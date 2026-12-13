package cz.krechler.spotr.data

import cz.krechler.spotr.BuildConfig
import cz.krechler.spotr.data.cloudkit.CloudKitClient
import cz.krechler.spotr.data.cloudkit.CloudKitRepository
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
    /**
     * The repository the app uses: CloudKit when the build has an API token (`cloudkit.apiToken` in
     * `android/local.properties` or `SPOTR_CK_API_TOKEN`, never in git), else the made-up demo spots.
     */
    var spots: SpotRepository = BuildConfig.CK_API_TOKEN.takeIf { it.isNotBlank() }
        ?.let { CloudKitRepository(CloudKitClient(it, BuildConfig.CK_ENVIRONMENT)) }
        ?: DemoRepository

    val isDemo: Boolean get() = spots === DemoRepository
}
