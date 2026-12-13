package cz.krechler.spotr.photocheck

import androidx.annotation.StringRes
import cz.krechler.spotr.R
import kotlin.math.abs
import kotlin.math.asin
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

// Photo check before a photo goes public, port of iOS `Spotr/Community/PhotoCheckModel.swift`.
// Pure decision logic without ML Kit and without Android, so it is testable on the JVM.
// Rule from iOS: rather let a photo through than block a spot. Only clear non-spots with high confidence
// are blocked. On Android every new spot is public, so a blocked photo can only be removed (no "Add just for
// me"), an unsure one can be kept and a moderator looks at it (every Android spot waits for moderation).
//
// INPUT DIFFERENCE: iOS uses Apple Vision labels (`VNClassifyImageRequest`, ~1300 snake_case labels).
// Android uses the ML Kit base image labeling model (447 labels, English names like "Food", "Stairs").
// Each iOS group below is mapped to the closest ML Kit labels (comments say which iOS labels it replaces).
// Labels that have no ML Kit counterpart are noted. ML Kit confidences are calibrated differently from
// Vision and these thresholds are NOT tuned on real spot photos yet (iOS ones were tuned on 484 photos):
// they are set a little higher than iOS where a label is generic, so the Android filter lets more through.

/** Why a photo does not go to the community (same raw ids as iOS `PhotoBlockReason`). */
enum class PhotoBlockReason(val raw: String, @StringRes val whyRes: Int) {
    SCREENSHOT("screenshot", R.string.photo_why_screenshot),
    FOOD("food", R.string.photo_why_food),
    ANIMAL("animal", R.string.photo_why_animal),
    PORTRAIT("portrait", R.string.photo_why_portrait),
    DOCUMENT("document", R.string.photo_why_document),
    SCREEN("screen", R.string.photo_why_screen),
    HOME("home", R.string.photo_why_home),
    FLOWER("flower", R.string.photo_why_flower),
    PEOPLE("people", R.string.photo_why_people),
    DRAWING("drawing", R.string.photo_why_drawing);

    companion object {
        fun fromRaw(raw: String): PhotoBlockReason? = entries.firstOrNull { it.raw == raw }
    }
}

/** Ok, blocked with a reason, or unsure (goes through, a moderator looks at it). Same codes as iOS. */
sealed class PhotoVerdict {
    data object Ok : PhotoVerdict()
    data class Blocked(val reason: PhotoBlockReason) : PhotoVerdict()
    data class Unsure(val reason: PhotoBlockReason) : PhotoVerdict()

    /** Reason of a block. An unsure photo has none (it goes through). */
    val blockReason: PhotoBlockReason? get() = (this as? Blocked)?.reason
    val unsureReason: PhotoBlockReason? get() = (this as? Unsure)?.reason

    /** "ok", "food", unsure "?food" (iOS `PhotoVerdict.code`). */
    val code: String
        get() = when (this) {
            Ok -> "ok"
            is Blocked -> reason.raw
            is Unsure -> "?" + reason.raw
        }

    companion object {
        fun fromCode(code: String): PhotoVerdict? {
            if (code == "ok") return Ok
            if (code.startsWith("?")) return PhotoBlockReason.fromRaw(code.drop(1))?.let { Unsure(it) }
            return PhotoBlockReason.fromRaw(code)?.let { Blocked(it) }
        }
    }
}

/** A box in an image, 0 to 1, origin top left (Android and ML Kit; iOS Vision has it bottom left). */
data class NormRect(val left: Double, val top: Double, val right: Double, val bottom: Double) {
    val width: Double get() = right - left
    val height: Double get() = bottom - top
    val area: Double get() = max(0.0, width) * max(0.0, height)
    val centerX: Double get() = (left + right) / 2
    fun intersects(o: NormRect): Boolean = left < o.right && o.left < right && top < o.bottom && o.top < bottom
    fun clamped(): NormRect = NormRect(left.coerceIn(0.0, 1.0), top.coerceIn(0.0, 1.0), right.coerceIn(0.0, 1.0), bottom.coerceIn(0.0, 1.0))
    /** Grown by [share] of width and height on each side (iOS `insetBy(dx: -w * share, ...)`). */
    fun padded(share: Double): NormRect =
        NormRect(left - width * share, top - height * share, right + width * share, bottom + height * share)
}

