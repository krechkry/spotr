package cz.krechler.spotr.ui.add

import cz.krechler.spotr.model.BustLevel
import cz.krechler.spotr.model.SpotType
import cz.krechler.spotr.photocheck.PhotoBlockReason
import cz.krechler.spotr.photocheck.PhotoVerdict
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TextLimitsTest {
    @Test fun limitsLikeIOS() {
        assertEquals(60, TextKind.SPOT_NAME.limit)
        assertEquals(500, TextKind.SPOT_NOTE.limit)
        assertTrue(TextKind.SPOT_NOTE.keepsLineBreaks)
        assertFalse(TextKind.SPOT_NAME.keepsLineBreaks)
    }

    @Test fun clampKeepsEmojiWhole() {
        assertEquals("ab", TextLimits.clamp("abc", 2))
        val emoji = "a🚲b" // a, bicycle, b
        assertEquals(3, TextLimits.count(emoji))
        assertEquals("a🚲", TextLimits.clamp(emoji, 2))
    }

    @Test fun singleLine() {
        assertEquals("a b", TextLimits.singleLine("a \n  b"))
        assertEquals("a b c", TextLimits.singleLine("\na\nb\r\nc\n"))
        assertEquals("plain", TextLimits.singleLine("plain"))
    }

    @Test fun cleanOnlyNoteKeepsLines() {
        assertEquals("a b", TextLimits.clean("a\nb", TextKind.SPOT_NAME))
        assertEquals("a\nb", TextLimits.clean("a\nb", TextKind.SPOT_NOTE))
        assertEquals(60, TextLimits.clean("x".repeat(80), TextKind.SPOT_NAME).length)
    }

    @Test fun editEnterSubmits() {
        val e = TextLimits.edit("Rail", "Rail\n", TextKind.SPOT_NAME)
        assertEquals(TextEdit("Rail", true), e)
    }

    @Test fun editPasteIsOneLineAndFits() {
        val e = TextLimits.edit("ab", "a12\n34b", TextKind.SPOT_NAME)
        assertEquals(TextEdit("a12 34b", false), e)
        val full = "x".repeat(58)
        val pasted = TextLimits.edit(full, full + "12345", TextKind.SPOT_NAME)
        assertEquals(60, pasted.text.length)
        assertEquals(full + "12", pasted.text)
    }

    @Test fun counter() {
        assertFalse(TextLimits.showsCounter(399, TextKind.SPOT_NOTE))
        assertTrue(TextLimits.showsCounter(400, TextKind.SPOT_NOTE))
        assertFalse(TextLimits.showsCounter(59, TextKind.SPOT_NAME))
    }
}

class CompletenessTest {
    @Test fun requiredPhotoNameType() {
        val empty = SpotDraft().completeness(hasPhoto = false)
        assertFalse(empty.isReady)
        assertEquals(
            listOf(SpotCompleteness.Field.PHOTO, SpotCompleteness.Field.NAME, SpotCompleteness.Field.TYPE),
            empty.missingRequired,
        )
        // Best time is preselected (Daytime) like iOS.
        assertEquals(listOf(SpotCompleteness.Field.DESCRIPTION), empty.missingBonus)
        val ready = SpotDraft(name = "Letná rail").withType(SpotType.RAIL_DOWN).completeness(hasPhoto = true)
        assertTrue(ready.isReady)
        assertEquals(3, ready.requiredFilled)
        assertEquals(1, ready.bonusFilled)
        assertFalse(SpotDraft(name = "   ").withType(SpotType.GAP).completeness(true).isReady)
        assertFalse(SpotDraft(name = "Gap").withType(SpotType.GAP).completeness(false).isReady)
    }

    @Test fun typeChangeKeepsOnlySameGroupExtras() {
        val d = SpotDraft().withType(SpotType.STAIRS).toggleExtra(SpotType.RAIL_DOWN).toggleExtra(SpotType.BANK)
        assertEquals(listOf(SpotType.RAIL_DOWN, SpotType.BANK), d.extraTypes)
        assertEquals(emptyList<SpotType>(), d.withType(SpotType.SKATEPARK).extraTypes)
        assertEquals(listOf(SpotType.BANK), d.toggleExtra(SpotType.RAIL_DOWN).extraTypes)
        // Order of the type list, not of tapping.
        val e = SpotDraft().withType(SpotType.GAP).toggleExtra(SpotType.WALLRIDE).toggleExtra(SpotType.RAIL_FLAT)
        assertEquals(listOf(SpotType.RAIL_FLAT, SpotType.WALLRIDE), e.extraTypes)
    }

    @Test fun saveZoom() {
        assertTrue(SaveZoom.isCloseEnough(0.01))
        assertFalse(SaveZoom.isCloseEnough(0.02))
    }
}

class NewSpotTest {
    private val draft = SpotDraft(
        name = "  Letná handrail  ",
        note = "Ten stairs.\nSecurity on weekdays.",
        bust = BustLevel.SOMETIMES,
        bestTime = setOf(BestTimeTag.WEEKEND, BestTimeTag.MORNING),
    ).withType(SpotType.RAIL_DOWN).toggleExtra(SpotType.STAIRS)

