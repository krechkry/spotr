import XCTest
import CoreLocation
@testable import Spotr

/// Posun pinu v uprave spotu (`PinMoveRule`, od 2026-12-05).
final class SpotLocationTests: XCTestCase {
    private let letna = CLLocationCoordinate2D(latitude: 50.0975, longitude: 14.4233)

    /// O tolik metru na sever.
    private func north(_ meters: Double) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: letna.latitude + meters / 111_195, longitude: letna.longitude)
    }

    func testOnlyMySpotsCanMove() {
        // Muj spot (i z importu, zverejneny nebo v crew) ano, cizi verejny ne.
        XCTAssertTrue(PinMoveRule.canMove(isCommunity: false))
        XCTAssertFalse(PinMoveRule.canMove(isCommunity: true))
    }

    func testTinyMoveIsNoChange() {
        XCTAssertNil(PinMoveRule.moved(from: letna, to: letna))
        XCTAssertNil(PinMoveRule.moved(from: letna, to: north(0.2)))
        let moved = PinMoveRule.moved(from: letna, to: north(20))
        XCTAssertNotNil(moved)
        XCTAssertEqual(moved?.latitude ?? 0, north(20).latitude, accuracy: 1e-9)
    }

    func testSmallMoveKeepsVerified() {
        XCTAssertTrue(PinMoveRule.keepsVerified(wasVerified: true, from: letna, to: north(30)))
        XCTAssertTrue(PinMoveRule.keepsVerified(wasVerified: true, from: letna, to: north(95)))
    }

    func testBigMoveDropsVerified() {
        XCTAssertFalse(PinMoveRule.keepsVerified(wasVerified: true, from: letna, to: north(150)))
        XCTAssertFalse(PinMoveRule.keepsVerified(wasVerified: true, from: letna, to: north(5_000)))
    }

    func testNeverVerifiedStaysUnverified() {
        XCTAssertFalse(PinMoveRule.keepsVerified(wasVerified: false, from: letna, to: north(10)))
    }
}
