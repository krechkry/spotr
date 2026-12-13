package cz.krechler.spotr.data

import cz.krechler.spotr.model.PublicSpot
import kotlinx.coroutines.delay

/**
 * One public photo to upload (record `PublicPhoto`, name `photo.<id>`, assets `full` and `thumb`).
 * Both JPEGs are the public versions: faces blurred, no EXIF (no location), sizes as iOS
 * (`cz.krechler.spotr.photocheck.PublicPhotoSpec`).
 */
class PublicPhotoUpload(val id: String, val fullJpeg: ByteArray, val thumbJpeg: ByteArray)

/**
 * Writes a new public spot with its photos. [DemoPublisher] now; later a CloudKit Web Services implementation
 * (Apple ID sign-in, session Android 01) of the same interface. The spot comes with `review = "pending"`,
 * so others see it only after a moderator approves it.
 */
interface SpotPublisher {
    /** Uploads the photos, then the spot. Returns the spot as saved. */
    suspend fun publish(spot: PublicSpot, photos: List<PublicPhotoUpload>): Result<PublicSpot>
}

/** Pretends to upload: waits a moment and returns the spot. Nothing leaves the phone. */
object DemoPublisher : SpotPublisher {
    override suspend fun publish(spot: PublicSpot, photos: List<PublicPhotoUpload>): Result<PublicSpot> {
        delay(1200L + photos.size * 150L)
        return Result.success(spot)
    }
}

object Publishers {
    /** The publisher the app uses. Swapped for the CloudKit one when writing works. */
    var spots: SpotPublisher = DemoPublisher
}
