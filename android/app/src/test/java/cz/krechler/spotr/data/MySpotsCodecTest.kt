package cz.krechler.spotr.data

import cz.krechler.spotr.model.PublicSpot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class MySpotsCodecTest {
    private val spot = PublicSpot(
        id = "ABC-1",
        name = "Ledge u řeky",
        typeRaw = "ledge",
        extraTypesRaw = listOf("rail-flat"),
        note = "Hladký \"mramor\"",
        bustRaw = "low",
        bestTimeTags = listOf("evening"),
        photoIDs = listOf("p1", "p2"),
        latitude = 50.0755,
        longitude = 14.4378,
        createdAt = 1_700_000_000_000,
        authorName = "Krystof",
        verified = true,
        review = "pending",
    )

    @Test fun roundTrip() {
        val back = MySpotsCodec.decode(MySpotsCodec.encode(listOf(spot)))
        assertEquals(listOf(spot), back)
    }

    @Test fun emptyAndBroken() {
        assertTrue(MySpotsCodec.decode(null).isEmpty())
        assertTrue(MySpotsCodec.decode("").isEmpty())
        assertTrue(MySpotsCodec.decode("{nope").isEmpty())
    }

    @Test fun skipsEntryWithoutLocation() {
        val text = """[{"id":"X"},${MySpotsCodec.encode(listOf(spot)).trim('[', ']')}]"""
        assertEquals(listOf("ABC-1"), MySpotsCodec.decode(text).map { it.id })
    }
}
