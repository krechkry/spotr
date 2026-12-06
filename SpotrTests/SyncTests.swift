import XCTest
import CloudKit
@testable import Spotr

/// Testy synchronizace s iCloudem, seznamu a hodnoceni (faze 2). Bez iCloudu: jen prevody
/// a rozhodovani, co nahrat a co smazat.
final class SyncTests: XCTestCase {
    // MARK: Zony a jmena zaznamu

    func testMainZoneIsMine() {
        let zone = SyncZone.main
        XCTAssertTrue(zone.isMine)
        XCTAssertEqual(zone.zoneID.zoneName, "Spots")
        XCTAssertEqual(zone.zoneID.ownerName, CKCurrentUserDefaultName)
        XCTAssertEqual(SyncZone(zone.zoneID), .main)
    }

    func testCrewZoneFromSomeoneElse() {
        let zoneID = CKRecordZone.ID(zoneName: "crew-ABC", ownerName: "_owner123")
        let zone = SyncZone(zoneID)
        XCTAssertFalse(zone.isMine)
        XCTAssertEqual(zone.name, "crew-ABC")
        XCTAssertEqual(zone.zoneID, zoneID)
    }

    func testRecordNameRoundTrip() {
        let id = UUID().uuidString
        let name = SyncKind.spot.recordName(id)
        let parsed = SyncKind.parse(name)
        XCTAssertEqual(parsed?.0, .spot)
        XCTAssertEqual(parsed?.1, id)
        // Hodnoceni ma v id tecku (spot.autor), rozdeli se jen podle prvni tecky.
        let rating = SyncKind.parse(SyncKind.rating.recordName("\(id)._abc"))
        XCTAssertEqual(rating?.0, .rating)
        XCTAssertEqual(rating?.1, "\(id)._abc")
        XCTAssertNil(SyncKind.parse("nonsense"))
        XCTAssertNil(SyncKind.parse("cloudkit.zoneshare"))
    }

    func testRefKeyRoundTrip() {
        let ref = SyncRef(zone: SyncZone(name: "crew-1", owner: "_x"), recordName: "spot.123")
        let back = SyncRef(key: ref.key)
        XCTAssertEqual(back, ref)
        let main = SyncRef(zone: .main, recordName: "photo.A")
        XCTAssertEqual(SyncRef(key: main.key), main)
    }

    // MARK: Hodnoty spotu

    private func sampleFields() -> SpotFields {
        var fields = SpotFields()
        fields.name = "Letna ledge"
        fields.typeRaw = SpotType.gap.rawValue
        fields.extraTypesRaw = [SpotType.stairs.rawValue]
        fields.note = "Hladky povrch"
        fields.bustRaw = BustLevel.allCases.first?.rawValue ?? ""
        fields.bestTime = "nedele"
        fields.photoIDs = ["P1", "P2"]
        fields.latitude = 50.1
        fields.longitude = 14.4
        fields.createdAt = Date(timeIntervalSince1970: 1_700_000_000)
        fields.importSource = "Google My Maps: test"
        fields.importSourceURL = "https://example.com/map"
        fields.addedByID = "_me"
        fields.addedByName = "Krystof"
        return fields
    }

    func testSpotFieldsRecordRoundTrip() {
        let fields = sampleFields()
        let record = CKRecord(recordType: "Spot", recordID: CKRecord.ID(recordName: "spot.X"))
        fields.write(to: record, isPrivate: true)
        let back = SpotFields(record: record)
        XCTAssertEqual(back, fields)
        XCTAssertEqual(back.fingerprint, fields.fingerprint)
    }

    func testCrewRecordHasNoImportLink() {
        let record = CKRecord(recordType: "Spot", recordID: CKRecord.ID(recordName: "spot.X"))
        sampleFields().write(to: record, isPrivate: false)
        XCTAssertEqual(record["importSourceURL"] as? String, "")
        XCTAssertEqual(record["importSource"] as? String, "Google My Maps: test")
    }

