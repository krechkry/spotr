import XCTest
@testable import Spotr

/// Testy spravce importu (Moje importy v menu, 2026-12-02).
final class ImportLibraryTests: XCTestCase {
    private func spot(_ source: String, daysAgo: Double? = nil, sample: Bool = false, community: Bool = false) -> Spot {
        let spot = Spot(name: "X", type: .gap, latitude: 0, longitude: 0, isSample: sample)
        spot.importSource = source
        spot.isCommunity = community
        if let daysAgo { spot.importedAt = Date(timeIntervalSince1970: 1_000_000 - daysAgo * 86_400) }
        return spot
    }

    func testSummariesNewestFirst() {
        let spots = [
            spot("Google My Maps: A", daysAgo: 10), spot("Google My Maps: A", daysAgo: 2),
            spot("b.gpx", daysAgo: 5), spot("c.kml"), spot(""),
            spot("Sample", sample: true), spot("Cizi", community: true),
        ]
        let list = ImportLibrary.summaries(of: spots)
        XCTAssertEqual(list.map(\.name), ["Google My Maps: A", "b.gpx", "c.kml"])
        XCTAssertEqual(list.first?.count, 2)
        // Datum je posledni import do zdroje.
        XCTAssertEqual(list.first?.importedAt, Date(timeIntervalSince1970: 1_000_000 - 2 * 86_400))
        XCTAssertNil(list.last?.importedAt)
    }

    func testDeletionKeepsPublishedCrewAndListed() {
        let plain = spot("a.gpx")
        let published = spot("a.gpx")
        published.publishedAt = Date()
        let crew = spot("a.gpx")
        crew.zoneName = "crew-123"
        let listed = spot("a.gpx")
        let plan = ImportLibrary.deletionPlan([plain, published, crew, listed], listedIDs: [listed.id])
        XCTAssertEqual(plan.delete.map(\.id), [plain.id])
        XCTAssertEqual(plan.keep.count, 3)
        XCTAssertEqual(ImportLibrary.keepReason(published, listedIDs: []), .published)
        XCTAssertEqual(ImportLibrary.keepReason(crew, listedIDs: []), .crew)
        XCTAssertEqual(ImportLibrary.keepReason(listed, listedIDs: [listed.id]), .list)
        XCTAssertNil(ImportLibrary.keepReason(plain, listedIDs: []))
    }

    func testOnlySpotsOfTheImport() {
        let a = spot("a.gpx"), b = spot("b.gpx"), other = spot("a.gpx", community: true)
        XCTAssertEqual(ImportLibrary.spots(of: "a.gpx", in: [a, b, other]).map(\.id), [a.id])
    }

    func testCleanName() {
        XCTAssertEqual(ImportLibrary.cleanName("  Praha\nstreet  "), "Praha street")
        XCTAssertEqual(ImportLibrary.cleanName("   "), "")
        XCTAssertEqual(ImportLibrary.cleanName(String(repeating: "a", count: 300)).count, TextKind.importName.limit)
    }

    func testHideAndShowSource() {
        let all = [SpotSource.appKey, "a.gpx", "b.gpx"]
        var filter = SpotFilter()
        XCTAssertFalse(filter.isSourceHidden("a.gpx"))

        // Schovat = vybrat vsechny ostatni zdroje.
        XCTAssertTrue(filter.hideSource("a.gpx", allKeys: all))
        XCTAssertEqual(filter.sources, [SpotSource.appKey, "b.gpx"])
        XCTAssertTrue(filter.isSourceHidden("a.gpx"))
        XCTAssertFalse(filter.matches(types: [.gap], isSample: false, source: "a.gpx"))
        XCTAssertTrue(filter.matches(types: [.gap], isSample: false, source: "b.gpx"))

        // Ukazat zpet: vsechny vybrane = filtr zdroju pryc.
        filter.showSource("a.gpx", allKeys: all)
        XCTAssertTrue(filter.sources.isEmpty)
        XCTAssertFalse(filter.isActive)

        // Byl vybrany jen tenhle zdroj: po schovani ostatni.
        filter.toggleSource("a.gpx")
        filter.hideSource("a.gpx", allKeys: all)
        XCTAssertEqual(filter.sources, [SpotSource.appKey, "b.gpx"])

        // Jediny zdroj schovat nejde (mapa by byla prazdna).
        var single = SpotFilter()
        XCTAssertFalse(single.hideSource("a.gpx", allKeys: ["a.gpx"]))
        XCTAssertTrue(single.sources.isEmpty)
    }

    func testRenameAndForgetSource() {
        var filter = SpotFilter()
        filter.toggleSource("a.gpx")
        filter.toggleSource("b.gpx")
        filter.renameSource("a.gpx", to: "Praha")
        XCTAssertEqual(filter.sources, ["Praha", "b.gpx"])
        filter.forgetSource("b.gpx")
        XCTAssertEqual(filter.sources, ["Praha"])
        filter.forgetSource("Praha")
        XCTAssertFalse(filter.isActive)
    }
}
