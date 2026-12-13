package cz.krechler.spotr.ui.add

import androidx.annotation.StringRes
import cz.krechler.spotr.R
import cz.krechler.spotr.model.BustLevel
import cz.krechler.spotr.model.PublicSpot
import cz.krechler.spotr.model.SpotGroup
import cz.krechler.spotr.model.SpotType
import java.util.UUID

// Pure logic of adding a spot (no Android, testable): text limits, best time, readiness, the new public spot.

/** Text field kinds used when adding, limits as iOS `TextKind` (`Spotr/Model/TextLimits.swift`). */
enum class TextKind(val limit: Int, val keepsLineBreaks: Boolean = false, val showsCounter: Boolean = false) {
    SPOT_NAME(60),
    SPOT_NOTE(500, keepsLineBreaks = true, showsCounter = true),
    NICKNAME(24),
}

/** Result of one change in a field: the text and whether the rider pressed Enter. */
data class TextEdit(val text: String, val submitted: Boolean)

/** iOS `TextLimits`. Counts code points (Kotlin String length counts UTF-16 units, emoji are 2). */
object TextLimits {
    /** The counter shows from 80 % of the limit. */
    const val COUNTER_FRACTION = 0.8

    fun count(text: String): Int = text.codePointCount(0, text.length)

    fun showsCounter(count: Int, kind: TextKind): Boolean = kind.showsCounter && count >= kind.limit * COUNTER_FRACTION

    /** Cut to the limit by whole characters (an emoji is not split). */
    fun clamp(text: String, limit: Int): String {
        if (count(text) <= limit) return text
        return text.substring(0, text.offsetByCodePoints(0, limit))
    }

    /** One line: every line break (with spaces around it) becomes one space; breaks at the ends disappear. */
    fun singleLine(text: String): String {
        if (text.none { it == '\n' || it == '\r' }) return text
        val result = StringBuilder()
        var pendingSpace = false
        for (c in text) {
            if (c == '\n' || c == '\r') {
                while (result.isNotEmpty() && (result.last() == ' ' || result.last() == '\t')) result.setLength(result.length - 1)
                pendingSpace = result.isNotEmpty()
            } else if (pendingSpace && (c == ' ' || c == '\t')) {
                continue
            } else {
                if (pendingSpace) result.append(' ')
                pendingSpace = false
                result.append(c)
            }
        }
        return result.toString()
    }

    /** Text going out: one line (except the note) and cut to the limit. */
    fun clean(text: String, kind: TextKind): String = clamp(if (kind.keepsLineBreaks) text else singleLine(text), kind.limit)

    /**
     * One change while typing or pasting (iOS `TextLimits.edit`): Enter at the end is not inserted and returns
     * `submitted`, pasted lines become one line, pasted text is cut to fit the limit, text that
     * was already there stays.
     */
    fun edit(old: String, new: String, kind: TextKind): TextEdit {
        if (new == old) return TextEdit(new, false)
        val before = old.codePoints().toArray()
        val after = new.codePoints().toArray()
        var head = 0
        while (head < before.size && head < after.size && before[head] == after[head]) head++
        var tail = 0
        while (tail < before.size - head && tail < after.size - head &&
            before[before.size - 1 - tail] == after[after.size - 1 - tail]
        ) tail++
        var inserted = after.copyOfRange(head, after.size - tail).toList()
        var submitted = false
        val isBreak = { cp: Int -> cp == '\n'.code || cp == '\r'.code }
        val breaks = inserted.count(isBreak)
        if (breaks == 1 && isBreak(inserted.last())) {
            inserted = inserted.dropLast(1)
            submitted = true
        } else if (breaks > 0) {
            inserted = singleLine(codePointsToString(inserted)).codePoints().toArray().toList()
        }
        val room = kind.limit - head - tail
        if (inserted.size > room) inserted = inserted.take(maxOf(0, room))
        val text = codePointsToString(after.take(head)) + codePointsToString(inserted) + codePointsToString(after.takeLast(tail))
        return TextEdit(text, submitted)
    }

    private fun codePointsToString(cps: List<Int>): String {
        val sb = StringBuilder()
        cps.forEach { sb.appendCodePoint(it) }
        return sb.toString()
    }
}

/** Best time as bubbles, iOS `BestTimeTag` (raw values are the same in CloudKit `bestTimeTags`). */
enum class BestTimeTag(val raw: String, @StringRes val nameRes: Int) {
    MORNING("morning", R.string.add_time_morning),
    DAYTIME("daytime", R.string.add_time_daytime),
    EVENING("evening", R.string.add_time_evening),
    NIGHT("night", R.string.add_time_night),
    WEEKEND("weekend", R.string.add_time_weekend),
    WEEKDAYS("weekdays", R.string.add_time_weekdays),
    AFTER_HOURS("afterHours", R.string.add_time_after_hours),
    DRY("dry", R.string.add_time_dry);

    companion object {
        /** Preselected for a new spot (iOS `newSpotDefault`). */
        val NEW_SPOT_DEFAULT: Set<BestTimeTag> = setOf(DAYTIME)
    }
}

