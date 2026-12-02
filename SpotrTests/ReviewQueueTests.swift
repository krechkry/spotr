import XCTest
@testable import Spotr

/// Fronta ke schvaleni novych verejnych spotu a balicek karet na obrazovce moderace.
final class ReviewQueueTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func testModeParse() {
        XCTAssertEqual(ReviewMode.parse("all"), .all)
        XCTAssertEqual(ReviewMode.parse(" ALL\n"), .all)
        XCTAssertEqual(ReviewMode.parse("unsure"), .unsure)
        // Neznamy text nebo chybejici zaznam = vychozi jen sporne.
        XCTAssertEqual(ReviewMode.parse(nil), .unsure)
        XCTAssertEqual(ReviewMode.parse("vsechno"), .unsure)
    }

    func testNeedsReview() {
        XCTAssertFalse(ReviewRule.needsReview(mode: .unsure, unsurePhotos: 0, wasRejected: false))
        XCTAssertTrue(ReviewRule.needsReview(mode: .unsure, unsurePhotos: 1, wasRejected: false))
        XCTAssertTrue(ReviewRule.needsReview(mode: .all, unsurePhotos: 0, wasRejected: false))
        // Odmitnuty spot poslany znovu jde ke schvaleni vzdy.
        XCTAssertTrue(ReviewRule.needsReview(mode: .unsure, unsurePhotos: 0, wasRejected: true))
    }

    func testWaitingForOthers() {
        XCTAssertFalse(ReviewRule.isWaiting(review: nil, decision: nil))
        XCTAssertFalse(ReviewRule.isWaiting(review: .approved, decision: nil))
        XCTAssertTrue(ReviewRule.isWaiting(review: .pending, decision: nil))
        XCTAssertTrue(ReviewRule.isWaiting(review: .rejected, decision: nil))
        // Schvaleni ma prednost pred polem, ktere autor prepsal na "pending".
        XCTAssertFalse(ReviewRule.isWaiting(review: .pending, decision: ModerationDecision(action: .approve, date: t0)))
        XCTAssertTrue(ReviewRule.isWaiting(review: .pending, decision: ModerationDecision(action: .reject, date: t0)))
    }

    func testModeratorQueue() {
        XCTAssertTrue(ReviewRule.needsModerator(review: .pending, decision: nil, createdAt: t0))
        XCTAssertFalse(ReviewRule.needsModerator(review: nil, decision: nil, createdAt: t0))
        XCTAssertFalse(ReviewRule.needsModerator(review: .pending, decision: ModerationDecision(action: .approve, date: t0), createdAt: t0))
        XCTAssertFalse(ReviewRule.needsModerator(review: .pending, decision: ModerationDecision(action: .remove, date: t0), createdAt: t0))
        // Odmitnuty: ve fronte jen kdyz ho autor poslal znovu (zaznam vznikl po odmitnuti).
        let reject = ModerationDecision(action: .reject, date: t0)
        XCTAssertFalse(ReviewRule.needsModerator(review: .pending, decision: reject, createdAt: t0.addingTimeInterval(-60)))
        XCTAssertTrue(ReviewRule.needsModerator(review: .pending, decision: reject, createdAt: t0.addingTimeInterval(60)))
    }

    func testAuthorOutcome() {
        XCTAssertEqual(ReviewRule.outcome(decision: nil, submittedAt: t0), .waiting)
        XCTAssertEqual(ReviewRule.outcome(decision: ModerationDecision(action: .approve, date: t0), submittedAt: t0), .approved)
        XCTAssertEqual(ReviewRule.outcome(decision: ModerationDecision(action: .reject, date: t0.addingTimeInterval(5), reason: .notASpot), submittedAt: t0), .rejected(.notASpot))
        // Stare odmitnuti z doby pred znovu poslanim neplati.
        XCTAssertEqual(ReviewRule.outcome(decision: ModerationDecision(action: .reject, date: t0.addingTimeInterval(-5)), submittedAt: t0), .waiting)
    }

    func testRejectIsNotPermanentRemoval() {
        XCTAssertFalse(ModerationAction.reject.removes)
        XCTAssertTrue(ModerationAction.reject.hides)
        XCTAssertTrue(ModerationAction.approve.clears)
        // Odmitnuty spot ostatni nevidi, schvaleny ano, i s nahlasenimi pred schvalenim.
        XCTAssertTrue(Moderation.isHidden(reports: [:], decision: ModerationDecision(action: .reject, date: t0)))
        let before = ["a": t0, "b": t0, "c": t0]
        XCTAssertFalse(Moderation.isHidden(reports: before, decision: ModerationDecision(action: .approve, date: t0.addingTimeInterval(1))))
    }

    func testSwipeMapsToAction() {
        XCTAssertEqual(ModCardSource.newSpot.action(for: .approve), .approve)
        XCTAssertEqual(ModCardSource.newSpot.action(for: .reject(.spam)), .reject)
        let report = ModCardSource.report(kind: "spot", reportCount: 3)
        XCTAssertEqual(report.action(for: .approve), .restore)
        XCTAssertEqual(report.action(for: .reject(.dangerous)), .remove)
    }

    private struct Card: Identifiable { let id: Int }

    func testDeckCommitsPreviousAndUndo() {
        var deck = ModDeck([Card(id: 1), Card(id: 2), Card(id: 3)])
        XCTAssertEqual(deck.current?.id, 1)
        XCTAssertFalse(deck.canUndo)
        // Prvni rozhodnuti se jeste nezapisuje (jde vratit).
        XCTAssertNil(deck.decide(.approve))
        XCTAssertEqual(deck.current?.id, 2)
        XCTAssertTrue(deck.undo())
        XCTAssertEqual(deck.current?.id, 1)
        XCTAssertFalse(deck.undo())
        // Az dalsi rozhodnuti zapise to predchozi.
        XCTAssertNil(deck.decide(.reject(.spam)))
        let committed = deck.decide(.approve)
        XCTAssertEqual(committed?.card.id, 1)
        XCTAssertEqual(committed?.verdict, .reject(.spam))
        XCTAssertEqual(deck.decided, 2)
        _ = deck.decide(.approve)
        XCTAssertTrue(deck.isDone)
        XCTAssertNil(deck.decide(.approve))
        // Zavreni zapise posledni.
        let last = deck.finish()
        XCTAssertEqual(last?.card.id, 3)
        XCTAssertNil(deck.finish())
    }

    func testPublicFieldsReview() {
        var fields = PublicSpotFields()
        let plain = fields.fingerprint
        fields.review = ReviewState.pending.rawValue
        XCTAssertEqual(fields.reviewState, .pending)
        // Bez pole se otisk starsich spotu nemeni, pojistka bez noveho pole ho zahodi.
        XCTAssertNotEqual(fields.fingerprint, plain)
        XCTAssertEqual(fields.withoutVerified.fingerprint, plain)
    }

    func testModeratorOnlyAlerts() {
        XCTAssertFalse(AlertKind.available(isModerator: false).contains(.spotToReview))
        XCTAssertTrue(AlertKind.available(isModerator: true).contains(.spotToReview))
        XCTAssertTrue(AlertKind.available(isModerator: false).contains(.spotRejected))
        XCTAssertTrue(PushTopic.review.isForModerators)
        XCTAssertFalse(PushTopic.rejected.isForModerators)
    }
}
