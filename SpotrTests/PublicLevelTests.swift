import XCTest
@testable import Spotr

/// Level jen z verejne databaze (od 2026-12-06): body z verejnych zaznamu, mezipamet overenych levelu,
/// moderace od LVL 21.
final class PublicLevelTests: XCTestCase {
    private typealias Row = PublicRiderRecords.SpotRow

    private func spot(_ id: String, type: SpotType = .railFlat, note: String = "", bestTime: String = "", verified: Bool = false, hidden: Bool = false) -> Row {
        Row(id: id, typeRaw: type.rawValue, photoIDs: ["p-\(id)"], note: note, bestTime: bestTime, verified: verified, isHidden: hidden)
    }

    func testGoodSpotIs22Points() {
        var r = PublicRiderRecords()
        r.spots = [spot("a", note: "Long rail", bestTime: "Evening", verified: true)]
        let a = PublicActivity.make(r)
        XCTAssertEqual(a.spots, 1)
        XCTAssertEqual(a.completeSpots, 1)
        XCTAssertEqual(a.verifiedSpots, 1)
        XCTAssertEqual(a.points, 22)
    }

    func testHiddenAndPhotolessSpotsDontCount() {
        var r = PublicRiderRecords()
        r.spots = [spot("waiting", hidden: true), Row(id: "nophoto", typeRaw: SpotType.railFlat.rawValue), spot("ok")]
        XCTAssertEqual(PublicActivity.make(r).spots, 1)
    }

    func testParksAreSeparateAndNotComplete() {
        var r = PublicRiderRecords()
        r.spots = [spot("park", type: .skatepark, note: "Bowl", bestTime: "Day")]
        let a = PublicActivity.make(r)
        XCTAssertEqual(a.spots, 0)
        XCTAssertEqual(a.parks, 1)
        XCTAssertEqual(a.completeSpots, 0)
        XCTAssertEqual(a.points, PublicPoints.park)
    }

    func testBestTimeTagsCountAsFilledIn() {
        var r = PublicRiderRecords()
        var row = spot("a", note: "Ledges")
        row.bestTimeTags = ["evening"]
        r.spots = [row]
        XCTAssertEqual(PublicActivity.make(r).completeSpots, 1)
    }

    func testGuestPhotoCountsOnlyWhenApproved() {
        var r = PublicRiderRecords()
        r.spots = [spot("mine")]
        r.photos = [.init(id: "p-mine", spotID: "mine"), .init(id: "g1", spotID: "foreign"), .init(id: "g2", spotID: "foreign")]
        r.foreignSpotPhotos = ["foreign": ["g1", "x"]]
        XCTAssertEqual(PublicActivity.make(r).guestPhotos, 1, "Fotka u mojeho spotu ani neschvalena se nepocita")
    }

    func testTopFromOthers() {
        var r = PublicRiderRecords()
        r.spots = [spot("a"), spot("b")]
        r.ratingsOnMySpots = ["a": [5, 5, 4], "b": [5, 5]]
        XCTAssertEqual(PublicActivity.make(r).topSpots, 1)
    }

    func testRatingsAndStatusHaveCaps() {
        var r = PublicRiderRecords()
        r.ratedSpots = Set((0..<500).map { "s\($0)" })
        r.statusSpots = Set((0..<500).map { "s\($0)" })
        let a = PublicActivity.make(r)
        XCTAssertEqual(a.ratings, 500)
        XCTAssertEqual(a.points, PublicPoints.ratingCap + PublicPoints.statusCap)
        XCTAssertFalse(ModeratorAccess.canVote(points: a.points), "Hodnocenim a stavem se moderator udelat neda")
    }

    func testOwnSpotRatingDoesntCount() {
        var r = PublicRiderRecords()
        r.spots = [spot("mine")]
        r.ratedSpots = ["mine", "other"]
        XCTAssertEqual(PublicActivity.make(r).ratings, 1)
    }

    func testModeratorFromLevel21() {
        XCTAssertEqual(ModeratorAccess.minPoints, 2100)
        XCTAssertFalse(ModeratorAccess.canVote(points: 2099))
        XCTAssertTrue(ModeratorAccess.canVote(points: 2100))
        XCTAssertEqual(RiderLevel.level(for: 2100), 21)
        // Asi 95 poradnych spotu.
        let goodSpots = (ModeratorAccess.minPoints + 21) / 22
        XCTAssertTrue((90...100).contains(goodSpots))
    }

    func testActivityRoundTrip() throws {
        let a = PublicActivity(spots: 3, parks: 1, completeSpots: 2, verifiedSpots: 1, topSpots: 1, guestPhotos: 2, knowledge: 4, ratings: 5, statusSpots: 6)
        XCTAssertEqual(try JSONDecoder().decode(PublicActivity.self, from: JSONEncoder().encode(a)), a)
    }

    // MARK: Mezipamet

    func testLevelCacheExpires() {
        var cache = LevelCache()
        let t = Date(timeIntervalSince1970: 1_000_000)
        cache.store(2500, for: "high", now: t)
        cache.store(300, for: "low", now: t)
        XCTAssertEqual(cache.points(of: "high", now: t.addingTimeInterval(20 * 3600)), 2500)
        XCTAssertNil(cache.points(of: "high", now: t.addingTimeInterval(25 * 3600)))
        // Pod LVL 21 casteji (muze ho prave dosahnout).
        XCTAssertNil(cache.points(of: "low", now: t.addingTimeInterval(7 * 3600)))
        XCTAssertNil(cache.points(of: "nobody", now: t))
    }

    func testLevelCacheLimit() {
        var cache = LevelCache()
        let t = Date(timeIntervalSince1970: 1_000_000)
        for i in 0..<(LevelCache.limit + 10) { cache.store(i, for: "u\(i)", now: t.addingTimeInterval(Double(i))) }
        XCTAssertEqual(cache.entries.count, LevelCache.limit)
        XCTAssertNil(cache.entries["u0"], "Nejstarsi odpadnou")
    }
}
