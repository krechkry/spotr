import XCTest
@testable import Spotr

/// Testy seskupeni vic fotek do spotu podle polohy.
final class PhotoGrouperTests: XCTestCase {
    /// Bod posunuty o dany pocet metru na sever a na vychod od Prahy.
    private func item(_ north: Double, _ east: Double, minute: Int? = nil) -> PhotoGrouper.Item {
        let lat = 50.08 + north / 111_320
        let lon = 14.42 + east / (111_320 * cos(50.08 * .pi / 180))
        return PhotoGrouper.Item(latitude: lat, longitude: lon, date: minute.map { Date(timeIntervalSince1970: Double($0) * 60) })
    }

    func testCloseAnglesAreOneSpot() {
        let result = PhotoGrouper.group([item(0, 0), item(12, 5), item(-8, 10)])
        XCTAssertEqual(result.groups, [[0, 1, 2]])
        XCTAssertTrue(result.withoutLocation.isEmpty)
    }

    func testDistantPhotosAreSeparateSpots() {
        let result = PhotoGrouper.group([item(0, 0), item(0, 80), item(200, 0)])
        XCTAssertEqual(result.groups.count, 3)
    }

    /// Krystofuv priklad: 25 spotu, k 7 z nich jeste druhy uhel = 32 fotek, 25 spotu.
    func testTwentyFiveSpotsWithSevenSecondAngles() {
        var items: [PhotoGrouper.Item] = []
        for s in 0..<25 { items.append(item(Double(s) * 120, 0, minute: s * 10)) }
        for s in 0..<7 { items.append(item(Double(s) * 120 + 10, 8, minute: 500 + s)) }
        let result = PhotoGrouper.group(items)
        XCTAssertEqual(result.groups.count, 25)
        XCTAssertEqual(result.groups.filter { $0.count == 2 }.count, 7)
    }

    /// Spoty kazdych 20 m podel ulice se nesmi spojit do jednoho dlouheho retezu.
    func testNoChainingAlongStreet() {
        let items = (0..<10).map { item(0, Double($0) * 20) }
        let result = PhotoGrouper.group(items)
        XCTAssertGreaterThan(result.groups.count, 3)
        XCTAssertTrue(result.groups.allSatisfy { $0.count <= 3 })
    }

    func testPhotosWithoutLocationStayApart() {
        let noGPS = PhotoGrouper.Item(latitude: nil, longitude: nil, date: nil)
        let result = PhotoGrouper.group([noGPS, item(0, 0), noGPS])
        XCTAssertEqual(result.groups, [[1]])
        XCTAssertEqual(result.withoutLocation, [0, 2])
    }

    func testOrderedByTime() {
        let result = PhotoGrouper.group([item(0, 0, minute: 30), item(500, 0, minute: 10)])
        XCTAssertEqual(result.groups, [[1], [0]])
    }

    // MARK: Pocty a texty v obou jazycich (plural varianty v Shared/Localizable.xcstrings)

    override func tearDown() {
        Loc.testLanguage = nil
        super.tearDown()
    }

    func testCzechCount() {
        Loc.testLanguage = "cs"
        XCTAssertEqual(CountText.photos(1), "1 fotka")
        XCTAssertEqual(CountText.photos(3), "3 fotky")
        XCTAssertEqual(CountText.photos(32), "32 fotek")
        XCTAssertEqual(CountText.spots(1), "1 spot")
        XCTAssertEqual(CountText.spots(4), "4 spoty")
        XCTAssertEqual(CountText.spots(25), "25 spotů")
    }

    func testEnglishCount() {
        Loc.testLanguage = "en"
        XCTAssertEqual(CountText.photos(1), "1 photo")
        XCTAssertEqual(CountText.photos(3), "3 photos")
        XCTAssertEqual(CountText.spots(1), "1 spot")
        XCTAssertEqual(CountText.spots(25), "25 spots")
    }

    func testSaveTitle() {
        Loc.testLanguage = "cs"
        XCTAssertEqual(BatchAddView.saveTitle(adding: 25, merging: 0), "Uložit 25 spotů")
        XCTAssertEqual(BatchAddView.saveTitle(adding: 0, merging: 2), "Doplnit fotky k 2 spotům")
        XCTAssertEqual(BatchAddView.saveTitle(adding: 0, merging: 1), "Doplnit fotky k 1 spotu")
        XCTAssertEqual(BatchAddView.saveTitle(adding: 1, merging: 2), "Uložit 1 spot, doplnit 2")
        XCTAssertEqual(BatchAddView.saveTitle(adding: 0, merging: 0), "Pokračovat")
    }

    func testEnglishSaveTitle() {
        Loc.testLanguage = "en"
        XCTAssertEqual(BatchAddView.saveTitle(adding: 25, merging: 0), "Save 25 spots")
        XCTAssertEqual(BatchAddView.saveTitle(adding: 0, merging: 1), "Add photos to 1 spot")
        XCTAssertEqual(BatchAddView.saveTitle(adding: 0, merging: 2), "Add photos to 2 spots")
        XCTAssertEqual(BatchAddView.saveTitle(adding: 1, merging: 2), "Save 1 spot, add photos to 2")
        XCTAssertEqual(BatchAddView.saveTitle(adding: 0, merging: 0), "Continue")
    }

    /// Kazdy cesky preklad v katalogu ma stejne zastupne znaky (%lld, %@) jako anglicky klic
    /// a v textech neni dlouha pomlcka.
    func testCatalogPlaceholders() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "cs", withExtension: "lproj"))
        let strings = try XCTUnwrap(NSDictionary(contentsOf: url.appendingPathComponent("Localizable.strings")) as? [String: String])
        XCTAssertGreaterThan(strings.count, 150)
        func placeholders(_ s: String) -> [String] {
            let regex = try! NSRegularExpression(pattern: "%(?:\\d+\\$)?(lld|@)")
            return regex.matches(in: s, range: NSRange(s.startIndex..., in: s))
                .map { String(s[Range($0.range(at: 1), in: s)!]) }
                .sorted()
        }
        for (key, value) in strings {
            XCTAssertEqual(placeholders(key), placeholders(value), "\(key) -> \(value)")
            XCTAssertFalse(value.contains("\u{2014}"), value)
        }
    }
}
