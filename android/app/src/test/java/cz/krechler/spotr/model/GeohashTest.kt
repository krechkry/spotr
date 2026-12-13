package cz.krechler.spotr.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class GeohashTest {
    @Test fun encodesLikeIOS() {
        assertEquals("u2fk", Geohash.encode(50.0755, 14.4378))
        assertEquals("u2ed", Geohash.encode(48.2082, 16.3738))

    }

    @Test fun pragueViewNeedsFewTiles() {
        val tiles = Geohash.tiles(49.95, 50.18, 14.25, 14.70)!!
        assertTrue("u2fk" in tiles)
        assertTrue(tiles.size <= Geohash.MAX_TILES)
    }

    @Test fun wholeCountryIsTooFar() {
        assertNull(Geohash.tiles(48.5, 51.1, 12.0, 18.9))
    }
}