    func testFingerprintChangesWithValues() {
        var fields = sampleFields()
        let before = fields.fingerprint
        fields.note = "Jiny popis"
        XCTAssertNotEqual(fields.fingerprint, before)
        // Nepatrny rozdil v poloze (zaokrouhleni) otisk nemeni.
        var tiny = sampleFields()
        tiny.latitude += 1e-10
        XCTAssertEqual(tiny.fingerprint, before)
    }

    func testMergedPhotosKeepsBoth() {
        XCTAssertEqual(SpotFields.mergedPhotos(server: ["A", "B"], local: ["A", "C"]), ["A", "C", "B"])
        // Moje nove poradi (titulni fotka) vyhrava, fotka od crew zustane na konci.
        XCTAssertEqual(SpotFields.mergedPhotos(server: ["A", "B", "X"], local: ["B", "A"]), ["B", "A", "X"])
        XCTAssertEqual(SpotFields.mergedPhotos(server: [], local: ["X"]), ["X"])
    }

    func testSystemFieldsArchive() {
        let id = CKRecord.ID(recordName: "spot.Y", zoneID: SyncZone.main.zoneID)
        let record = CKRecord(recordType: "Spot", recordID: id)
        let data = RecordArchive.encode(record)
        let back = RecordArchive.decode(data)
        XCTAssertEqual(back?.recordID, id)
        // Stara data k jinemu zaznamu se nepouziji.
        let other = CKRecord.ID(recordName: "spot.Z", zoneID: SyncZone.main.zoneID)
        XCTAssertEqual(RecordArchive.record(type: "Spot", id: other, data: data).recordID, other)
    }

    // MARK: Co nahrat a co smazat

    private func item(_ zone: SyncZone, _ kind: SyncKind, _ id: String, _ fp: String) -> (String, SyncDiff.Item) {
        let ref = SyncRef(zone: zone, recordName: kind.recordName(id))
        return (ref.key, SyncDiff.Item(ref: ref, fingerprint: fp))
    }

    func testNewAndChangedRecordsAreSaved() {
        var ledger = SyncLedger()
        let (k1, i1) = item(.main, .spot, "S1", "a")
        let (k2, i2) = item(.main, .spot, "S2", "b")
        ledger[k1] = "a"
        ledger[k2] = "old"
        let (k3, i3) = item(.main, .spot, "S3", "c")
        let diff = SyncDiff.compute(current: [k1: i1, k2: i2, k3: i3], ledger: ledger, localSpots: ["S1": .main, "S2": .main, "S3": .main])
        XCTAssertEqual(Set(diff.save.map(\.recordName)), ["spot.S2", "spot.S3"])
        XCTAssertTrue(diff.delete.isEmpty)
    }

    func testDeletedSpotDeletesItsPhotos() {
        var ledger = SyncLedger()
        let (spotKey, _) = item(.main, .spot, "S1", "a")
        let (photoKey, _) = item(.main, .photo, "P1", "S1")
        ledger[spotKey] = "a"
        ledger[photoKey] = "S1"
        let diff = SyncDiff.compute(current: [:], ledger: ledger, localSpots: [:])
        XCTAssertEqual(Set(diff.delete.map(\.recordName)), ["spot.S1", "photo.P1"])
    }

    func testPhotoWaitsForItsSpot() {
        // Fotka dorazila ze serveru drive nez jeji spot: nesmi se smazat.
        var ledger = SyncLedger()
        let (photoKey, _) = item(.main, .photo, "P1", "S9")
        ledger[photoKey] = "S9"
        let diff = SyncDiff.compute(current: [:], ledger: ledger, localSpots: [:])
        XCTAssertTrue(diff.delete.isEmpty)
    }

    func testRemovedPhotoIsDeleted() {
        var ledger = SyncLedger()
        let (spotKey, spotItem) = item(.main, .spot, "S1", "new")
        let (photoKey, _) = item(.main, .photo, "P1", "S1")
        ledger[spotKey] = "old"
        ledger[photoKey] = "S1"
        let diff = SyncDiff.compute(current: [spotKey: spotItem], ledger: ledger, localSpots: ["S1": .main])
        XCTAssertEqual(diff.delete.map(\.recordName), ["photo.P1"])
        XCTAssertEqual(diff.save.map(\.recordName), ["spot.S1"])
    }

