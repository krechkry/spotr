import XCTest
@testable import Spotr

final class MapLegendTests: XCTestCase {
    func testTapCyclesThroughThreeModes() {
        XCTAssertEqual(LegendMode.basic.next, .detail)
        XCTAssertEqual(LegendMode.detail.next, .mini)
        XCTAssertEqual(LegendMode.mini.next, .basic)
    }

    func testRestoreKeepsSavedModeAndConvertsOldSetting() {
        XCTAssertEqual(LegendMode.restore(saved: "detail", oldOpen: false), .detail)
        XCTAssertEqual(LegendMode.restore(saved: nil, oldOpen: false), .mini)
        XCTAssertEqual(LegendMode.restore(saved: nil, oldOpen: true), .basic)
        XCTAssertEqual(LegendMode.restore(saved: nil, oldOpen: nil), .basic)
        XCTAssertEqual(LegendMode.restore(saved: "nesmysl", oldOpen: nil), .basic)
    }

    func testColumnsKeepEveryTypeOnceAndCategoriesTogether() {
        let columns = LegendMode.columns(extraRight: 2)
        XCTAssertEqual(Set(columns.left + columns.right), Set(SpotType.allCases))
        XCTAssertEqual(columns.left.count + columns.right.count, SpotType.allCases.count)
        let leftCats = Set(columns.left.map(\.category))
        let rightCats = Set(columns.right.map(\.category))
        XCTAssertTrue(leftCats.isDisjoint(with: rightCats))
        XCTAssertLessThanOrEqual(abs(columns.left.count - (columns.right.count + 2)), 3)
    }
}