/** What ML Kit found in one photo (iOS `PhotoGate.Analysis`). */
data class PhotoAnalysis(
    /** ML Kit label text to confidence (0 to 1). */
    val labels: Map<String, Float>,
    /** Faces from ML Kit face detection. */
    val faces: List<NormRect> = emptyList(),
) {
    val largestFace: Double get() = faces.maxOfOrNull { it.area } ?: 0.0
    val people: List<NormRect> get() = PersonEstimate.fromFaces(faces)
    val largestPerson: Double get() = people.maxOfOrNull { it.area } ?: 0.0
    val peopleArea: Double get() = min(1.0, people.sumOf { it.area })

    fun verdict(isScreenshot: Boolean, noCameraInfo: Boolean): PhotoVerdict = PhotoCheckRules.decide(
        labels = labels, largestFace = largestFace, isScreenshot = isScreenshot,
        largestPerson = largestPerson, peopleArea = peopleArea, noCameraInfo = noCameraInfo,
    )
}

/**
 * Person boxes from face boxes. iOS has `VNDetectHumanRectanglesRequest` (whole bodies); ML Kit has no person
 * detector in the dependencies we use (pose detection would be a new, big dependency), so a body is estimated
 * from the face: a head is about 1/7 of a standing person, shoulders about 3 faces wide. The estimate is clipped
 * to the image, so a close portrait is "mostly people" like on iOS, a rider far away on a rail is tiny.
 * People seen from behind or the side (no face) are not counted, labels "Crowd" and "Team" cover groups.
 */
object PersonEstimate {
    const val BODY_HEIGHT_FACES = 7.0
    const val BODY_WIDTH_FACES = 3.0

    fun fromFaces(faces: List<NormRect>): List<NormRect> = faces.map { f ->
        val w = f.width * BODY_WIDTH_FACES
        val h = f.height * BODY_HEIGHT_FACES
        NormRect(f.centerX - w / 2, f.top - f.height * 0.2, f.centerX + w / 2, f.top - f.height * 0.2 + h).clamped()
    }
}

object PhotoCheckRules {
    data class Group(val reason: PhotoBlockReason, val labels: Set<String>, val threshold: Float)

