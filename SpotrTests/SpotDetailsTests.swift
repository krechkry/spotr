import XCTest
@testable import Spotr

/// Podrobnosti vyplnovane rovnou pri pridavani spotu (2026-11-30).
final class SpotDetailsTests: XCTestCase {
    func testCompletenessWhileAdding() {
        var details = SpotDetails()
        // Vychozi: vyhazovani "Nevim", nejlepsi doba "Pres den".
        XCTAssertEqual(details.bust, .unknown)
        XCTAssertEqual(details.bestTimeTags, [.daytime])
        // Nazev se doplni sam, nejlepsi doba je predvyplnena, fotka je: chybi typ a popis.
        XCTAssertEqual(details.completeness(hasPhoto: true).filled, 3)
        XCTAssertEqual(details.completeness(hasPhoto: false).filled, 2)
        XCTAssertFalse(details.completeness(hasPhoto: true).isReady)

        details.type = .drop
        // Fotka, nazev a typ: hotovy spot, i bez popisu.
        XCTAssertTrue(details.completeness(hasPhoto: true).isReady)
        XCTAssertFalse(details.completeness(hasPhoto: false).isReady)
        details.note = "  Sraz z rampy  "
        let full = details.completeness(hasPhoto: true)
        XCTAssertTrue(full.isComplete)
        XCTAssertEqual(full.filled, full.total)
        // Mezery se nepocitaji jako vyplnene.
        XCTAssertFalse(SpotDetails(note: "   ").completeness(hasPhoto: true).items.first { $0.id == "description" }!.isFilled)
        // Bez nejlepsi doby (odtuknuta) je to bonus, ne povinne.
        details.bestTimeTags = []
        XCTAssertTrue(details.completeness(hasPhoto: true).isReady)
        XCTAssertFalse(details.completeness(hasPhoto: true).isComplete)
    }

    func testDefaultBestTimeOnlyForNewSpots() {
        // Spot z importu nebo stary spot vychozi dobu nedostane.
        let spot = Spot(name: "Stary", type: .boxFlat, latitude: 50, longitude: 14)
        XCTAssertFalse(spot.hasBestTime)
        XCTAssertEqual(spot.bust, .unknown)
        // Novy spot z appky ji dostane z formulare.
        SpotDetails(type: .boxFlat).apply(to: spot)
        XCTAssertEqual(spot.bestTimeTags, [.daytime])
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
        // Vyhazovani se do vyplneni nepocita ("Nevim" staci).
        XCTAssertNil(SpotCompleteness(spot: spot).items.first { $0.id == "bust" })
    }
}
