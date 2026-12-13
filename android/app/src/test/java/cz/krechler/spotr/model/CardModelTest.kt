package cz.krechler.spotr.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CardModelTest {
    @Test fun bestTimeIdsMatchIOS() {
        assertEquals(
            listOf("morning", "daytime", "evening", "night", "weekend", "weekdays", "afterHours", "dry"),
            BestTimeTag.entries.map { it.raw },
        )
        // Fixed order, unknown and repeated ids skipped.
        assertEquals(listOf(BestTimeTag.EVENING, BestTimeTag.WEEKEND), BestTimeTag.list(listOf("weekend", "hoverboard", "evening", "weekend")))
    }

    @Test fun reportReasonsMatchIOS() {
        assertEquals(
            listOf("notASpot", "wrongLocation", "duplicate", "privateProperty", "dangerous", "inappropriate", "spam", "other"),
            ReportReason.choices.map { it.raw },
        )
        assertFalse(ReportReason.REMOVED_BY_SPOT_OWNER in ReportReason.choices)
        assertTrue(ReportReason.OTHER.needsNote)
        assertFalse(ReportReason.SPAM.needsNote)
        assertEquals(ReportReason.DUPLICATE, ReportReason.fromRaw("duplicate"))
    }
}
