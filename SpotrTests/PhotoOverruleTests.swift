import XCTest
@testable import Spotr

/// Prebiti filtru fotek "Je to spot, poslat ke schvaleni" (od verze 1.2, 2026-12-17).
final class PhotoOverruleTests: XCTestCase {

    // MARK: Co jde prebit

    func testScreenshotCantBeOverruled() {
        XCTAssertFalse(PhotoOverrule.canOverrule(.screenshot))
        for reason in PhotoBlockReason.allCases where reason != .screenshot {
            XCTAssertTrue(PhotoOverrule.canOverrule(reason), "\(reason)")
        }
    }

    func testOfferOnlyWhenEveryPhotoCanBeOverruled() {
        XCTAssertTrue(PhotoOverrule.canOverrule([.home]))
        XCTAssertTrue(PhotoOverrule.canOverrule([.home, .drawing]))
        XCTAssertFalse(PhotoOverrule.canOverrule([.home, .screenshot]))
        XCTAssertFalse(PhotoOverrule.canOverrule([PhotoBlockReason]()))
    }

    // MARK: Vysledek filtru po prebiti

    func testOverruledBlockBecomesUnsureWithSameReason() {
        // Tester: spot uvnitr, filtr ho mel za byt nebo kancelar.
        XCTAssertEqual(PhotoOverrule.verdict(.blocked(.home), overruled: true), .unsure(.home))
        XCTAssertEqual(PhotoOverrule.verdict(.blocked(.home), overruled: true).reason, nil)
        XCTAssertEqual(PhotoOverrule.verdict(.blocked(.home), overruled: true).unsureReason, .home)
    }

    func testWithoutOverruleNothingChanges() {
        XCTAssertEqual(PhotoOverrule.verdict(.blocked(.food), overruled: false), .blocked(.food))
        XCTAssertEqual(PhotoOverrule.verdict(.ok, overruled: false), .ok)
    }

    func testOverruleKeepsOkUnsureAndScreenshot() {
        XCTAssertEqual(PhotoOverrule.verdict(.ok, overruled: true), .ok)
        XCTAssertEqual(PhotoOverrule.verdict(.unsure(.people), overruled: true), .unsure(.people))
        XCTAssertEqual(PhotoOverrule.verdict(.blocked(.screenshot), overruled: true), .blocked(.screenshot))
    }

    func testOverruledPhotoGoesToModeration() {
        // Sporna fotka posle novy spot ke schvaleni i v rezimu Jen sporne.
        let verdict = PhotoOverrule.verdict(.blocked(.home), overruled: true)
        let unsure = verdict.unsureReason == nil ? 0 : 1
        XCTAssertTrue(ReviewRule.needsReview(mode: .unsure, unsurePhotos: unsure, wasRejected: false))
    }

    // MARK: Odpoved v Upravit

    func testEditorOverruleKeepsPhotosAndMarksThem() {
        let outcome = EditorPhotoRule.resolve(saved: ["A", "B", "C"], blocked: ["C", "A"], answer: .overrule)
        XCTAssertEqual(outcome.added, ["A", "B", "C"])
        XCTAssertEqual(outcome.discarded, [])
        XCTAssertEqual(outcome.keptPrivate, [])
        XCTAssertEqual(outcome.overruled, ["A", "C"])
    }

    func testOldAnswersUnchanged() {
        XCTAssertEqual(EditorPhotoRule.resolve(saved: ["A", "B"], blocked: ["B"], answer: .remove),
                       EditorPhotoRule.resolve(saved: ["A", "B"], blocked: ["B"], keepPrivate: false))
        XCTAssertEqual(EditorPhotoRule.resolve(saved: ["A", "B"], blocked: ["B"], answer: .keepPrivate),
                       EditorPhotoRule.resolve(saved: ["A", "B"], blocked: ["B"], keepPrivate: true))
        XCTAssertEqual(EditorPhotoRule.resolve(saved: ["A", "B"], blocked: ["B"], answer: .keepPrivate).overruled, [])
    }

    // MARK: Kam fotka pujde

    func testTarget() {
        XCTAssertEqual(PhotoCheckRule.target(isCommunity: true, reviewRaw: ""), .foreignSpot)
        XCTAssertEqual(PhotoCheckRule.target(isCommunity: false, reviewRaw: ReviewState.check.rawValue), .spotInReview)
        XCTAssertEqual(PhotoCheckRule.target(isCommunity: false, reviewRaw: ReviewState.pending.rawValue), .spotInReview)
        XCTAssertEqual(PhotoCheckRule.target(isCommunity: false, reviewRaw: ""), .approvedSpot)
    }