    val groups: List<Group> = listOf(
        // iOS food, drink, dessert, baked_goods, fruit, vegetable, meat, seafood, cocktail, coffee, beer, wine,
        // pizza, salad, soup, sandwich, hamburger, sushi, cake.
        Group(
            PhotoBlockReason.FOOD,
            setOf(
                "Food", "Fast food", "Cuisine", "Meal", "Lunch", "Supper", "Bento", "Cheeseburger", "Hot dog", "Pizza",
                "Sushi", "Pho", "Couscous", "Bread", "Cake", "Pie", "Cookie", "Pasteles", "Gelato", "Icing", "Fruit",
                "Vegetable", "Coffee", "Cappuccino", "Juice", "Cola", "Wine", "Alcohol",
            ),
            0.6f,
        ),
        // iOS animal, mammal, bird, canine, feline, dog, cat, insect, reptile, fish, ungulates, rodent.
        // ML Kit has breeds as labels (Shetland sheepdog, Himalayan cat...), they count as animals too.
        Group(
            PhotoBlockReason.ANIMAL,
            setOf(
                "Animal", "Pet", "Dog", "Cat", "Bird", "Insect", "Butterfly", "Larva", "Horse", "Cattle", "Bull", "Bear",
                "Duck", "Penguin", "Monkey", "Primate", "Turtle", "Crocodile", "Seal", "Waterfowl", "Gerbil", "Herd",
                "Pomacentridae", "Shetland sheepdog", "Dalmatian", "Cairn terrier", "Basset hound", "Shikoku",
                "Cavalier", "Himalayan", "Ragdoll", "Sphynx", "Pixie-bob",
            ),
            0.6f,
        ),
        // iOS printed_page, receipt, book, magazine, newspaper, passport, credit_card, currency, money, ticket.
        // No book, magazine, credit card or ticket in ML Kit.
        Group(PhotoBlockReason.DOCUMENT, setOf("Receipt", "Newspaper", "Passport", "Money", "Menu"), 0.6f),
        // iOS document, handwriting, diagram, chart (higher: graffiti at spots gives "document" on iOS).
        // ML Kit "Paper", "News", "Whiteboard", "Blackboard".
        Group(PhotoBlockReason.DOCUMENT, setOf("Paper", "News", "Whiteboard", "Blackboard"), 0.75f),
        // iOS screenshot, computer_monitor, television, laptop, computer_keyboard, videogame.
        // ML Kit adds "Web page" and "Mobile phone" (a photo of a phone screen).
        Group(PhotoBlockReason.SCREEN, setOf("Screenshot", "Web page", "Computer", "Television", "Mobile phone"), 0.6f),
        // iOS living_room, bedroom, kitchen_room, bathroom_room, dining_room, bathroom, kitchen.
        Group(PhotoBlockReason.HOME, setOf("Bedroom", "Bathroom", "Kitchen", "Laundry"), 0.6f),
        // iOS flower, flower_arrangement, bouquet. ML Kit "Centrepiece" is a table flower arrangement.
        Group(PhotoBlockReason.FLOWER, setOf("Flower", "Petal", "Centrepiece"), 0.8f),
        // iOS illustrations, painting (0.45). ML Kit "Watercolor paint", "Comics". Higher than iOS because
        // ML Kit may call graffiti a painting and graffiti is everywhere at spots.
        Group(PhotoBlockReason.DRAWING, setOf("Watercolor paint", "Comics"), 0.6f),
        // Android only: ML Kit has a "Selfie" label (iOS sees selfies only through the face size).
        Group(PhotoBlockReason.PORTRAIT, setOf("Selfie"), 0.7f),
        // Android only: groups of people without faces towards the camera (iOS sees them as human rectangles).
        Group(PhotoBlockReason.PEOPLE, setOf("Crowd", "Team"), 0.8f),
    )

    /**
     * Labels that point to a spot. When one has at least [RESCUE_THRESHOLD], the photo passes even with a dog or
     * food in it. iOS: stairs, skatepark, skateboarding, skateboard, skating, rollerskating, cycling, bicycle,
     * scooter, street, sidewalk, road, alley, crosswalk, parking_lot, driveway, structure, building, bench, fence,
     * bridge, graffiti, tunnel, cityscape, railroad, plaza, path, playground. ML Kit has no skatepark, scooter,
     * sidewalk, graffiti or fence; it has "Handrail", "Skateboarder", "Asphalt", "Wall" and "Pool" (skate pools).
     */
    val spotLabels: Set<String> = setOf(
        "Stairs", "Handrail", "Skateboard", "Skateboarder", "Longboard", "Cycling", "Bicycle", "Unicycle", "Roller",
        "Road", "Asphalt", "Bridge", "Bench", "Playground", "Park", "Track", "Pier", "Dam", "Monument", "Skyline",
        "Skyscraper", "Infrastructure", "Construction", "Building", "Wall", "Brick", "Pool", "Stadium", "Sports",
    )
    const val RESCUE_THRESHOLD = 0.6f

    // Interior (iOS from 2026-12-02): a wall in a flat or an office is not a spot, even when "structure" would
    // rescue it. ML Kit has no "outdoor" label: [outdoor] is the strongest of the outdoor labels below.

    /**
     * Concrete spot signs that also work indoors (covered skatepark, garage, underpass). Generic "Building",
     * "Wall", "Brick", "Construction" and "Infrastructure" are not here: a wall in a flat gets them too
     * (iOS drops "structure" and "building"). iOS extra: recreation, sport, sports_equipment, arena, stadium,
     * garage, hangar, escalator, elevator, train_station, track_rail, rollerskates, storefront, trampoline.
     */
    val indoorSpotLabels: Set<String> =
        spotLabels - setOf("Building", "Wall", "Brick", "Construction", "Infrastructure") +
            setOf("Sports", "Stadium", "Gymnastics", "Competition", "Racing", "Train", "Helmet")
    const val INDOOR_RESCUE_THRESHOLD = 0.3f

