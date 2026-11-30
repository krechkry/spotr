import XCTest
@testable import Spotr

/// Testy filtru spotu na mape (krok 1.5).
final class FilterTests: XCTestCase {
    func testEmptyFilterShowsEverything() {
        let filter = SpotFilter()
        XCTAssertFalse(filter.isActive)
        XCTAssertTrue(filter.matches(types: [.gap], isSample: true, source: SpotSource.sampleKey))
    }

    func testCategoryToggle() {
        var filter = SpotFilter()
        filter.toggle(.rail)
        XCTAssertEqual(filter.types, [.railFlat, .railDown])
        XCTAssertEqual(filter.selection(of: .rail), .all)
        XCTAssertEqual(filter.activeCount, 1)
        XCTAssertTrue(filter.matches(types: [.railDown], isSample: false, source: ""))
        XCTAssertFalse(filter.matches(types: [.stairs], isSample: false, source: ""))

        // Jen jeden typ z kategorie = castecne vybrana, dalsi tuknuti vybere celou.
        filter.toggle(.railDown)
        XCTAssertEqual(filter.selection(of: .rail), .some)
        filter.toggle(.rail)
        XCTAssertEqual(filter.selection(of: .rail), .all)
        filter.toggle(.rail)
        XCTAssertFalse(filter.isActive)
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
        filter.toggle(.drop)
        filter.onlyMine = true
        filter.toggleSource("Google My Maps: Test")
        filter.save(to: defaults)
        XCTAssertEqual(SpotFilter.load(from: defaults), filter)

        // Prazdny filtr se neuklada, po zruseni je zase videt vse.
        SpotFilter().save(to: defaults)
        XCTAssertEqual(SpotFilter.load(from: defaults), SpotFilter())

        // Rozbita data = prazdny filtr, ne pad appky.
        defaults.set(Data("nesmysl".utf8), forKey: "mapFilter")
        XCTAssertEqual(SpotFilter.load(from: defaults), SpotFilter())
        defaults.removePersistentDomain(forName: "FilterTests")
    }

    func testEveryTypeHasCategory() {
        let all = SpotCategory.allCases.flatMap(\.types)
        XCTAssertEqual(Set(all), Set(SpotType.allCases))
        XCTAssertEqual(all.count, SpotType.allCases.count)
    }
}
