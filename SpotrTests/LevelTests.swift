import XCTest
@testable import Spotr

/// Level jezdce: tydenni strop, okno 52 tydnu, tydny v rade, posledni 4 tydny.
final class LevelTests: XCTestCase {
    /// Stred tydne (streda v poledne UTC), at hranice tydnu nedela potize.
    private let now = Date(timeIntervalSinceReferenceDate: 1_000 * 7 * 86_400 + 2.5 * 86_400)
    private let week: TimeInterval = 7 * 86_400

    private func event(weeksAgo: Double, _ points: Int) -> ContributionEvent {
        ContributionEvent(date: now.addingTimeInterval(-weeksAgo * week), points: points)
    }

    func testThresholds() {
        XCTAssertEqual(RiderLevel.threshold(level: 1), 0)
        XCTAssertEqual(RiderLevel.threshold(level: 2), 10)
        XCTAssertEqual(RiderLevel.threshold(level: 5), 100)
        XCTAssertEqual(RiderLevel.level(forXP: 0), 1)
        XCTAssertEqual(RiderLevel.level(forXP: 10), 2, "Prvni spot da hned level 2")
        XCTAssertEqual(RiderLevel.level(forXP: 29), 2)
        XCTAssertEqual(RiderLevel.level(forXP: 30), 3)
        XCTAssertEqual(RiderLevel.level(forXP: 450), 10)
    }

    func testBigImportIsCappedPerWeek() {
        // 3211 spotu z Google najednou: 32 110 bodu, ale jen jeden tyden.
        let importer = RiderLevel.compute([event(weeksAgo: 0, 32_110)], now: now)
        XCTAssertEqual(importer.xp, RiderLevel.weeklyCap)
        // Jeden spot tydne po pul roce: 26 tydnu po 10 bodech.
        let regular = RiderLevel.compute((0..<26).map { event(weeksAgo: Double($0), 10) }, now: now)
        XCTAssertEqual(regular.xp, 260)
        XCTAssertGreaterThan(regular.level, importer.level, "Pravidelnost vyhrava nad jednim importem")
        XCTAssertEqual(regular.streak, 26)
    }

    func testOldWeeksFallOut() {
        let level = RiderLevel.compute([event(weeksAgo: 60, 100), event(weeksAgo: 10, 40)], now: now)
        XCTAssertEqual(level.xp, 40, "Starsi nez 52 tydnu se nepocita, level pomalu klesa")
        XCTAssertEqual(level.activeWeeks, 1)
        XCTAssertEqual(level.streak, 0)
        XCTAssertEqual(level.recentXP, 0)
    }

    func testStreakSurvivesCurrentWeekWithoutContribution() {
        let level = RiderLevel.compute([event(weeksAgo: 1, 10), event(weeksAgo: 2, 10), event(weeksAgo: 4, 10)], now: now)
        XCTAssertEqual(level.streak, 2, "Tento tyden jeste bezi, rada se neprerusi")
        let broken = RiderLevel.compute([event(weeksAgo: 2, 10)], now: now)
        XCTAssertEqual(broken.streak, 0)
    }

    func testRecentXPAndProgress() {
        let level = RiderLevel.compute([event(weeksAgo: 0, 30), event(weeksAgo: 3, 150), event(weeksAgo: 4, 50)], now: now)
        XCTAssertEqual(level.recentXP, 130)
        XCTAssertEqual(level.xp, 180)
        XCTAssertEqual(level.level, 6)
        XCTAssertEqual(level.xpToNext, 210 - 180)
        XCTAssertEqual(level.progress, 30.0 / 60.0, accuracy: 0.001)
    }

    func testFutureDatesCountAsThisWeek() {
        let level = RiderLevel.compute([event(weeksAgo: -3, 10)], now: now)
        XCTAssertEqual(level.xp, 10)
        XCTAssertEqual(level.streak, 1)
    }
}
