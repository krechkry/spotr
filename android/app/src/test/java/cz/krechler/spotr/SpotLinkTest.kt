package cz.krechler.spotr

import cz.krechler.spotr.SpotLink.Reading
import cz.krechler.spotr.model.SpotType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.net.URLEncoder
import java.util.UUID

/** Same cases as iOS `SpotrTests/SpotLinkTests.swift` (branch v1.1), only the parts Android uses. */
class SpotLinkTest {
    private val id = "3F2504E0-4F89-41D3-9A0C-0305E82C3301"
    private val shortID = "A929C4EB-356C-4CDC-858F-4A736C9C05ED"
    private val code = "qSnE6zVsTNyFj0pzbJwF7Q"

    private fun page(tail: String) = "https://krechkry.github.io/spotr/spot$tail"
    private fun appLink(query: String) = "spotr://spot?$query"
    private fun public(id: String) = Reading.PublicSpot(id)

    @Test fun publicLinkIsShort() {
        val url = SpotLink.url(shortID)
        assertEquals("https://krechkry.github.io/spotr/spot?$code", url)
        assertEquals(shortID, SpotLink.spotID(url!!))
        assertEquals(shortID, SpotLink.spotID(appLink(code)))
        assertEquals(shortID, SpotLink.spotID(SpotLink.url(shortID.lowercase())!!))
        val ids = (0 until 300).map { UUID.randomUUID() } +
            listOf(UUID.fromString("FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF"), UUID.fromString("FBEFBEFB-EFBE-4FBE-BBEF-BEFBEFBEFBEF"))
        for (uuid in ids) {
            val c = SpotLink.shortCode(uuid)
            assertTrue(c, Regex("[A-Za-z0-9_\\-]{22}").matches(c))
            assertEquals(uuid.toString().uppercase(), SpotLink.spotID(SpotLink.url(uuid.toString())!!))
        }
        assertNull(SpotLink.url("not-a-uuid"))
    }

    @Test fun shortLinkWithSocialTails() {
        for (tail in listOf("&fbclid=IwAR0x-y_z", "&utm_source=ig&utm_medium=share", "&igsh=MzRlODBiNWFlZA==", "?fbclid=abc", "=", "=&fbclid=abc", ".", ")", "%29", "&", "#", "#:~:text=x", "&fbclid=a%ZZ")) {
            assertEquals(tail, public(shortID), SpotLink.read(page("?$code$tail")))
            assertEquals(tail, public(shortID), SpotLink.read(appLink(code + tail)))
        }
        assertEquals(public(shortID), SpotLink.read(page("?fbclid=abc&$code")))
        assertEquals(public(shortID), SpotLink.read(page(".html?$code")))
        assertEquals(public(shortID), SpotLink.read(page("/?$code")))
    }

    @Test fun brokenShortCode() {
        val start = code.dropLast(1)
        for (bad in listOf(start, code + "a", "$code-", start + "R", start + "B", "abc", "qSnE6zVsTNyFj0pzbJw+7Q", "qSnE6zVsTNyFj0pzbJw%2F7Q", "%00$code", "../$code", "$start?fbclid=abc")) {
            assertEquals(bad, Reading.Broken, SpotLink.read(page("?$bad")))
            assertEquals(bad, Reading.Broken, SpotLink.read(appLink(bad)))
            // A broken code is never taken as a private spot.
            assertEquals(bad, Reading.Broken, SpotLink.read(page("?$bad#n=Rail&t=rail-flat&ll=50.1,14.4")))
            assertEquals(bad, Reading.Broken, SpotLink.read(appLink("$bad&n=Rail&t=rail-flat&ll=50.1,14.4")))
        }
        // A 22 character long foreign parameter is not a code.
        assertEquals(Reading.Empty, SpotLink.read(page("?$code=1")))
    }

    @Test fun emptyLink() {
        for (tail in listOf("", "#", "?", "?fbclid=abc", "?fbclid=abc&utm_source=ig", ".html", "/", "#_=_")) {
            assertEquals(tail, Reading.Empty, SpotLink.read(page(tail)))
        }
        assertEquals(Reading.Empty, SpotLink.read("spotr://spot"))
        for (tail in listOf("#id=123", "#n=Rail", "#ll=", "#abc", "#n=Rail&t=rail-flat&ll=91,14")) {
            assertEquals(tail, Reading.Broken, SpotLink.read(page(tail)))
        }
        assertEquals(Reading.Broken, SpotLink.read(appLink("id=")))
    }

    @Test fun oldPublicLinks() {
        val data = "id=$id&n=Rail&t=rail-flat&ll=50.087500,14.421300"
        for (link in listOf("#$data", ".html#$data", "/#$data", "?fbclid=abc#$data")) {
            assertEquals(link, id, SpotLink.spotID(page(link)))
        }
        assertEquals(id, SpotLink.spotID(appLink(data)))
        assertEquals(id, SpotLink.spotID(appLink("id=${id.lowercase()}")))
    }

