import XCTest
import CloudKit
@testable import Spotr

/// Verejne spoty po hromadnem zverejneni z importu (od 2026-12-06, Viden: kamos zverejnil pres 150 spotu,
/// ostatni videli jen par).
final class PublishCheckTests: XCTestCase {

    /// 160 vymyslenych spotu rozhazenych po Vidni (jako import mapy), deterministicky.
    private func viennaSpots(_ count: Int = 160) -> [(lat: Double, lon: Double)] {
        (0..<count).map { i in
            let lat = 48.12 + Double((i * 37) % 100) / 100 * 0.22
            let lon = 16.20 + Double((i * 53) % 100) / 100 * 0.38
            return (lat, lon)
        }
    }

    // MARK: Stazeni po dlazdicich

    func testAllImportedSpotsAreInTilesOfTheMapView() {
        // Krystofuv vyrez Vidne ze screenshotu (cele mesto) i pohled na jednu ctvrt.
        let city = Geohash.tiles(minLat: 48.05, maxLat: 48.40, minLon: 16.10, maxLon: 16.70)
        XCTAssertNotNil(city, "cela Viden se musi stahovat, ne jen po priblizeni")
        let tiles = Set(city ?? [])
        for spot in viennaSpots() {
            let fields = Self.fields(lat: spot.lat, lon: spot.lon)
            XCTAssertTrue(tiles.contains(fields.geohash), "spot \(spot) je mimo stazene dlazdice")
        }
    }

    func testRecordWrittenFromImportedSpotKeepsTileAndLocation() {
        for spot in viennaSpots(20) {
            let fields = Self.fields(lat: spot.lat, lon: spot.lon)
            let record = CKRecord(recordType: PublicRecord.spot, recordID: CKRecord.ID(recordName: PublicRecord.spotName(UUID())))
            fields.write(to: record)
            XCTAssertEqual(record["geohash"] as? String, Geohash.encode(latitude: spot.lat, longitude: spot.lon))
            XCTAssertEqual(record["geohash"] as? String, PublicSpotFields(record: record).geohash)
            XCTAssertNil(record["review"], "bez cekani na moderatora se pole review nezapisuje")
            XCTAssertFalse(ReviewRule.isWaiting(review: PublicSpotFields(record: record).reviewState, decision: nil),
                           "hotovy spot z importu ostatni vidi hned")
        }
    }

    // MARK: Kontrola u autora

    func testMissingRecordIsUploadedAgain() {
        let fix = PublishCheck.repair(latitude: 48.2, longitude: 16.37, published: ["a"], server: nil, existingPhotos: ["a"])
        XCTAssertTrue(fix.record)
        XCTAssertEqual(fix.photos, [])
    }

    func testCorrectRecordNeedsNothing() {
        let server = PublishCheck.Server(geohash: Geohash.encode(latitude: 48.2, longitude: 16.37), latitude: 48.2, longitude: 16.37, photoIDs: ["a", "b"])
        let fix = PublishCheck.repair(latitude: 48.2, longitude: 16.37, published: ["a", "b"], server: server, existingPhotos: ["a", "b"])
        XCTAssertFalse(fix.isNeeded)
    }

    func testWrongOrMissingTileIsFixed() {
        let wrong = PublishCheck.Server(geohash: "s000", latitude: 48.2, longitude: 16.37, photoIDs: ["a"])
        XCTAssertTrue(PublishCheck.repair(latitude: 48.2, longitude: 16.37, published: ["a"], server: wrong, existingPhotos: ["a"]).record)
        let empty = PublishCheck.Server(geohash: nil, latitude: 48.2, longitude: 16.37, photoIDs: ["a"])
        XCTAssertTrue(PublishCheck.repair(latitude: 48.2, longitude: 16.37, published: ["a"], server: empty, existingPhotos: ["a"]).record)
        let tooShort = PublishCheck.Server(geohash: "u2e", latitude: 48.2, longitude: 16.37, photoIDs: ["a"])
        XCTAssertTrue(PublishCheck.repair(latitude: 48.2, longitude: 16.37, published: ["a"], server: tooShort, existingPhotos: ["a"]).record)
    }

    func testMovedOrMissingLocationIsFixed() {
        let tile = Geohash.encode(latitude: 48.2, longitude: 16.37)
        let moved = PublishCheck.Server(geohash: tile, latitude: 48.21, longitude: 16.37, photoIDs: ["a"])
        XCTAssertTrue(PublishCheck.repair(latitude: 48.2, longitude: 16.37, published: ["a"], server: moved, existingPhotos: ["a"]).record)
        let noLocation = PublishCheck.Server(geohash: tile, latitude: nil, longitude: nil, photoIDs: ["a"])
        XCTAssertTrue(PublishCheck.repair(latitude: 48.2, longitude: 16.37, published: ["a"], server: noLocation, existingPhotos: ["a"]).record)
        let rounding = PublishCheck.Server(geohash: tile, latitude: 48.2000000004, longitude: 16.3699999996, photoIDs: ["a"])
        XCTAssertFalse(PublishCheck.repair(latitude: 48.2, longitude: 16.37, published: ["a"], server: rounding, existingPhotos: ["a"]).isNeeded,
                       "zaokrouhleni v iCloudu neni chyba")
    }

