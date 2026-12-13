package cz.krechler.spotr.data

import cz.krechler.spotr.model.PublicKnowledge
import cz.krechler.spotr.model.PublicPhoto
import cz.krechler.spotr.model.PublicSpot

/**
 * Where public spots come from. [DemoRepository] now (no CloudKit token yet), later a CloudKit Web Services
 * implementation of the same interface (session Android 01 verifies reading and writing).
 */
interface SpotRepository {
    /** Spots in the given geohash tiles (4 characters, see `Geohash.tiles`). */
    suspend fun spotsInTiles(tiles: List<String>): List<PublicSpot>
    suspend fun spot(id: String): PublicSpot?
    /** Photos of a spot in the spot's order (`PublicSpot.photoIDs`). */
    suspend fun photos(spot: PublicSpot): List<PublicPhoto>
    suspend fun knowledge(spot: PublicSpot): List<PublicKnowledge>
}

object Repositories {
    /** The repository the app uses. Swapped for the CloudKit one when the token exists. */
    var spots: SpotRepository = DemoRepository
}
