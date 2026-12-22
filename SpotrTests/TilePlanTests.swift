import XCTest
import MapKit
@testable import Spotr

/// Stahovani komunitnich spotu i z dalky (od 1.2.1): vyber oblasti podle zoomu, davky, poradi od stredu,
/// cerstve oblasti a mezipamet. Souradnice jsou jen priblizne obdelniky mest a zemi, zadne skutecne spoty.
final class TilePlanTests: XCTestCase {
    private let city = TilePlan.Box(minLat: 49.12, maxLat: 49.28, minLon: 16.50, maxLon: 16.72)
    private let country = TilePlan.Box(minLat: 48.5, maxLat: 51.1, minLon: 12.1, maxLon: 18.9)
    private let europe = TilePlan.Box(minLat: 35, maxLat: 70, minLon: -10, maxLon: 40)
    private let world = TilePlan.Box(minLat: -85, maxLat: 85, minLon: -180, maxLon: 180)

    // MARK: Presnost podle zoomu

    func testCloseUpUsesFineTiles() {
        XCTAssertEqual(TilePlan.precision(for: city), Geohash.precision)
        // Cela CR se drive nestahovala vubec (nad 16 dlazdic), ted dlazdice po davkach.
        XCTAssertEqual(TilePlan.precision(for: country), Geohash.precision)
        let keys = TilePlan.keys(for: country)
        XCTAssertGreaterThan(keys.count, Geohash.maxTiles)
        XCTAssertLessThanOrEqual(keys.count, TilePlan.maxFineTiles)
    }

    func testFarAwayUsesCoarseAreasWithFewQueries() {
        let p = TilePlan.precision(for: europe)
        XCTAssertLessThan(p, Geohash.precision)
        let units = TilePlan.units(for: europe) { _ in true }
        XCTAssertLessThanOrEqual(units.count, TilePlan.maxCoarseCells)
        XCTAssertTrue(units.allSatisfy { $0.prefix?.count == p })
        // Cely svet: nejhrubsi oblasti, porad malo dotazu.
        let worldUnits = TilePlan.units(for: world) { _ in true }
        XCTAssertEqual(TilePlan.precision(for: world), 1)
        XCTAssertLessThanOrEqual(worldUnits.count, 32)
    }

    func testEveryCornerIsCovered() {
        for box in [city, country, europe] {
            let keys = Set(TilePlan.keys(for: box))
            for (lat, lon) in [(box.minLat, box.minLon), (box.minLat, box.maxLon), (box.maxLat, box.minLon),
                               (box.maxLat, box.maxLon), (box.centerLat, box.centerLon)] {
                XCTAssertTrue(Geohash.isCovered(Geohash.encode(latitude: lat, longitude: lon), by: keys), "\(lat), \(lon)")
            }
        }
    }

    func testCrossesDateLine() throws {
        let box = TilePlan.Box(minLat: -20, maxLat: -10, minLon: 175, maxLon: 185)
        let keys = Set(TilePlan.keys(for: box))
        XCTAssertTrue(Geohash.isCovered(Geohash.encode(latitude: -15, longitude: 179), by: keys))
        XCTAssertTrue(Geohash.isCovered(Geohash.encode(latitude: -15, longitude: -179), by: keys))
    }

