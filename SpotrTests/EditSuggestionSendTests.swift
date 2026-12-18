import CloudKit
import CoreLocation
import XCTest
@testable import Spotr

/// Navrhnout upravu, krok 2 (poslani): formular, moje otevrene navrhy, chyby CloudKitu, posun pinu do 150 m
/// a stav navrhu pro kroky 3 a 4.
final class EditSuggestionSendTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private let day: TimeInterval = 24 * 3600

    private func snapshot(type: SpotType = .railFlat, bestTime: String = "", tags: [String] = [BestTimeTag.evening.rawValue],
                          park: String = "") -> EditSnapshot {
        EditSnapshot(name: "Letna rail", typeRaw: type.rawValue, extraTypesRaw: [SpotType.stairs.rawValue], note: "Long rail",
                     bestTimeTags: tags, bestTime: bestTime, bustRaw: BustLevel.chill.rawValue,
                     parkInfoRaw: park, latitude: 50.1, longitude: 14.4, verified: true)
    }

    private func north(_ s: EditSnapshot, _ meters: Double) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: s.latitude + meters / 111_320, longitude: s.longitude)
    }

    // MARK: - Formular

    func testUntouchedFormSendsNothing() {
        let cases = [snapshot(), snapshot(bestTime: "after 7 pm, weekends", tags: []),
                     snapshot(type: .skatepark, park: ParkInfo(cover: .indoor, hours: "10-22").raw)]
        for base in cases {
            let draft = SuggestDraft(base)
            XCTAssertTrue(draft.changes(base: base, initial: draft, movedTo: nil).isEmpty, "\(base)")
        }
    }

    func testUnknownTypeFromNewerVersionIsNotChanged() {
        var base = snapshot()
        base.typeRaw = "future-type"
        base.extraTypesRaw = ["future-extra"]
        var draft = SuggestDraft(base)
        let initial = draft
        XCTAssertTrue(draft.changes(base: base, initial: initial, movedTo: nil).isEmpty)
        draft.note = "Waxed"
        let c = draft.changes(base: base, initial: initial, movedTo: nil)
        XCTAssertEqual(c.fields, [.note])
    }

    func testOnlyChangedFieldsAreSent() {
        let base = snapshot()
        var draft = SuggestDraft(base)
        let initial = draft
        draft.name = "Letna handrail"
        draft.bust = .instant
        let c = draft.changes(base: base, initial: initial, movedTo: nil)
        XCTAssertEqual(c.fields, [.name, .bust])
        XCTAssertEqual(c.name?.to, "Letna handrail")
        XCTAssertEqual(c.bust?.to, BustLevel.instant.rawValue)
    }

    func testChangedBackIsNoChange() {
        let base = snapshot()
        var draft = SuggestDraft(base)
        let initial = draft
        draft.name = "Other"
        draft.name = "Letna rail"
        XCTAssertTrue(draft.changes(base: base, initial: initial, movedTo: nil).isEmpty)
    }

    func testTypeChangeDropsExtrasFromOtherGroup() {
        let base = snapshot()
        var draft = SuggestDraft(base)
        let initial = draft
        draft.setType(.skatepark)
        XCTAssertTrue(draft.extraTypes.isEmpty)
        let c = draft.changes(base: base, initial: initial, movedTo: nil)
        XCTAssertEqual(c.type?.to, SpotType.skatepark.rawValue)
        XCTAssertEqual(c.extraTypes?.to, [])
    }

    func testOldBestTimeTextConvertedLikeEditor() {
        let base = snapshot(bestTime: "evenings", tags: [])
        var draft = SuggestDraft(base)
        let initial = draft
        XCTAssertEqual(draft.bestTimeTags, BestTime.convert("evenings").tags)
        draft.bestTimeTags = [.morning]
        let c = draft.changes(base: base, initial: initial, movedTo: nil)
        XCTAssertEqual(c.bestTimeTags?.to, [BestTimeTag.morning.rawValue])
        XCTAssertEqual(c.bestTimeTags?.fromText, "evenings")
    }

    func testPinMoveUpTo150Meters() {
        let base = snapshot()
        let draft = SuggestDraft(base)
        XCTAssertEqual(draft.changes(base: base, initial: draft, movedTo: north(base, 40)).fields, [.location])
        XCTAssertTrue(draft.changes(base: base, initial: draft, movedTo: north(base, 200)).isEmpty)
        XCTAssertTrue(PinMoveRule.isWithin(PinMoveRule.maxSuggestionMove, from: base.coordinate, to: north(base, 149)))
        XCTAssertFalse(PinMoveRule.isWithin(PinMoveRule.maxSuggestionMove, from: base.coordinate, to: north(base, 151)))
        XCTAssertTrue(PinMoveRule.isWithin(nil, from: base.coordinate, to: north(base, 5000)))
        XCTAssertTrue(PinMoveRule.canSuggestMove(isCommunity: true))
        XCTAssertFalse(PinMoveRule.canSuggestMove(isCommunity: false))
    }

    // MARK: - Kdo smi navrhnout

    func testOnlyForeignCommunitySpots() {
        XCTAssertTrue(EditSuggestRule.canSuggest(isCommunity: true, ownerID: "owner", me: "me"))
        XCTAssertTrue(EditSuggestRule.canSuggest(isCommunity: true, ownerID: "owner", me: ""))
        XCTAssertFalse(EditSuggestRule.canSuggest(isCommunity: true, ownerID: "me", me: "me"))
        XCTAssertFalse(EditSuggestRule.canSuggest(isCommunity: false, ownerID: "owner", me: "me"))
        XCTAssertFalse(EditSuggestRule.canSuggest(isCommunity: true, ownerID: "", me: "me"))
    }

    // MARK: - Moje otevrene navrhy

    private func mine(_ spot: UUID, at date: Date, changes: EditChanges? = nil) -> MyEditSuggestion {
        var c = EditChanges()
        c.name = EditChange(from: "Letna rail", to: "Letna handrail")
        return MyEditSuggestion(id: UUID(), spotID: spot, spotOwnerID: "owner", spotName: "Letna rail",
                                changes: (changes ?? c).json, createdAt: date)
    }

    func testNewSuggestionReplacesOldForSameSpot() {
        let spot = UUID(), other = UUID()
        var list: [MyEditSuggestion] = []
        let first = mine(spot, at: t0)
        list = MyEditList.adding(first, to: list)
        list = MyEditList.adding(mine(other, at: t0), to: list)
        let second = mine(spot, at: t0 + 60)
        list = MyEditList.adding(second, to: list)
        XCTAssertEqual(list.count, 2)
        XCTAssertEqual(MyEditList.open(for: spot, in: list)?.id, second.id)
        XCTAssertNil(MyEditList.open(for: UUID(), in: list))
    }

    func testListSurvivesUserDefaultsRoundTrip() {
        let list = [mine(UUID(), at: t0), mine(UUID(), at: t0 + 5)]
        XCTAssertEqual(MyEditList.decode(MyEditList.encode(list)), list)
        XCTAssertEqual(MyEditList.decode(Data("garbage".utf8)), [])
        XCTAssertEqual(MyEditList.decode(nil), [])
    }

    func testStaleWhenOwnerChangedEverything() {
        let base = snapshot()
        let s = mine(UUID(), at: t0)
        XCTAssertFalse(EditSuggestRule.isStale(s, current: base))
        var changed = base
        changed.name = "Letna kinked rail"
        XCTAssertTrue(EditSuggestRule.isStale(s, current: changed))
    }

    func testWaitingForModeratorsAfterSevenDays() {
        let s = mine(UUID(), at: t0)
        XCTAssertFalse(EditSuggestRule.isWithModerators(s, now: t0 + 6 * day))
        XCTAssertTrue(EditSuggestRule.isWithModerators(s, now: t0 + 7 * day))
    }

    // MARK: - Chyby

    func testMissingRecordTypeMeansTryLater() {
        XCTAssertEqual(EditSendFailure.classify(code: .unknownItem, message: "Did not find record type: EditSuggestion"), .notReady)
        XCTAssertEqual(EditSendFailure.classify(code: .invalidArguments, message: "Cannot create new type EditSuggestion in production schema"), .notReady)
        XCTAssertEqual(EditSendFailure.classify(code: .serverRejectedRequest, message: "Schema mismatch"), .notReady)
        XCTAssertEqual(EditSendFailure.classify(code: .invalidArguments, message: "Field too long"), .other)
        XCTAssertEqual(EditSendFailure.classify(code: .networkUnavailable, message: ""), .network)
        XCTAssertEqual(EditSendFailure.classify(code: .notAuthenticated, message: ""), .notSignedIn)
        XCTAssertEqual(EditSendFailure.classify(CKError(.unknownItem)), .notReady)
        XCTAssertEqual(EditSendFailure.classify(NSError(domain: "x", code: 1)), .other)
        for failure in [EditSendFailure.notSignedIn, .notReady, .network, .other] {
            XCTAssertFalse(failure.message.isEmpty)
        }
    }

    // MARK: - Stav navrhu (kroky 3 a 4)

    private func suggestion(author: String, owner: String = "owner", spot: UUID = UUID(), at date: Date) -> EditSuggestion {
        var c = EditChanges()
        c.name = EditChange(from: "Letna rail", to: "Letna handrail")
        return EditSuggestion(spotID: spot, spotOwnerID: owner, authorID: author, authorName: "Rider", changes: c, createdAt: date)
    }

    func testItemsAndVisibleSuggestions() {
        let spot = UUID()
        let waiting = suggestion(author: "a", spot: spot, at: t0)
        let accepted = suggestion(author: "b", spot: spot, at: t0)
        let old = suggestion(author: "c", at: t0 - 8 * day)
        let blocked = suggestion(author: "spammer", at: t0)
        let mineToOwn = suggestion(author: "owner", at: t0)
        let votes: [UUID: [ReviewVote]] = [accepted.id: [ReviewVote(voterID: "owner", choice: .yes, date: t0 + 60)]]
        let items = EditItem.make([waiting, accepted, old, blocked, mineToOwn], votes: votes, decision: { _ in nil }, allowed: [], now: t0 + 3600)
        XCTAssertEqual(items.first { $0.id == accepted.id }?.outcome, .accepted(by: .owner))
        XCTAssertEqual(items.first { $0.id == old.id }?.outcome, .inModeration(votes: .open(yes: 0, no: 0)))
        let shown = EditItem.visible(items, blocked: ["spammer"]).map(\.id)
        XCTAssertEqual(Set(shown), [waiting.id, old.id])
    }

    func testModeratorDecisionWins() {
        let s = suggestion(author: "a", at: t0)
        let decision = ModerationDecision(action: .reject, date: t0 + 60, reason: .duplicate)
        let items = EditItem.make([s], votes: [:], decision: { $0 == s.id ? decision : nil }, allowed: [], now: t0 + 120)
        XCTAssertEqual(items.first?.outcome, .rejected(by: .moderator, reason: .duplicate))
        XCTAssertTrue(EditItem.visible(items, blocked: []).isEmpty)
    }
}
