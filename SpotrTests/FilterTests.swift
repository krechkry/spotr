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
        filter.togglePrivate()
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

    func testPublicAndPrivate() {
        var filter = SpotFilter()
        // Vychozi: obe zapnute, filtr neni aktivni a projde vsechno.
        XCTAssertTrue(filter.showPublic && filter.showPrivate)
        XCTAssertFalse(filter.isActive)
        XCTAssertTrue(filter.matches(types: [.bank], isSample: false, source: "", isPublic: true))
        XCTAssertTrue(filter.matches(types: [.bank], isSample: false, source: "", isPublic: false))

        // Jen verejne: soukrome a ukazkove spoty zmizi.
        XCTAssertTrue(filter.togglePrivate())
        XCTAssertTrue(filter.isActive)
        XCTAssertEqual(filter.activeCount, 1)
        XCTAssertTrue(filter.matches(types: [.bank], isSample: false, source: SpotSource.communityKey, isPublic: true))
        XCTAssertFalse(filter.matches(types: [.bank], isSample: false, source: "", isPublic: false))
        XCTAssertFalse(filter.matches(types: [.bank], isSample: true, source: SpotSource.sampleKey))

        // Posledni zapnutou vypnout nejde.
        XCTAssertFalse(filter.togglePublic())
        XCTAssertTrue(filter.showPublic)

        // Jen soukrome.
        filter.togglePrivate()
        filter.togglePublic()
        XCTAssertFalse(filter.showPublic)
        XCTAssertFalse(filter.togglePrivate())
        XCTAssertTrue(filter.matches(types: [.bank], isSample: false, source: "", isPublic: false))
        XCTAssertFalse(filter.matches(types: [.bank], isSample: false, source: "", isPublic: true))
    }

    func testPublicAndPrivateWithSpots() {
        var filter = SpotFilter()
        filter.togglePublic()
        let mine = Spot(name: "Moje", type: .gap, latitude: 0, longitude: 0)
        let published = Spot(name: "Zverejneny", type: .gap, latitude: 0, longitude: 0)
        published.publishedAt = Date()
        let other = Spot(name: "Cizi", type: .gap, latitude: 0, longitude: 0)
        other.isCommunity = true
        XCTAssertTrue(filter.matches(mine))
        XCTAssertFalse(filter.matches(published))
        XCTAssertFalse(filter.matches(other))

        filter = SpotFilter()
        filter.togglePrivate()
        XCTAssertFalse(filter.matches(mine))
        XCTAssertTrue(filter.matches(published))
        XCTAssertTrue(filter.matches(other))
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

        // Verejne / Soukrome se pamatuje taky.
        var onlyPublic = filter
        onlyPublic.togglePrivate()
        onlyPublic.save(to: defaults)
        XCTAssertEqual(SpotFilter.load(from: defaults), onlyPublic)

        // Filtr ulozeny starsi verzi (bez novych voleb) jde porad nacist.
        defaults.set(Data(#"{"types":["gap"],"onlyMine":false,"sources":[]}"#.utf8), forKey: "mapFilter")
        XCTAssertEqual(SpotFilter.load(from: defaults).types, [.gap])

        // Stara pole Jen moje, Nove a Top (do 2026-12-02) se ignoruji, Verejne i Soukrome jsou zapnute.
        defaults.set(Data(#"{"types":["gap"],"onlyMine":true,"onlyNew":true,"onlyTop":true,"sources":["x"]}"#.utf8), forKey: "mapFilter")
        let old = SpotFilter.load(from: defaults)
        XCTAssertEqual(old.types, [.gap])
        XCTAssertEqual(old.sources, ["x"])
        XCTAssertTrue(old.showPublic && old.showPrivate)
        XCTAssertEqual(old.activeCount, 2)

        // Obe vypnute (rozbity zaznam) = obe zapnute, jinak by mapa byla prazdna.
        defaults.set(Data(#"{"showPublic":false,"showPrivate":false}"#.utf8), forKey: "mapFilter")
        XCTAssertEqual(SpotFilter.load(from: defaults), SpotFilter())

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
