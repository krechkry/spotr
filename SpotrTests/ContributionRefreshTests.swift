import XCTest
@testable import Spotr

/// Body a zebricek po hromadnem nahrani (od 2026-12-07): kdy se body prepocitaji samy a kdy se
/// otevreny zebricek nacte znovu.
final class ContributionRefreshTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    func testOneUploadWaitsForQuiet() {
        var timer = ContributionRefreshTimer()
        XCTAssertFalse(timer.isWaiting)
        XCTAssertEqual(timer.changed(at: start), at(ContributionRefreshRule.quiet))
        XCTAssertTrue(timer.isWaiting)
    }

    func testEachUploadPushesTheRefreshLater() {
        var timer = ContributionRefreshTimer()
        _ = timer.changed(at: start)
        XCTAssertEqual(timer.changed(at: at(5)), at(5 + ContributionRefreshRule.quiet))
    }

    /// Stovky spotu za sebou: body se prepocitaji i behem nahravani, nejdyl po `maxWait`.
    func testLongUploadRefreshesAfterMaxWait() {
        var timer = ContributionRefreshTimer()
        var fire = timer.changed(at: start)
        for second in stride(from: 2.0, through: 60, by: 2) {
            fire = timer.changed(at: at(second))
        }
        XCTAssertEqual(fire, at(60))
        XCTAssertLessThanOrEqual(timer.changed(at: at(40)), at(ContributionRefreshRule.maxWait))
    }

    func testFireIsNeverInThePast() {
        var timer = ContributionRefreshTimer()
        _ = timer.changed(at: start)
        XCTAssertEqual(timer.changed(at: at(100)), at(100))
    }

    func testRoundEndRefreshesSoonAndOnceMore() {
        var timer = ContributionRefreshTimer()
        _ = timer.changed(at: start)
        XCTAssertEqual(timer.changed(at: at(1), roundFinished: true), at(1 + ContributionRefreshRule.afterRound))
        // Druhy prepocet: CloudKit nove zaznamy v dotazech ukaze az za chvili.
        XCTAssertEqual(timer.fired(), ContributionRefreshRule.settle)
        XCTAssertFalse(timer.isWaiting)
        XCTAssertNil(timer.fired())
    }

    func testRefreshDuringUploadHasNoFollowUp() {
        var timer = ContributionRefreshTimer()
        _ = timer.changed(at: start)
        XCTAssertNil(timer.fired())
        // Po prepoctu se ceka znovu od dalsi zmeny.
        XCTAssertEqual(timer.changed(at: at(50)), at(50 + ContributionRefreshRule.quiet))
    }

    func testQuietIsShorterThanMaxWait() {
        XCTAssertLessThan(ContributionRefreshRule.afterRound, ContributionRefreshRule.quiet)
        XCTAssertLessThan(ContributionRefreshRule.quiet, ContributionRefreshRule.maxWait)
    }

    func testLeaderboardReloadsOnlyOnNewerVersion() {
        XCTAssertTrue(LeaderboardRefresh.shouldReload(shown: 2, current: 3))
        XCTAssertFalse(LeaderboardRefresh.shouldReload(shown: 3, current: 3))
        XCTAssertFalse(LeaderboardRefresh.shouldReload(shown: 4, current: 3))
    }

    func testUploadingRowOnlyWhileSomethingIsLeft() {
        XCTAssertTrue(LeaderboardRefresh.showsUploading(backlog: 12))
        XCTAssertFalse(LeaderboardRefresh.showsUploading(backlog: 0))
    }

    func testUploadingTextInCzech() {
        Loc.testLanguage = "cs"
        defer { Loc.testLanguage = nil }
        let text = Loc.string("Uploading, \(CountText.spots(3)) left. Your points will keep coming.")
        XCTAssertEqual(text, "Nahrává se, zbývá \(CountText.spots(3)). Body ještě přibydou.")
        XCTAssertTrue(text.contains("3"))
    }
}
