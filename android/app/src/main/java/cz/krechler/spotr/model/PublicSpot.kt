package cz.krechler.spotr.model

/**
 * A public spot (CloudKit record `PublicSpot`, record name `spot.<UUID>`), fields as iOS `PublicSpotFields`.
 * [id] is the UUID part of the record name (upper case like iOS).
 */
data class PublicSpot(
    val id: String,
    val name: String = "",
    val typeRaw: String = "",
    val extraTypesRaw: List<String> = emptyList(),
    val note: String = "",
    val bustRaw: String = "",
    val bestTime: String = "",
    val bestTimeTags: List<String> = emptyList(),
    val photoIDs: List<String> = emptyList(),
    val latitude: Double,
    val longitude: Double,
    val createdAt: Long = 0,
    val publishedAt: Long = 0,
    /** iCloud id of the author in the app. Empty = anonymous. */
    val authorID: String = "",
    val authorName: String = "",
    val verified: Boolean = false,
    /** "pending" = waits for a moderator (others do not see it), "approved", "rejected", null = old or approved. */
    val review: String? = null,
    /** Skatepark and pumptrack details (iOS `ParkInfo.raw`). */
    val parkInfo: String? = null,
) {
    val type: SpotType get() = SpotType.fromRaw(typeRaw)
    val extraTypes: List<SpotType> get() = extraTypesRaw.mapNotNull { r -> SpotType.entries.firstOrNull { it.raw == r } }
    val bust: BustLevel get() = BustLevel.fromRaw(bustRaw)
    val geohash: String get() = Geohash.encode(latitude, longitude)
    val recordName: String get() = "spot.$id"
    val isAnonymous: Boolean get() = authorID.isEmpty()

    /** Others see a spot only when it is not waiting for or rejected by moderation. */
    val isVisibleToOthers: Boolean get() = review == null || review == "approved"
}

/** A public photo (record `PublicPhoto`, name `photo.<id>`), [thumbUrl] and [fullUrl] from the assets. */
data class PublicPhoto(
    val id: String,
    val spotID: String,
    val thumbUrl: String?,
    val fullUrl: String?,
    val authorName: String = "",
)

/** Street knowledge entry (record `PublicKnowledge`): ABD (`kind` = "abd") or video part (`kind` = "video"). */
data class PublicKnowledge(
    val id: String,
    val spotID: String,
    val kind: String,
    val title: String = "",
    val url: String = "",
    val seconds: Long? = null,
    val rider: String = "",
    val sport: String = "",
    val `when`: String = "",
    val authorName: String = "",
)
