package cz.krechler.spotr.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SpotTypeTest {
    @Test fun rawIdsMatchIOS() {
        assertEquals(17, SpotType.entries.size)
        assertEquals(SpotType.RAIL_DOWN, SpotType.fromRaw("rail-down"))
        assertEquals(SpotType.OTHER, SpotType.fromRaw("nonsense"))
        assertEquals(SpotType.OTHER, SpotType.fromRaw(null))
    }

    @Test fun groups() {
        assertEquals(listOf(SpotType.SKATEPARK), SpotGroup.SKATEPARK.types)
        assertEquals(3, SpotGroup.PUMPTRACK.types.size)
        assertTrue(SpotType.BIKEPARK.isPark)
        assertFalse(SpotType.GAP.isPark)
        assertFalse(SpotType.SKATEPARK in SpotGroup.extraChoices(SpotType.RAIL_FLAT))
    }

    @Test fun filterMatchesExtraTypes() {
        val spot = PublicSpot("X", typeRaw = "box-flat", extraTypesRaw = listOf("manual-pad"), latitude = 0.0, longitude = 0.0)
        assertTrue(SpotFilter().matches(spot))
        assertTrue(SpotFilter(setOf(SpotType.MANUAL_PAD)).matches(spot))
        assertFalse(SpotFilter(setOf(SpotType.GAP)).matches(spot))
    }
}