    /** Labels of being outside (stand-in for the iOS "outdoor" label). */
    val outdoorLabels: Set<String> = setOf(
        "Sky", "Skyline", "Skyscraper", "Road", "Asphalt", "Park", "Forest", "Field", "Garden", "Mountain", "Beach",
        "Lake", "River", "Sunset", "Fog", "Plant", "Branch", "Twig", "Snowboarding", "Prairie", "Canyon", "Cliff",
    )

    fun outdoor(labels: Map<String, Float>): Float = outdoorLabels.maxOfOrNull { labels[it] ?: 0f } ?: 0f

    data class IndoorHint(val outdoorBelow: Float, val labels: Set<String>, val threshold: Float)

    /** iOS interior_room, living_room, bedroom, kitchen_room, bathroom_room, dining_room, bathroom. */
    val homeRooms: Set<String> = setOf("Room", "Bedroom", "Bathroom", "Kitchen", "Laundry")
    /** Home furniture (not bench and chair, those are at spots too). iOS sofa, armchair, bed, curtain, desk... */
    val homeFurniture: Set<String> = setOf(
        "Couch", "Loveseat", "Bunk bed", "Cushion", "Pillow", "Curtain", "Desk", "Cabinetry", "Shelf", "Drawer",
        "Lampshade", "Countertop", "Tablecloth", "Armrest",
    )
    val officeThings: Set<String> = setOf("Desk", "Computer", "Whiteboard", "Presentation")

    /**
     * iOS has wood_processed (wall panels, parquet) with no ML Kit counterpart. "Room" in ML Kit is a common
     * label of any interior, so it needs more than iOS interior_room (0.1).
     */
    val indoorHints: List<IndoorHint> = listOf(
        // Not outside at all (wall, floor, room without a window).
        IndoorHint(0.1f, homeRooms, 0.5f),
        IndoorHint(0.1f, homeFurniture, 0.4f),
        // Inside with a window (office, living room).
        IndoorHint(0.35f, homeRooms - "Room", 0.6f),
        IndoorHint(0.35f, homeRooms, 0.75f),
        IndoorHint(0.35f, officeThings + homeFurniture, 0.55f),
    )

    /** Inside a flat or an office without any spot sign. */
    fun looksLikeHomeInterior(labels: Map<String, Float>, factor: Float = 1f): Boolean {
        if (indoorSpotLabels.any { (labels[it] ?: 0f) >= INDOOR_RESCUE_THRESHOLD }) return false
        val out = outdoor(labels)
        return indoorHints.any { hint ->
            out < hint.outdoorBelow && hint.labels.any { (labels[it] ?: 0f) >= hint.threshold * factor }
        }
    }

    // People (iOS from 2026-12-02): "no people as the main subject". Areas as a share of the image.
    /** One person takes at least this much: people are the main subject. */
    const val MAIN_PERSON_AREA = 0.25
    /** All people together (a group). */
    const val MAIN_PEOPLE_AREA = 0.35
    /** From this it is unsure (a rider close up), a moderator looks. */
    const val UNSURE_PERSON_AREA = 0.12

    /** Group labels this much under the block threshold = unsure. */
    const val UNSURE_MARGIN = 0.15f
    /** Interior: home signs at least at this share of the threshold = unsure. */
    const val UNSURE_INDOOR_FACTOR = 0.6f

    /** A face takes at least this much: portrait or selfie close up. */
    const val PORTRAIT_FACE_AREA = 0.06
    /** From this it is a selfie even with a spot behind. */
    const val SELFIE_FACE_AREA = 0.2

    // iOS also blocks big text (graphics, `VNRecognizeTextRequest`). ML Kit text recognition would be a new
    // dependency, so Android has no text area: screenshots of apps are caught by the screenshot hint and labels.

