import XCTest
@testable import Spotr

/// Testy parovani spotu z importu s fotkami z galerie (2026-12-03). Vsechna data jsou vymyslena.
final class GalleryPairingTests: XCTestCase {
    private let lat = 50.0
    private let lon = 14.0
    /// Asi 1 m na sever ve stupnich.
    private let meter = 1.0 / 111_195

    private func spot(_ north: Double = 0, east: Double = 0, id: UUID = UUID()) -> GalleryPairing.SpotPoint {
        GalleryPairing.SpotPoint(id: id, latitude: lat + north * meter, longitude: lon + east * meter / cos(lat * .pi / 180))
    }

    private func photo(_ id: String, north: Double, east: Double = 0, at seconds: Double? = nil, accuracy: Double = 0) -> GalleryPairing.PhotoPoint {
        GalleryPairing.PhotoPoint(id: id, latitude: lat + north * meter, longitude: lon + east * meter / cos(lat * .pi / 180),
                                  date: seconds.map { Date(timeIntervalSince1970: 1_000_000 + $0) }, accuracy: accuracy)
    }

    private func candidate(_ id: String, _ distance: Double, at seconds: Double? = nil) -> GalleryPairing.Candidate {
        GalleryPairing.Candidate(photoID: id, distance: distance, date: seconds.map { Date(timeIntervalSince1970: 1_000_000 + $0) })
    }

    func testDistance() {
        let d = GalleryPairing.distance(lat, lon, lat + 30 * meter, lon)
        XCTAssertEqual(d, 30, accuracy: 0.5)
        let east = GalleryPairing.distance(lat, lon, lat, lon + 30 * meter / cos(lat * .pi / 180))
        XCTAssertEqual(east, 30, accuracy: 0.5)
    }

    func testRadiusIsBetween30And50Meters() {
        XCTAssertGreaterThanOrEqual(GalleryPairing.radius, 30)
        XCTAssertLessThanOrEqual(GalleryPairing.radius, 50)
    }

    func testPhotoInsideAndOutsideRadius() {
        let s = spot()
        let matcher = GalleryPairing.Matcher(spots: [s])
        XCTAssertEqual(matcher.nearest(photo("a", north: 25))?.spot.id, s.id)
        XCTAssertEqual(matcher.nearest(photo("b", north: 0, east: -35))?.spot.id, s.id)
        XCTAssertNil(matcher.nearest(photo("c", north: 60)))
        XCTAssertNil(matcher.nearest(photo("d", north: 0, east: 80)))
    }

    func testPhotoGoesToNearestSpotOnly() {
        let a = spot(0)
        let b = spot(30)
        var collector = GalleryPairing.Collector(spots: [a, b])
        collector.add(photo("x", north: 20))
        collector.add(photo("y", north: 5))
        XCTAssertEqual(collector.candidates[b.id]?.map(\.photoID), ["x"])
        XCTAssertEqual(collector.candidates[a.id]?.map(\.photoID), ["y"])
    }

    func testBandEdgeStillFindsSpot() {
        // Spot a fotka v sousednich pasech sirky.
        let s = spot(39)
        let matcher = GalleryPairing.Matcher(spots: [s])
        XCTAssertEqual(matcher.nearest(photo("a", north: 1))?.spot.id, s.id)
    }

    func testUnusableLocations() {
        XCTAssertFalse(GalleryPairing.isUsable(GalleryPairing.PhotoPoint(id: "z", latitude: 0, longitude: 0)))
        XCTAssertFalse(GalleryPairing.isUsable(photo("bad", north: 0, accuracy: 500)))
        XCTAssertTrue(GalleryPairing.isUsable(photo("ok", north: 0, accuracy: 15)))
        XCTAssertTrue(GalleryPairing.isUsable(photo("unknown", north: 0, accuracy: -1)))
        let s = spot()
        XCTAssertNil(GalleryPairing.Matcher(spots: [s]).nearest(photo("bad", north: 2, accuracy: 300)))
    }

    func testCandidatesSortedAndBurstsCollapsed() {
        let list = GalleryPairing.candidates(from: [
            candidate("far", 30, at: 0),
            candidate("near", 5, at: 1000),
            candidate("burst", 6, at: 1010),
            candidate("later", 10, at: 2000),
            candidate("nodate", 8),
        ])
        XCTAssertEqual(list.map(\.photoID), ["near", "nodate", "later", "far"])
    }