    @Test fun privateLinkIsReadButHasNoID() {
        val link = page("#n=%C5%BDi%C5%BEkov%20%26%20rail&t=rail-down&ll=50.087500,14.421300")
        assertEquals(Reading.PrivateSpot(SpotLink.Info("Žižkov & rail", SpotType.RAIL_DOWN, 50.0875, 14.4213)), SpotLink.read(link))
        assertNull(SpotLink.spotID(link))
        assertEquals(SpotLink.read(link), SpotLink.read(page("?fbclid=abc#n=%C5%BDi%C5%BEkov%20%26%20rail&t=rail-down&ll=50.087500,14.421300")))
    }

    @Test fun otherLinksAreNotSpots() {
        for (link in listOf("spotr://shared", "spotr://crew?share=0abcdefgh", "https://krechkry.github.io/spotr/", "https://krechkry.github.io/spotr/crew#0abcdefgh",
            "https://krechkry.github.io/spot#ll=50,14", "https://evil.example/spotr/spot#ll=50,14", "http://krechkry.github.io/spotr/spot#ll=50,14", "https://evil.example/spotr/spot?$code",
            "https://krechkry.github.io.evil.example/spotr/spot#ll=50,14", "https://krechkry.github.io@evil.example/spotr/spot#ll=50,14")) {
            assertFalse(link, SpotLink.isLink(link))
            assertNull(link, SpotLink.spotID(link))
        }
        assertTrue(SpotLink.isLink("HTTPS://Krechkry.GitHub.io:443/spotr/spot?$code"))
    }

    @Test fun brokenIDIsNotAPrivateSpot() {
        for (bad in listOf("", "123", "../../x", "3F2504E0-4F89-41D3-9A0C-0305E82C330Z", "spot.3F2504E0-4F89-41D3-9A0C-0305E82C3301", "1-1-1-1-1")) {
            assertEquals(bad, Reading.Broken, SpotLink.read(appLink("id=$bad&n=Rail&t=rail-flat&ll=50.1,14.4")))
        }
    }

    @Test fun coordinatesMustBeInRange() {
        for (bad in listOf("", "50.1", "91,14", "-90.1,14", "50,180.5", "0,0", "0.000000,0.000000", "nan,nan", "inf,14", "1e1,14", "0x10,14", "50.1,14.12345678901", "50.1.2,14.4", " 50.1,14.4", "50.1%2014.4")) {
            assertFalse(bad, SpotLink.read(appLink("n=Rail&t=rail-flat&ll=${bad.replace(" ", "%20")}")) is Reading.PrivateSpot)
        }
        assertFalse(SpotLink.read(appLink("n=Rail&t=rail-flat")) is Reading.PrivateSpot)
        assertTrue(SpotLink.read(appLink("ll=-90,180")) is Reading.PrivateSpot)
        assertTrue(SpotLink.read(appLink("ll=50.1%2C14.4")) is Reading.PrivateSpot)
        val clean = SpotLink.read(appLink("ll=50.1,14.4"))
        for (tail in listOf(".", ")", "?utm_source=ig", ",3")) assertEquals(tail, clean, SpotLink.read(appLink("ll=50.1,14.4$tail")))
    }

    @Test fun nameIsCleanedAndCut() {
        fun name(raw: String): String? {
            val encoded = URLEncoder.encode(raw, "UTF-8").replace("+", "%20")
            return (SpotLink.read(appLink("ll=50.1,14.4&n=$encoded")) as? Reading.PrivateSpot)?.info?.name
        }
        assertEquals(SpotLink.NAME_LIMIT, name("a".repeat(300))?.length)
        assertEquals("Rail u školy", name("Rail\nu školy"))
        assertEquals("Rail lia", name("  Rail\u0000\u0007 ‮lia"))
        assertEquals("👨‍👩‍👧 gap", name("👨‍👩‍👧 gap"))
    }

    @Test fun unknownTypeAndRepeatedKeys() {
        val reading = SpotLink.read(appLink("ll=50.1,14.4&t=hover-rail&n=A&n=B&ll=1,1&x=%ZZ&y"))
        val info = (reading as Reading.PrivateSpot).info
        assertNull(info.type)
        assertEquals("A", info.name)
        assertEquals(50.1, info.latitude, 0.0)
        // A too long link is not read.
        assertNotNull(SpotLink.read(appLink("ll=50.1,14.4&n=" + "a".repeat(100))) as? Reading.PrivateSpot)
        assertEquals(Reading.Broken, SpotLink.read(appLink("ll=50.1,14.4&n=" + "a".repeat(3000))))
    }
}