    func testSpotMovedToCrewZone() {
        // Spot presunuty do crew seznamu: v moji zone smazat, v zone crew nahrat i s fotkou.
        let crew = SyncZone(name: "crew-L1", owner: "")
        var ledger = SyncLedger()
        let (oldSpot, _) = item(.main, .spot, "S1", "a")
        let (oldPhoto, _) = item(.main, .photo, "P1", "S1")
        ledger[oldSpot] = "a"
        ledger[oldPhoto] = "S1"
        let (newSpot, newSpotItem) = item(crew, .spot, "S1", "a")
        let (newPhoto, newPhotoItem) = item(crew, .photo, "P1", "S1")
        let diff = SyncDiff.compute(current: [newSpot: newSpotItem, newPhoto: newPhotoItem], ledger: ledger, localSpots: ["S1": crew])
        XCTAssertEqual(Set(diff.save.map(\.key)), [newSpot, newPhoto])
        XCTAssertEqual(Set(diff.delete.map(\.key)), [oldSpot, oldPhoto])
    }

    func testLedgerRemoveZone() {
        var ledger = SyncLedger()
        let crew = SyncZone(name: "crew-1", owner: "_o")
        ledger[item(crew, .spot, "A", "x").0] = "x"
        ledger[item(.main, .spot, "B", "y").0] = "y"
        ledger.removeZone(crew)
        XCTAssertEqual(ledger.keys.count, 1)
    }

    // MARK: Hodnoceni

    func testRatingSummary() {
        XCTAssertNil(RatingSummary.make([]))
        XCTAssertNil(RatingSummary.make([0, 7]))
        let summary = RatingSummary.make([5, 4, 3, 0])
        XCTAssertEqual(summary?.count, 3)
        XCTAssertEqual(summary?.average ?? 0, 4.0, accuracy: 0.001)
    }

    func testRatingKeyIsPerPerson() {
        let spot = UUID()
        XCTAssertNotEqual(SpotRating.key(spotID: spot, authorID: "_a"), SpotRating.key(spotID: spot, authorID: "_b"))
        XCTAssertEqual(SpotRating.key(spotID: spot, authorID: "_a"), SpotRating.key(spotID: spot, authorID: "_a"))
    }

    // MARK: Filtr podle seznamu

    func testListFilterIsRememberedAndCounted() throws {
        var filter = SpotFilter()
        filter.listID = UUID()
        XCTAssertTrue(filter.isActive)
        XCTAssertEqual(filter.activeCount, 1)
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "SyncTests"))
        defaults.removePersistentDomain(forName: "SyncTests")
        filter.save(to: defaults)
        XCTAssertEqual(SpotFilter.load(from: defaults).listID, filter.listID)
    }

    func testOldSavedFilterStillLoads() throws {
        // Filtr ulozeny starsi verzi appky (bez seznamu) se nacte bez chyby.
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "SyncTestsOld"))
        defaults.removePersistentDomain(forName: "SyncTestsOld")
        defaults.set(Data(#"{"types":["ledge"],"onlyMine":false,"sources":[]}"#.utf8), forKey: "mapFilter")
        let filter = SpotFilter.load(from: defaults)
        XCTAssertNil(filter.listID)
    }

    // MARK: Hlasky chyb

    func testICloudErrorsGetHumanMessages() {
        let rejected = CloudSync.message(for: CKError(.serverRejectedRequest))
        XCTAssertFalse(rejected.contains("Error saving record"))
        XCTAssertTrue(rejected.hasSuffix("(iCloud \(CKError.Code.serverRejectedRequest.rawValue))"))
        let offline = CloudSync.message(for: CKError(.networkUnavailable))
        XCTAssertNotEqual(offline, rejected)
        // Chyba uvnitr davky se rozbali.
        let id = CKRecord.ID(recordName: "x")
        let partial = CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: [id: CKError(.quotaExceeded)]])
        XCTAssertEqual(CloudSync.message(for: partial), CloudSync.message(for: CKError(.quotaExceeded)))
    }
}
