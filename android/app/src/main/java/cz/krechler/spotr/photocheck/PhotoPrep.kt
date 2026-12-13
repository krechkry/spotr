package cz.krechler.spotr.photocheck

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.net.Uri
import android.util.Log
import android.os.Build
import android.provider.MediaStore
import android.provider.OpenableColumns
import androidx.exifinterface.media.ExifInterface
import com.google.android.gms.tasks.Task
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetectorOptions
import com.google.mlkit.vision.label.ImageLabeling
import com.google.mlkit.vision.label.defaults.ImageLabelerOptions
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.util.UUID
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlin.math.max
import kotlin.math.roundToInt

/** Sizes and JPEG quality of the public copies, the same as iOS uploads. */
object PublicPhotoSpec {
    /** iOS `PhotoStore.publicSize` (1200 px longer side) at quality 0.72 (`makePublicCopy`). */
    const val FULL_SIZE = 1200
    const val FULL_QUALITY = 72
    /** iOS `PhotoStore.thumbSize` (300 px) at 0.75; when faces get blurred iOS rewrites it at 0.72. */
    const val THUMB_SIZE = 300
    const val THUMB_QUALITY = 75
    const val THUMB_BLURRED_QUALITY = 72

    /** New photo id like iOS (`UUID().uuidString`, upper case). Public record name is `photo.<id>`. */
    fun newID(): String = UUID.randomUUID().toString().uppercase()

    /** Size that fits [maxSide] on the longer side. Never bigger than the original (like ImageIO thumbnails). */
    fun fitted(width: Int, height: Int, maxSide: Int): Pair<Int, Int> {
        val longer = max(width, height)
        if (longer <= maxSide || longer == 0) return width to height
        val scale = maxSide.toDouble() / longer
        return max(1, (width * scale).roundToInt()) to max(1, (height * scale).roundToInt())
    }

    /** `BitmapFactory` sample size that still leaves at least [maxSide] on the longer side. */
    fun sampleSize(width: Int, height: Int, maxSide: Int): Int {
        var sample = 1
        while (max(width, height) / (sample * 2) >= maxSide) sample *= 2
        return sample
    }
}

/** A picked photo ready to publish: checked, faces blurred, public JPEGs without any EXIF (no location). */
class PreparedPhoto(
    val id: String,
    val source: Uri,
    /** GPS of the original, only to place the pin and for "Verified on site". Never stored or sent. */
    val location: Pair<Double, Double>?,
    val origin: PhotoOrigin,
    val verdict: PhotoVerdict,
    val fullJpeg: ByteArray,
    val thumbJpeg: ByteArray,
    /** Small preview for the form (the public, blurred version). */
    val preview: Bitmap,
    val blurredFaces: Int,
)

/** Metadata of the original photo. */
data class PhotoMeta(
    val width: Int,
    val height: Int,
    val orientation: Int,
    val location: Pair<Double, Double>?,
    val userComment: String?,
    val make: String?,
    val model: String?,
    val hasExposure: Boolean,
    val fileName: String?,
    val mimeType: String?,
) {
    val origin: PhotoOrigin
        get() = PhotoOrigin.classify(userComment, make, model, hasExposure, width, height, fileName, mimeType)
}

/** Reading, checking (ML Kit) and preparing the public versions of picked photos. All on the phone. */
object PhotoPrep {
    private const val TAG = "SpotrPhoto"

    /** ACCESS_MEDIA_LOCATION is needed for the GPS of photos (Android 10+ hides it otherwise). */
    fun hasMediaLocation(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            context.checkSelfPermission(Manifest.permission.ACCESS_MEDIA_LOCATION) == PackageManager.PERMISSION_GRANTED

    /**
     * Uri with the original metadata when allowed (`MediaStore.setRequireOriginal`). Photo picker uris may not
     * support it: then the plain uri, and the location is usually missing (the pin starts at the map center).
     */
    private fun originalUri(context: Context, uri: Uri): Uri {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q || !hasMediaLocation(context)) return uri
        val original = runCatching { MediaStore.setRequireOriginal(uri) }.getOrNull() ?: return uri
        // Check it really opens (picker uris throw for the original).
        return runCatching { context.contentResolver.openInputStream(original)?.use { } ; original }.getOrDefault(uri)
    }