    func testNormalPhotosUploadAsBefore() {
        for target in [PhotoCheckRule.Target.spotInReview, .approvedSpot, .foreignSpot] {
            XCTAssertEqual(PhotoCheckRule.step(overruled: false, target: target, queued: false, decision: nil), .upload)
        }
    }

    func testNewSpotTakesOverruledPhotoToReview() {
        // Novy nebo cekajici spot: fotka jde se spotem, spot ceka na moderatora.
        XCTAssertEqual(PhotoCheckRule.step(overruled: true, target: .spotInReview, queued: false, decision: nil), .upload)
    }

    func testApprovedSpotHoldsOverruledPhotoForModerator() {
        XCTAssertEqual(PhotoCheckRule.step(overruled: true, target: .approvedSpot, queued: false, decision: nil), .uploadForCheck)
        XCTAssertEqual(PhotoCheckRule.step(overruled: true, target: .approvedSpot, queued: true, decision: nil), .waiting)
        XCTAssertEqual(PhotoCheckRule.step(overruled: true, target: .approvedSpot, queued: true, decision: .approve), .publish)
        XCTAssertEqual(PhotoCheckRule.step(overruled: true, target: .approvedSpot, queued: true, decision: .reject), .drop)
        XCTAssertEqual(PhotoCheckRule.step(overruled: true, target: .approvedSpot, queued: true, decision: .remove), .drop)
    }

    func testApprovedBeforeQueuedOnThisPhoneUploads() {
        // Moderator uz schvalil (fotku poslal jiny muj telefon): staci nahrat.
        XCTAssertEqual(PhotoCheckRule.step(overruled: true, target: .approvedSpot, queued: false, decision: .approve), .upload)
    }

    func testRejectedPhotoNeverUploads() {
        XCTAssertEqual(PhotoCheckRule.step(overruled: false, target: .approvedSpot, queued: false, decision: .reject), .drop)
        XCTAssertEqual(PhotoCheckRule.step(overruled: true, target: .spotInReview, queued: false, decision: .reject), .drop)
    }

    func testForeignSpotGoesToModeratorToo() {
        XCTAssertEqual(PhotoCheckRule.step(overruled: true, target: .foreignSpot, queued: false, decision: nil), .uploadForCheck)
    }

    // MARK: Zaznam ve fronte moderatora

    func testQueueNameRoundTrip() {
        let photo = "5F0C1B9E-2C1D-4F6A-9D3B-1A2B3C4D5E6F"
        let name = PhotoCheckRule.queueName(photoID: photo, reason: .home)
        XCTAssertEqual(name, "photocheck.\(photo).home")
        XCTAssertEqual(PhotoCheckRule.parse(queueName: name)?.photoID, photo)
        XCTAssertEqual(PhotoCheckRule.parse(queueName: name)?.reason, .home)
    }

    func testQueueNameForVideoAndWithoutReason() {
        let video = "video-5F0C1B9E-2C1D-4F6A-9D3B-1A2B3C4D5E6F"
        let parsed = PhotoCheckRule.parse(queueName: PhotoCheckRule.queueName(photoID: video, reason: nil))
        XCTAssertEqual(parsed?.photoID, video)
        XCTAssertNil(parsed?.reason)
    }

    func testReportQueueIsNotAPhotoCheck() {
        XCTAssertNil(PhotoCheckRule.parse(queueName: Moderation.queueName(targetID: "abc", decision: nil)))
        XCTAssertNil(PhotoCheckRule.parse(queueName: "photocheck."))
    }

    func testModeratorSeesOnlyUndecided() {
        XCTAssertTrue(PhotoCheckRule.needsModerator(decision: nil))
        XCTAssertFalse(PhotoCheckRule.needsModerator(decision: ModerationDecision(action: .approve, date: Date())))
        XCTAssertFalse(PhotoCheckRule.needsModerator(decision: ModerationDecision(action: .reject, date: Date())))
    }

    func testModeratorDecisionIsApproveOrReject() {
        XCTAssertEqual(ModCardSource.photoCheck.action(for: .approve), .approve)
        XCTAssertEqual(ModCardSource.photoCheck.action(for: .reject(.notASpot)), .reject)
        // Zamitnuta fotka se skryje vsem a autor ji ma jako zamitnutou (`isPhotoRejected`).
        XCTAssertTrue(ModerationAction.reject.hides)
    }
}
