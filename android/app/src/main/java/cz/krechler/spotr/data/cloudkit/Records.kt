package cz.krechler.spotr.data.cloudkit

import cz.krechler.spotr.model.ModerationAction
import cz.krechler.spotr.model.ModerationDecision
import cz.krechler.spotr.model.PublicKnowledge
import cz.krechler.spotr.model.PublicPhoto
import cz.krechler.spotr.model.PublicSpot
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.longOrNull

/**
 * Records of the public database (CloudKit Web Services JSON) to app values. Field names as iOS
 * (`PublicSpotFields.Key`, `Config/CloudKitSchema.ckdb`). Texts from others are cut to the iOS limits.
 */
object Records {
    // Limits from iOS `TextLimits.swift`.
    const val NAME_LIMIT = 60
    const val NOTE_LIMIT = 500
    const val BEST_TIME_LIMIT = 60
    const val NICKNAME_LIMIT = 24

    private fun JsonObject.fields(): JsonObject? = this["fields"] as? JsonObject
    private fun JsonObject.value(key: String) = (fields()?.get(key) as? JsonObject)?.get("value")

    fun string(record: JsonObject, key: String): String? = (record.value(key) as? JsonPrimitive)?.takeIf { it.isString }?.content
    fun text(record: JsonObject, key: String, limit: Int): String = string(record, key).orEmpty().trim().take(limit)
    fun long(record: JsonObject, key: String): Long? = (record.value(key) as? JsonPrimitive)?.longOrNull
    fun strings(record: JsonObject, key: String): List<String> =
        (record.value(key) as? JsonArray)?.mapNotNull { (it as? JsonPrimitive)?.content } ?: emptyList()

    fun recordName(record: JsonObject): String = (record["recordName"] as? JsonPrimitive)?.content.orEmpty()

    /** Creation time in ms (`created.timestamp`). */
    fun created(record: JsonObject): Long? = ((record["created"] as? JsonObject)?.get("timestamp") as? JsonPrimitive)?.longOrNull

    /** Download URL of an asset field; CloudKit puts `${f}` where the file name goes. */
    fun assetURL(record: JsonObject, key: String, fileName: String = "photo.jpg"): String? {
        val asset = record.value(key) as? JsonObject ?: return null
        val url = (asset["downloadURL"] as? JsonPrimitive)?.content ?: return null
        return url.replace("\${f}", fileName)
    }

    fun spot(record: JsonObject): PublicSpot? {
        val name = recordName(record)
        if (!name.startsWith("spot.")) return null
        val id = name.removePrefix("spot.").uppercase()
        val location = record.value("location") as? JsonObject ?: return null
        val lat = (location["latitude"] as? JsonPrimitive)?.doubleOrNull ?: return null
        val lon = (location["longitude"] as? JsonPrimitive)?.doubleOrNull ?: return null
        return PublicSpot(
            id = id,
            name = text(record, "name", NAME_LIMIT),
            typeRaw = string(record, "type").orEmpty(),
            extraTypesRaw = strings(record, "extraTypes"),
            note = text(record, "note", NOTE_LIMIT),
            bustRaw = string(record, "bust").orEmpty(),
            bestTime = text(record, "bestTime", BEST_TIME_LIMIT),
            bestTimeTags = strings(record, "bestTimeTags"),
            photoIDs = strings(record, "photoIDs").filter { it !in strings(record, "rejectedPhotoIDs") },
            latitude = lat,
            longitude = lon,
            createdAt = long(record, "createdAt") ?: 0,
            publishedAt = long(record, "publishedAt") ?: created(record) ?: 0,
            authorID = string(record, "authorID").orEmpty(),
            authorName = text(record, "authorName", NICKNAME_LIMIT),
            verified = (long(record, "verifiedOnSite") ?: 0) != 0L,
            review = string(record, "review"),
            parkInfo = string(record, "parkInfo")?.takeIf { it.isNotEmpty() },
        )
    }

    fun photo(record: JsonObject): PublicPhoto? {
        val name = recordName(record)
        if (!name.startsWith("photo.")) return null
        return PublicPhoto(
            id = name.removePrefix("photo."),
            spotID = string(record, "spotID").orEmpty().uppercase(),
            thumbUrl = assetURL(record, "thumb") ?: assetURL(record, "full"),
            fullUrl = assetURL(record, "full"),
            authorName = text(record, "authorName", NICKNAME_LIMIT),
        )
    }

    fun knowledge(record: JsonObject): PublicKnowledge? {
        val name = recordName(record)
        if (!name.startsWith("knowledge.")) return null
        return PublicKnowledge(
            id = name.removePrefix("knowledge.").uppercase(),
            spotID = string(record, "spotID").orEmpty().uppercase(),
            kind = string(record, "kind").orEmpty(),
            title = text(record, "title", 100),
            url = string(record, "url").orEmpty().trim(),
            seconds = long(record, "seconds"),
            rider = text(record, "rider", 40),
            sport = string(record, "sport").orEmpty(),
            `when` = text(record, "when", 20),
            authorName = text(record, "authorName", NICKNAME_LIMIT),
        )
    }

    /** Moderator decisions by target id (`Moderation`, one record per target). */
    fun decision(record: JsonObject): Pair<String, ModerationDecision>? {
        val target = string(record, "targetID")?.uppercase() ?: return null
        val action = ModerationAction.fromRaw(string(record, "action")) ?: return null
        val date = long(record, "createdAt") ?: created(record) ?: 0
        return target to ModerationDecision(action, date)
    }
}
