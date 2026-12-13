import XCTest
@testable import Spotr

/// Pin otevrene karty doprostred volne mapy nad kartou (od verze 1.2).
final class MapCenteringTests: XCTestCase {

    func testTargetIsMiddleOfFreeMap() {
        // Lista konci na 145, karta zacina na 407: stred 276, hrot o kousek niz (ikonka je nad nim).
        let target = MapCentering.target(top: 145, cardTop: 407, width: 402)
        XCTAssertEqual(target?.x, 201)
        XCTAssertEqual(target?.y, 276 + MapCentering.pinLift)
    }

    func testNoTargetWhenCardCoversMap() {
        // Karta vytazena skoro nahoru: neni kam pin dat.
        XCTAssertNil(MapCentering.target(top: 145, cardTop: 200, width: 402))
        XCTAssertNil(MapCentering.target(top: 0, cardTop: 500, width: 0))
        // Zaporny horni okraj se bere jako 0.
        XCTAssertEqual(MapCentering.target(top: -20, cardTop: 400, width: 400)?.y, 200 + MapCentering.pinLift)
    }

    func testShift() {
        let target = CGPoint(x: 200, y: 300)
        // Pin vpravo dole: stred mapy se posune doprava dolu o stejny kus.
        let shift = MapCentering.shift(pin: CGPoint(x: 350, y: 520), target: target)
        XCTAssertEqual(shift?.dx, 150)
        XCTAssertEqual(shift?.dy, 220)
        // Skoro na miste: nic.
        XCTAssertNil(MapCentering.shift(pin: CGPoint(x: 203, y: 302), target: target))
        XCTAssertNil(MapCentering.shift(pin: CGPoint(x: CGFloat.nan, y: 302), target: target))
    }
}
