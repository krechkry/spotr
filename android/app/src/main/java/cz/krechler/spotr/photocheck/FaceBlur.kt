package cz.krechler.spotr.photocheck

import android.graphics.Bitmap
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * Faces blurred in the public version of a photo, port of iOS `Spotr/Community/FaceBlur.swift`.
 * A rider on the spot or a person in the background does not block the photo, only their face gets blurred
 * in the public copy. Runs on the phone only (ML Kit face detection, see [PhotoAnalyzer]).
 *
 * Difference from iOS: iOS also blurs the head of a person seen from the side or from behind
 * (`VNDetectHumanRectanglesRequest`). ML Kit face detection only finds faces turned towards the camera, there is
 * no person detector without a new dependency, so heads without a visible face stay as they are.
 *
 * The pixel work is plain Kotlin on an ARGB [IntArray] (no RenderScript), so it is testable on the JVM.
 */
object FaceBlur {
    /** Padding around a face (share of width and height on each side), so chin and hair are not recognizable. */
    const val FACE_PADDING = 0.45
    /** How many squares across the area: few = not recognizable. */
    const val BLOCKS_ACROSS = 6.0

    /** Areas to blur (0 to 1, origin top left) from the found faces. */
    fun regions(faces: List<NormRect>): List<NormRect> = faces.map { it.padded(FACE_PADDING) }

    /** Square size in pixels for an area (iOS: `max(4, max(w, h) / blocksAcross)`). */
    fun blockSize(widthPx: Int, heightPx: Int): Int = max(4, (max(widthPx, heightPx) / BLOCKS_ACROSS).roundToInt())

    /** Box blur radius for 3 passes that matches a Gaussian with sigma = block * 0.5 (iOS `applyingGaussianBlur`). */
    fun blurRadius(block: Int): Int {
        val sigma = block * 0.5
        val width = sqrt(12 * sigma * sigma / 3 + 1)
        return max(1, ((width - 1) / 2).roundToInt())
    }

    /**
     * Blurs [regions] in an ARGB image in place: squares (pixelate) and then a soft blur, size by the area.
     * Each area is made from the original pixels, like iOS (every blur starts from `original`).
     */
    fun blurPixels(pixels: IntArray, width: Int, height: Int, regions: List<NormRect>): Int {
        if (regions.isEmpty() || width <= 0 || height <= 0) return 0
        val original = pixels.copyOf()
        var done = 0
        for (region in regions) {
            val left = floor(region.left * width).toInt().coerceIn(0, width)
            val top = floor(region.top * height).toInt().coerceIn(0, height)
            val right = ceil(region.right * width).toInt().coerceIn(0, width)
            val bottom = ceil(region.bottom * height).toInt().coerceIn(0, height)
            if (right - left <= 0 || bottom - top <= 0) continue
            val block = blockSize(right - left, bottom - top)
            val radius = blurRadius(block)
            // Work window: the area and room for the blur around it (the blur reads pixels outside the area).
            val margin = radius * 3 + block
            val wl = max(0, left - margin); val wt = max(0, top - margin)
            val wr = min(width, right + margin); val wb = min(height, bottom + margin)
            val ww = wr - wl; val wh = wb - wt
            val window = IntArray(ww * wh)
            for (y in 0 until wh) System.arraycopy(original, (wt + y) * width + wl, window, y * ww, ww)
            pixelate(window, ww, wh, originX = left - wl, originY = top - wt, block = block)
            repeat(3) { boxBlur(window, ww, wh, radius) }
            for (y in top until bottom) {
                System.arraycopy(window, (y - wt) * ww + (left - wl), pixels, y * width + left, right - left)
            }
            done++
        }
        return done
    }

    /** Squares of [block] pixels aligned to ([originX], [originY]) (iOS `CIPixellate` with the center at the area). */
    internal fun pixelate(px: IntArray, w: Int, h: Int, originX: Int, originY: Int, block: Int) {
        val startX = originX - ceil(originX.toDouble() / block).toInt() * block
        val startY = originY - ceil(originY.toDouble() / block).toInt() * block
        var by = startY
        while (by < h) {
            var bx = startX
            while (bx < w) {
                val x0 = max(0, bx); val x1 = min(w, bx + block)
                val y0 = max(0, by); val y1 = min(h, by + block)
                if (x1 > x0 && y1 > y0) {
                    var a = 0L; var r = 0L; var g = 0L; var b = 0L
                    for (y in y0 until y1) for (x in x0 until x1) {
                        val c = px[y * w + x]
                        a += (c ushr 24) and 0xFF; r += (c shr 16) and 0xFF; g += (c shr 8) and 0xFF; b += c and 0xFF
                    }
                    val n = ((x1 - x0) * (y1 - y0)).toLong()
                    val avg = ((a / n).toInt() shl 24) or ((r / n).toInt() shl 16) or ((g / n).toInt() shl 8) or (b / n).toInt()
                    for (y in y0 until y1) for (x in x0 until x1) px[y * w + x] = avg
                }
                bx += block
            }
            by += block
        }
    }

    /** One horizontal and one vertical box blur pass with edge clamping. */
    internal fun boxBlur(px: IntArray, w: Int, h: Int, radius: Int) {
        val tmp = IntArray(px.size)
        pass(px, tmp, w, h, radius, horizontal = true)
        pass(tmp, px, w, h, radius, horizontal = false)
    }

    private fun pass(src: IntArray, dst: IntArray, w: Int, h: Int, radius: Int, horizontal: Boolean) {
        val lines = if (horizontal) h else w
        val len = if (horizontal) w else h
        val size = 2 * radius + 1
        for (line in 0 until lines) {
            fun at(i: Int): Int {
                val k = i.coerceIn(0, len - 1)
                return if (horizontal) src[line * w + k] else src[k * w + line]
            }
            var a = 0; var r = 0; var g = 0; var b = 0
            for (i in -radius..radius) {
                val c = at(i)
                a += (c ushr 24) and 0xFF; r += (c shr 16) and 0xFF; g += (c shr 8) and 0xFF; b += c and 0xFF
            }
            for (i in 0 until len) {
                val out = ((a / size) shl 24) or ((r / size) shl 16) or ((g / size) shl 8) or (b / size)
                if (horizontal) dst[line * w + i] = out else dst[i * w + line] = out
                val add = at(i + radius + 1); val sub = at(i - radius)
                a += ((add ushr 24) and 0xFF) - ((sub ushr 24) and 0xFF)
                r += ((add shr 16) and 0xFF) - ((sub shr 16) and 0xFF)
                g += ((add shr 8) and 0xFF) - ((sub shr 8) and 0xFF)
                b += (add and 0xFF) - (sub and 0xFF)
            }
        }
    }

    /** Blurs the faces in a mutable copy of [bitmap]. Returns the bitmap to use (the same one when nothing to blur). */
    fun blur(bitmap: Bitmap, faces: List<NormRect>): Bitmap {
        val regions = regions(faces)
        if (regions.isEmpty()) return bitmap
        val w = bitmap.width; val h = bitmap.height
        val pixels = IntArray(w * h)
        bitmap.getPixels(pixels, 0, w, 0, 0, w, h)
        blurPixels(pixels, w, h, regions)
        val out = bitmap.copy(Bitmap.Config.ARGB_8888, true)
        out.setPixels(pixels, 0, w, 0, 0, w, h)
        return out
    }
}
