import CloudKit
import CoreLocation
import XCTest
@testable import Spotr

/// Navrhnout upravu ciziho spotu (verze 1.2): tvar zmen, rozdil, pouziti, limity, rozhodnuti a body.
final class EditSuggestionTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private let day: TimeInterval = 24 * 3600

    private func snapshot() -> EditSnapshot {
        EditSnapshot(name: "Letna rail", typeRaw: SpotType.railFlat.rawValue, extraTypesRaw: [], note: "Long rail",
                     bestTimeTags: [BestTimeTag.evening.rawValue], bestTime: "", bustRaw: BustLevel.chill.rawValue,
                     parkInfoRaw: "", latitude: 50.1, longitude: 14.4, verified: true)
    }

    /// Bod posunuty o `meters` na sever.
    private func north(_ s: EditSnapshot, _ meters: Double) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: s.latitude + meters / 111_320, longitude: s.longitude)
    }

    private func suggestion(author: String = "rider", owner: String = "owner", spot: UUID = UUID(),
                            at date: Date? = nil, changes: EditChanges? = nil) -> EditSuggestion {
        var c = EditChanges()
        c.name = EditChange(from: "Letna rail", to: "Letna handrail")
        return EditSuggestion(spotID: spot, spotOwnerID: owner, authorID: author, authorName: "Rider",
                              changes: changes ?? c, createdAt: date ?? t0)
    }

    private func vote(_ voter: String, _ choice: VoteChoice, at date: Date, reason: ReportReason? = nil) -> ReviewVote {
        ReviewVote(voterID: voter, choice: choice, reason: reason, date: date)
    }

    // MARK: - JSON

    func testJSONShapeWithVersionAndLocationArray() throws {
        var c = EditChanges()
        c.name = EditChange(from: "Letna rail", to: "Letna handrail")
        c.location = EditChange(from: EditCoordinate(latitude: 50.1, longitude: 14.4),
                                to: EditCoordinate(latitude: 50.1001, longitude: 14.4002))
        let json = c.json
        XCTAssertTrue(json.contains("\"v\":1"), json)
        XCTAssertTrue(json.contains("\"location\":{\"from\":[50.1,14.4],\"to\":[50.1001,14.4002]}"), json)
        XCTAssertFalse(json.contains("note"), "jen menena pole")
        XCTAssertEqual(EditChanges.parse(json), c)
    }

    func testParseRejectsBrokenNewerAndEmpty() {
        XCTAssertNil(EditChanges.parse(nil))
        XCTAssertNil(EditChanges.parse("not json"))
        XCTAssertNil(EditChanges.parse("{\"v\":1}"), "nic nemeni")
        XCTAssertNil(EditChanges.parse("{\"v\":2,\"name\":{\"from\":\"a\",\"to\":\"b\"}}"), "novejsi tvar neznam")
        XCTAssertNotNil(EditChanges.parse("{\"v\":1,\"name\":{\"from\":\"a\",\"to\":\"b\"},\"futureField\":1}"))
    }

    func testSanitizeDropsInvalidValues() {
        var c = EditChanges()
        c.name = EditChange(from: "a", to: "   ")
        c.type = EditChange(from: "rail-flat", to: "rocket")
        c.bust = EditChange(from: "", to: "never")
        c.note = EditChange(from: "x", to: String(repeating: "n", count: 900))
        c.location = EditChange(from: EditCoordinate(latitude: 50.1, longitude: 14.4),
                                to: EditCoordinate(latitude: 50.11, longitude: 14.4)) // asi 1,1 km
        let clean = c.sanitized
        XCTAssertNil(clean.name)
        XCTAssertNil(clean.type)
        XCTAssertNil(clean.bust)
        XCTAssertNil(clean.location)
        XCTAssertEqual(clean.note?.to.count, TextKind.spotNote.limit)
        XCTAssertEqual(clean.fields, [.note])
    }

    func testSanitizeExtraTypesSameGroupOnly() {
        var c = EditChanges()
        c.extraTypes = EditChange(from: [], to: [SpotType.boxFlat.rawValue, SpotType.skatepark.rawValue, SpotType.railFlat.rawValue, "rocket"])
        c.type = EditChange(from: SpotType.boxFlat.rawValue, to: SpotType.railFlat.rawValue)
        XCTAssertEqual(c.sanitized.extraTypes?.to, [SpotType.boxFlat.rawValue], "bez hlavniho, parku a neznameho typu")
    }

    // MARK: - Rozdil

    func testDiffOnlyChangedFields() {
        let old = snapshot()
        XCTAssertTrue(EditDiff.changes(from: old, to: old).isEmpty, "nic nezmeneno = Poslat sede")
        var new = old
        new.name = "  Letna handrail "
        new.note = "Long rail "
        new.bestTimeTags = [BestTimeTag.evening.rawValue]
        let c = EditDiff.changes(from: old, to: new)
        XCTAssertEqual(c.fields, [.name])
        XCTAssertEqual(c.name, EditChange(from: "Letna rail", to: "Letna handrail"))
    }

    func testDiffIgnoresTinyAndHugeMoves() {
        let old = snapshot()
        var new = old
        let tiny = north(old, 0.2)
        new.latitude = tiny.latitude
        XCTAssertNil(EditDiff.changes(from: old, to: new).location, "chveni mapy")
        let ok = north(old, 40)
        new.latitude = ok.latitude
        XCTAssertNotNil(EditDiff.changes(from: old, to: new).location)
        let far = north(old, 200)
        new.latitude = far.latitude
        XCTAssertNil(EditDiff.changes(from: old, to: new).location, "nad 150 m je jine misto")
    }

    func testDiffOldBestTimeTextConvertsLikeEditor() {
        var old = snapshot()
        old.bestTimeTags = []
        old.bestTime = "evening"
        var same = old
        same.bestTimeTags = BestTime.convert(old.bestTime).tags.map(\.rawValue)
        XCTAssertNil(EditDiff.changes(from: old, to: same).bestTimeTags, "formular ukazal prevedene bublinky, jezdec nic nemenil")
        var removed = old
        removed.bestTimeTags = []
        let c = EditDiff.changes(from: old, to: removed)
        XCTAssertEqual(c.bestTimeTags, BestTimeChange(from: [], fromText: "evening", to: []))
        XCTAssertNotNil(EditChanges.parse(c.json)?.bestTimeTags, "smazani stare doby prezije cteni")
    }

    // MARK: - Pouziti

    func testApplyOnlyWhereCurrentEqualsFrom() {
        let old = snapshot()
        var new = old
        new.name = "Letna handrail"
        new.note = "Long round rail"
        let c = EditDiff.changes(from: old, to: new)
        var current = old
        current.note = "Owner changed it"
        let r = EditApplyRule.apply(c, to: current)
        XCTAssertEqual(r.applied, [.name])
        XCTAssertEqual(r.skipped, [.note])
        XCTAssertEqual(r.values.name, "Letna handrail")
        XCTAssertEqual(r.values.note, "Owner changed it", "autorova hodnota vyhrava")
        XCTAssertFalse(r.isStale)
    }

    func testStaleWhenNothingApplies() {
        let old = snapshot()
        var new = old
        new.name = "Letna handrail"
        let c = EditDiff.changes(from: old, to: new)
        var current = old
        current.name = "Something else"
        XCTAssertTrue(EditApplyRule.isStale(c, current: current))
        XCTAssertFalse(EditApplyRule.isStale(c, current: old))
    }

    func testMoveOver100mDropsVerified() {
        let old = snapshot()
        for (meters, keeps) in [(60.0, true), (130.0, false)] {
            var new = old
            new.latitude = north(old, meters).latitude
            let r = EditApplyRule.apply(EditDiff.changes(from: old, to: new), to: old)
            XCTAssertEqual(r.applied, [.location])
            XCTAssertEqual(r.values.verified, keeps, "\(meters) m")
            XCTAssertEqual(r.values.latitude, new.latitude, accuracy: 1e-7)
        }
    }

    func testLocationMatchesWithinOneMeter() {
        let old = snapshot()
        var new = old
        new.latitude = north(old, 50).latitude
        let c = EditDiff.changes(from: old, to: new)
        var current = old
        current.latitude += 0.3 / 111_320 // zaokrouhleni v iCloudu
        XCTAssertEqual(EditApplyRule.apply(c, to: current).applied, [.location])
        current.latitude = north(old, 20).latitude // autor pin mezitim posunul
        XCTAssertTrue(EditApplyRule.apply(c, to: current).isStale)
    }

    func testTypeChangeDropsExtrasFromOtherGroup() {
        var old = snapshot()
        old.extraTypesRaw = [SpotType.boxFlat.rawValue]
        var new = old
        new.typeRaw = SpotType.skatepark.rawValue
        new.extraTypesRaw = [SpotType.boxFlat.rawValue]
        let c = EditDiff.changes(from: old, to: new)
        XCTAssertEqual(c.extraTypes?.to, [], "box k parku nejde")
        let r = EditApplyRule.apply(c, to: old)
        XCTAssertEqual(r.values.typeRaw, SpotType.skatepark.rawValue)
        XCTAssertEqual(r.values.extraTypesRaw, [])
    }

    func testLegacyBikeparkCountsAsSkatepark() {
        var current = snapshot()
        current.typeRaw = SpotType.legacyBikepark
        var c = EditChanges()
        c.type = EditChange(from: SpotType.skatepark.rawValue, to: SpotType.pumptrackDirt.rawValue)
        XCTAssertEqual(EditApplyRule.apply(c, to: current).applied, [.type])
    }

    func testApplyOldBestTimeKeepsRest() {
        var old = snapshot()
        old.bestTimeTags = []
        old.bestTime = "evening, bring a broom"
        let converted = BestTime.convert(old.bestTime)
        var new = old
        new.bestTimeTags = [BestTimeTag.morning.rawValue]
        let r = EditApplyRule.apply(EditDiff.changes(from: old, to: new), to: old)
        XCTAssertEqual(r.values.bestTimeTags, [BestTimeTag.morning.rawValue])
        XCTAssertEqual(r.values.bestTime, converted.rest)
    }

    func testParkInfoChange() {
        let old = snapshot()
        var new = old
        new.parkInfoRaw = ParkInfo(hours: " 9-21 ").raw
        let c = EditDiff.changes(from: old, to: new)
        XCTAssertEqual(ParkInfo(raw: c.parkInfo?.to ?? "").hours, "9-21")
        XCTAssertEqual(ParkInfo(raw: EditApplyRule.apply(c, to: old).values.parkInfoRaw).hours, "9-21")
    }

    func testSnapshotWritesToPublicFields() {
        var fields = PublicSpotFields()
        fields.name = "Letna rail"
        var s = EditSnapshot(fields: fields)
        s.name = "Letna handrail"
        s.bestTimeTags = []
        s.parkInfoRaw = ""
        s.verified = false
        s.write(to: &fields)
        XCTAssertEqual(fields.name, "Letna handrail")
        XCTAssertNil(fields.bestTimeTags, "prazdne zustane nil, otisk se nemeni")
        XCTAssertNil(fields.parkInfo)
        XCTAssertNil(fields.verified)
    }

    // MARK: - Jmena zaznamu a zaznam

    func testRecordNames() {
        let id = UUID()
        XCTAssertEqual(PublicRecord.editName(id), "edit.\(id.uuidString)")
        XCTAssertEqual(PublicRecord.editID(fromName: "edit.\(id.uuidString)"), id)
        XCTAssertNil(PublicRecord.editID(fromName: "spot.\(id.uuidString)"))
        let vote = EditVote.recordName(suggestionID: id, voterID: "_abc")
        XCTAssertEqual(vote, "editvote.\(id.uuidString)._abc")
        XCTAssertEqual(EditVote.parse(recordName: vote)?.suggestionID, id)
        XCTAssertEqual(EditVote.parse(recordName: vote)?.voterID, "_abc")
        XCTAssertNil(EditVote.parse(recordName: "vote.\(id.uuidString)._abc"))
    }

    /// Starsi verze appky (1.1, 1.2 bez navrhu) hlasy `editvote.` nesmi brat jako hlas o spotu ani o fotce.
    func testOldVoteParsersIgnoreEditVotes() {
        let id = UUID()
        let name = EditVote.recordName(suggestionID: id, voterID: "_abc")
        XCTAssertNil(ReviewVote.parse(recordName: name))
        XCTAssertNil(PhotoVote.parse(recordName: name, spotID: UUID().uuidString))
    }

    func testRecordRoundTripAndCreatorCheck() {
        var c = EditChanges()
        c.name = EditChange(from: "a", to: "b")
        let s = EditSuggestion(spotID: UUID(), spotOwnerID: "owner", authorID: "rider", authorName: "Rider",
                               changes: c, comment: String(repeating: "x", count: 400), createdAt: t0, geohash: "u2fk")
        let record = CKRecord(recordType: PublicRecord.edit, recordID: CKRecord.ID(recordName: s.recordName))
        s.write(to: record)
        let read = EditSuggestion(record: record, creatorID: nil)
        XCTAssertEqual(read?.id, s.id)
        XCTAssertEqual(read?.spotID, s.spotID)
        XCTAssertEqual(read?.changes, c)
        XCTAssertEqual(read?.comment.count, TextKind.editComment.limit)
        XCTAssertEqual(read?.geohash, "u2fk")
        XCTAssertNotNil(EditSuggestion(record: record, creatorID: "rider"))
        XCTAssertNil(EditSuggestion(record: record, creatorID: "someoneElse"), "navrhovatel musi byt tvurce zaznamu")
    }

    func testEditCommentLimit() {
        XCTAssertEqual(TextKind.editComment.limit, 300)
        XCTAssertTrue(TextKind.editComment.showsCounter)
    }

    // MARK: - Limity

    func testLatestOpenPerRiderAndSpot() {
        let spot = UUID()
        let old = suggestion(spot: spot, at: t0)
        let new = suggestion(spot: spot, at: t0 + 60)
        let other = suggestion(spot: UUID(), at: t0 + 30)
        let visible = EditLimits.visible([old, new, other], isOpen: { _ in true }, rejectedByOwner: { _ in false }, blocked: [])
        XCTAssertEqual(visible.map(\.id), [other.id, new.id])
        XCTAssertEqual(EditLimits.replaced([old, new, other], isOpen: { _ in true }), [old.id])
    }

    func testTenPerDay() {
        let list = (0..<12).map { suggestion(at: t0 + Double($0) * 60) }
        let visible = EditLimits.visible(list, isOpen: { _ in true }, rejectedByOwner: { _ in false }, blocked: [])
        XCTAssertEqual(visible.count, 10)
        XCTAssertEqual(EditLimits.overDailyLimit(list), Set(list.suffix(2).map(\.id)))
        let tomorrow = suggestion(at: t0 + day + 12 * 60)
        XCTAssertFalse(EditLimits.overDailyLimit(list + [tomorrow]).contains(tomorrow.id), "za 24 h zase jde")
    }

    func testThreeRejectionsMuteRiderForThatOwner() {
        let rejected = (0..<3).map { suggestion(at: t0 + Double($0) * day * 2) }
        let next = suggestion(at: t0 + 10 * day)
        let elsewhere = suggestion(owner: "otherOwner", at: t0 + 10 * day)
        let ids = Set(rejected.map(\.id))
        let visible = EditLimits.visible(rejected + [next, elsewhere], isOpen: { !ids.contains($0.id) },
                                         rejectedByOwner: { ids.contains($0.id) }, blocked: [])
        XCTAssertEqual(visible.map(\.id), [elsewhere.id])
        let two = EditLimits.visible(Array(rejected.prefix(2)) + [next], isOpen: { !ids.contains($0.id) },
                                     rejectedByOwner: { ids.contains($0.id) }, blocked: [])
        XCTAssertEqual(two.map(\.id), [next.id])
    }

    func testBlockedAndOwnSpotHidden() {
        let blocked = suggestion(author: "spammer")
        let own = suggestion(author: "owner", owner: "owner")
        let visible = EditLimits.visible([blocked, own], isOpen: { _ in true }, rejectedByOwner: { _ in false }, blocked: ["spammer"])
        XCTAssertTrue(visible.isEmpty)
    }

    // MARK: - Rozhodnuti

    func testOwnerHasSevenDays() {
        let s = suggestion()
        XCTAssertEqual(EditDecision.outcome(s, decision: nil, votes: [], allowed: [], now: t0 + day),
                       .waitingForOwner(until: t0 + 7 * day))
        XCTAssertEqual(EditDecision.outcome(s, decision: nil, votes: [vote("owner", .yes, at: t0 + day)], allowed: [], now: t0 + day),
                       .accepted(by: .owner))
        let no = EditDecision.outcome(s, decision: nil, votes: [vote("owner", .no, at: t0 + day, reason: .spam)], allowed: [], now: t0 + day)
        XCTAssertEqual(no, .rejected(by: .owner, reason: .spam))
        XCTAssertTrue(no.isRejectedByOwner)
        XCTAssertFalse(no.isOpen)
    }

    func testVoteFromNonOwnerDuringOwnerWindowDoesNothing() {
        let s = suggestion()
        XCTAssertEqual(EditDecision.outcome(s, decision: nil, votes: [vote("mod", .yes, at: t0 + day)], allowed: ["mod"], now: t0 + 2 * day),
                       .waitingForOwner(until: t0 + 7 * day))
    }

    func testModeratorDecidesAnytime() {
        let s = suggestion()
        let approve = ModerationDecision(action: .approve, date: t0 + 60)
        XCTAssertEqual(EditDecision.outcome(s, decision: approve, votes: [vote("owner", .no, at: t0 + 30)], allowed: [], now: t0 + 120),
                       .accepted(by: .moderator))
        let reject = ModerationDecision(action: .reject, date: t0 + 60, reason: .wrongLocation)
        XCTAssertEqual(EditDecision.outcome(s, decision: reject, votes: [], allowed: [], now: t0 + 120),
                       .rejected(by: .moderator, reason: .wrongLocation))
    }

    func testRidersVoteAfterSevenDays() {
        let s = suggestion()
        let handoff = t0 + 7 * day
        let votes = [vote("lvl21", .yes, at: handoff + 3600), vote("rider", .no, at: handoff + 3600), vote("lowLevel", .no, at: handoff + 3600)]
        let allowed: Set<String> = ["lvl21", "rider", "lowLevel2"]
        let open = EditDecision.outcome(s, decision: nil, votes: votes, allowed: allowed, now: handoff + 3600)
        XCTAssertEqual(open, .inModeration(votes: .open(yes: 1, no: 0)), "navrhovatel ani nizky level se nepocita")
        XCTAssertTrue(EditDecision.needsModerator(open))
        XCTAssertEqual(EditDecision.outcome(s, decision: nil, votes: votes, allowed: allowed, now: handoff + 49 * 3600),
                       .accepted(by: .riders))
        XCTAssertEqual(EditDecision.outcome(s, decision: nil, votes: [], allowed: allowed, now: handoff + 49 * 3600),
                       .inModeration(votes: .nobody(round: 1)))
    }

    func testVoteBeforeHandoffDoesNotCount() {
        let s = suggestion()
        let early = [vote("lvl21", .yes, at: t0 + day)]
        XCTAssertEqual(EditDecision.outcome(s, decision: nil, votes: early, allowed: ["lvl21"], now: t0 + 10 * day),
                       .inModeration(votes: .nobody(round: 1)))
    }

    func testOwnerStillDecidesInModerationUntilRidersFinish() {
        let s = suggestion()
        let handoff = t0 + 7 * day
        let ownerLate = vote("owner", .no, at: handoff + 3600)
        XCTAssertEqual(EditDecision.outcome(s, decision: nil, votes: [ownerLate], allowed: [], now: handoff + 2 * 3600),
                       .rejected(by: .owner, reason: nil))
        // Hlasovani skoncilo schvalenim, autor pak odmitl: plati hlasovani.
        let votes = [vote("lvl21", .yes, at: handoff + 3600), vote("owner", .no, at: handoff + 50 * 3600)]
        XCTAssertEqual(EditDecision.outcome(s, decision: nil, votes: votes, allowed: ["lvl21"], now: handoff + 51 * 3600),
                       .accepted(by: .riders))
    }

    func testNeedsVote() {
        let s = suggestion()
        let handoff = t0 + 7 * day
        let outcome = EditDecision.outcome(s, decision: nil, votes: [], allowed: [], now: handoff + 60)
        XCTAssertTrue(EditDecision.needsVote(from: "lvl21", suggestion: s, votes: [], outcome: outcome))
        XCTAssertFalse(EditDecision.needsVote(from: "rider", suggestion: s, votes: [], outcome: outcome), "navrhovatel")
        XCTAssertFalse(EditDecision.needsVote(from: "owner", suggestion: s, votes: [], outcome: outcome), "autor spotu")
        XCTAssertFalse(EditDecision.needsVote(from: "lvl21", suggestion: s, votes: [vote("lvl21", .yes, at: handoff + 30)], outcome: outcome))
        let waiting = EditDecision.outcome(s, decision: nil, votes: [], allowed: [], now: t0 + 60)
        XCTAssertFalse(EditDecision.needsVote(from: "lvl21", suggestion: s, votes: [], outcome: waiting), "jeste rozhoduje autor")
    }

    func testRidersVoteIsTheConfirmedVariant() {
        XCTAssertTrue(EditDecision.ridersVote, "Krystof 2026-12-18: po 7 dnech rozhoduji jezdci s LVL 21+")
    }

    // MARK: - Body

    func testAcceptedEditPointsWithCap() {
        XCTAssertEqual(PublicActivity(acceptedEdits: 1).points, PublicPoints.acceptedEdit)
        XCTAssertEqual(PublicActivity(acceptedEdits: 1).points, 2)
        XCTAssertEqual(PublicActivity(acceptedEdits: 500).points, PublicPoints.editCap)
        var r = PublicRiderRecords()
        r.acceptedEdits = 3
        XCTAssertEqual(PublicActivity.make(r).acceptedEdits, 3)
        XCTAssertTrue(PublicPoints.rules.contains { $0.id == "edit" && $0.points == 2 })
    }

    /// Ulozeny JSON ze starsi verze appky (bez `acceptedEdits`) jde nacist.
    func testOldStoredActivityDecodes() throws {
        let old = #"{"spots":3,"parks":1,"completeSpots":2,"verifiedSpots":1,"topSpots":0,"guestPhotos":2,"knowledge":4,"ratings":5,"statusSpots":6}"#
        let a = try JSONDecoder().decode(PublicActivity.self, from: Data(old.utf8))
        XCTAssertEqual(a.spots, 3)
        XCTAssertEqual(a.statusSpots, 6)
        XCTAssertEqual(a.acceptedEdits, 0)
        let roundTrip = try JSONDecoder().decode(PublicActivity.self, from: JSONEncoder().encode(PublicActivity(spots: 1, acceptedEdits: 7)))
        XCTAssertEqual(roundTrip, PublicActivity(spots: 1, acceptedEdits: 7))
    }
}