/** "3 of 3 filled in" like iOS `SpotCompleteness`: photo, name and type required, description and best time bonus. */
data class SpotCompleteness(val items: List<Item>) {
    enum class Field(@StringRes val labelRes: Int) {
        PHOTO(R.string.add_item_photo),
        NAME(R.string.add_item_name),
        TYPE(R.string.add_item_type),
        DESCRIPTION(R.string.add_item_description),
        BEST_TIME(R.string.add_item_best_time),
    }

    data class Item(val field: Field, val isFilled: Boolean, val isRequired: Boolean = true)

    val required: List<Item> get() = items.filter { it.isRequired }
    val bonus: List<Item> get() = items.filter { !it.isRequired }
    val requiredFilled: Int get() = required.count { it.isFilled }
    val bonusFilled: Int get() = bonus.count { it.isFilled }
    /** Ready: everything required. */
    val isReady: Boolean get() = required.all { it.isFilled }
    val missingRequired: List<Field> get() = required.filter { !it.isFilled }.map { it.field }
    val missingBonus: List<Field> get() = bonus.filter { !it.isFilled }.map { it.field }

    companion object {
        fun of(hasPhoto: Boolean, name: String, hasType: Boolean, note: String, hasBestTime: Boolean) = SpotCompleteness(
            listOf(
                Item(Field.PHOTO, hasPhoto),
                Item(Field.NAME, name.isNotBlank()),
                Item(Field.TYPE, hasType),
                Item(Field.DESCRIPTION, note.isNotBlank(), isRequired = false),
                Item(Field.BEST_TIME, hasBestTime, isRequired = false),
            ),
        )
    }
}

/** What the rider filled in (iOS `SpotDetails` plus name). */
data class SpotDraft(
    val name: String = "",
    val type: SpotType? = null,
    val extraTypes: List<SpotType> = emptyList(),
    val note: String = "",
    val bust: BustLevel = BustLevel.UNKNOWN,
    val bestTime: Set<BestTimeTag> = BestTimeTag.NEW_SPOT_DEFAULT,
) {
    val isPark: Boolean get() = type?.isPark == true

    /** Picks the main type. Extra types stay only from the same group (no rail at a skatepark). */
    fun withType(newType: SpotType): SpotDraft {
        val allowed = SpotGroup.extraChoices(newType)
        return copy(type = newType, extraTypes = extraTypes.filter { it in allowed })
    }

    /** Turns an extra type on or off, keeping the order of the type list (same on the card every time). */
    fun toggleExtra(t: SpotType): SpotDraft {
        val set = extraTypes.toMutableSet()
        if (!set.add(t)) set.remove(t)
        return copy(extraTypes = SpotType.entries.filter { it in set })
    }

    fun toggleBestTime(tag: BestTimeTag): SpotDraft = copy(bestTime = if (tag in bestTime) bestTime - tag else bestTime + tag)

    fun completeness(hasPhoto: Boolean): SpotCompleteness =
        SpotCompleteness.of(hasPhoto, name, type != null, note, bestTime.isNotEmpty())
}

/** The new public spot from Android (iOS `PublicSpotFields.make` for a new, anonymous spot). */
object NewSpot {
    /** "pending" = waits for a moderator (iOS `ReviewState.pending`). Every spot from Android goes to moderation. */
    const val REVIEW_PENDING = "pending"

    /** New spot id like iOS (`UUID().uuidString`, upper case); record name `spot.<id>`. */
    fun newID(): String = UUID.randomUUID().toString().uppercase()

    fun make(
        draft: SpotDraft,
        photoIDs: List<String>,
        latitude: Double,
        longitude: Double,
        verified: Boolean,
        now: Long = System.currentTimeMillis(),
        id: String = newID(),
        authorID: String = "",
        authorName: String = "",
    ): PublicSpot {
        val type = requireNotNull(draft.type) { "A new spot needs a type" }
        val allowed = SpotGroup.extraChoices(type)
        return PublicSpot(
            id = id,
            name = TextLimits.clean(draft.name.trim(), TextKind.SPOT_NAME),
            typeRaw = type.raw,
            extraTypesRaw = draft.extraTypes.filter { it != type && it in allowed }.map { it.raw },
            note = TextLimits.clean(draft.note.trim(), TextKind.SPOT_NOTE),
            // At a park bust is not written (iOS `SpotDetails.apply`).
            bustRaw = if (type.isPark) "" else draft.bust.raw,
            bestTime = "",
            bestTimeTags = BestTimeTag.entries.filter { it in draft.bestTime }.map { it.raw },
            photoIDs = photoIDs,
            latitude = latitude,
            longitude = longitude,
            createdAt = now,
            publishedAt = now,
            // Anonymous until Apple ID sign-in exists on Android (empty = anonymous, no points).
            authorID = authorID,
            authorName = if (authorID.isEmpty()) "" else TextLimits.clean(authorName, TextKind.NICKNAME),
            verified = verified,
            review = REVIEW_PENDING,
            parkInfo = null,
        )
    }
}

/** When the spot can be saved: the map must be zoomed in on it (iOS `PinPlacer.maxSaveSpan`, about 2 km). */
object SaveZoom {
    const val MAX_SAVE_SPAN = 0.018

    fun isCloseEnough(latitudeSpan: Double): Boolean = latitudeSpan < MAX_SAVE_SPAN

    /** Zoom the "Zoom in on the spot" button goes to (about 300 m across on a phone). */
    const val TARGET_ZOOM = 17.0
}