    /**
     * The decision (iOS `PhotoCheckRules.decide` without the text area).
     * @param noCameraInfo the original has no camera EXIF (`PhotoOrigin.NO_CAMERA`): at least unsure.
     */
    fun decide(
        labels: Map<String, Float>,
        largestFace: Double = 0.0,
        isScreenshot: Boolean = false,
        largestPerson: Double = 0.0,
        peopleArea: Double = 0.0,
        noCameraInfo: Boolean = false,
    ): PhotoVerdict {
        if (isScreenshot) return PhotoVerdict.Blocked(PhotoBlockReason.SCREENSHOT)
        val verdict = decideContent(labels, largestFace, largestPerson, peopleArea)
        if (verdict == PhotoVerdict.Ok && noCameraInfo) return PhotoVerdict.Unsure(PhotoBlockReason.SCREENSHOT)
        return verdict
    }

    private fun decideContent(labels: Map<String, Float>, largestFace: Double, largestPerson: Double, peopleArea: Double): PhotoVerdict {
        if (largestFace >= SELFIE_FACE_AREA) return PhotoVerdict.Blocked(PhotoBlockReason.PORTRAIT)
        val looksLikeSpot = spotLabels.any { (labels[it] ?: 0f) >= RESCUE_THRESHOLD }
        val mostlyPeople = largestPerson >= MAIN_PERSON_AREA || peopleArea >= MAIN_PEOPLE_AREA
        if (mostlyPeople) {
            return if (looksLikeSpot) PhotoVerdict.Unsure(PhotoBlockReason.PEOPLE) else PhotoVerdict.Blocked(PhotoBlockReason.PEOPLE)
        }
        // Before the rescue: a wall in a flat may have "Wall" or "Building", which would let it through.
        if (looksLikeHomeInterior(labels)) {
            val reason = strongestGroup(labels, 0f)
            if (reason != null && reason != PhotoBlockReason.SCREEN) return PhotoVerdict.Blocked(reason)
            return PhotoVerdict.Blocked(PhotoBlockReason.HOME)
        }
        if (looksLikeSpot) {
            return if (largestPerson >= UNSURE_PERSON_AREA) PhotoVerdict.Unsure(PhotoBlockReason.PEOPLE) else PhotoVerdict.Ok
        }
        if (largestFace >= PORTRAIT_FACE_AREA) return PhotoVerdict.Blocked(PhotoBlockReason.PORTRAIT)
        strongestGroup(labels, 0f)?.let { return PhotoVerdict.Blocked(it) }
        // Unsure: just under the thresholds.
        if (largestPerson >= UNSURE_PERSON_AREA) return PhotoVerdict.Unsure(PhotoBlockReason.PEOPLE)
        if (looksLikeHomeInterior(labels, UNSURE_INDOOR_FACTOR)) return PhotoVerdict.Unsure(PhotoBlockReason.HOME)
        strongestGroup(labels, UNSURE_MARGIN)?.let { return PhotoVerdict.Unsure(it) }
        return PhotoVerdict.Ok
    }

    /** The group with the biggest reserve over its threshold (lowered by [margin]). */
    private fun strongestGroup(labels: Map<String, Float>, margin: Float): PhotoBlockReason? {
        var best: PhotoBlockReason? = null
        var bestOver = 0f
        for (group in groups) {
            val top = group.labels.maxOf { labels[it] ?: 0f }
            val threshold = group.threshold - margin
            if (top < threshold) continue
            val over = top - threshold
            if (best == null || over > bestOver) { best = group.reason; bestOver = over }
        }
        return best
    }
}

/** Where a photo comes from by the original's metadata (iOS `PhotoOrigin`). */
enum class PhotoOrigin {
    /** Camera EXIF (make, model or exposure): a photo from a camera. */
    CAMERA,
    /** A screenshot (blocked, [ScreenshotHint]). */
    SCREENSHOT,
    /** No camera data: a saved image from another app, a downloaded or forwarded photo. Unsure. */
    NO_CAMERA;

    companion object {
        fun classify(
            userComment: String?, cameraMake: String?, cameraModel: String?, hasExposure: Boolean,
            width: Int, height: Int, fileName: String? = null, mimeType: String? = null,
        ): PhotoOrigin {
            if (ScreenshotHint.isScreenshot(userComment, cameraMake, width, height, fileName, mimeType)) return SCREENSHOT
            val hasCamera = listOf(cameraMake, cameraModel).any { !it.isNullOrBlank() }
            return if (hasCamera || hasExposure) CAMERA else NO_CAMERA
        }
    }
}