    func testCandidatesCapped() {
        let many = (0..<30).map { candidate("p\($0)", Double($0), at: Double($0) * 100) }
        let list = GalleryPairing.candidates(from: many)
        XCTAssertEqual(list.count, GalleryPairing.maxChecksPerSpot)
        XCTAssertEqual(list.first?.photoID, "p0")
    }

    func testOnlySpotsWithoutOwnPhoto() {
        XCTAssertTrue(GalleryPairing.needsPhoto(isCommunity: false, isSample: false, hasOwnPhoto: false))
        XCTAssertFalse(GalleryPairing.needsPhoto(isCommunity: false, isSample: false, hasOwnPhoto: true))
        XCTAssertFalse(GalleryPairing.needsPhoto(isCommunity: true, isSample: false, hasOwnPhoto: false))
        XCTAssertFalse(GalleryPairing.needsPhoto(isCommunity: false, isSample: true, hasOwnPhoto: false))
    }

    func testFilterVerdictMapping() {
        XCTAssertEqual(GalleryPairing.check(.ok), .ok)
        XCTAssertEqual(GalleryPairing.check(.blocked(.portrait)), .blocked)
        XCTAssertEqual(GalleryPairing.check(.blocked(.people)), .blocked)
        XCTAssertEqual(GalleryPairing.check(.unsure(.people)), .unsure)
        XCTAssertEqual(GalleryPairing.check(nil), .unsure)
        // Selfie a screenshot podle filtru nikdy neprojdou.
        XCTAssertEqual(GalleryPairing.check(PhotoCheckRules.decide(labels: ["stairs": 0.9], largestFace: 0.3)), .blocked)
        XCTAssertEqual(GalleryPairing.check(PhotoCheckRules.decide(labels: [:], isScreenshot: true)), .blocked)
        XCTAssertEqual(GalleryPairing.check(PhotoCheckRules.decide(labels: ["food": 0.9])), .blocked)
        XCTAssertEqual(GalleryPairing.check(PhotoCheckRules.decide(labels: ["stairs": 0.9])), .ok)
        XCTAssertTrue(GalleryPairing.skipsAsset(isScreenshot: true, hasLocation: true))
        XCTAssertTrue(GalleryPairing.skipsAsset(isScreenshot: false, hasLocation: false))
        XCTAssertFalse(GalleryPairing.skipsAsset(isScreenshot: false, hasLocation: true))
    }

    func testOffersOkFirstUnsureLastBlockedNever() {
        let offers = GalleryPairing.offers([
            (candidate("unsure", 2), .unsure),
            (candidate("blocked", 1), .blocked),
            (candidate("ok-far", 20), .ok),
            (candidate("ok-near", 9), .ok),
        ])
        XCTAssertEqual(offers.map(\.photoID), ["ok-near", "ok-far", "unsure"])
        XCTAssertEqual(offers.map(\.preselected), [true, false, false])
        XCTAssertEqual(offers.map(\.isUnsure), [false, false, true])
    }

    func testUnsureNeverPreselected() {
        let offers = GalleryPairing.offers([(candidate("u", 1), .unsure), (candidate("b", 2), .blocked)])
        XCTAssertEqual(offers.map(\.photoID), ["u"])
        XCTAssertFalse(offers[0].preselected)
        XCTAssertTrue(GalleryPairing.offers([(candidate("b", 2), .blocked)]).isEmpty)
    }

    func testOffersCappedAndEnough() {
        let checked: [(candidate: GalleryPairing.Candidate, check: GalleryPairing.Check)] =
            (0..<5).map { (candidate("ok\($0)", Double($0)), .ok) } + [(candidate("u", 0.5), .unsure)]
        let offers = GalleryPairing.offers(checked)
        XCTAssertEqual(offers.count, GalleryPairing.maxOffersPerSpot)
        XCTAssertFalse(offers.contains { $0.isUnsure })
        XCTAssertTrue(GalleryPairing.hasEnough([.ok, .ok, .ok]))
        XCTAssertFalse(GalleryPairing.hasEnough([.ok, .unsure, .ok, .blocked]))
    }

    func testSpotOrderSureFirst() {
        let a = UUID(), b = UUID(), c = UUID(), d = UUID()
        let order = GalleryPairing.spotOrder([
            a: [GalleryPairing.Offer(photoID: "1", distance: 3, isUnsure: true, preselected: false)],
            b: [GalleryPairing.Offer(photoID: "2", distance: 20, isUnsure: false, preselected: true)],
            c: [GalleryPairing.Offer(photoID: "3", distance: 5, isUnsure: false, preselected: true)],
            d: [],
        ])
        XCTAssertEqual(order, [c, b, a])
    }
}
