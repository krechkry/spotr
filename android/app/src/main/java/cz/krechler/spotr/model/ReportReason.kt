package cz.krechler.spotr.model

import androidx.annotation.StringRes
import cz.krechler.spotr.R

/**
 * Why a rider reports a spot, like iOS `ReportReason` (`Spotr/Community/CommunityModel.swift`).
 * [raw] is the same id as iOS and in CloudKit (record `Report`, field `reason`).
 */
enum class ReportReason(val raw: String, @StringRes val nameRes: Int) {
    NOT_A_SPOT("notASpot", R.string.card_report_not_a_spot),
    WRONG_LOCATION("wrongLocation", R.string.card_report_wrong_location),
    DUPLICATE("duplicate", R.string.card_report_duplicate),
    PRIVATE_PROPERTY("privateProperty", R.string.card_report_private_property),
    DANGEROUS("dangerous", R.string.card_report_dangerous),
    INAPPROPRIATE("inappropriate", R.string.card_report_inappropriate),
    SPAM("spam", R.string.card_report_spam),
    /** Another reason, with a short text (required). */
    OTHER("other", R.string.card_report_other),
    /** Not for riders: the spot's author removed someone else's street knowledge at their spot. */
    REMOVED_BY_SPOT_OWNER("removedBySpotOwner", R.string.card_report_removed_by_owner);

    /** This reason needs a short text. */
    val needsNote: Boolean get() = this == OTHER

    companion object {
        /** Reasons a rider picks from (without the internal [REMOVED_BY_SPOT_OWNER]). */
        val choices: List<ReportReason> get() = entries.filter { it != REMOVED_BY_SPOT_OWNER }

        fun fromRaw(raw: String?): ReportReason? = entries.firstOrNull { it.raw == raw }
    }
}