/**
 * A screenshot by the photo's metadata (iOS `ScreenshotHint`). iPhone writes "Screenshot" into the EXIF user
 * comment; Android screenshots are files named "Screenshot_..." (the photo picker tells the display name),
 * usually PNG without any camera data. Otherwise: no camera make and the exact size of a phone display.
 */
object ScreenshotHint {
    /** iPhone displays in pixels (width x height upright), same list as iOS. */
    val iPhoneSizes: Set<Pair<Int, Int>> = setOf(
        640 to 960, 640 to 1136, 750 to 1334, 1080 to 1920, 1242 to 2208, 1125 to 2436, 828 to 1792,
        1242 to 2688, 1080 to 2340, 1170 to 2532, 1284 to 2778, 1179 to 2556, 1290 to 2796,
        1206 to 2622, 1320 to 2868, 1260 to 2736,
    )

    /** Common Android displays (Pixel, Samsung Galaxy, Xiaomi, OnePlus...). */
    val androidSizes: Set<Pair<Int, Int>> = setOf(
        720 to 1280, 720 to 1520, 720 to 1600, 1080 to 2160, 1080 to 2220, 1080 to 2280, 1080 to 2310,
        1080 to 2400, 1080 to 2408, 1080 to 2412, 1080 to 2424, 1080 to 2460, 1440 to 2560, 1440 to 2960,
        1440 to 3040, 1440 to 3088, 1440 to 3120, 1440 to 3200, 1440 to 3216, 1344 to 2992, 1280 to 2856,
        1220 to 2712, 1240 to 2772, 1264 to 2780,
    )

    val screenSizes: Set<Pair<Int, Int>> = iPhoneSizes + androidSizes

    fun isScreenshot(
        userComment: String?, cameraMake: String?, width: Int, height: Int,
        fileName: String? = null, mimeType: String? = null,
    ): Boolean {
        if (userComment?.contains("screenshot", ignoreCase = true) == true) return true
        if (fileName?.contains("screenshot", ignoreCase = true) == true) return true
        if (!cameraMake.isNullOrBlank()) return false
        val size = min(width, height) to max(width, height)
        if (size in screenSizes) return true
        // A tall PNG without a camera is a screen capture (cameras save JPEG or HEIC, and never 2:1 upright).
        val tall = min(width, height) > 0 && max(width, height).toDouble() / min(width, height) >= 1.75
        return mimeType.equals("image/png", ignoreCase = true) && tall
    }
}

/**
 * Photo location against the pin (iOS `OnSiteCheck`). The photo location is only compared on the phone, it is
 * never stored or sent: only yes / no "Verified on site" goes into the public spot.
 */
object OnSiteCheck {
    /** Up to this many meters from the pin the photo is from the spot (GPS in photos is often 15 to 50 m off). */
    const val VERIFIED_RADIUS = 250.0
    /** From this many meters the photo is from somewhere else. */
    const val FAR_DISTANCE = 1000.0

    enum class Result { NO_LOCATION, ON_SITE, NEARBY, FAR }

    fun distance(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Double {
        val r = 6_371_000.0
        val dLat = Math.toRadians(lat2 - lat1)
        val dLon = Math.toRadians(lon2 - lon1)
        val a = sin(dLat / 2) * sin(dLat / 2) +
            cos(Math.toRadians(lat1)) * cos(Math.toRadians(lat2)) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(sqrt(min(1.0, abs(a))))
    }

    fun classify(photo: Pair<Double, Double>?, pinLat: Double, pinLon: Double): Result {
        photo ?: return Result.NO_LOCATION
        val d = distance(photo.first, photo.second, pinLat, pinLon)
        return when {
            d <= VERIFIED_RADIUS -> Result.ON_SITE
            d > FAR_DISTANCE -> Result.FAR
            else -> Result.NEARBY
        }
    }

    /** At least one photo is from the spot's place. */
    fun isVerified(photos: List<Pair<Double, Double>?>, pinLat: Double, pinLon: Double): Boolean =
        photos.any { classify(it, pinLat, pinLon) == Result.ON_SITE }
}
