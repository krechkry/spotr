import XCTest
@testable import Spotr

/// Vlastni vyber fotek (od 1.0.1): kde pokracovat, fotky kousek od spotu, pristup ke galerii. Vymyslena data.
final class GalleryPickTests: XCTestCase {

    private let day: TimeInterval = 86_400

    func testRememberLastPickedDate() {
        let a = Date(timeIntervalSince1970: 1_000), b = Date(timeIntervalSince1970: 2_000)
        XCTAssertEqual(GalleryResume.dateToRemember(selected: [a, b]), b)
        XCTAssertEqual(GalleryResume.dateToRemember(selected: [a, nil]), a)
        XCTAssertNil(GalleryResume.dateToRemember(selected: [nil]))
        XCTAssertNil(GalleryResume.dateToRemember(selected: []))
    }

    func testResumeIndexInNewestFirstGallery() {
        // 5000 fotek, kazdy den jedna, nejnovejsi napred.
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let dates = (0..<5000).map { start.addingTimeInterval(-Double($0) * day) }
        var lookups = 0
        let index = GalleryResume.index(of: dates[3210], count: dates.count) { lookups += 1; return dates[$0] }
        XCTAssertEqual(index, 3210)
        XCTAssertLessThan(lookups, 20)
        // Datum mezi dvema fotkami: prvni starsi.
        XCTAssertEqual(GalleryResume.index(of: dates[10].addingTimeInterval(-day / 2), count: dates.count) { dates[$0] }, 11)
        // Novejsi nez vsechny: zacatek. Starsi nez vsechny: posledni.
        XCTAssertEqual(GalleryResume.index(of: start.addingTimeInterval(day), count: dates.count) { dates[$0] }, 0)
        XCTAssertEqual(GalleryResume.index(of: Date(timeIntervalSince1970: 0), count: dates.count) { dates[$0] }, 4999)
        XCTAssertEqual(GalleryResume.index(of: start, count: 0) { _ in nil }, 0)
    }

    func testOfferOnlyBelowFirstScreen() {
        XCTAssertFalse(GalleryResume.shouldOffer(index: nil))
        XCTAssertFalse(GalleryResume.shouldOffer(index: 3))
        XCTAssertTrue(GalleryResume.shouldOffer(index: 500))
    }

    func testNearbyPhotosClosestFirst() {
        let lat = 50.08, lon = 14.43
        let photos = [
            GalleryNearby.Photo(id: "far", latitude: lat + 0.01, longitude: lon),          // asi 1,1 km
            GalleryNearby.Photo(id: "50m", latitude: lat + 0.00045, longitude: lon),
            GalleryNearby.Photo(id: "10m", latitude: lat + 0.00009, longitude: lon),
            GalleryNearby.Photo(id: "zero", latitude: 0, longitude: 0),
            GalleryNearby.Photo(id: "bad", latitude: lat, longitude: lon, accuracy: 500),
        ]
        XCTAssertEqual(GalleryNearby.photos(photos, latitude: lat, longitude: lon), ["10m", "50m"])
    }

    func testNearbyLimit() {
        let photos = (0..<100).map { GalleryNearby.Photo(id: "\($0)", latitude: 50.08 + Double($0) * 0.000001, longitude: 14.43) }
        let result = GalleryNearby.photos(photos, latitude: 50.08, longitude: 14.43)
        XCTAssertEqual(result.count, GalleryNearby.maxCount)
        XCTAssertEqual(result.first, "0")
    }

    func testAccessSteps() {
        XCTAssertEqual(GalleryAccessRule.step(authorized: true, limited: false, notDetermined: false), .gallery)
        XCTAssertEqual(GalleryAccessRule.step(authorized: false, limited: true, notDetermined: false), .gallery)
        XCTAssertEqual(GalleryAccessRule.step(authorized: false, limited: false, notDetermined: true), .explain)
        XCTAssertEqual(GalleryAccessRule.step(authorized: false, limited: false, notDetermined: false), .systemPicker)
    }
}
