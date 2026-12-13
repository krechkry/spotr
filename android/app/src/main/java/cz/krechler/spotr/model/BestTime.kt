package cz.krechler.spotr.model

import androidx.annotation.StringRes
import cz.krechler.spotr.R

/**
 * Best time as tags (several at once), like iOS `BestTimeTag` (`Spotr/Model/BestTime.swift`).
 * [raw] is the same id as iOS and in CloudKit (`PublicSpot.bestTimeTags`), so a new tag never breaks old data.
 */
enum class BestTimeTag(val raw: String, @StringRes val nameRes: Int) {
    MORNING("morning", R.string.card_best_morning),
    DAYTIME("daytime", R.string.card_best_daytime),
    EVENING("evening", R.string.card_best_evening),
    NIGHT("night", R.string.card_best_night),
    WEEKEND("weekend", R.string.card_best_weekend),
    WEEKDAYS("weekdays", R.string.card_best_weekdays),
    AFTER_HOURS("afterHours", R.string.card_best_after_hours),
    DRY("dry", R.string.card_best_dry);

    companion object {
        /** Known tags in the fixed order, unknown ids (from a newer app) are skipped. */
        fun list(raw: List<String>): List<BestTimeTag> {
            val set = raw.toSet()
            return entries.filter { it.raw in set }
        }
    }
}
