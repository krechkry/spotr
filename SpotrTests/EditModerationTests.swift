import CloudKit
import CoreLocation
import XCTest
@testable import Spotr

/// Navrhnout upravu, krok 4 (moderace a body): ktere navrhy jdou na obrazovku moderace a komu, co role Moderator
/// zapise do `PublicSpot`, body za prijate navrhy, kontrola mych verejnych spotu bez znalosti navrhu.
final class EditModerationTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private let day: TimeInterval = 24 * 3600
    private let owner = "_owner"
    private let spotID = UUID()

    private func snapshot() -> EditSnapshot {
        EditSnapshot(name: "Letna rail", typeRaw: SpotType.railFlat.rawValue, extraTypesRaw: [], note: "Long rail",
                     bestTimeTags: [BestTimeTag.evening.rawValue], bestTime: "", bustRaw: BustLevel.chill.rawValue,
                     parkInfoRaw: "", latitude: 50.1, longitude: 14.4, verified: true)
    }

    private func suggestion(_ edit: (inout EditSnapshot) -> Void, author: String = "_ema", spot: UUID? = nil,
                            owner: String? = nil, created: Date? = nil) -> EditSuggestion {
        let old = snapshot()
        var new = old
        edit(&new)
        return EditSuggestion(spotID: spot ?? spotID, spotOwnerID: owner ?? self.owner, authorID: author, authorName: "Ema",
                              changes: EditDiff.changes(from: old, to: new), createdAt: created ?? t0)
    }

    private func item(_ s: EditSuggestion, _ outcome: EditDecision.Outcome, votes: [ReviewVote] = []) -> EditItem {
        EditItem(suggestion: s, votes: votes, outcome: outcome)
    }

    private var inModeration: EditDecision.Outcome { .inModeration(votes: .open(yes: 0, no: 0)) }

    // MARK: - Karty

    func testModeratorDecidesAndWritesVoterVotes() {
        let s = suggestion { $0.name = "Letna handrail" }
        XCTAssertEqual(EditModRule.role(for: item(s, inModeration), me: "_mod", isModerator: true), .decide)
        XCTAssertEqual(EditModRule.role(for: item(s, .accepted(by: .riders)), me: "_mod", isModerator: true), .write)
        XCTAssertNil(EditModRule.role(for: item(s, .accepted(by: .moderator)), me: "_mod", isModerator: true))
        XCTAssertNil(EditModRule.role(for: item(s, .waitingForOwner(until: t0.addingTimeInterval(7 * day))), me: "_mod", isModerator: true))
        XCTAssertEqual(EditModRule.role(for: item(s, inModeration), me: "_voter", isModerator: false), .vote)
        // Schvalene hlasy jen zapisuje role, jezdec nic.
        XCTAssertNil(EditModRule.role(for: item(s, .accepted(by: .riders)), me: "_voter", isModerator: false))
        // Uz jsem hlasoval (po predani moderaci).
        let voted = item(s, inModeration, votes: [ReviewVote(voterID: "_voter", choice: .yes, date: EditDecision.handoff(s).addingTimeInterval(60))])
        XCTAssertNil(EditModRule.role(for: voted, me: "_voter", isModerator: false))
    }

    func testCardsSkipOwnStaleMissingAndMine() {
        let good = suggestion({ $0.name = "Letna handrail" }, author: "_a")
        // spotOwnerID v navrhu je falesny, skutecny tvurce verejneho spotu je navrhovatel.
        let ownSpot = suggestion({ $0.note = "Mine" }, author: "_b", owner: "_someone")
        let stale = suggestion({ $0.bustRaw = BustLevel.instant.rawValue }, author: "_c")
        let missing = suggestion({ $0.name = "Gone" }, author: "_d", spot: UUID())
        let mine = suggestion({ $0.note = "Waxed" }, author: "_mod")
        let ownSpotID = UUID()
        var own = ownSpot
        own.spotID = ownSpotID
        var current = snapshot()
        current.bustRaw = BustLevel.sometimes.rawValue // autor vyhazovani mezitim zmenil
        let items = [good, own, stale, missing, mine].map { item($0, inModeration) }
        let cards = EditModRule.cards(items, me: "_mod", isModerator: true, blocked: [], creators: [ownSpotID: "_b"]) { id in
            id == self.spotID || id == ownSpotID ? current : nil
        }
        XCTAssertEqual(cards.map(\.item.id), [good.id])
        XCTAssertEqual(cards.first?.role, .decide)
        XCTAssertEqual(cards.first?.current, current)
    }

    func testCardsForMySpotAreNotInModeration() {
        let s = suggestion { $0.name = "Letna handrail" }
        let cards = EditModRule.cards([item(s, inModeration)], me: owner, isModerator: true, blocked: [], creators: [spotID: owner]) { _ in self.snapshot() }
        XCTAssertTrue(cards.isEmpty)
    }

    func testWriteCardsOnlyForModeratorAndUntilBaked() {
        let s = suggestion { $0.name = "Letna handrail" }
        let approved = item(s, .accepted(by: .riders))
        let forRole = EditModRule.cards([approved], me: "_mod", isModerator: true, blocked: [], creators: [:]) { _ in self.snapshot() }
        XCTAssertEqual(forRole.map(\.role), [.write])
        let forVoter = EditModRule.cards([approved], me: "_voter", isModerator: false, blocked: [], creators: [:]) { _ in self.snapshot() }
        XCTAssertTrue(forVoter.isEmpty)
        // Autor uz zapekl (ve verejnem spotu je nova hodnota): neni co zapsat.
        var baked = snapshot()
        baked.name = "Letna handrail"
        let after = EditModRule.cards([approved], me: "_mod", isModerator: true, blocked: [], creators: [:]) { _ in baked }
        XCTAssertTrue(after.isEmpty)
        // Zablokovany navrhovatel ani tady.
        let blocked = EditModRule.cards([approved], me: "_mod", isModerator: true, blocked: ["_ema"], creators: [:]) { _ in self.snapshot() }
        XCTAssertTrue(blocked.isEmpty)
    }

    func testCardsOldestHandoffFirst() {
        let newer = suggestion({ $0.name = "A" }, author: "_a", spot: UUID(), created: t0)
        let older = suggestion({ $0.name = "B" }, author: "_b", spot: UUID(), created: t0.addingTimeInterval(-day))
        let cards = EditModRule.cards([newer, older].map { item($0, inModeration) }, me: "_mod", isModerator: true, blocked: [], creators: [:]) { _ in self.snapshot() }
        XCTAssertEqual(cards.map(\.item.id), [older.id, newer.id])
    }

    func testEditCardSourceAndKind() {
        XCTAssertEqual(ModCardSource.editSuggestion.action(for: .approve), .approve)
        XCTAssertEqual(ModCardSource.editSuggestion.action(for: .reject(.spam)), .reject)
        let card = ModCard(id: UUID().uuidString, source: .editSuggestion, spotID: spotID.uuidString, targetUserID: "_ema", name: "Letna")
        XCTAssertEqual(card.kind, "edit")
        XCTAssertTrue(card.isEdit)
        XCTAssertFalse(card.isNewSpot)
        XCTAssertFalse(card.isReport)
    }

    // MARK: - Zapis do PublicSpot

    private func publicRecord(_ s: EditSnapshot) -> CKRecord {
        let record = CKRecord(recordType: PublicRecord.spot, recordID: CKRecord.ID(recordName: PublicRecord.spotName(spotID)))
        var fields = PublicSpotFields()
        fields.photoIDs = ["p1"]
        fields.review = ReviewState.approved.rawValue
        s.write(to: &fields)
        fields.write(to: record)
        return record
    }

    func testWritesOnlyAppliedFields() {
        let current = snapshot()
        let record = publicRecord(current)
        let s = suggestion { $0.name = "Letna handrail"; $0.note = "Waxed" }
        var changed = current
        changed.note = "Author's own note" // autor popis mezitim zmenil: zustane jeho
        record[PublicSpotFields.Key.note] = changed.note
        let result = EditApplyRule.apply(s.changes, to: changed)
        EditPublicWrite.write(result, previous: changed, to: record)
        let fields = PublicSpotFields(record: record)
        XCTAssertEqual(fields.name, "Letna handrail")
        XCTAssertEqual(fields.note, "Author's own note")
        XCTAssertEqual(fields.photoIDs, ["p1"])
        XCTAssertEqual(fields.review, ReviewState.approved.rawValue)
        XCTAssertEqual(result.skipped, [.note])
    }

    func testFarMoveRewritesTileAndDropsVerified() {
        let current = snapshot()
        let record = publicRecord(current)
        let s = suggestion { $0.latitude += 130 / 111_000 }
        let result = EditApplyRule.apply(s.changes, to: current)
        EditPublicWrite.write(result, previous: current, to: record)
        let fields = PublicSpotFields(record: record)
        XCTAssertEqual(fields.latitude, current.latitude + 130 / 111_000, accuracy: 1e-7)
        XCTAssertEqual(record[PublicSpotFields.Key.geohash] as? String, Geohash.encode(latitude: fields.latitude, longitude: fields.longitude))
        XCTAssertNil(fields.verified)
        XCTAssertEqual(EditSnapshot(fields: fields).verified, false)
    }

    func testTypeChangeAlsoWritesExtraTypes() {
        var current = snapshot()
        current.extraTypesRaw = [SpotType.railDown.rawValue]
        let record = publicRecord(current)
        let s = EditSuggestion(spotID: spotID, spotOwnerID: owner, authorID: "_ema", authorName: "Ema",
                               changes: EditChanges(type: EditChange(from: current.typeRaw, to: SpotType.skatepark.rawValue)), createdAt: t0)
        let result = EditApplyRule.apply(s.changes, to: current)
        EditPublicWrite.write(result, previous: current, to: record)
        let fields = PublicSpotFields(record: record)
        XCTAssertEqual(fields.typeRaw, SpotType.skatepark.rawValue)
        XCTAssertFalse(fields.extraTypesRaw.contains(SpotType.railDown.rawValue))
    }

    // MARK: - Body

    private func points(_ suggestions: [EditSuggestion], creators: [UUID: String]? = nil, votes: [UUID: [ReviewVote]] = [:],
                        decisions: [UUID: ModerationDecision] = [:], allowed: Set<String> = [], now: Date? = nil) -> Int {
        EditPoints.accepted(suggestions, riderID: "_ema", spotCreators: creators ?? [spotID: owner], votes: votes,
                            decision: { decisions[$0] }, allowed: allowed, now: now ?? t0.addingTimeInterval(day))
    }

    func testModeratorApprovalCounts() {
        let s = suggestion { $0.name = "Letna handrail" }
        XCTAssertEqual(points([s], decisions: [s.id: ModerationDecision(action: .approve, date: t0)]), 1)
        XCTAssertEqual(points([s], decisions: [s.id: ModerationDecision(action: .reject, date: t0, reason: .spam)]), 0)
    }

    func testOwnerYesCountsOnlyFromRealSpotCreator() {
        let s = suggestion { $0.name = "Letna handrail" }
        let yes = ReviewVote(voterID: owner, choice: .yes, date: t0.addingTimeInterval(60))
        XCTAssertEqual(points([s], votes: [s.id: [yes]]), 1)
        // Navrh tvrdi, ze spot patri komplici, ktery hlasoval ano. Skutecny tvurce je nekdo jiny.
        let fake = suggestion({ $0.name = "Letna handrail" }, owner: "_friend")
        let friendYes = ReviewVote(voterID: "_friend", choice: .yes, date: t0.addingTimeInterval(60))
        XCTAssertEqual(points([fake], votes: [fake.id: [friendYes]]), 0)
        // Ne od autora = bez bodu.
        XCTAssertEqual(points([s], votes: [s.id: [ReviewVote(voterID: owner, choice: .no, date: t0.addingTimeInterval(60))]]), 0)
    }

    func testNoPointsForOwnSpotOpenOrOthers() {
        let s = suggestion { $0.name = "Letna handrail" }
        // Muj vlastni spot (tvurce verejneho spotu = ja), i se schvalenim.
        XCTAssertEqual(points([s], creators: [spotID: "_ema"], decisions: [s.id: ModerationDecision(action: .approve, date: t0)]), 0)
        // Nikdo nerozhodl (otevreny nebo zastaraly navrh).
        XCTAssertEqual(points([s]), 0)
        // Cizi navrh (jiny autor) se jezdci nepocita.
        let other = suggestion({ $0.note = "x" }, author: "_jan")
        XCTAssertEqual(points([other], decisions: [other.id: ModerationDecision(action: .approve, date: t0)]), 0)
    }

    func testRidersVoteCountsOnlyVerifiedAfterTheirTime() {
        let s = suggestion { $0.name = "Letna handrail" }
        let handoff = EditDecision.handoff(s)
        let vote = ReviewVote(voterID: "_high", choice: .yes, date: handoff.addingTimeInterval(3600))
        let after = handoff.addingTimeInterval(VoteRule.window + 3600)
        XCTAssertEqual(points([s], votes: [s.id: [vote]], allowed: ["_high"], now: after), 1)
        XCTAssertEqual(points([s], votes: [s.id: [vote]], allowed: [], now: after), 0)
        XCTAssertEqual(points([s], votes: [s.id: [vote]], allowed: ["_high"], now: handoff.addingTimeInterval(3600 * 2)), 0)
    }

    func testDeletedSpotStillCountsModeratorApproval() {
        let s = suggestion { $0.name = "Letna handrail" }
        let yes = ReviewVote(voterID: owner, choice: .yes, date: t0.addingTimeInterval(60))
        XCTAssertEqual(points([s], creators: [:], votes: [s.id: [yes]]), 0)
        XCTAssertEqual(points([s], creators: [:], decisions: [s.id: ModerationDecision(action: .approve, date: t0)]), 1)
    }

    func testDuplicatesCountOnceAndCapApplies() {
        let s = suggestion { $0.name = "Letna handrail" }
        XCTAssertEqual(points([s, s], decisions: [s.id: ModerationDecision(action: .approve, date: t0)]), 1)
        XCTAssertEqual(PublicActivity(acceptedEdits: 7).points, 14)
        XCTAssertEqual(PublicActivity(acceptedEdits: 80).points, PublicPoints.editCap)
    }

    func testRiderRecordsCarryAcceptedEdits() {
        var r = PublicRiderRecords()
        r.acceptedEdits = 3
        XCTAssertEqual(PublicActivity.make(r).acceptedEdits, 3)
        XCTAssertEqual(PublicActivity.make(r).points, 3 * PublicPoints.acceptedEdit)
    }

    // MARK: - Kontrola mych verejnych spotu

    func testLocationCheckedOnlyWhenEditsAreKnown() {
        XCTAssertTrue(EditBakeGuard.checksLocation(.ok))
        XCTAssertTrue(EditBakeGuard.checksLocation(.notReady))
        XCTAssertFalse(EditBakeGuard.checksLocation(.failed))
        XCTAssertFalse(EditBakeGuard.checksLocation(.unknown))
        XCTAssertEqual(EditBakeGuard.fetchState(for: CKError(.unknownItem)), .notReady)
        XCTAssertEqual(EditBakeGuard.fetchState(for: CKError(.networkFailure)), .failed)
    }

    func testRepairWithoutLocationKeepsModeratorsMove() {
        let server = PublishCheck.Server(geohash: Geohash.encode(latitude: 50.1003, longitude: 14.4), latitude: 50.1003, longitude: 14.4, photoIDs: ["p1"])
        let full = PublishCheck.repair(latitude: 50.1, longitude: 14.4, published: ["p1"], server: server, existingPhotos: ["p1"])
        XCTAssertTrue(full.isNeeded)
        let held = PublishCheck.repair(latitude: 50.1, longitude: 14.4, published: ["p1"], server: server, existingPhotos: ["p1"], checksLocation: false)
        XCTAssertFalse(held.isNeeded)
        // Chybejici zaznam nebo fotka se opravi i tak.
        XCTAssertTrue(PublishCheck.repair(latitude: 50.1, longitude: 14.4, published: ["p1"], server: nil, existingPhotos: ["p1"], checksLocation: false).record)
        XCTAssertEqual(PublishCheck.repair(latitude: 50.1, longitude: 14.4, published: ["p1"], server: server, existingPhotos: [], checksLocation: false).photos, ["p1"])
    }

    // MARK: - Upozorneni

    func testEditToReviewIsForModerators() {
        XCTAssertTrue(AlertKind.editToReview.isForModerators)
        XCTAssertFalse(AlertKind.available(isModerator: false, canVote: false).contains(.editToReview))
        XCTAssertTrue(AlertKind.available(isModerator: true).contains(.editToReview))
        XCTAssertEqual(AlertKind.available(isModerator: false, canVote: true).contains(.editToReview), EditDecision.ridersVote)
        let id = UUID()
        let alert = SpotrAlert.editToReview(editID: id, spotID: spotID, actor: "Ema", title: "Letna", date: t0)
        XCTAssertEqual(alert.id, "editreview.\(id.uuidString)")
        XCTAssertEqual(alert.kind, .editToReview)
        XCTAssertFalse(AlertText.title(alert).isEmpty)
        XCTAssertTrue(AlertText.detail(alert).contains("Letna"))
    }
}
