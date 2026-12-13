package cz.krechler.spotr.ui.map

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MapMathTest {
    @Test fun centerBelow() {
        assertEquals(50.0, MapMath.centerLatitudeBelow(50.0, 15.0, 0.0), 1e-9)
        val center = MapMath.centerLatitudeBelow(50.0, 15.0, 200.0)
        // 200 dp at zoom 15 in Prague (512 dp tiles) is about 200 * 1.54 m = 307 m south, 0.00276 degrees.
        assertTrue(center < 50.0)
        assertEquals(0.00276, 50.0 - center, 0.0002)
        // One zoom level closer, the same dp are half the distance.
        val next = MapMath.centerLatitudeBelow(50.0, 16.0, 200.0)
        assertEquals((50.0 - center) / 2, 50.0 - next, 1e-4)
    }

    @Test fun moveOnlyWhenHidden() {
        assertTrue(MapMath.needsMove(null, 1000f))
        assertTrue(MapMath.needsMove(-5f, 1000f))
        assertTrue(MapMath.needsMove(800f, 1000f))
        assertFalse(MapMath.needsMove(300f, 1000f))
    }
}
