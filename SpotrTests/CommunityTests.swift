import XCTest
import CloudKit
@testable import Spotr

/// Faze 3 Komunita: dlazdice mapy, verejny spot, stav, nahlaseni, body a odznaky, fotky ke schvaleni.
final class CommunityTests: XCTestCase {
    // MARK: Dlazdice

    func testGeohashKnownValue() {
        // Znamy priklad z popisu geohashe.
        XCTAssertEqual(Geohash.encode(latitude: 57.64911, longitude: 10.40744, precision: 11), "u4pruydqqvj")
        // Praha (Staromestske namesti) lezi v dlazdici u2fk.
        XCTAssertEqual(Geohash.encode(latitude: 50.0875, longitude: 14.4213), "u2fk")
    }

    func testTilesCoverCityRegion() throws {
        // Vyrez pres Prahu: par dlazdic a mezi nimi ta se stredem.
        let tiles = try XCTUnwrap(Geohash.tiles(minLat: 50.0, maxLat: 50.15, minLon: 14.3, maxLon: 14.55))
        XCTAssertTrue(tiles.contains("u2fk"))
        XCTAssertTrue(tiles.count <= Geohash.maxTiles)
        XCTAssertEqual(Set(tiles).count, tiles.count)
        // Kazdy roh vyrezu je v nektere dlazdici.
        for (lat, lon) in [(50.0, 14.3), (50.0, 14.55), (50.15, 14.3), (50.15, 14.55)] {
            XCTAssertTrue(tiles.contains(Geohash.encode(latitude: lat, longitude: lon)))
        }
    }

    func testTilesRefuseWholeCountry() {
        // Cela Ceska republika je moc velka: komunitni spoty se stahuji az po priblizeni.
        XCTAssertNil(Geohash.tiles(minLat: 48.5, maxLat: 51.1, minLon: 12.1, maxLon: 18.9))
    }

    // MARK: Verejny spot

    func testPublicSpotRoundTripAndPrivacy() {
        let spot = Spot(name: "Letna rail", type: .railDown, note: "Long rail", latitude: 50.0985, longitude: 14.423)
        spot.photoIDs = ["a", "b", "c"]
        spot.publishedPhotoIDs = ["c", "a"]
        spot.importSource = "Google My Maps: Cizi mapa"
        spot.importSourceURL = "https://example.com/map"
        spot.publishedAt = Date(timeIntervalSince1970: 1_000_000)

        let fields = PublicSpotFields.make(from: spot, authorID: "user1", authorName: "Kry")
        // Jen zverejnene fotky, v poradi spotu.
        XCTAssertEqual(fields.photoIDs, ["a", "c"])
        XCTAssertEqual(fields.authorName, "Kry")

        let record = CKRecord(recordType: PublicRecord.spot, recordID: CKRecord.ID(recordName: PublicRecord.spotName(spot.id)))
        fields.write(to: record)
        // Zdroj importu a odkaz na cizi mapu do verejne databaze nikdy.
        XCTAssertNil(record["importSource"])
        XCTAssertNil(record["importSourceURL"])
        XCTAssertEqual(record["geohash"] as? String, "u2fm")
        let back = PublicSpotFields(record: record)
        XCTAssertEqual(back, fields)
        XCTAssertEqual(back.fingerprint, fields.fingerprint)
        XCTAssertEqual(PublicRecord.spotID(fromName: record.recordID.recordName), spot.id)

        // Anonymne: bez id a prezdivky.
        spot.publishedAnonymously = true
        let anonymous = PublicSpotFields.make(from: spot, authorID: "user1", authorName: "Kry")
        XCTAssertTrue(anonymous.isAnonymous)
        XCTAssertEqual(anonymous.authorName, "")
        XCTAssertNotEqual(anonymous.fingerprint, fields.fingerprint)
    }

