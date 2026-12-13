package cz.krechler.spotr.data

import cz.krechler.spotr.model.PublicSpot
import cz.krechler.spotr.model.ReportReason
import kotlinx.coroutines.delay

/**
 * Sends a report of a public spot. The real one writes a `Report` record to CloudKit (needs Apple ID sign-in,
 * later). Throws when it can't send.
 */
interface SpotReporter {
    suspend fun report(spot: PublicSpot, reason: ReportReason, note: String)
}

/** Pretends to send: waits a moment and succeeds. Nothing leaves the phone. */
object DemoSpotReporter : SpotReporter {
    override suspend fun report(spot: PublicSpot, reason: ReportReason, note: String) {
        delay(600)
    }
}

object SpotReporters {
    /** The reporter the card uses. Swapped for the CloudKit one when sign-in exists. */
    var current: SpotReporter = DemoSpotReporter
}