    func testRegionWithZeroOrHugeSpanStillPlans() {
        let region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 10, longitude: 0),
                                        span: MKCoordinateSpan(latitudeDelta: 180, longitudeDelta: 360))
        XCTAssertFalse(TilePlan.keys(for: TilePlan.Box(region)).isEmpty)
    }

    // MARK: Davky a poradi

    func testFineTilesGoInBatchesCenterFirst() throws {
        let units = TilePlan.units(for: country) { _ in true }
        XCTAssertGreaterThan(units.count, 1)
        XCTAssertTrue(units.allSatisfy { $0.keys.count <= TilePlan.tilesPerQuery && $0.prefix == nil })
        let all = units.flatMap(\.keys)
        XCTAssertEqual(Set(all).count, all.count, "zadna dlazdice dvakrat")
        XCTAssertEqual(Set(all), Set(TilePlan.keys(for: country)))
        // Prvni dotaz obsahuje dlazdici se stredem vyrezu.
        let middle = Geohash.encode(latitude: country.centerLat, longitude: country.centerLon)
        XCTAssertTrue(units[0].keys.contains(middle))
    }

    func testOnlyStaleAreasArePlanned() {
        let fresh = Set(TilePlan.keys(for: city).prefix(2))
        let units = TilePlan.units(for: city) { !fresh.contains($0) }
        XCTAssertTrue(units.flatMap(\.keys).allSatisfy { !fresh.contains($0) })
        XCTAssertTrue(TilePlan.units(for: city) { _ in false }.isEmpty)
    }

    func testDistanceOrder() {
        let box = TilePlan.Box(minLat: 49.0, maxLat: 49.4, minLon: 16.4, maxLon: 16.8)
        let near = Geohash.encode(latitude: 49.2, longitude: 16.6)
        let far = Geohash.encode(latitude: 49.39, longitude: 16.79)
        XCTAssertEqual(TilePlan.byDistance([far, near], from: box), [near, far])
    }

    // MARK: Hrubsi oblasti

    func testCoverageByPrefix() {
        XCTAssertTrue(Geohash.isCovered("u2ez", by: ["u2"]))
        XCTAssertTrue(Geohash.isCovered("u2ez", by: ["u2ez"]))
        XCTAssertFalse(Geohash.isCovered("u2ez", by: ["u2f", "u3"]))
        XCTAssertFalse(Geohash.isCovered("", by: ["u"]))
        XCTAssertFalse(Geohash.isCovered("u2ez", by: []))
    }

    func testCellCenterRoundTrip() throws {
        for hash in ["u2ez", "ev3j", "u2", "9"] {
            let c = try XCTUnwrap(Geohash.center(of: hash))
            XCTAssertEqual(Geohash.encode(latitude: c.lat, longitude: c.lon, precision: hash.count), hash)
        }
        XCTAssertNil(Geohash.center(of: "a!"))
    }

    func testTrackerTreatsCoarseAreaAsFresh() {
        var tracker = TileTracker()
        let now = Date()
        tracker.begin(["u2"])
        XCTAssertFalse(tracker.needs("u2ez", now: now, maxAge: 300, force: false), "stahuje se v hrubsi oblasti")
        tracker.finish(["u2"], success: true, now: now)
        XCTAssertFalse(tracker.needs("u2ez", now: now.addingTimeInterval(60), maxAge: 300, force: false))
        XCTAssertTrue(tracker.needs("u2ez", now: now.addingTimeInterval(60), maxAge: 300, force: true))
        XCTAssertTrue(tracker.needs("u3ab", now: now, maxAge: 300, force: false))
        XCTAssertTrue(tracker.needs("u2ez", now: now.addingTimeInterval(400), maxAge: 300, force: false))
    }

    // MARK: Mezipamet

    func testVisibleCoarseAreaKeepsItsSpots() {
        let inside = UUID(), outside = UUID()
        let items: [CommunityCacheRule.Item] = [
            .init(id: inside, geohash: "u2ez", isProtected: false),
            .init(id: outside, geohash: "ev3j", isProtected: false),
        ]
        let evicted = CommunityCacheRule.evict(items, visits: TileVisits(), now: Date(), keepTiles: ["u2"])
        XCTAssertEqual(evicted, [outside])
    }

    func testWholeCountryFitsInCache() {
        // Cela CR (vsechny dlazdice) se vejde do limitu oblasti, takze se pri dalsim stazeni nemaze.
        XCTAssertGreaterThanOrEqual(CommunityCacheRule.maxTiles, TilePlan.keys(for: country).count)
    }

    // MARK: Ukazatel

    func testLoadState() {
        XCTAssertEqual(CommunityLoadState.make(loading: true, failed: true), .loading)
        XCTAssertEqual(CommunityLoadState.make(loading: false, failed: true), .failed)
        XCTAssertEqual(CommunityLoadState.make(loading: false, failed: false), .idle)
    }
}
