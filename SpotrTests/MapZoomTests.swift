import XCTest
import MapKit
@testable import Spotr

/// Zoom na mape: shluky jen z dalky, bliz tecky a ikonky podle mista na obrazovce, Nove a Top vzdy ikonka (2026-12-02).
final class MapZoomTests: XCTestCase {
    func testClustersOnlyFar() {
        XCTAssertTrue(MapZoomLevel.far.clusters)
        XCTAssertFalse(MapZoomLevel.mid.clusters)
        XCTAssertFalse(MapZoomLevel.close.clusters)
    }

    func testLevels() {
        func level(_ span: Double) -> MapZoomLevel {
            MapZoomLevel(region: MKCoordinateRegion(center: .init(latitude: 50.08, longitude: 14.43),
                                                    span: .init(latitudeDelta: span, longitudeDelta: span)))
        }
        XCTAssertEqual(level(0.16), .far)
        XCTAssertEqual(level(0.03), .mid)
        XCTAssertEqual(level(0.005), .mid) // ulice: jeste tecky, kde se ikonky prekryvaji
        XCTAssertEqual(level(0.001), .close)
    }

    func testHighlightedAlwaysIconBetween() {
        XCTAssertTrue(MapZoomLevel.mid.showsIcon(badge: .new, hasRoom: false))
        XCTAssertTrue(MapZoomLevel.mid.showsIcon(badge: .top, hasRoom: false))
        XCTAssertFalse(MapZoomLevel.mid.showsIcon(badge: .none, hasRoom: false))
        XCTAssertFalse(MapZoomLevel.mid.showsIcon(badge: .draft, hasRoom: false))
        XCTAssertTrue(MapZoomLevel.mid.showsIcon(badge: .none, hasRoom: true))
        XCTAssertTrue(MapZoomLevel.mid.showsIcon(badge: .draft, hasRoom: true))
    }

    func testFarDotsCloseIcons() {
        for badge in [PinBadge.none, .new, .top, .draft] {
            for room in [false, true] {
                XCTAssertFalse(MapZoomLevel.far.showsIcon(badge: badge, hasRoom: room))
                XCTAssertTrue(MapZoomLevel.close.showsIcon(badge: badge, hasRoom: room))
            }
        }
    }

    /// Ikonka jen bez prekryvu nebo s minimalnim, mezi prahy zustava, co bylo.
    func testRoomThresholds() {
        XCTAssertTrue(IconRoom.showsIcon(room: 1.0, wasIcon: false))
        XCTAssertTrue(IconRoom.showsIcon(room: IconRoom.showAbove, wasIcon: false))
        XCTAssertFalse(IconRoom.showsIcon(room: 0.5, wasIcon: false))
        XCTAssertFalse(IconRoom.showsIcon(room: 0.5, wasIcon: true))
        XCTAssertFalse(IconRoom.showsIcon(room: 0.8, wasIcon: false))
        XCTAssertTrue(IconRoom.showsIcon(room: 0.8, wasIcon: true))
        XCTAssertLessThan(IconRoom.hideBelow, IconRoom.showAbove)
    }

    /// Zoom tam a zpatky kolem prahu: prepne se jen jednou na kazdou stranu, ne pri kazdem kroku.
    func testNoFlicker() {
        let reach = 1.0 / 100 // ikonky se dotykaji pri meritku 100
        var icon = false
        var switches = 0
        for scale in [50.0, 70, 85, 91, 88, 80, 92, 78, 76, 74, 79, 86] {
            let next = IconRoom.showsIcon(room: IconRoom.room(reach: reach, scale: scale), wasIcon: icon)
            if next != icon { switches += 1 }
            icon = next
        }
        XCTAssertEqual(switches, 2) // na 91 ikonka, na 74 zpatky tecka
        XCTAssertFalse(icon)
    }

    func testNearestReach() {
        let w = IconRoom.iconWidth, h = IconRoom.iconHeight
        let points = [
            MKMapPoint(x: 0, y: 0),
            MKMapPoint(x: w * 2, y: 0),       // dve ikonky vedle sebe od prvniho
            MKMapPoint(x: w * 2, y: h * 0.5), // pul ikonky pod druhym
            MKMapPoint(x: w * 100, y: h * 100),
        ]
        let reach = IconRoom.nearestReach(points)
        XCTAssertEqual(reach[0], 2, accuracy: 1e-9)
        XCTAssertEqual(reach[1], 0.5, accuracy: 1e-9)
        XCTAssertEqual(reach[2], 0.5, accuracy: 1e-9)
        XCTAssertEqual(reach[3], 99.5, accuracy: 1e-9) // svisle (4400 - 22) / 44
        XCTAssertEqual(IconRoom.nearestReach([MKMapPoint(x: 5, y: 5)]), [.infinity])
        XCTAssertEqual(IconRoom.nearestReach([]), [])
    }

    /// Stejny vysledek jako porovnani kazdeho s kazdym, i pro nahodne body na hromadach.
    func testNearestReachMatchesBruteForce() {
        var rng = SeededRandom(seed: 7)
        let points = (0..<400).map { i -> MKMapPoint in
            let cx = Double(i % 4) * 5000, cy = Double(i % 3) * 3000
            return MKMapPoint(x: cx + rng.next() * 900, y: cy + rng.next() * 700)
        } + [MKMapPoint(x: 10, y: 10), MKMapPoint(x: 10, y: 10)] // dva na stejnem miste
        let fast = IconRoom.nearestReach(points)
        for i in points.indices {
            var best = Double.infinity
            for j in points.indices where j != i {
                let d = max(abs(points[j].x - points[i].x) / IconRoom.iconWidth,
                            abs(points[j].y - points[i].y) / IconRoom.iconHeight)
                best = min(best, d)
            }
            XCTAssertEqual(fast[i], best, accuracy: 1e-9, "\(i)")
        }
        XCTAssertEqual(fast[points.count - 1], 0)
    }

    /// Tisice spotu: nejblizsi sousede jsou zlomek vteriny.
    func testNearestReachPerformance() {
        var rng = SeededRandom(seed: 3)
        let points = (0..<5000).map { _ in MKMapPoint(x: rng.next() * 2_000_000, y: rng.next() * 2_000_000) }
        let start = Date()
        _ = IconRoom.nearestReach(points)
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.5)
    }

    func testHighlightBadges() {
        XCTAssertTrue(PinBadge.new.isHighlight)
        XCTAssertTrue(PinBadge.top.isHighlight)
        XCTAssertFalse(PinBadge.draft.isHighlight)
        XCTAssertFalse(PinBadge.none.isHighlight)
    }

    /// Novy = verejny spot zverejneny v poslednich 14 dnech (kymkoli, i muj). Neverejny nikdy.
    func testNewBadgeOnPin() {
        let spot = Spot(name: "Rail", type: .railFlat, latitude: 50.09, longitude: 14.43)
        XCTAssertFalse(SpotPin(spot).badge.isHighlight) // neverejny
        spot.publishedAt = Date().addingTimeInterval(-2 * 86_400)
        XCTAssertEqual(SpotPin(spot).badge, .new)
        XCTAssertEqual(SpotPin(spot, isTop: true).badge, .top)
        spot.publishedAt = Date().addingTimeInterval(-30 * 86_400)
        XCTAssertFalse(SpotPin(spot).badge.isHighlight)
    }
}
