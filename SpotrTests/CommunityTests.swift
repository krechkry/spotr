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
        XCTAssertFalse(Moderation.isHidden(reporters: ["a", "b"], action: nil))
        XCTAssertTrue(Moderation.isHidden(reporters: ["a", "b", "c"], action: nil))
        // Moderator obsah vratil: nahlaseni se nepocitaji.
        XCTAssertFalse(Moderation.isHidden(reporters: ["a", "b", "c", "d"], action: .restore))
        XCTAssertTrue(Moderation.isHidden(reporters: [], action: .hide))
        // Jeden clovek nahlasi vickrat = jedno nahlaseni (jmeno zaznamu obsahuje nahlasovatele).
        XCTAssertEqual(PublicRecord.reportName(kind: "spot", targetID: "t", reporterID: "a"),
                       PublicRecord.reportName(kind: "spot", targetID: "t", reporterID: "a"))
    }

    // MARK: Body a odznaky

    func testPointsAndBadges() {
        let c = Contributions(spots: 10, photos: 20, notes: 3, updates: 1)
        XCTAssertEqual(c.points, 10 * 10 + 20 * 3 + 3 * 2 + 1 * 2)
        let earned = Set(Badge.earned(by: BadgeStats(contributions: c)))
        XCTAssertTrue(earned.contains(.firstSpot))
        XCTAssertTrue(earned.contains(.spotHunter))
        XCTAssertTrue(earned.contains(.photographer))
        XCTAssertTrue(earned.contains(.spotCheck))
        XCTAssertFalse(earned.contains(.mapper))
        XCTAssertFalse(earned.contains(.legend))
        XCTAssertFalse(earned.contains(.profile))
        XCTAssertEqual(Badge.earned(by: BadgeStats()), [])
        XCTAssertTrue(Contributions.countsAsNote("Long rail by the stairs, smooth run"))
        XCTAssertFalse(Contributions.countsAsNote("rail"))
    }

    func testBadgePathStartsEasy() {
        // Nic: dalsi je Profil hotovy, po onboardingu Sberatel (seznam), ne pridani spotu.
        var stats = BadgeStats()
        XCTAssertEqual(Badge.next(for: stats), .profile)
        stats.profileDone = true
        XCTAssertEqual(Badge.earned(by: stats), [.profile])
        XCTAssertEqual(Badge.next(for: stats), .collector)
        stats.listEntries = 1
        stats.knowledge = 1
        XCTAssertTrue(Badge.bedna.isEarned(by: stats), "Bedna za street knowledge")
        XCTAssertEqual(Badge.next(for: stats), .firstSpot)
    }

    func testBadgeProgressAndStreaks() {
        var stats = BadgeStats(streak: 3, ratings: 2, spotTypes: 5, cities: 2)
        XCTAssertEqual(Badge.judge.progress(stats).have, 2)
        XCTAssertEqual(Badge.judge.progress(stats).need, 5)
        XCTAssertTrue(Badge.allRounder.isEarned(by: stats))
        XCTAssertFalse(Badge.traveller.isEarned(by: stats))
        XCTAssertFalse(Badge.onARoll.isEarned(by: stats))
        stats.streak = 4
        XCTAssertTrue(Badge.onARoll.isEarned(by: stats))
        XCTAssertFalse(Badge.machine.isEarned(by: stats))
        stats.contributions = Contributions(spots: 50, photos: 0, notes: 0, updates: 0)
        XCTAssertTrue(Badge.legend.isEarned(by: stats), "50 spotu = 500 bodu")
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