    func testRecordWithoutPhotosOrMissingPhotoIsUploadedAgain() {
        let tile = Geohash.encode(latitude: 48.2, longitude: 16.37)
        let bare = PublishCheck.Server(geohash: tile, latitude: 48.2, longitude: 16.37, photoIDs: [])
        XCTAssertTrue(PublishCheck.repair(latitude: 48.2, longitude: 16.37, published: ["a"], server: bare, existingPhotos: ["a"]).record)
        let full = PublishCheck.Server(geohash: tile, latitude: 48.2, longitude: 16.37, photoIDs: ["a", "b"])
        let fix = PublishCheck.repair(latitude: 48.2, longitude: 16.37, published: ["a", "b"], server: full, existingPhotos: ["a"])
        XCTAssertEqual(fix.photos, ["b"], "chybejici fotka se nahraje znovu")
        XCTAssertTrue(fix.record)
    }

    func testBatchOfImportedSpotsOnlyBrokenOnesAreRepaired() {
        // 160 spotu z importu: kazdy desaty se nenahral, kazdy patnacty ma zaznam bez fotek.
        var repaired = 0
        var expected = 0
        for (i, spot) in viennaSpots().enumerated() {
            let photos = ["p\(i)"]
            var server: PublishCheck.Server? = PublishCheck.Server(geohash: Geohash.encode(latitude: spot.lat, longitude: spot.lon),
                                                                    latitude: spot.lat, longitude: spot.lon, photoIDs: photos)
            if i % 10 == 0 { server = nil }
            else if i % 15 == 0 { server?.photoIDs = [] }
            if server == nil || server?.photoIDs.isEmpty == true { expected += 1 }
            if PublishCheck.repair(latitude: spot.lat, longitude: spot.lon, published: photos, server: server, existingPhotos: Set(photos)).isNeeded {
                repaired += 1
            }
        }
        XCTAssertEqual(repaired, expected)
        XCTAssertGreaterThan(repaired, 0)
    }

    func testChunksForQueries() {
        let ids = Array(0..<250)
        let chunks = PublishCheck.chunks(ids)
        XCTAssertEqual(chunks.map(\.count), [100, 100, 50])
        XCTAssertEqual(chunks.flatMap { $0 }, ids)
        XCTAssertEqual(PublishCheck.chunks([Int]()).count, 0)
    }

    // MARK: Kolo zverejnovani

    func testRunningRoundIsNotCancelledBySave() {
        // Pri importu se kazda stazena fotka uklada: bezici nahravani se nesmi zrusit, jen pustit znovu.
        XCTAssertEqual(PublishSchedule.action(isRunning: true), .runAgainAfter)
        XCTAssertEqual(PublishSchedule.action(isRunning: false), .schedule)
    }

    // MARK: Fotky z importu a fronta ke schvaleni (skutecna pricina, 2026-12-06)

    func testImportedPhotoWithoutCameraInfoIsNotUnsure() {
        // Google My Maps udaje fotoaparatu vzdy smaze: fotka z importu nesmi byt sporna jen kvuli tomu.
        XCTAssertFalse(PhotoCheckRules.countsNoCamera(true, imported: true))
        XCTAssertTrue(PhotoCheckRules.countsNoCamera(true, imported: false), "ulozeny obrazek z jine appky zustava sporny")
        XCTAssertFalse(PhotoCheckRules.countsNoCamera(false, imported: false))
        let spotLabels: [String: Float] = ["handrail": 0.8, "stairs": 0.6, "outdoor": 0.9]
        let imported = PhotoCheckRules.decide(labels: spotLabels, noCameraInfo: PhotoCheckRules.countsNoCamera(true, imported: true))
        XCTAssertNil(imported.unsureReason)
        XCTAssertNil(imported.reason)
    }

    func testBatchOfImportedSpotsGoesPublicWithoutModerator() {
        // 160 spotu z importu, kazdy s fotkou z mapy bez udaju fotoaparatu, rezim "Jen sporne".
        let spotLabels: [String: Float] = ["handrail": 0.8, "outdoor": 0.9]
        var waiting = 0
        for _ in viennaSpots() {
            let verdict = PhotoCheckRules.decide(labels: spotLabels, noCameraInfo: PhotoCheckRules.countsNoCamera(true, imported: true))
            let unsure = verdict.unsureReason == nil ? 0 : 1
            if ReviewRule.needsReview(mode: .unsure, unsurePhotos: unsure, wasRejected: false) { waiting += 1 }
        }
        XCTAssertEqual(waiting, 0, "driv cekalo vsech 160 a ostatni je nevideli")
    }

