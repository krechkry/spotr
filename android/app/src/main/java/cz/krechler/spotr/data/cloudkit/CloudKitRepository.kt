package cz.krechler.spotr.data.cloudkit

import cz.krechler.spotr.data.SpotRepository
import cz.krechler.spotr.model.ModerationDecision
import cz.krechler.spotr.model.PublicKnowledge
import cz.krechler.spotr.model.PublicPhoto
import cz.krechler.spotr.model.PublicSpot
import cz.krechler.spotr.model.Visibility
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.serialization.json.JsonPrimitive

/**
 * Public spots from CloudKit, like iOS `Community.fetch(tiles:)`: spots and reports per geohash tile,
 * moderator decisions for everyone (refreshed every 10 minutes). Waiting, rejected, removed and
 * reported (3+) spots are left out ([Visibility]).
 */
class CloudKitRepository(private val client: CloudKitClient) : SpotRepository {
    private val moderationLock = Mutex()
    private var moderation: Map<String, ModerationDecision> = emptyMap()
    private var moderationFetched = 0L

    private suspend fun decisions(): Map<String, ModerationDecision> = moderationLock.withLock {
        if (System.currentTimeMillis() - moderationFetched > 10 * 60 * 1000) {
            moderation = client.query("Moderation", emptyList(), listOf("targetID", "action", "createdAt"))
                .mapNotNull(Records::decision).toMap()
            moderationFetched = System.currentTimeMillis()
        }
        moderation
    }

    override suspend fun spotsInTiles(tiles: List<String>): List<PublicSpot> = coroutineScope {
        if (tiles.isEmpty()) return@coroutineScope emptyList()
        val filter = listOf(CloudKitClient.Filter("geohash", "IN", CloudKitClient.stringList(tiles), "STRING_LIST"))
        val spots = async { client.query("PublicSpot", filter) }
        val reports = async { client.query("Report", filter, listOf("targetID", "reporterID", "createdAt", "reason")) }
        val decisions = async { decisions() }
        // "Removed by the spot's author" is only for street knowledge, it never counts toward the 3 reports (like iOS).
        val reportsBySpot = reports.await().filter { Records.string(it, "reason") != "removedBySpotOwner" }.groupBy { Records.string(it, "targetID")?.uppercase().orEmpty() }
            .mapValues { (_, list) ->
                list.associate { (Records.string(it, "reporterID").orEmpty()) to (Records.long(it, "createdAt") ?: 0L) }
            }
        val moderation = decisions.await()
        spots.await().mapNotNull(Records::spot).filter { spot ->
            Visibility.isShown(spot, reportsBySpot[spot.id].orEmpty(), moderation[spot.id])
        }
    }

    override suspend fun spot(id: String): PublicSpot? {
        val spot = client.lookup(listOf("spot.${id.uppercase()}")).firstNotNullOfOrNull(Records::spot) ?: return null
        val moderation = decisions()
        return spot.takeIf { !Visibility.isWaiting(it.review, moderation[it.id]) && moderation[it.id]?.action?.hides != true }
    }

    override suspend fun photos(spot: PublicSpot): List<PublicPhoto> {
        if (spot.photoIDs.isEmpty()) return emptyList()
        val byID = client.lookup(spot.photoIDs.map { "photo.$it" }).mapNotNull(Records::photo).associateBy { it.id }
        val moderation = decisions()
        return spot.photoIDs.mapNotNull { byID[it] }.filter { moderation[it.id]?.action?.hides != true }
    }

    override suspend fun knowledge(spot: PublicSpot): List<PublicKnowledge> {
        if (spot.type.isPark) return emptyList()
        val filter = listOf(CloudKitClient.Filter("spotID", "EQUALS", JsonPrimitive(spot.id), "STRING"))
        val moderation = decisions()
        return client.query("PublicKnowledge", filter).mapNotNull(Records::knowledge)
            .filter { moderation[it.id]?.action?.hides != true }
    }
}
