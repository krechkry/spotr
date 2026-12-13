package cz.krechler.spotr.data

import android.content.Context
import cz.krechler.spotr.model.PublicPhoto
import cz.krechler.spotr.model.PublicSpot
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.longOrNull
import java.io.File

/**
 * Spots I added on this phone. Others see them only after a moderator approves them, so the public
 * database does not give them back while they wait: the phone keeps a copy (the spot and its public,
 * blurred photos, no location from the photos) to show them on my map and card with "Waiting for approval".
 * When the public version comes (approved), it replaces the copy.
 */
class MySpots(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private val photoDir = File(context.applicationContext.filesDir, "my_photos")

    fun load(): List<PublicSpot> = MySpotsCodec.decode(prefs.getString(KEY, null))

    /** Saves the spot and its public photos. */
    fun add(spot: PublicSpot, photos: List<PublicPhotoUpload>) {
        photoDir.mkdirs()
        photos.forEach { p ->
            runCatching {
                File(photoDir, "${p.id}_full.jpg").writeBytes(p.fullJpeg)
                File(photoDir, "${p.id}_thumb.jpg").writeBytes(p.thumbJpeg)
            }
        }
        val all = load().filter { it.id != spot.id } + spot
        prefs.edit().putString(KEY, MySpotsCodec.encode(all)).apply()
    }

    /** The saved photos of my spot, in its order. Empty when there are none on this phone. */
    fun photos(spot: PublicSpot): List<PublicPhoto> = spot.photoIDs.mapNotNull { id ->
        val full = File(photoDir, "${id}_full.jpg")
        if (!full.exists()) return@mapNotNull null
        val thumb = File(photoDir, "${id}_thumb.jpg")
        PublicPhoto(
            id = id,
            spotID = spot.id,
            thumbUrl = (if (thumb.exists()) thumb else full).toURI().toString(),
            fullUrl = full.toURI().toString(),
            authorName = spot.authorName,
        )
    }

    private companion object {
        const val PREFS = "spotr_mine"
        const val KEY = "mySpots"
    }
}

/** The text form of my saved spots (JSON list). Unknown or broken entries are skipped. */
object MySpotsCodec {
    fun encode(spots: List<PublicSpot>): String = JsonArray(spots.map(::toJson)).toString()

    fun decode(text: String?): List<PublicSpot> {
        if (text.isNullOrBlank()) return emptyList()
        val array = runCatching { Json.parseToJsonElement(text).jsonArray }.getOrNull() ?: return emptyList()
        return array.mapNotNull { runCatching { fromJson(it.jsonObject) }.getOrNull() }
    }

    private fun toJson(s: PublicSpot): JsonObject {
        val map = mutableMapOf(
            "id" to JsonPrimitive(s.id),
            "name" to JsonPrimitive(s.name),
            "type" to JsonPrimitive(s.typeRaw),
            "extraTypes" to JsonArray(s.extraTypesRaw.map(::JsonPrimitive)),
            "note" to JsonPrimitive(s.note),
            "bust" to JsonPrimitive(s.bustRaw),
            "bestTime" to JsonPrimitive(s.bestTime),
            "bestTimeTags" to JsonArray(s.bestTimeTags.map(::JsonPrimitive)),
            "photoIDs" to JsonArray(s.photoIDs.map(::JsonPrimitive)),
            "lat" to JsonPrimitive(s.latitude),
            "lon" to JsonPrimitive(s.longitude),
            "createdAt" to JsonPrimitive(s.createdAt),
            "publishedAt" to JsonPrimitive(s.publishedAt),
            "authorID" to JsonPrimitive(s.authorID),
            "authorName" to JsonPrimitive(s.authorName),
            "verified" to JsonPrimitive(s.verified),
        )
        s.review?.let { map["review"] = JsonPrimitive(it) }
        s.parkInfo?.let { map["parkInfo"] = JsonPrimitive(it) }
        return JsonObject(map)
    }

    private fun fromJson(o: JsonObject): PublicSpot? {
        fun str(key: String) = o[key]?.jsonPrimitive?.contentOrNull
        fun list(key: String) = o[key]?.jsonArray?.mapNotNull { it.jsonPrimitive.contentOrNull }.orEmpty()
        val id = str("id")?.takeIf { it.isNotBlank() } ?: return null
        val lat = o["lat"]?.jsonPrimitive?.doubleOrNull ?: return null
        val lon = o["lon"]?.jsonPrimitive?.doubleOrNull ?: return null
        return PublicSpot(
            id = id,
            name = str("name").orEmpty(),
            typeRaw = str("type").orEmpty(),
            extraTypesRaw = list("extraTypes"),
            note = str("note").orEmpty(),
            bustRaw = str("bust").orEmpty(),
            bestTime = str("bestTime").orEmpty(),
            bestTimeTags = list("bestTimeTags"),
            photoIDs = list("photoIDs"),
            latitude = lat,
            longitude = lon,
            createdAt = o["createdAt"]?.jsonPrimitive?.longOrNull ?: 0,
            publishedAt = o["publishedAt"]?.jsonPrimitive?.longOrNull ?: 0,
            authorID = str("authorID").orEmpty(),
            authorName = str("authorName").orEmpty(),
            verified = o["verified"]?.jsonPrimitive?.booleanOrNull ?: false,
            review = str("review"),
            parkInfo = str("parkInfo"),
        )
    }
}
