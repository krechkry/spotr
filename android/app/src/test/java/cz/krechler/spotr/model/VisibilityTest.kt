package cz.krechler.spotr.model

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class VisibilityTest {
    private val spot = PublicSpot("A", latitude = 0.0, longitude = 0.0)

    @Test fun pendingIsHiddenUntilApproved() {
        assertTrue(Visibility.isShown(spot, emptyMap(), null))
        assertFalse(Visibility.isShown(spot.copy(review = "pending"), emptyMap(), null))
        assertTrue(Visibility.isShown(spot.copy(review = "pending"), emptyMap(), ModerationDecision(ModerationAction.APPROVE, 1)))
        assertFalse(Visibility.isShown(spot.copy(review = "rejected"), emptyMap(), null))
        assertTrue(Visibility.isShown(spot.copy(review = "approved"), emptyMap(), null))
    }

    @Test fun threeReportsHideUntilRestore() {
        val reports = mapOf("a" to 10L, "b" to 11L, "c" to 12L)
        assertFalse(Visibility.isShown(spot, reports, null))
        assertTrue(Visibility.isShown(spot, reports.minus("c"), null))
        assertTrue(Visibility.isShown(spot, reports, ModerationDecision(ModerationAction.RESTORE, 20)))
        assertFalse(Visibility.isShown(spot, reports, ModerationDecision(ModerationAction.REMOVE, 20)))
    }
}
