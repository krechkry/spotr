package cz.krechler.spotr.data

import cz.krechler.spotr.model.PublicKnowledge
import cz.krechler.spotr.model.PublicPhoto
import cz.krechler.spotr.model.PublicSpot

/** Made-up public spots around Prague, Brno and Vienna, so the app works before CloudKit is connected. */
object DemoRepository : SpotRepository {
    private val day = 24L * 3600 * 1000
    private val now = System.currentTimeMillis()

    val spots: List<PublicSpot> = listOf(
        PublicSpot("D0000001-0000-4000-8000-000000000001", "Letná handrail", "rail-down", note = "Ten stairs, smooth run up. Security on weekdays.", bustRaw = "sometimes", bestTimeTags = listOf("weekend", "evening"), latitude = 50.0975, longitude = 14.4205, publishedAt = now - 3 * day, authorName = "Kuba"),
        PublicSpot("D0000001-0000-4000-8000-000000000002", "Stalin ledges", "box-flat", extraTypesRaw = listOf("manual-pad"), note = "Classic marble ledges above the river.", bustRaw = "chill", latitude = 50.0961, longitude = 14.4157, publishedAt = now - 40 * day, authorName = "Anna"),
        PublicSpot("D0000001-0000-4000-8000-000000000003", "Vinohrady hubba", "box-down", bustRaw = "instant", latitude = 50.0755, longitude = 14.4378, publishedAt = now - 90 * day),
        PublicSpot("D0000001-0000-4000-8000-000000000004", "Smíchov wallride", "wallride", note = "Smooth wall behind the mall.", latitude = 50.0712, longitude = 14.4035, publishedAt = now - 10 * day, authorName = "Tom"),
        PublicSpot("D0000001-0000-4000-8000-000000000005", "Florenc gap", "gap", latitude = 50.0905, longitude = 14.4400, publishedAt = now - 200 * day, authorName = "Kuba"),
        PublicSpot("D0000001-0000-4000-8000-000000000006", "Žižkov stairs", "stairs", latitude = 50.0838, longitude = 14.4517, publishedAt = now - 5 * day),
        PublicSpot("D0000001-0000-4000-8000-000000000007", "Karlín bank", "bank", latitude = 50.0927, longitude = 14.4520, publishedAt = now - 60 * day, authorName = "Eva"),
        PublicSpot("D0000001-0000-4000-8000-000000000008", "Holešovice quarter", "quarter", latitude = 50.1030, longitude = 14.4400, publishedAt = now - 15 * day),
        PublicSpot("D0000001-0000-4000-8000-000000000009", "Výstaviště random jib", "other", latitude = 50.1065, longitude = 14.4300, publishedAt = now - 2 * day),
        PublicSpot("D0000001-0000-4000-8000-00000000000A", "Demo skatepark Štvanice", "skatepark", note = "Outdoor park with bowl and street section.", latitude = 50.0950, longitude = 14.4330, publishedAt = now - 100 * day, parkInfo = null),
        PublicSpot("D0000001-0000-4000-8000-00000000000B", "Demo pumptrack Ládví", "pumptrack-asphalt", latitude = 50.1270, longitude = 14.4690, publishedAt = now - 30 * day),
        PublicSpot("D0000001-0000-4000-8000-00000000000C", "Demo dirt Prokopák", "pumptrack-dirt", latitude = 50.0370, longitude = 14.3350, publishedAt = now - 30 * day),
        PublicSpot("D0000001-0000-4000-8000-00000000000D", "Brno rail", "rail-flat", latitude = 49.1951, longitude = 16.6068, publishedAt = now - 20 * day, authorName = "Petr"),
        PublicSpot("D0000001-0000-4000-8000-00000000000E", "Brno drop", "drop", latitude = 49.1990, longitude = 16.6100, publishedAt = now - 20 * day),
        PublicSpot("D0000001-0000-4000-8000-00000000000F", "Wien curved wall", "curved-wallride", latitude = 48.2082, longitude = 16.3738, publishedAt = now - 8 * day),
    )

    override suspend fun spotsInTiles(tiles: List<String>): List<PublicSpot> =
        spots.filter { it.geohash in tiles && it.isVisibleToOthers }

    override suspend fun spot(id: String): PublicSpot? = spots.firstOrNull { it.id.equals(id, ignoreCase = true) }

    override suspend fun photos(spot: PublicSpot): List<PublicPhoto> = emptyList()

    override suspend fun knowledge(spot: PublicSpot): List<PublicKnowledge> =
        if (spot.id.endsWith("01")) listOf(
            PublicKnowledge("K1", spot.id, "abd", title = "Double peg down", rider = "Kuba", sport = "bmx"),
            PublicKnowledge("K2", spot.id, "video", title = "Street part 2025", url = "https://vimeo.com/76979871", seconds = 95, rider = "Anna"),
        ) else emptyList()
}