    func testPrivateSyncFingerprintUnchangedWithoutCommunityData() {
        // Spot bez stavu a zverejneni ma stejny otisk jako pred fazi 3 (spoty se po aktualizaci znovu nenahravaji).
        let spot = Spot(name: "Bank", type: .bank, latitude: 50, longitude: 14)
        let before = spot.syncFields(isPrivate: true)
        XCTAssertNil(before.status)
        XCTAssertNil(before.publishedAt)
        let json = String(data: try! JSONEncoder().encode(before), encoding: .utf8)!
        XCTAssertFalse(json.contains("status"))
        XCTAssertFalse(json.contains("published"))

        spot.status = .skatestopped
        spot.statusAt = Date()
        XCTAssertNotEqual(spot.syncFields(isPrivate: true).fingerprint, before.fingerprint)

        // Stav a zverejneni se prenesou na druhe zarizeni.
        spot.publishedAt = Date(timeIntervalSince1970: 5)
        spot.publishedPhotoIDs = ["p"]
        let record = CKRecord(recordType: "Spot")
        spot.syncFields(isPrivate: true).write(to: record, isPrivate: true)
        let other = Spot(name: "", type: .other, latitude: 0, longitude: 0)
        other.apply(SpotFields(record: record), keepImportURL: false)
        XCTAssertEqual(other.status, .skatestopped)
        XCTAssertEqual(other.publishedAt, Date(timeIntervalSince1970: 5))
        XCTAssertEqual(other.publishedPhotoIDs, ["p"])
    }

    // MARK: Stav

    func testLatestStatusWins() {
        let old = StatusUpdate(spotID: "s", status: .standing, date: Date(timeIntervalSince1970: 10), authorName: "A")
        let new = StatusUpdate(spotID: "s", status: .demolished, date: Date(timeIntervalSince1970: 20), authorName: "B")
        let other = StatusUpdate(spotID: "t", status: .skatestopped, date: Date(timeIntervalSince1970: 5), authorName: "C")
        let latest = StatusUpdate.latest([new, old, other])
        XCTAssertEqual(latest["s"], new)
        XCTAssertEqual(latest["t"], other)
        XCTAssertTrue(SpotStatus.demolished.isGone)
        XCTAssertFalse(SpotStatus.standing.isGone)
    }

    // MARK: Nove a Top

    func testHighlights() {
        let now = Date()
        XCTAssertTrue(Highlight.isNew(publishedAt: now.addingTimeInterval(-3 * 86_400), now: now))
        XCTAssertFalse(Highlight.isNew(publishedAt: now.addingTimeInterval(-20 * 86_400), now: now))
        XCTAssertFalse(Highlight.isNew(publishedAt: nil, now: now))
        XCTAssertTrue(Highlight.isTop(RatingSummary.make([5, 5, 4])))
        XCTAssertFalse(Highlight.isTop(RatingSummary.make([5, 5])))       // malo hodnoceni
        XCTAssertFalse(Highlight.isTop(RatingSummary.make([5, 4, 4])))    // prumer 4,3
    }

    func testFilterCommunityOptions() {
        var filter = SpotFilter()
        filter.onlyNew = true
        XCTAssertTrue(filter.matches(types: [.gap], isSample: false, source: SpotSource.communityKey, isMine: false, isNew: true))
        XCTAssertFalse(filter.matches(types: [.gap], isSample: false, source: SpotSource.communityKey, isMine: false, isNew: false))
        filter = SpotFilter()
        filter.onlyTop = true
        XCTAssertTrue(filter.matches(types: [.gap], isSample: false, source: "", isTop: true))
        XCTAssertFalse(filter.matches(types: [.gap], isSample: false, source: ""))
        filter = SpotFilter()
        filter.onlyMine = true
        XCTAssertFalse(filter.matches(types: [.gap], isSample: false, source: SpotSource.communityKey, isMine: false))
        XCTAssertTrue(filter.matches(types: [.gap], isSample: false, source: "", isMine: true))
        XCTAssertEqual(filter.activeCount, 1)

        // Komunitni spot ma vlastni zdroj ve filtru.
        let spot = Spot(name: "X", type: .gap, latitude: 0, longitude: 0)
        spot.isCommunity = true
        XCTAssertEqual(SpotSource.key(for: spot), SpotSource.communityKey)
        XCTAssertFalse(filter.matches(spot))
    }

    // MARK: Nahlaseni a moderace

