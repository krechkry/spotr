import XCTest
@testable import Spotr

/// Testy filtru spotu na mape (krok 1.5).
final class FilterTests: XCTestCase {
    func testEmptyFilterShowsEverything() {
        let filter = SpotFilter()
        XCTAssertFalse(filter.isActive)
        XCTAssertTrue(filter.matches(types: [.gap], isSample: true, source: SpotSource.sampleKey))
    }

    func testTypeToggle() {
        var filter = SpotFilter()
        filter.toggle(.railFlat)
        XCTAssertEqual(filter.types, [.railFlat])
        XCTAssertEqual(filter.activeCount, 1)
        XCTAssertTrue(filter.matches(types: [.railFlat], isSample: false, source: ""))
        // Vsechny typy jsou si rovny: rail neukaze handrail, i kdyz maji stejnou barvu.
        XCTAssertFalse(filter.matches(types: [.railDown], isSample: false, source: ""))
        XCTAssertFalse(filter.matches(types: [.stairs], isSample: false, source: ""))

        // Dalsi typ se prida, kazdy se pocita zvlast.
        filter.toggle(.railDown)
        XCTAssertEqual(filter.activeCount, 2)
        XCTAssertTrue(filter.matches(types: [.railDown], isSample: false, source: ""))

        // Opakovane tuknuti typ odebere.
        filter.toggle(.railFlat)
        filter.toggle(.railDown)
        XCTAssertFalse(filter.isActive)
        XCTAssertEqual(filter.activeCount, 0)
    }

    func testActiveCountAddsEverything() {
        var filter = SpotFilter()
        filter.toggle(.gap)
        filter.toggle(.bank)
        filter.onlyMine = true
        filter.toggleSource("Google My Maps: Test")
        XCTAssertEqual(filter.activeCount, 4)
    }

    func testExtraTypesCount() {
        var filter = SpotFilter()
        filter.toggle(.stairs)
        // Rail se schody jako dalsim typem projde.
        XCTAssertTrue(filter.matches(types: [.railDown, .stairs], isSample: false, source: ""))
        XCTAssertFalse(filter.matches(types: [.railDown], isSample: false, source: ""))
    }

    func testOnlyMineHidesSamples() {
        var filter = SpotFilter()
        filter.onlyMine = true
        XCTAssertFalse(filter.matches(types: [.bank], isSample: true, source: SpotSource.sampleKey))
        XCTAssertTrue(filter.matches(types: [.bank], isSample: false, source: "Google My Maps: Test"))
        XCTAssertEqual(filter.activeCount, 1)
    }

    func testSources() {
        var filter = SpotFilter()
        filter.toggleSource(SpotSource.appKey)
        XCTAssertTrue(filter.matches(types: [.gap], isSample: false, source: SpotSource.appKey))
        XCTAssertFalse(filter.matches(types: [.gap], isSample: false, source: "Google My Maps: Test"))
        filter.toggleSource(SpotSource.appKey)
        XCTAssertFalse(filter.isActive)
    }

    func testFilterIsRemembered() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "FilterTests"))
        defaults.removePersistentDomain(forName: "FilterTests")
        XCTAssertEqual(SpotFilter.load(from: defaults), SpotFilter())

        var filter = SpotFilter()
        filter.toggle(.stairs)
        filter.toggle(.gap)
        filter.toggleSource("Google My Maps: Test")
        filter.save(to: defaults)
        XCTAssertEqual(SpotFilter.load(from: defaults), filter)

        // Od faze 3 je "Jen moje" zase v UI a pamatuje se (spolu s Nove a Top).
        var mine = filter
        mine.onlyMine = true
        mine.onlyTop = true
        mine.save(to: defaults)
        XCTAssertEqual(SpotFilter.load(from: defaults), mine)

        // Filtr ulozeny starsi verzi (bez novych voleb) jde porad nacist.
        defaults.set(Data(#"{"types":["gap"],"onlyMine":false,"sources":[]}"#.utf8), forKey: "mapFilter")
        XCTAssertEqual(SpotFilter.load(from: defaults).types, [.gap])

        // Prazdny filtr se neuklada, po zruseni je zase videt vse.
        SpotFilter().save(to: defaults)
        XCTAssertEqual(SpotFilter.load(from: defaults), SpotFilter())

        // Rozbita data = prazdny filtr, ne pad appky.
        defaults.set(Data("nesmysl".utf8), forKey: "mapFilter")
        XCTAssertEqual(SpotFilter.load(from: defaults), SpotFilter())
        defaults.removePersistentDomain(forName: "FilterTests")
    }

    func testEveryColorGroupHasType() {
        // Barevne skupiny jsou jen barva na mape, kazda ma aspon jeden typ.
        for group in SpotCategory.allCases {
            XCTAssertTrue(SpotType.allCases.contains { $0.category == group }, group.rawValue)
        }
    }
}
