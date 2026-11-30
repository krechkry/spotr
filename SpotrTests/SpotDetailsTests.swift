import XCTest
@testable import Spotr

/// Podrobnosti vyplnovane rovnou pri pridavani spotu (2026-11-30).
final class SpotDetailsTests: XCTestCase {
    func testCompletenessWhileAdding() {
        var details = SpotDetails()
        // Nazev se doplni sam, fotka je: chybi typ, popis, vyhazovani, nejlepsi doba.
        XCTAssertEqual(details.completeness(hasPhoto: true).filled, 2)
        XCTAssertEqual(details.completeness(hasPhoto: false).filled, 1)

        details.type = .drop
        details.note = "  Sraz z rampy  "
        details.bust = .chill
        details.bestTime = "nedele rano"
        let full = details.completeness(hasPhoto: true)
        XCTAssertTrue(full.isComplete)
        XCTAssertEqual(full.filled, full.total)
        // Mezery se nepocitaji jako vyplnene.
        XCTAssertFalse(SpotDetails(note: "   ").completeness(hasPhoto: true).items.first { $0.id == "description" }!.isFilled)
    }

    func testApplyWritesEverythingButMainType() {
        let spot = Spot(name: "Test", type: .curvedWallride, latitude: 50, longitude: 14)
        var details = SpotDetails(type: .curvedWallride)
        details.extraTypes = [.bank, .curvedWallride, .drop]
        details.note = "  Hladky beton \n"
        details.bust = .sometimes
        details.bestTime = " vecer "
        details.apply(to: spot)
        XCTAssertEqual(spot.allTypes, [.curvedWallride, .bank, .drop])
        XCTAssertEqual(spot.note, "Hladky beton")
        XCTAssertEqual(spot.bust, .sometimes)
        XCTAssertEqual(spot.bestTime, "vecer")
        XCTAssertTrue(SpotCompleteness(spot: spot).items.first { $0.id == "bust" }!.isFilled)
    }
}
