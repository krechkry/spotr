import XCTest
import CoreLocation
import MapKit
@testable import Spotr

/// Tlacitko Moje poloha na hlavni mape (od verze 1.2).
final class MyLocationTests: XCTestCase {

    func testTapCyclesLikeAppleMaps() {
        // Vypnuto > za mnou > i se smerem > zpet za mnou (sever nahoru).
        XCTAssertEqual(LocationButtonRule.action(permission: .allowed, tracking: .off, headingAvailable: true), .track(.follow))
        XCTAssertEqual(LocationButtonRule.action(permission: .allowed, tracking: .follow, headingAvailable: true),
                       .track(.followWithHeading))
        XCTAssertEqual(LocationButtonRule.action(permission: .allowed, tracking: .followWithHeading, headingAvailable: true),
                       .track(.follow))
    }

    func testWithoutCompassSecondTapOnlyRecenters() {
        // Telefon bez kompasu (simulator): druhy tuk mapu jen znovu vycentruje.
        XCTAssertEqual(LocationButtonRule.action(permission: .allowed, tracking: .follow, headingAvailable: false), .track(.follow))
    }

    func testPermission() {
        // Poprve otazka, bez povoleni vysvetleni (zakazano s odkazem do Nastaveni, omezeno bez).
        XCTAssertEqual(LocationButtonRule.action(permission: .notAsked, tracking: .off, headingAvailable: true), .ask)
        XCTAssertEqual(LocationButtonRule.action(permission: .denied, tracking: .off, headingAvailable: true), .explainDenied)
        XCTAssertEqual(LocationButtonRule.action(permission: .restricted, tracking: .off, headingAvailable: true), .explainRestricted)
        // Po odpovedi na otazku: povoleno = rovnou za mnou, zakazano = nic (zadna dalsi hlaska hned po "ne").
        XCTAssertEqual(LocationButtonRule.afterAnswer(.allowed), .follow)
        XCTAssertNil(LocationButtonRule.afterAnswer(.denied))
        XCTAssertNil(LocationButtonRule.afterAnswer(.restricted))
    }

    func testPermissionFromSystem() {
        XCTAssertEqual(MyLocation.permission(of: .notDetermined), .notAsked)
        XCTAssertEqual(MyLocation.permission(of: .denied), .denied)
        XCTAssertEqual(MyLocation.permission(of: .restricted), .restricted)
        XCTAssertEqual(MyLocation.permission(of: .authorizedWhenInUse), .allowed)
        XCTAssertEqual(MyLocation.permission(of: .authorizedAlways), .allowed)
    }

    func testSymbols() {
        XCTAssertEqual(LocationButtonRule.symbol(permission: .notAsked, tracking: .off), "location")
        XCTAssertEqual(LocationButtonRule.symbol(permission: .allowed, tracking: .off), "location")
        XCTAssertEqual(LocationButtonRule.symbol(permission: .allowed, tracking: .follow), "location.fill")
        XCTAssertEqual(LocationButtonRule.symbol(permission: .allowed, tracking: .followWithHeading), "location.north.line.fill")
        XCTAssertEqual(LocationButtonRule.symbol(permission: .denied, tracking: .off), "location.slash")
        XCTAssertEqual(LocationButtonRule.symbol(permission: .restricted, tracking: .follow), "location.slash")
        // Symboly musi existovat (preklep = prazdne tlacitko).
        for symbol in ["location", "location.fill", "location.north.line.fill", "location.slash"] {
            XCTAssertNotNil(UIImage(systemName: symbol), symbol)
        }
        XCTAssertFalse(LocationButtonRule.isActive(.off))
        XCTAssertTrue(LocationButtonRule.isActive(.follow))
        XCTAssertTrue(LocationButtonRule.isActive(.followWithHeading))
    }

    func testDoesNotFightOtherMapMoves() {
        // Dosnapovani na plochou mapu jen bez sledovani.
        XCTAssertTrue(LocationButtonRule.allowsSnapToFlat(.off))
        XCTAssertFalse(LocationButtonRule.allowsSnapToFlat(.follow))
        XCTAssertFalse(LocationButtonRule.allowsSnapToFlat(.followWithHeading))
        // Kompas: se smerem na plochou mapu jen zpet na sever nahoru a sledovani dal, jinak konec sledovani.
        XCTAssertEqual(LocationButtonRule.trackingAfterCompassTap(.followWithHeading, isTilted: false), .follow)
        XCTAssertEqual(LocationButtonRule.trackingAfterCompassTap(.followWithHeading, isTilted: true), .off)
        XCTAssertEqual(LocationButtonRule.trackingAfterCompassTap(.follow, isTilted: true), .off)
        XCTAssertEqual(LocationButtonRule.trackingAfterCompassTap(.off, isTilted: true), .off)
    }

    func testMapKitModes() {
        for tracking in [LocationTracking.off, .follow, .followWithHeading] {
            XCTAssertEqual(LocationTracking(tracking.mapKit), tracking)
        }
        XCTAssertEqual(LocationTracking.follow.mapKit, .follow)
        XCTAssertEqual(LocationTracking.off.mapKit, .none)
    }

    @MainActor
    func testTrackingChangeFromMapUpdatesButton() {
        // Posun prstem: mapa hlasi .none a tlacitko se vrati na prazdnou sipku.
        let location = MyLocation.shared
        location.trackingChanged(.follow)
        XCTAssertEqual(location.tracking, .follow)
        location.trackingChanged(.off)
        XCTAssertEqual(location.tracking, .off)
    }
}