    fun readMeta(context: Context, uri: Uri): PhotoMeta? {
        val resolver = context.contentResolver
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        // decodeStream returns null when only reading the size, so the stream itself says whether the photo opened.
        resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds); Unit } ?: return null
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        val exif = runCatching {
            resolver.openInputStream(originalUri(context, uri))?.use { ExifInterface(it) }
        }.getOrNull()
        val latLong = exif?.latLong?.takeIf { it.size == 2 && !(it[0] == 0.0 && it[1] == 0.0) }
        val fileName = runCatching {
            resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) c.getString(0) else null
            }
        }.getOrNull()
        val exposure = listOf(ExifInterface.TAG_EXPOSURE_TIME, ExifInterface.TAG_F_NUMBER, ExifInterface.TAG_PHOTOGRAPHIC_SENSITIVITY)
            .any { exif?.getAttribute(it) != null }
        return PhotoMeta(
            width = bounds.outWidth,
            height = bounds.outHeight,
            orientation = exif?.getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
                ?: ExifInterface.ORIENTATION_NORMAL,
            location = latLong?.let { it[0] to it[1] },
            userComment = exif?.getAttribute(ExifInterface.TAG_USER_COMMENT),
            make = exif?.getAttribute(ExifInterface.TAG_MAKE),
            model = exif?.getAttribute(ExifInterface.TAG_MODEL),
            hasExposure = exposure,
            fileName = fileName,
            mimeType = resolver.getType(uri) ?: bounds.outMimeType,
        )
    }

    /** Decodes the photo upright (EXIF orientation applied) and at most [maxSide] on the longer side. */
    fun loadUpright(context: Context, uri: Uri, meta: PhotoMeta, maxSide: Int): Bitmap? {
        val options = BitmapFactory.Options().apply {
            inSampleSize = PublicPhotoSpec.sampleSize(meta.width, meta.height, maxSide)
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        val decoded = context.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) }
            ?: return null
        val (w, h) = PublicPhotoSpec.fitted(decoded.width, decoded.height, maxSide)
        // Scale first, then turn upright (post order: the scale is applied before the orientation).
        val full = Matrix().apply {
            setScale(w.toFloat() / decoded.width, h.toFloat() / decoded.height)
            postConcat(orientationMatrix(meta.orientation))
        }
        val result = Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, full, true)
        if (result !== decoded) decoded.recycle()
        return result
    }

    /** EXIF orientation as a matrix (same mapping as Glide `TransformationUtils`). */
    private fun orientationMatrix(orientation: Int): Matrix = Matrix().apply {
        when (orientation) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> setScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> setRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> { setRotate(180f); postScale(-1f, 1f) }
            ExifInterface.ORIENTATION_TRANSPOSE -> { setRotate(90f); postScale(-1f, 1f) }
            ExifInterface.ORIENTATION_ROTATE_90 -> setRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> { setRotate(-90f); postScale(-1f, 1f) }
            ExifInterface.ORIENTATION_ROTATE_270 -> setRotate(-90f)
        }
    }

    /** ML Kit labels and faces of an upright bitmap. Null when ML Kit fails (the photo then passes, like iOS). */
    suspend fun analyze(bitmap: Bitmap): PhotoAnalysis? {
        val image = InputImage.fromBitmap(bitmap, 0)
        // Low threshold: the rules need weak labels too (unsure margin, interior hints).
        val labeler = ImageLabeling.getClient(ImageLabelerOptions.Builder().setConfidenceThreshold(0.1f).build())
        val detector = FaceDetection.getClient(
            FaceDetectorOptions.Builder()
                .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_ACCURATE)
                .setMinFaceSize(0.02f)
                .build(),
        )
        return try {
            val labels = labeler.process(image).await().associate { it.text to it.confidence }
            val w = bitmap.width.toDouble(); val h = bitmap.height.toDouble()
            val faces = detector.process(image).await().map { f ->
                val b = f.boundingBox
                NormRect(b.left / w, b.top / h, b.right / w, b.bottom / h).clamped()
            }
            PhotoAnalysis(labels, faces)
        } catch (e: Exception) {
            null
        } finally {
            labeler.close()
            detector.close()
        }
    }

    fun jpeg(bitmap: Bitmap, quality: Int): ByteArray =
        ByteArrayOutputStream().use { out ->
            // Bitmap.compress writes only the image: no EXIF, no GPS.
            bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
            out.toByteArray()
        }

    /**
     * Reads, checks and prepares one picked photo: upright 1200 px copy, ML Kit check, faces blurred,
     * public JPEGs (full 1200 px, thumb 300 px) without metadata. Null when it is not a readable image.
     */
    suspend fun prepare(context: Context, uri: Uri): PreparedPhoto? = withContext(Dispatchers.Default) {
        val meta = runCatching { readMeta(context, uri) }
            .onFailure { Log.w(TAG, "reading the photo failed", it) }.getOrNull()
            ?: return@withContext null.also { Log.w(TAG, "no photo data: $uri") }
        val upright = runCatching { loadUpright(context, uri, meta, PublicPhotoSpec.FULL_SIZE) }
            .onFailure { Log.w(TAG, "decoding the photo failed", it) }.getOrNull()
            ?: return@withContext null
        val origin = meta.origin
        val analysis = analyze(upright)
        val verdict = when {
            origin == PhotoOrigin.SCREENSHOT -> PhotoVerdict.Blocked(PhotoBlockReason.SCREENSHOT)
            analysis == null -> PhotoVerdict.Ok
            else -> analysis.verdict(isScreenshot = false, noCameraInfo = origin == PhotoOrigin.NO_CAMERA)
        }
        val faces = analysis?.faces.orEmpty()
        val blurred = FaceBlur.blur(upright, faces)
        val full = jpeg(blurred, PublicPhotoSpec.FULL_QUALITY)
        val (tw, th) = PublicPhotoSpec.fitted(blurred.width, blurred.height, PublicPhotoSpec.THUMB_SIZE)
        val thumb = Bitmap.createScaledBitmap(blurred, tw, th, true)
        val thumbJpeg = jpeg(thumb, if (faces.isEmpty()) PublicPhotoSpec.THUMB_QUALITY else PublicPhotoSpec.THUMB_BLURRED_QUALITY)
        if (blurred !== upright) blurred.recycle()
        upright.recycle()
        PreparedPhoto(
            id = PublicPhotoSpec.newID(),
            source = uri,
            location = meta.location,
            origin = origin,
            verdict = verdict,
            fullJpeg = full,
            thumbJpeg = thumbJpeg,
            preview = thumb,
            blurredFaces = faces.size,
        )
    }

    /** Only the GPS of a photo again (after the rider allowed photo locations). */
    fun location(context: Context, uri: Uri): Pair<Double, Double>? =
        runCatching { readMeta(context, uri)?.location }.getOrNull()
}

private suspend fun <T> Task<T>.await(): T = suspendCancellableCoroutine { cont ->
    addOnSuccessListener { cont.resume(it) }
    addOnFailureListener { cont.resumeWithException(it) }
    addOnCanceledListener { cont.cancel() }
}
