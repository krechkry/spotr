import CoreLocation
import XCTest
@testable import Spotr

/// Navrhnout upravu, krok 3 (autor spotu): co autorovi nabidnout, co zapect po rozhodnuti moderace,
/// pamet telefonu, upozorneni navrhovateli a radky nahledu.
final class EditOwnerTests: XCTestCase {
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

    private func item(_ s: EditSuggestion, _ outcome: EditDecision.Outcome) -> EditItem {
        EditItem(suggestion: s, votes: [], outcome: outcome)
    }

    private var waiting: EditDecision.Outcome { .waitingForOwner(until: t0.addingTimeInterval(7 * day)) }

    // MARK: - Nabidka autorovi

    func testOffersOpenSuggestionForMySpot() {
        let s = suggestion { $0.name = "Letna handrail" }
        let offered = EditOwnerRule.offered([item(s, waiting)], blocked: [], decided: []) { $0 == self.spotID ? self.snapshot() : nil }
        XCTAssertEqual(offered.map(\.id), [s.id])
    }

    func testSkipsStaleBlockedDecidedAndUnknownSpots() {
        let renamed = suggestion { $0.name = "Letna handrail" }
        let blocked = suggestion({ $0.note = "Waxed" }, author: "_troll")
        let decided = suggestion({ $0.bustRaw = BustLevel.instant.rawValue }, author: "_petr")
        let elsewhere = suggestion({ $0.name = "Other" }, author: "_jan", spot: UUID())
        var current = snapshot()
        current.name = "Letna kinked rail" // autor nazev mezitim zmenil sam: navrh na nazev je zastaraly
        let items = [renamed, blocked, decided, elsewhere].map { item($0, waiting) }
        let offered = EditOwnerRule.offered(items, blocked: ["_troll"], decided: [decided.id]) { $0 == self.spotID ? current : nil }
        XCTAssertTrue(offered.isEmpty)
    }

    func testPartlyStaleIsStillOffered() {
        let s = suggestion { $0.name = "Letna handrail"; $0.note = "Waxed" }
        var current = snapshot()
        current.name = "Letna kinked rail"
        let offered = EditOwnerRule.offered([item(s, waiting)], blocked: [], decided: []) { _ in current }
        XCTAssertEqual(offered.count, 1)
        let rows = EditReviewRows.make(s.changes, current: current)
        XCTAssertEqual(rows.filter(\.isSkipped).map(\.field), [.name])
    }

    func testDecidedAndModerationOutcomesAreNotOffered() {
        let accepted = suggestion { $0.name = "A" }
        let inModeration = suggestion({ $0.name = "B" }, author: "_petr")
        let items = [item(accepted, .accepted(by: .owner)), item(inModeration, .inModeration(votes: nil))]
        let offered = EditOwnerRule.offered(items, blocked: [], decided: []) { _ in self.snapshot() }
        // Autor muze rozhodnout i behem moderace (dokud hlasovani neskoncilo).
        XCTAssertEqual(offered.map(\.id), [inModeration.id])
    }

    // MARK: - Zapeceni

    func testBakesOnlyModerationApprovals() {
        let byModerator = suggestion({ $0.name = "A" }, created: t0)
        let byRiders = suggestion({ $0.note = "B" }, author: "_petr", created: t0.addingTimeInterval(-day))
        let byOwner = suggestion({ $0.name = "C" }, author: "_jan")
        let rejected = suggestion({ $0.name = "D" }, author: "_eva")
        let own = suggestion({ $0.name = "E" }, author: owner)
        let baked = suggestion({ $0.name = "F" }, author: "_ola")
        let items = [item(byModerator, .accepted(by: .moderator)), item(byRiders, .accepted(by: .riders)),
                     item(byOwner, .accepted(by: .owner)), item(rejected, .rejected(by: .moderator, reason: nil)),
                     item(own, .accepted(by: .moderator)), item(baked, .accepted(by: .moderator))]
        let result = EditOwnerRule.toBake(items, baked: [baked.id])
        // Od nejstarsiho.
        XCTAssertEqual(result.map(\.id), [byRiders.id, byModerator.id])
        XCTAssertEqual(EditOwnerRule.bakedBy(.accepted(by: .riders)), .riders)
        XCTAssertNil(EditOwnerRule.bakedBy(.accepted(by: .owner)))
    }

    func testBakingUsesApplyRuleAndKeepsOwnerChanges() {
        let s = suggestion { $0.name = "Letna handrail"; $0.note = "Waxed" }
        var current = snapshot()
        current.note = "Owner wrote this"
        let result = EditApplyRule.apply(s.changes, to: current)
        XCTAssertEqual(result.values.name, "Letna handrail")
        XCTAssertEqual(result.values.note, "Owner wrote this")
        XCTAssertEqual(result.skipped, [.note])
        // Po zapeceni je navrh zastaraly: podruhe se nic nezapise.
        XCTAssertTrue(EditApplyRule.isStale(s.changes, current: result.values))
    }

    // MARK: - Pamet

