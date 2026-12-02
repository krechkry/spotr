import XCTest
@testable import Spotr

/// Polozoom: ikonky pri malo spotech, tecky pri hodne, Nove a Top vzdy jako ikonka (2026-12-02).
final class MapZoomTests: XCTestCase {
    func testFewSpotsShowIcons() {
        XCTAssertEqual(MidZoomStyle.dots.next(visible: 0), .icons)
        XCTAssertEqual(MidZoomStyle.dots.next(visible: MidZoomStyle.iconsUpTo), .icons)
        XCTAssertEqual(MidZoomStyle.icons.next(visible: 10), .icons)
    }

    func testManySpotsShowDots() {
        XCTAssertEqual(MidZoomStyle.icons.next(visible: MidZoomStyle.dotsAbove + 1), .dots)
        XCTAssertEqual(MidZoomStyle.dots.next(visible: 1000), .dots)
    }

    /// Mezi prahy zustava, co bylo: posunuti o par spotu mapu neprepne sem a tam.
    func testReserveBetweenThresholds() {
        for n in (MidZoomStyle.iconsUpTo + 1)...MidZoomStyle.dotsAbove {
            XCTAssertEqual(MidZoomStyle.icons.next(visible: n), .icons, "\(n)")
            XCTAssertEqual(MidZoomStyle.dots.next(visible: n), .dots, "\(n)")
        }
        XCTAssertLessThan(MidZoomStyle.iconsUpTo, MidZoomStyle.dotsAbove)
    }

    /// Pocet kolisajici kolem prahu: prepne se jen jednou, ne pri kazdem kroku.
    func testNoFlicker() {
        var style = MidZoomStyle.dots
        var switches = 0
        for n in [40, 30, 24, 28, 33, 26, 35, 30, 36, 30, 27] {
            let next = style.next(visible: n)
            if next != style { switches += 1 }
            style = next
        }
        XCTAssertEqual(switches, 2) // 24 na ikonky, 36 zpatky na tecky
        XCTAssertEqual(style, .dots)
    }

    func testHighlightedAlwaysIconInMid() {
        XCTAssertTrue(MapZoomLevel.mid.showsIcon(badge: .new, midStyle: .dots))
        XCTAssertTrue(MapZoomLevel.mid.showsIcon(badge: .top, midStyle: .dots))
        XCTAssertFalse(MapZoomLevel.mid.showsIcon(badge: .none, midStyle: .dots))
        XCTAssertFalse(MapZoomLevel.mid.showsIcon(badge: .draft, midStyle: .dots))
        XCTAssertTrue(MapZoomLevel.mid.showsIcon(badge: .none, midStyle: .icons))
        XCTAssertTrue(MapZoomLevel.mid.showsIcon(badge: .draft, midStyle: .icons))
    }

    /// Shluky z dalky a ikonky zblizka zustavaji, jak byly.
    func testFarAndCloseUnchanged() {
        for badge in [PinBadge.none, .new, .top, .draft] {
            for style in [MidZoomStyle.icons, .dots] {
                XCTAssertFalse(MapZoomLevel.far.showsIcon(badge: badge, midStyle: style))
                XCTAssertTrue(MapZoomLevel.close.showsIcon(badge: badge, midStyle: style))
            }
        }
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