    func testModerationRule() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        func reports(_ names: [String], at date: Date = t0) -> [String: Date] {
            Dictionary(uniqueKeysWithValues: names.map { ($0, date) })
        }
        XCTAssertFalse(Moderation.isHidden(reports: reports(["a", "b"]), decision: nil))
        XCTAssertTrue(Moderation.isHidden(reports: reports(["a", "b", "c"]), decision: nil))
        // Odstranit (i starsi Skryt) = skryto natrvalo pro vsechny.
        XCTAssertTrue(Moderation.isHidden(reports: [:], decision: ModerationDecision(action: .remove, date: t0)))
        XCTAssertTrue(Moderation.isHidden(reports: [:], decision: ModerationDecision(action: .hide, date: t0)))
        // Autor spotu odstranil cizi zapis: skryte hned.
        XCTAssertTrue(Moderation.isHidden(reports: [:], decision: nil, removedByOwner: true))
        // Jeden clovek nahlasi vickrat = jedno nahlaseni (jmeno zaznamu obsahuje nahlasovatele).
        XCTAssertEqual(PublicRecord.reportName(kind: "spot", targetID: "t", reporterID: "a"),
                       PublicRecord.reportName(kind: "spot", targetID: "t", reporterID: "a"))
    }

    func testKeepResetsReports() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        let keep = ModerationDecision(action: .restore, date: t0.addingTimeInterval(60))
        var reports: [String: Date] = ["a": t0, "b": t0, "c": t0, "d": t0]
        // Nechat: stara nahlaseni se nepocitaji, obsah vidi vsichni.
        XCTAssertFalse(Moderation.isHidden(reports: reports, decision: keep))
        XCTAssertFalse(Moderation.needsDecision(reports: reports, decision: keep))
        XCTAssertTrue(Moderation.openReporters(reports, decision: keep).isEmpty)
        // Dalsi 3 nahlaseni po rozhodnuti: zase skryto a zase k moderaci.
        let later = t0.addingTimeInterval(3600)
        reports["a"] = later
        reports["e"] = later
        XCTAssertFalse(Moderation.isHidden(reports: reports, decision: keep))
        reports["f"] = later
        XCTAssertTrue(Moderation.isHidden(reports: reports, decision: keep))
        XCTAssertTrue(Moderation.needsDecision(reports: reports, decision: keep))
    }

    func testQueueOnlyFromThirdReport() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        // Push moderatorum az od 3 nahlaseni, ne pri kazdem.
        XCTAssertFalse(Moderation.needsDecision(reports: ["a": t0], decision: nil))
        XCTAssertFalse(Moderation.needsDecision(reports: ["a": t0, "b": t0], decision: nil))
        XCTAssertTrue(Moderation.needsDecision(reports: ["a": t0, "b": t0, "c": t0], decision: nil))
        // Uz odstraneny obsah moderatora neceka.
        XCTAssertFalse(Moderation.needsDecision(reports: ["a": t0, "b": t0, "c": t0], decision: ModerationDecision(action: .remove, date: t0)))
        // Jedno kolo = jedno jmeno zaznamu (vic lidi najednou = jeden push), po Nechat nove kolo.
        XCTAssertEqual(Moderation.queueName(targetID: "x", decision: nil), Moderation.queueName(targetID: "x", decision: nil))
        let keep = ModerationDecision(action: .restore, date: t0)
        XCTAssertNotEqual(Moderation.queueName(targetID: "x", decision: nil), Moderation.queueName(targetID: "x", decision: keep))
    }

    func testReportReasons() {
        // Duvod je povinny, Jine potrebuje text, interni duvod autora spotu se nenabizi.
        XCTAssertTrue(ReportReason.choices.contains(.notASpot))
        XCTAssertTrue(ReportReason.choices.contains(.wrongLocation))
        XCTAssertTrue(ReportReason.choices.contains(.duplicate))
        XCTAssertEqual(ReportReason.choices.last, .other)
        XCTAssertFalse(ReportReason.choices.contains(.removedBySpotOwner))
        XCTAssertTrue(ReportReason.other.needsNote)
        XCTAssertFalse(ReportReason.spam.needsNote)
    }

    func testReportGroupCounts() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        var group = ReportGroup(targetID: "s", kind: "spot", spotID: "s", targetUserID: "u", reports: [
            .init(reporterID: "a", reason: .notASpot, note: "", date: t0),
            .init(reporterID: "b", reason: .notASpot, note: "", date: t0),
            .init(reporterID: "c", reason: .other, note: "parking garage", date: t0),
        ])
        XCTAssertTrue(group.needsDecision)
        XCTAssertEqual(group.reasonCounts.first?.0, .notASpot)
        XCTAssertEqual(group.reasonCounts.first?.1, 2)
        XCTAssertEqual(group.notes, ["parking garage"])
        group.decision = ModerationDecision(action: .remove, date: t0)
        XCTAssertTrue(group.isRemoved)
        XCTAssertFalse(group.needsDecision)
    }

    // MARK: Street knowledge verejne

    func testPublicKnowledgeFields() {
        let base = KnowledgeFields(spotID: UUID().uuidString, kind: "abd", sport: "bmx", title: "Double peg", rider: "Tomas", when: "2021",
                                   url: "", seconds: 0, authorID: "me", authorName: "Kuba", createdAt: Date(timeIntervalSince1970: 100))
        // S prezdivkou: autor = moje id. Cizi spot: upozorneni jde autorovi spotu.
        let named = PublicKnowledgeFields(item: base, anonymous: false, geohash: "u2fk", spotOwnerID: "_owner", me: "_me")
        XCTAssertEqual(named.base.authorID, "_me")
        XCTAssertEqual(named.base.authorName, "Kuba")
        XCTAssertEqual(named.spotOwnerID, "_owner")
        XCTAssertFalse(named.isAnonymous)
        // Anonymne: bez id a prezdivky. Muj spot: upozorneni sam sobe nechodi.
        let anon = PublicKnowledgeFields(item: base, anonymous: true, geohash: "u2fk", spotOwnerID: "_me", me: "_me")
        XCTAssertEqual(anon.base.authorID, "")
        XCTAssertEqual(anon.base.authorName, "")
        XCTAssertEqual(anon.spotOwnerID, "")
        XCTAssertTrue(anon.isAnonymous)
        XCTAssertNotEqual(named.fingerprint, anon.fingerprint)
        // Zaznam tam a zpet.
        let record = CKRecord(recordType: PublicRecord.knowledge, recordID: CKRecord.ID(recordName: PublicRecord.knowledgeName(UUID())))
        named.write(to: record)
        XCTAssertEqual(PublicKnowledgeFields(record: record), named)
        let id = UUID()
        XCTAssertEqual(PublicRecord.knowledgeID(fromName: PublicRecord.knowledgeName(id)), id)
        XCTAssertNil(PublicRecord.knowledgeID(fromName: "spot.\(id.uuidString)"))
    }

    func testWhichKnowledgeIsPublished() {
        // Jen moje zapisy u verejnych spotu, ne u soukromych a crew (dokud spot neni verejny), ne odstranene.
        XCTAssertTrue(PublicKnowledgeFields.shouldPublish(isMine: true, spotIsPublic: true, spotRemoved: false, hidden: false))
        XCTAssertFalse(PublicKnowledgeFields.shouldPublish(isMine: true, spotIsPublic: false, spotRemoved: false, hidden: false))
        XCTAssertFalse(PublicKnowledgeFields.shouldPublish(isMine: false, spotIsPublic: true, spotRemoved: false, hidden: false))
        XCTAssertFalse(PublicKnowledgeFields.shouldPublish(isMine: true, spotIsPublic: true, spotRemoved: true, hidden: false))
        XCTAssertFalse(PublicKnowledgeFields.shouldPublish(isMine: true, spotIsPublic: true, spotRemoved: false, hidden: true))
    }

    // MARK: Body a odznaky

    func testPoints() {
        let c = Contributions(spots: 10, photos: 20, notes: 3, updates: 1)
        XCTAssertEqual(c.points, 10 * 10 + 20 * 3 + 3 * 2 + 1 * 2)
        XCTAssertTrue(Contributions.countsAsNote("Long rail by the stairs, smooth run"))
        XCTAssertFalse(Contributions.countsAsNote("rail"))
    }

    // MARK: Fotky ke schvaleni

    func testPendingPhotosFilter() {
        let spot = UUID(), other = UUID()
        let date = Date(timeIntervalSince1970: 100)
        let photos = [
            PendingPhoto(id: "new", spotID: spot, authorID: "a", authorName: "A", date: date),
            PendingPhoto(id: "approved", spotID: spot, authorID: "a", authorName: "A", date: date),
            PendingPhoto(id: "rejected", spotID: spot, authorID: "a", authorName: "A", date: date),
            PendingPhoto(id: "blocked", spotID: spot, authorID: "troll", authorName: "T", date: date),
            PendingPhoto(id: "gone", spotID: other, authorID: "a", authorName: "A", date: date),
        ]
        let result = PendingPhoto.filter(photos, spots: [spot: (photos: ["approved"], rejected: ["rejected"])], blocked: ["troll"])
        XCTAssertEqual(result.map(\.id), ["new"])
    }
}
