package cz.krechler.spotr.model

/**
 * Who sees what, the same rules as iOS (`ReviewRule.isWaiting` in `ReviewQueue.swift`, `Moderation.isHidden`
 * and `ModerationAction` in `CommunityModel.swift`). Nothing is ever deleted, hidden content just is not shown.
 */
enum class ModerationAction(val raw: String) {
    /** Older decision (up to build 13), counts as remove. */
    HIDE("hide"),
    /** Keep: content back for everyone, reports so far reset. */
    RESTORE("restore"),
    REMOVE("remove"),
    APPROVE("approve"),
    REJECT("reject");

    val removes: Boolean get() = this == HIDE || this == REMOVE
    val hides: Boolean get() = removes || this == REJECT
    val clears: Boolean get() = this == RESTORE || this == APPROVE

    companion object {
        fun fromRaw(raw: String?): ModerationAction? = entries.firstOrNull { it.raw == raw }
    }
}

/** A moderator's decision (record `Moderation`, name `mod.<targetID>`) and when it was made (ms). */
data class ModerationDecision(val action: ModerationAction, val date: Long)

object Visibility {
    /** After this many reports from different people content hides itself until a moderator decides. */
    const val HIDE_AFTER_REPORTS = 3

    /** Waits for a moderator (others do not see it): pending or rejected and not approved since. */
    fun isWaiting(review: String?, decision: ModerationDecision?): Boolean {
        if (review != "pending" && review != "rejected") return false
        return decision?.action?.clears != true
    }

    /** Reports that count (reporter id to time): after Keep only newer ones. */
    fun openReporters(reports: Map<String, Long>, decision: ModerationDecision?): Set<String> {
        if (decision == null || !decision.action.clears) return reports.keys
        return reports.filterValues { it > decision.date }.keys
    }

    fun isHidden(reports: Map<String, Long>, decision: ModerationDecision?): Boolean {
        if (decision?.action?.hides == true) return true
        return openReporters(reports, decision).size >= HIDE_AFTER_REPORTS
    }

    /** Can others see this public spot? */
    fun isShown(spot: PublicSpot, reports: Map<String, Long>, decision: ModerationDecision?): Boolean =
        !isWaiting(spot.review, decision) && !isHidden(reports, decision)
}
