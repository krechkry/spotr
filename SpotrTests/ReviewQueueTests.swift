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

    func testVerdictMapsToAction() {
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
        // LVL 21+ bez role: nove spoty ano, nahlaseni ne.
        XCTAssertTrue(AlertKind.available(isModerator: false, canVote: true).contains(.spotToReview))
        XCTAssertFalse(AlertKind.available(isModerator: false, canVote: true).contains(.report))
        XCTAssertTrue(AlertKind.available(isModerator: false).contains(.spotRejected))
        XCTAssertTrue(PushTopic.review.isForModerators)
        XCTAssertFalse(PushTopic.rejected.isForModerators)
    }

    // MARK: - Hlasy LVL 21+ (od 2026-12-06)

    private let sent = Date(timeIntervalSince1970: 2_000_000)
    private let hour: TimeInterval = 3600

    private func vote(_ who: String, _ choice: VoteChoice, _ reason: ReportReason? = nil, after hours: Double = 1) -> ReviewVote {
        ReviewVote(voterID: who, choice: choice, reason: reason, date: sent.addingTimeInterval(hours * hour))
    }

    func testNothingDecidedBefore48Hours() {
        let votes = [vote("a", .yes)]
        XCTAssertEqual(VoteRule.result(votes, submittedAt: sent, now: sent.addingTimeInterval(47 * hour)), .open(yes: 1, no: 0))
        XCTAssertEqual(VoteRule.result(votes, submittedAt: sent, now: sent.addingTimeInterval(48 * hour)), .approved)
    }

    func testOneYesNoNoApproves() {
        let after = sent.addingTimeInterval(49 * hour)
        XCTAssertEqual(VoteRule.result([vote("a", .yes), vote("b", .yes)], submittedAt: sent, now: after), .approved)
    }

    func testMajorityDecidesWithNo() {
        let after = sent.addingTimeInterval(49 * hour)
        XCTAssertEqual(VoteRule.result([vote("a", .yes), vote("b", .yes), vote("c", .no, .spam)], submittedAt: sent, now: after), .approved)
        XCTAssertEqual(VoteRule.result([vote("a", .yes), vote("b", .no, .spam), vote("c", .no, .notASpot), vote("d", .no, .notASpot)], submittedAt: sent, now: after),
                       .rejected(.notASpot))
        XCTAssertEqual(VoteRule.result([vote("a", .no, .spam)], submittedAt: sent, now: after), .rejected(.spam))
        XCTAssertEqual(VoteRule.result([vote("a", .yes), vote("b", .no, .spam)], submittedAt: sent, now: after), .tie(yes: 1, no: 1))
    }

    func testNobodyVotedComesBackEvery48Hours() {
        XCTAssertEqual(VoteRule.result([], submittedAt: sent, now: sent.addingTimeInterval(50 * hour)), .nobody(round: 1))
        XCTAssertEqual(VoteRule.result([], submittedAt: sent, now: sent.addingTimeInterval(97 * hour)), .nobody(round: 2))
        XCTAssertEqual(VoteRule.reminderDate(submittedAt: sent, round: 2), sent.addingTimeInterval(96 * hour))
        // Nikdo nehlasoval: spot se sam nezverejni.
        XCTAssertEqual(ReviewRule.outcome(decision: nil, votes: [], submittedAt: sent, now: sent.addingTimeInterval(500 * hour)), .waiting)
    }

    func testOnlyVerifiedVotesSinceSubmissionCount() {
        let votes = [
            vote("high", .yes),
            vote("low", .no, .spam),                 // nema LVL 21
            vote("author", .yes),                    // autor spotu
            vote("old", .no, .spam, after: -5),      // z drivejsiho poslani
        ]
        let valid = VoteRule.valid(votes, submittedAt: sent, authorID: "author", allowed: ["high", "author", "old"])
        XCTAssertEqual(valid.map(\.voterID), ["high"])
    }

    func testLatestVoteOfVoterWins() {
        let votes = [vote("a", .no, .spam, after: 1), vote("a", .yes, after: 2)]
        let valid = VoteRule.valid(votes, submittedAt: sent, authorID: "x", allowed: ["a"])
        XCTAssertEqual(valid.count, 1)
        XCTAssertEqual(valid.first?.choice, .yes)
    }

    func testRoleModeratorOverridesVotes() {
        let after = sent.addingTimeInterval(49 * hour)
        let reject = ModerationDecision(action: .reject, date: sent.addingTimeInterval(hour), reason: .dangerous)
        XCTAssertEqual(ReviewRule.outcome(decision: reject, votes: [vote("a", .yes)], submittedAt: sent, now: after), .rejected(.dangerous))
        let approve = ModerationDecision(action: .approve, date: sent.addingTimeInterval(hour))
        XCTAssertEqual(ReviewRule.outcome(decision: approve, votes: [vote("a", .no, .spam)], submittedAt: sent, now: sent), .approved)
        XCTAssertEqual(ReviewRule.outcome(decision: nil, votes: [vote("a", .yes)], submittedAt: sent, now: after), .approved)
    }

    func testWhoGetsTheCard() {
        let open = VoteRule.Result.open(yes: 0, no: 0)
        XCTAssertTrue(ReviewRule.needsVote(from: "me", authorID: "x", votes: [], result: open))
        XCTAssertFalse(ReviewRule.needsVote(from: "x", authorID: "x", votes: [], result: open), "Svuj spot ne")
        XCTAssertFalse(ReviewRule.needsVote(from: "me", authorID: "x", votes: [vote("me", .yes)], result: open), "Uz hlasoval")
        XCTAssertTrue(ReviewRule.needsVote(from: "me", authorID: "x", votes: [], result: .nobody(round: 3)))
        XCTAssertFalse(ReviewRule.needsVote(from: "me", authorID: "x", votes: [], result: .approved))
    }

    func testVoteRecordName() {
        let spot = UUID().uuidString
        let name = ReviewVote.recordName(spotID: spot, voterID: "_abc.def")
        XCTAssertEqual(ReviewVote.parse(recordName: name)?.spotID, spot)
        XCTAssertEqual(ReviewVote.parse(recordName: name)?.voterID, "_abc.def")
        XCTAssertNil(ReviewVote.parse(recordName: "vote.notauuid.x"))
        XCTAssertNil(ReviewVote.parse(recordName: "spot.\(spot)"))
    }

    func testApprovedByVotesIsWrittenByAuthor() {
        let spot = Spot(name: "A", type: .railFlat, latitude: 50, longitude: 14)
        spot.reviewRaw = ReviewState.approved.rawValue
        XCTAssertEqual(PublicSpotFields.make(from: spot, authorID: "me", authorName: "K").review, "approved")
        spot.reviewRaw = ""
        XCTAssertNil(PublicSpotFields.make(from: spot, authorID: "me", authorName: "K").review)
    }

    func testReminderAlertIsNewOnTop() {
        let id = UUID()
        let first = SpotrAlert.spotToReview(spotID: id, actor: "Ema", title: "A", date: sent)
        let reminder = SpotrAlert.spotToReview(spotID: id, actor: "Ema", title: "A", date: sent, round: 1)
        XCTAssertNotEqual(first.id, reminder.id)
        XCTAssertEqual(reminder.date, sent.addingTimeInterval(48 * hour))
        var feed = AlertFeed()
        feed.add([first], settings: AlertSettings())
        feed.markAllRead()
        let added = feed.add([reminder], settings: AlertSettings())
        XCTAssertEqual(added.map(\.id), [reminder.id])
        XCTAssertEqual(feed.visible(AlertSettings()).first?.id, reminder.id)
        XCTAssertFalse(AlertText.title(reminder).isEmpty)
    }

    // MARK: - Napred fotky, pak cely spot (od verze 1.1)

    func testPhotosFirstThenSpot() {
        var review = PhotoReview(["a", "b", "video-c"])
        XCTAssertTrue(review.isPerPhoto)
        XCTAssertEqual(review.step, .photos)
        XCTAssertFalse(review.canUndo)
        XCTAssertEqual(review.decide(false, at: 0), 1)
        XCTAssertEqual(review.decide(true, at: 1), 2)
        XCTAssertEqual(review.step, .photos)
        // Po posledni fotce prijde na radu cely spot, ukaze se prvni fotka, ktera prosla.
        XCTAssertEqual(review.decide(true, at: 2), 1)
        XCTAssertEqual(review.step, .spot)
        XCTAssertEqual(review.rejected, ["a"])
        XCTAssertEqual(review.passedCount, 2)
        XCTAssertFalse(review.isAllRejected)
        XCTAssertEqual(review.decision(at: 0), false)
        XCTAssertNil(review.decision(at: 9))
    }

    func testUndoPhotoDecision() {
        var review = PhotoReview(["a", "b"])
        _ = review.decide(true, at: 0)
        _ = review.decide(false, at: 1)
        XCTAssertEqual(review.step, .spot)
        XCTAssertEqual(review.undo(), 1)
        XCTAssertEqual(review.step, .photos)
        XCTAssertNil(review.decision(at: 1))
        XCTAssertEqual(review.undo(), 0)
        XCTAssertNil(review.undo())
        XCTAssertFalse(review.canUndo)
    }

    func testDecideInAnyOrderAndChangeMind() {
        var review = PhotoReview(["a", "b", "c"])
        // Moderator prolistoval na posledni a rozhodl ji jako prvni: dal prvni nerozhodnuta.
        XCTAssertEqual(review.decide(true, at: 2), 0)
        XCTAssertEqual(review.decide(false, at: 0), 1)
        // Vratil se swipem a rozhodl jinak, Zpet vrati predchozi rozhodnuti.
        XCTAssertEqual(review.decide(true, at: 0), 1)
        XCTAssertEqual(review.decision(at: 0), true)
        XCTAssertEqual(review.undo(), 0)
        XCTAssertEqual(review.decision(at: 0), false)
    }

    func testNoPhotoPassed() {
        var review = PhotoReview(["a", "b"])
        _ = review.decide(false, at: 0)
        _ = review.decide(false, at: 1)
        XCTAssertTrue(review.isAllRejected)
        XCTAssertEqual(review.passedCount, 0)
    }

    func testSinglePhotoIsOneStep() {
        var review = PhotoReview(["a"])
        XCTAssertFalse(review.isPerPhoto)
        XCTAssertEqual(review.step, .spot)
        XCTAssertEqual(review.decide(false, at: 0), 0)
        XCTAssertTrue(review.decisions.isEmpty)
        XCTAssertFalse(review.isAllRejected)
        XCTAssertEqual(PhotoReview().step, .spot)
        // Stejna fotka dvakrat v zaznamu se pocita jednou.
        XCTAssertEqual(PhotoReview(["a", "a"]).photoIDs, ["a"])
    }

    func testDeckKeepsPhotoDecisionsAfterUndo() {
        struct PhotoCard: Identifiable { let id: Int; var review: PhotoReview }
        var deck = ModDeck([PhotoCard(id: 1, review: PhotoReview(["a", "b"])), PhotoCard(id: 2, review: PhotoReview(["c"]))])
        deck.updateCurrent { _ = $0.review.decide(false, at: 0) }
        deck.updateCurrent { _ = $0.review.decide(true, at: 1) }
        _ = deck.decide(.approve)
        XCTAssertEqual(deck.current?.id, 2)
        XCTAssertTrue(deck.undo())
        // Zpet na cely spot, rozhodnuti o fotkach zustala a jdou vratit dalsim Zpet.
        XCTAssertEqual(deck.current?.review.rejected, ["a"])
        XCTAssertEqual(deck.current?.review.canUndo, true)
        _ = deck.decide(.approve)
        XCTAssertEqual(deck.decide(.approve)?.card.review.rejected, ["a"])
        XCTAssertTrue(deck.isDone)
        deck.updateCurrent { _ = $0.review.undo() }
    }

    private func photoVote(_ photo: String, _ who: String, _ choice: VoteChoice, after hours: Double = 1) -> PhotoVote {
        PhotoVote(photoID: photo, voterID: who, choice: choice, date: sent.addingTimeInterval(hours * hour))
    }

    private func outcome(_ votes: [ReviewVote], _ photoVotes: [PhotoVote], photos: [String], after hours: Double = 49) -> (result: VoteRule.Result, rejected: [String]) {
        let valid = PhotoVoteRule.valid(photoVotes, votes: votes, submittedAt: sent)
        return PhotoVoteRule.outcome(VoteRule.result(votes, submittedAt: sent, now: sent.addingTimeInterval(hours * hour)), photoIDs: photos, votes: votes, photoVotes: valid)
    }

    func testPhotoMajorityRejectsOnePhoto() {
        let result = outcome([vote("a", .yes)], [photoVote("p1", "a", .no), photoVote("p2", "a", .yes)], photos: ["p1", "p2"])
        XCTAssertEqual(result.result, .approved)
        XCTAssertEqual(result.rejected, ["p1"])
        // Do 48 h se nerozhoduje ani o fotkach.
        let early = outcome([vote("a", .yes)], [photoVote("p1", "a", .no)], photos: ["p1", "p2"], after: 10)
        XCTAssertEqual(early.result, .open(yes: 1, no: 0))
        XCTAssertTrue(early.rejected.isEmpty)
    }

    func testOldYesVoteMeansAllPhotosYes() {
        // Dva hlasy ze starsi verze (bez fotek) prehlasuji jedno ne u fotky.
        let result = outcome([vote("a", .yes), vote("b", .yes), vote("c", .yes)], [photoVote("p1", "c", .no)], photos: ["p1", "p2"])
        XCTAssertEqual(result.result, .approved)
        XCTAssertTrue(result.rejected.isEmpty)
        XCTAssertEqual(PhotoVoteRule.count("p1", votes: [vote("a", .yes), vote("b", .no, .wrongLocation)], photoVotes: []), PhotoVoteRule.Count(yes: 1, no: 0))
    }

    func testPhotoTieWaitsForModerator() {
        let result = outcome([vote("a", .yes), vote("b", .yes)], [photoVote("p1", "a", .no), photoVote("p1", "b", .yes)], photos: ["p1", "p2"])
        XCTAssertEqual(result.result, .tie(yes: 1, no: 1))
        XCTAssertTrue(result.rejected.isEmpty)
        // Remiza u fotky nezdrzi spot, ktery vetsina zamitla.
        let rejected = outcome([vote("a", .no, .spam)], [photoVote("p1", "a", .no), photoVote("p2", "a", .yes)], photos: ["p1", "p2"])
        XCTAssertEqual(rejected.result, .rejected(.spam))
        XCTAssertEqual(rejected.rejected, ["p1"])
    }

    func testNoPhotoPassedRejectsSpotByVotes() {
        // Kazdy pustil jinou fotku, vetsina ale nepustila zadnou.
        let votes = [vote("a", .yes), vote("b", .yes), vote("c", .yes)]
        let photos = ["p1", "p2", "p3"]
        let photoVotes = zip(["a", "b", "c"], photos).flatMap { voter, mine in photos.map { photoVote($0, voter, $0 == mine ? .yes : .no) } }
        let result = outcome(votes, photoVotes, photos: photos)
        XCTAssertEqual(result.result, .rejected(nil))
        XCTAssertEqual(result.rejected, photos)
    }

    func testOnlyValidPhotoVotesCount() {
        let votes = [vote("a", .yes)]
        let valid = PhotoVoteRule.valid([
            photoVote("p1", "a", .yes, after: 1), photoVote("p1", "a", .no, after: 2),  // plati posledni
            photoVote("p1", "low", .no),                                                  // nema platny hlas o spotu
            photoVote("p2", "a", .no, after: -5),                                         // z drivejsiho poslani
        ], votes: votes, submittedAt: sent)
        XCTAssertEqual(valid, [photoVote("p1", "a", .no, after: 2)])
        // Spot bez fotek rozhodnou jen hlasy o spotu.
        XCTAssertEqual(outcome(votes, [], photos: []).result, .approved)
    }

    func testPhotoVoteRecordName() {
        let spot = UUID().uuidString, photo = VideoRules.newID()
        let name = PhotoVote.recordName(photoID: photo, voterID: "_abc.def")
        XCTAssertEqual(PhotoVote.parse(recordName: name, spotID: spot)?.photoID, photo)
        XCTAssertEqual(PhotoVote.parse(recordName: name, spotID: spot)?.voterID, "_abc.def")
        // Hlas o spotu neni hlas o fotce.
        XCTAssertNil(PhotoVote.parse(recordName: ReviewVote.recordName(spotID: spot, voterID: "x"), spotID: spot))
        XCTAssertNil(PhotoVote.parse(recordName: "spot.\(spot)", spotID: spot))
    }

    func testRejectedPhotoNeverGoesPublicAgain() {
        let rejected: (String) -> Bool = { $0 == "bad" }
        XCTAssertEqual(RejectedPhotoRule.publishable(["a", "bad"], rejected: rejected), ["a"])
        // Nove zverejneni i zruseni zverejneni nechaji zamitnutou fotku soukromou.
        XCTAssertEqual(RejectedPhotoRule.privatePhotos(["a", "bad"], includePhotos: true, rejected: rejected), ["bad"])
        XCTAssertEqual(RejectedPhotoRule.privatePhotos(["a", "bad"], includePhotos: false, rejected: rejected), ["a", "bad"])
        XCTAssertTrue(RejectedPhotoRule.blocksPublishing(["bad"], rejected: rejected))
        XCTAssertFalse(RejectedPhotoRule.blocksPublishing(["bad", "a"], rejected: rejected))
        XCTAssertFalse(RejectedPhotoRule.blocksPublishing([], rejected: rejected))
        let lists = RejectedPhotoRule.publicLists(photoIDs: ["bad", "a"], rejectedIDs: ["old"], rejected: rejected)
        XCTAssertEqual(lists.photoIDs, ["a"])
        XCTAssertEqual(lists.rejectedIDs, ["old", "bad"])
    }

    func testRejectedPhotosAlert() {
        let id = UUID()
        let one = SpotrAlert.photosRejected(spotID: id, title: "Hubba", count: 1, date: sent)
        XCTAssertEqual(one.kind, .photoRejected)
        XCTAssertEqual(one.id, SpotrAlert.photosRejected(spotID: id, title: "Hubba", count: 1, date: sent).id)
        XCTAssertTrue(AlertText.detail(one).contains("Hubba"))
        XCTAssertFalse(AlertText.title(one).isEmpty)
        XCTAssertTrue(AlertKind.available(isModerator: false).contains(.photoRejected))
    }
}
