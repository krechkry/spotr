package cz.krechler.spotr.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SpotFilterTest {
    @Test fun emptyShowsEverythingAndIsOff() {
        val f = SpotFilter()
        assertFalse(f.isActive)
        assertEquals(0, f.activeCount)
        SpotType.entries.forEach { assertTrue(f.matches(it)) }
        SpotType.entries.forEach { assertEquals(CheckState.ALL_BY_DEFAULT, f.state(of = it)) }
        SpotGroup.entries.forEach { assertEquals(CheckState.ALL_BY_DEFAULT, f.state(of = it)) }
    }

    @Test fun toggleTypeAddsAndRemoves() {
        val on = SpotFilter().toggle(SpotType.GAP)
        assertEquals(setOf(SpotType.GAP), on.types)
        assertTrue(on.isActive)
        assertEquals(CheckState.SELECTED, on.state(of = SpotType.GAP))
        assertEquals(CheckState.OFF, on.state(of = SpotType.STAIRS))
        assertEquals(SpotFilter(), on.toggle(SpotType.GAP))
    }

    @Test fun toggleGroupSelectsAllThenRemoves() {
        val street = SpotFilter().toggle(SpotGroup.STREET)
        assertEquals(SpotGroup.STREET.types.toSet(), street.types)
        assertEquals(CheckState.SELECTED, street.state(of = SpotGroup.STREET))
        assertEquals(CheckState.OFF, street.state(of = SpotGroup.SKATEPARK))
        assertEquals(SpotFilter(), street.toggle(SpotGroup.STREET))
    }

    @Test fun toggleGroupWithSomeSelectedFillsIt() {
        val some = SpotFilter().toggle(SpotType.PUMPTRACK_DIRT)
        assertEquals(CheckState.PARTIAL, some.state(of = SpotGroup.PUMPTRACK))
        val all = some.toggle(SpotGroup.PUMPTRACK)
        assertEquals(SpotGroup.PUMPTRACK.types.toSet(), all.types)
        assertEquals(CheckState.SELECTED, all.state(of = SpotGroup.PUMPTRACK))
    }

    @Test fun groupToggleKeepsOtherGroups() {
        val f = SpotFilter().toggle(SpotType.SKATEPARK).toggle(SpotGroup.PUMPTRACK).toggle(SpotGroup.PUMPTRACK)
        assertEquals(setOf(SpotType.SKATEPARK), f.types)
    }

    @Test fun skateparkGroupIsOneType() {
        val f = SpotFilter().toggle(SpotType.SKATEPARK)
        assertEquals(CheckState.SELECTED, f.state(of = SpotGroup.SKATEPARK))
    }

    @Test fun matchesMainOrExtraType() {
        val f = SpotFilter(setOf(SpotType.STAIRS))
        assertTrue(f.matches(SpotType.STAIRS))
        assertTrue(f.matches(SpotType.RAIL_DOWN, listOf(SpotType.STAIRS)))
        assertFalse(f.matches(SpotType.RAIL_DOWN, listOf(SpotType.GAP)))
        val spot = PublicSpot("A", typeRaw = "rail-down", extraTypesRaw = listOf("stairs"), latitude = 0.0, longitude = 0.0)
        assertTrue(f.matches(spot))
        assertFalse(SpotFilter(setOf(SpotType.GAP)).matches(spot))
    }

    @Test fun unknownTypeIsRandomJib() {
        val spot = PublicSpot("A", typeRaw = "nonsense", latitude = 0.0, longitude = 0.0)
        assertTrue(SpotFilter(setOf(SpotType.OTHER)).matches(spot))
    }

    @Test fun activeCountLikeIOS() {
        assertEquals(1, SpotFilter().toggle(SpotGroup.STREET).activeCount)
        assertEquals(1, SpotFilter().toggle(SpotGroup.SKATEPARK).activeCount)
        assertEquals(2, SpotFilter().toggle(SpotType.GAP).toggle(SpotType.BANK).activeCount)
        assertEquals(2, SpotFilter().toggle(SpotGroup.STREET).toggle(SpotType.BIKEPARK).activeCount)
    }

    @Test fun encodeAndDecode() {
        val f = SpotFilter(setOf(SpotType.RAIL_DOWN, SpotType.BIKEPARK, SpotType.GAP))
        assertEquals("bikepark,gap,rail-down", f.encode())
        assertEquals(f, SpotFilter.decode(f.encode()))
        assertEquals("", SpotFilter().encode())
        assertEquals(SpotFilter(), SpotFilter.decode(""))
        assertEquals(SpotFilter(), SpotFilter.decode(null))
    }

    @Test fun decodeSkipsUnknownTypes() {
        assertEquals(SpotFilter(setOf(SpotType.GAP)), SpotFilter.decode("gap, removed-type,"))
        assertEquals(SpotFilter(), SpotFilter.decode("removed-type"))
    }
}
