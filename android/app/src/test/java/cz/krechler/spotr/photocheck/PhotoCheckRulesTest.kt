package cz.krechler.spotr.photocheck

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PhotoCheckRulesTest {
    private fun decide(vararg labels: Pair<String, Float>, face: Double = 0.0, person: Double = 0.0, people: Double = 0.0, noCamera: Boolean = false) =
        PhotoCheckRules.decide(mapOf(*labels), largestFace = face, largestPerson = person, peopleArea = people, noCameraInfo = noCamera)

    @Test fun plainSpotPasses() {
        assertEquals(PhotoVerdict.Ok, decide("Stairs" to 0.9f, "Handrail" to 0.7f, "Sky" to 0.5f))
        assertEquals(PhotoVerdict.Ok, decide())
    }

    @Test fun screenshotIsBlockedFirst() {
        val v = PhotoCheckRules.decide(mapOf("Stairs" to 0.95f), isScreenshot = true)
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.SCREENSHOT), v)
    }

    @Test fun clearNonSpotsAreBlocked() {
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.FOOD), decide("Food" to 0.85f, "Pizza" to 0.7f))
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.ANIMAL), decide("Dog" to 0.9f))
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.SCREEN), decide("Web page" to 0.8f))
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.FLOWER), decide("Flower" to 0.9f))
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.DRAWING), decide("Comics" to 0.7f))
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.DOCUMENT), decide("Receipt" to 0.65f))
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.PORTRAIT), decide("Selfie" to 0.8f))
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.PEOPLE), decide("Crowd" to 0.9f))
    }

    @Test fun strongestGroupWins() {
        // Food on a table with a cat: food is further over its threshold.
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.FOOD), decide("Food" to 0.95f, "Cat" to 0.65f))
    }

    @Test fun spotSignRescuesTheDog() {
        // A dog in front of stairs is still a photo of the spot.
        assertEquals(PhotoVerdict.Ok, decide("Dog" to 0.9f, "Stairs" to 0.7f))
    }

    @Test fun justUnderTheThresholdIsUnsure() {
        assertEquals(PhotoVerdict.Unsure(PhotoBlockReason.FOOD), decide("Food" to 0.5f))
        assertEquals(PhotoVerdict.Ok, decide("Food" to 0.3f))
    }

    @Test fun noCameraDataMakesAnOkPhotoUnsure() {
        assertEquals(PhotoVerdict.Unsure(PhotoBlockReason.SCREENSHOT), decide("Stairs" to 0.9f, noCamera = true))
        // A blocked photo stays blocked.
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.FOOD), decide("Food" to 0.9f, noCamera = true))
    }

    @Test fun faces() {
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.PORTRAIT), decide("Stairs" to 0.9f, face = 0.25))
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.PORTRAIT), decide(face = 0.08))
        // A small face at a spot is fine (the face gets blurred later).
        assertEquals(PhotoVerdict.Ok, decide("Stairs" to 0.9f, face = 0.01))
    }

    @Test fun people() {
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.PEOPLE), decide(person = 0.3))
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.PEOPLE), decide(person = 0.2, people = 0.4))
        assertEquals(PhotoVerdict.Unsure(PhotoBlockReason.PEOPLE), decide("Stairs" to 0.9f, person = 0.3))
        assertEquals(PhotoVerdict.Unsure(PhotoBlockReason.PEOPLE), decide("Stairs" to 0.9f, person = 0.15))
        assertEquals(PhotoVerdict.Unsure(PhotoBlockReason.PEOPLE), decide(person = 0.15))
    }

    @Test fun interior() {
        // Room without anything outside and without a spot sign: a flat.
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.HOME), decide("Room" to 0.8f, "Wall" to 0.7f))
        assertTrue(PhotoCheckRules.looksLikeHomeInterior(mapOf("Couch" to 0.6f)))
        // Food in a kitchen is food.
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.FOOD), decide("Kitchen" to 0.7f, "Food" to 0.9f))
        // A monitor in an office stays office.
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.HOME), decide("Desk" to 0.7f, "Computer" to 0.8f))
        // A covered skatepark: the skateboarder saves it.
        assertFalse(PhotoCheckRules.looksLikeHomeInterior(mapOf("Room" to 0.8f, "Skateboarder" to 0.4f)))
        assertEquals(PhotoVerdict.Ok, decide("Room" to 0.8f, "Skateboarder" to 0.7f))
        // A room seen with a lot of sky is not "inside" by the strong rule.
        assertFalse(PhotoCheckRules.looksLikeHomeInterior(mapOf("Room" to 0.6f, "Sky" to 0.5f)))
        // Weak home signs: unsure.
        assertEquals(PhotoVerdict.Unsure(PhotoBlockReason.HOME), decide("Couch" to 0.3f))
    }

    @Test fun verdictCodesLikeIOS() {
        val all = listOf(PhotoVerdict.Ok, PhotoVerdict.Blocked(PhotoBlockReason.FOOD), PhotoVerdict.Unsure(PhotoBlockReason.HOME))
        assertEquals(listOf("ok", "food", "?home"), all.map { it.code })
        all.forEach { assertEquals(it, PhotoVerdict.fromCode(it.code)) }
        assertNull(PhotoVerdict.fromCode("nonsense"))
        assertEquals(PhotoBlockReason.FOOD, PhotoVerdict.Blocked(PhotoBlockReason.FOOD).blockReason)
        assertNull(PhotoVerdict.Unsure(PhotoBlockReason.FOOD).blockReason)
        assertEquals(10, PhotoBlockReason.entries.size)
    }

    @Test fun mlKitLabelsExist() {
        // Every label in the rules must be in the ML Kit base model (447 labels), or it would never match.
        val all = PhotoCheckRules.groups.flatMap { it.labels } + PhotoCheckRules.spotLabels + PhotoCheckRules.indoorSpotLabels +
            PhotoCheckRules.outdoorLabels + PhotoCheckRules.homeRooms + PhotoCheckRules.homeFurniture + PhotoCheckRules.officeThings
        val unknown = all.toSet() - MlKitLabels.all
        assertTrue("Not ML Kit labels: $unknown", unknown.isEmpty())
    }

    @Test fun personFromFace() {
        val far = PersonEstimate.fromFaces(listOf(NormRect(0.5, 0.5, 0.51, 0.51))).single()
        assertTrue(far.area < 0.01)
        val close = PhotoAnalysis(emptyMap(), listOf(NormRect(0.4, 0.1, 0.6, 0.3)))
        assertTrue(close.largestPerson >= PhotoCheckRules.MAIN_PERSON_AREA)
        assertEquals(PhotoVerdict.Blocked(PhotoBlockReason.PEOPLE), close.verdict(isScreenshot = false, noCameraInfo = false))
        // Clipped to the image.
        val big = PersonEstimate.fromFaces(listOf(NormRect(0.0, 0.0, 1.0, 1.0))).single()
        assertEquals(1.0, big.area, 1e-9)
    }
}