    @Test fun fieldsLikeIOS() {
        val spot = NewSpot.make(draft, listOf("P1", "P2"), 50.0975, 14.4205, verified = true, now = 1_000L, id = "ABC")
        assertEquals("ABC", spot.id)
        assertEquals("spot.ABC", spot.recordName)
        assertEquals("Letná handrail", spot.name)
        assertEquals("rail-down", spot.typeRaw)
        assertEquals(listOf("stairs"), spot.extraTypesRaw)
        assertEquals("Ten stairs.\nSecurity on weekdays.", spot.note)
        assertEquals("sometimes", spot.bustRaw)
        assertEquals(listOf("morning", "weekend"), spot.bestTimeTags)
        assertEquals("", spot.bestTime)
        assertEquals(listOf("P1", "P2"), spot.photoIDs)
        assertEquals(50.0975, spot.latitude, 0.0)
        assertEquals(14.4205, spot.longitude, 0.0)
        assertEquals(1_000L, spot.createdAt)
        assertEquals(1_000L, spot.publishedAt)
        assertEquals("", spot.authorID)
        assertEquals("", spot.authorName)
        assertTrue(spot.isAnonymous)
        assertTrue(spot.verified)
        assertEquals("pending", spot.review)
        assertFalse(spot.isVisibleToOthers)
        assertNull(spot.parkInfo)
    }

    @Test fun parkHasNoBust() {
        val park = draft.withType(SpotType.SKATEPARK).copy(bust = BustLevel.INSTANT)
        val spot = NewSpot.make(park, listOf("P"), 50.0, 14.0, verified = false)
        assertEquals("", spot.bustRaw)
        assertEquals("skatepark", spot.typeRaw)
        assertEquals(emptyList<String>(), spot.extraTypesRaw)
        assertFalse(spot.verified)
    }

    @Test fun longTextsAreCut() {
        val spot = NewSpot.make(SpotDraft(name = "n".repeat(100), note = "x".repeat(900)).withType(SpotType.GAP), listOf("P"), 0.0, 0.0, false)
        assertEquals(60, spot.name.length)
        assertEquals(500, spot.note.length)
    }

    @Test fun idsAreUpperCaseUUIDs() {
        val a = NewSpot.newID()
        assertTrue(a.matches(Regex("[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}")))
        val spot = NewSpot.make(SpotDraft(name = "X").withType(SpotType.GAP), emptyList(), 0.0, 0.0, false)
        assertEquals(spot.id.uppercase(), spot.id)
        assertTrue(spot.createdAt > 0)
    }
}

class NotSpotRuleTest {
    private val ok = PhotoVerdict.Ok
    private val food = PhotoVerdict.Blocked(PhotoBlockReason.FOOD)
    private val shot = PhotoVerdict.Blocked(PhotoBlockReason.SCREENSHOT)
    private val unsureHome = PhotoVerdict.Unsure(PhotoBlockReason.HOME)
    private val noCamera = PhotoVerdict.Unsure(PhotoBlockReason.SCREENSHOT)

    @Test fun nothingToAsk() {
        assertNull(NotSpotRule.question(listOf("a" to ok, "b" to ok), emptySet()))
        assertNull(NotSpotRule.question(emptyList(), emptySet()))
    }

    @Test fun blockedFirst() {
        val q = NotSpotRule.question(listOf("a" to ok, "b" to unsureHome, "c" to food), emptySet())!!
        assertTrue(q.blocked)
        assertEquals(listOf("c"), q.photoIDs)
        assertEquals(PhotoBlockReason.FOOD, q.reason)
        assertFalse(q.isAll)
    }

    @Test fun allBlockedMeansChooseAnother() {
        val q = NotSpotRule.question(listOf("a" to shot, "b" to food), emptySet())!!
        assertTrue(q.isAll)
        assertEquals(2, q.count)
        assertEquals(PhotoBlockReason.SCREENSHOT, q.reason)
        // A screenshot says it all, no "Only photos of spots go public."
        assertNull(q.tailRes)
    }

    @Test fun unsureCanBeKept() {
        val photos = listOf("a" to ok, "b" to unsureHome)
        val q = NotSpotRule.question(photos, emptySet())!!
        assertFalse(q.blocked)
        assertEquals(listOf("b"), q.photoIDs)
        assertNull(NotSpotRule.question(photos, setOf("b")))
    }

    @Test fun noCameraIsNotCalledAScreenshot() {
        val q = NotSpotRule.question(listOf("a" to noCamera), emptySet())!!
        assertEquals(cz.krechler.spotr.R.string.photo_why_no_camera, q.whyRes)
        val blocked = NotSpotRule.question(listOf("a" to shot), emptySet())!!
        assertEquals(cz.krechler.spotr.R.string.photo_why_screenshot, blocked.whyRes)
    }

    @Test fun publishableSkipsBlocked() {
        assertEquals(listOf("a", "b"), NotSpotRule.publishable(listOf("a" to ok, "b" to unsureHome, "c" to food)))
    }
}