    func testMemoryRoundTripAndLimit() {
        var memory = EditOwnerMemory()
        let first = UUID()
        memory.decide(first)
        memory.decide(first)
        memory.bake(UUID())
        XCTAssertEqual(memory.decidedSet, [first])
        let decoded = EditOwnerMemory.decode(memory.encoded)
        XCTAssertEqual(decoded, memory)
        XCTAssertEqual(EditOwnerMemory.decode(Data("nonsense".utf8)), EditOwnerMemory())
        for _ in 0..<EditOwnerMemory.limit { memory.decide(UUID()) }
        XCTAssertEqual(memory.decidedSet.count, EditOwnerMemory.limit)
        XCTAssertFalse(memory.decidedSet.contains(first))
    }

    // MARK: - Upozorneni navrhovateli

    func testSuggesterAlerts() {
        let mine = MyEditSuggestion(id: UUID(), spotID: spotID, spotOwnerID: owner, spotName: "Letna", changes: "", createdAt: t0)
        let accepted = EditOwnerRule.alert(for: MyEditResult(mine: mine, outcome: .accepted(by: .owner)), date: t0)
        XCTAssertEqual(accepted?.kind, .editAccepted)
        XCTAssertNil(accepted?.byModerators)
        XCTAssertEqual(accepted?.editID, mine.id)
        XCTAssertEqual(accepted?.title, "Letna")
        let rejected = EditOwnerRule.alert(for: MyEditResult(mine: mine, outcome: .rejected(by: .moderator, reason: nil)), date: t0)
        XCTAssertEqual(rejected?.kind, .editRejected)
        XCTAssertEqual(rejected?.byModerators, true)
        XCTAssertEqual(accepted?.id, rejected?.id, "jedno upozorneni na navrh")
        XCTAssertNil(EditOwnerRule.alert(for: MyEditResult(mine: mine, outcome: nil)))
        XCTAssertNil(EditOwnerRule.alert(for: MyEditResult(mine: mine, outcome: .inModeration(votes: nil))))
    }

    func testNewAlertKindsCanBeTurnedOffAndOldFeedDecodes() throws {
        for kind in [AlertKind.editSuggested, .editApplied, .editAccepted, .editRejected] {
            XCTAssertTrue(AlertKind.available(isModerator: false).contains(kind))
            XCTAssertFalse(kind.isForModerators)
        }
        XCTAssertEqual(Set(PushTopic.editDecisions.kinds), [.editAccepted, .editRejected])
        XCTAssertEqual(PushTopic.edits.kinds, [.editSuggested])
        XCTAssertFalse(PushTopic.edits.isForModerators)
        // Ulozeny seznam ze starsiho buildu (bez `editID` a `byModerators`) jde nacist.
        let old = #"{"items":[{"id":"rating.x","kind":"rating","date":0,"actor":"Kuba","title":"Letna","stars":5,"isRead":false}]}"#
        let feed = try JSONDecoder().decode(AlertFeed.self, from: Data(old.utf8))
        XCTAssertEqual(feed.items.first?.editID, nil)
        let alert = SpotrAlert.editSuggested(editID: UUID(), spotID: spotID, actor: "Ema", title: "Letna", date: t0)
        let round = try JSONDecoder().decode(SpotrAlert.self, from: JSONEncoder().encode(alert))
        XCTAssertEqual(round, alert)
    }

    // MARK: - Radky nahledu

    func testReviewRows() {
        let s = suggestion {
            $0.name = "Letna handrail"
            $0.typeRaw = SpotType.railDown.rawValue
            $0.bestTimeTags = [BestTimeTag.weekend.rawValue]
            $0.longitude += 25 / 71_000
        }
        let rows = EditReviewRows.make(s.changes)
        XCTAssertEqual(rows.map(\.field), s.changes.fields)
        let type = rows.first { $0.field == .type }
        XCTAssertEqual(type?.oldType, .railFlat)
        XCTAssertEqual(type?.newType, .railDown)
        let location = rows.first { $0.field == .location }
        XCTAssertNotNil(location?.from)
        XCTAssertEqual(location?.meters ?? 0, 25, accuracy: 2)
        XCTAssertFalse(rows.contains(where: \.isSkipped))
        XCTAssertEqual(rows.first { $0.field == .name }?.old, "Letna rail")
        XCTAssertEqual(rows.first { $0.field == .name }?.new, "Letna handrail")
    }

    func testOldBestTimeTextShownAsOldValue() {
        let changes = EditChanges(bestTimeTags: BestTimeChange(from: [], fromText: "after 7 pm", to: [BestTimeTag.evening.rawValue]))
        let row = EditReviewRows.make(changes).first
        XCTAssertEqual(row?.old, "after 7 pm")
        XCTAssertEqual(row?.new, BestTimeTag.evening.name)
    }

    func testParkSummary() {
        XCTAssertEqual(EditReviewRows.park(ParkInfo(cover: .indoor, fee: .paid, hours: "10-22").raw),
                       [ParkCover.indoor.name, ParkFee.paid.name, "10-22"].joined(separator: ", "))
        XCTAssertFalse(EditReviewRows.park("").isEmpty)
    }
}