    func testWaitingSpotIsReleasedByAuthorOnlyWhenRulesAllow() {
        XCTAssertTrue(ReviewRule.releasesWaiting(mode: .unsure, unsurePhotos: 0, wasRejected: false, decision: nil))
        XCTAssertFalse(ReviewRule.releasesWaiting(mode: .unsure, unsurePhotos: 1, wasRejected: false, decision: nil), "porad sporna fotka")
        XCTAssertFalse(ReviewRule.releasesWaiting(mode: .all, unsurePhotos: 0, wasRejected: false, decision: nil), "rezim Vsechny nove spoty")
        XCTAssertFalse(ReviewRule.releasesWaiting(mode: .unsure, unsurePhotos: 0, wasRejected: true, decision: nil), "uz jednou odmitnuty")
        let decided = ModerationDecision(action: .reject, date: Date(), reason: nil)
        XCTAssertFalse(ReviewRule.releasesWaiting(mode: .unsure, unsurePhotos: 0, wasRejected: false, decision: decided), "rozhodl moderator")
    }

    // MARK: Stahovani dlazdic

    func testTileIsFreshOnlyAfterSuccessfulFetch() {
        var tracker = TileTracker()
        let now = Date()
        let vienna = ["u2ed", "u2ee", "u2e9"]
        XCTAssertEqual(tracker.stale(vienna, now: now, maxAge: 300, force: false), vienna)
        tracker.begin(vienna)
        // Behem stahovani mapa posunuta: stejne dlazdice se nestahuji podruhe, nove ano.
        XCTAssertEqual(tracker.stale(["u2ed", "u2ef"], now: now, maxAge: 300, force: false), ["u2ef"])
        tracker.finish(vienna, success: true, now: now)
        XCTAssertEqual(tracker.stale(vienna, now: now.addingTimeInterval(60), maxAge: 300, force: false), [])
        XCTAssertEqual(tracker.stale(vienna, now: now.addingTimeInterval(400), maxAge: 300, force: false), vienna, "po 5 minutach znovu")
    }

    func testFailedFetchIsRetriedOnNextView() {
        // Driv: dlazdice oznacena jako stazena uz pred stazenim, zrusene stahovani ji nechalo preskakovat.
        var tracker = TileTracker()
        let now = Date()
        tracker.begin(["u2ed"])
        tracker.finish(["u2ed"], success: false, now: now)
        XCTAssertEqual(tracker.stale(["u2ed"], now: now, maxAge: 300, force: false), ["u2ed"])
        XCTAssertTrue(tracker.inFlight.isEmpty)
    }

    func testForceSkipsOnlyTilesInFlight() {
        var tracker = TileTracker()
        let now = Date()
        tracker.begin(["a"])
        tracker.finish(["a"], success: true, now: now)
        tracker.begin(["b"])
        XCTAssertEqual(tracker.stale(["a", "b"], now: now, maxAge: 300, force: true), ["a"])
        tracker.reset()
        XCTAssertEqual(tracker.stale(["a"], now: now, maxAge: 300, force: false), ["a"])
    }

    // MARK: Nenahrane spoty

    func testNeverUploadedSpotsGoFirstAndAreCounted() {
        // Autor: 490 spotu ve Vidni "verejnych" jen v telefonu, par uz nahranych.
        let done = (0..<5).map { _ in PublishBacklog.Item(id: UUID(), uploaded: true) }
        let waiting = (0..<490).map { _ in PublishBacklog.Item(id: UUID(), uploaded: false) }
        let items = done + waiting
        XCTAssertEqual(PublishBacklog.count(items), 490)
        let order = PublishBacklog.order(items)
        XCTAssertEqual(Array(order.prefix(490)), waiting.map(\.id))
        XCTAssertEqual(Array(order.suffix(5)), done.map(\.id))
        XCTAssertEqual(PublishBacklog.count(done), 0)
    }

    // MARK: Pomocne

    private static func fields(lat: Double, lon: Double) -> PublicSpotFields {
        var fields = PublicSpotFields()
        fields.name = "Rail"
        fields.typeRaw = SpotType.allCases.first?.rawValue ?? ""
        fields.photoIDs = ["photo"]
        fields.latitude = lat
        fields.longitude = lon
        fields.authorID = "_friend"
        fields.authorName = "Kamos"
        return fields
    }
}
