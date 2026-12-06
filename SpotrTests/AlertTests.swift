import XCTest
@testable import Spotr

/// Centrum upozorneni: neprectene, vypnute druhy, opakovani, crew a misto v zebricku.
final class AlertTests: XCTestCase {
    private let spot = UUID()
    private let now = Date()

    private func rating(_ author: String, minutesAgo: Double) -> SpotrAlert {
        .rating(spotID: spot, authorID: author, actor: author, title: "Letná", stars: 4, date: now.addingTimeInterval(-minutesAgo * 60))
    }

    func testNewAlertsAreUnreadAndNewestFirst() {
        var feed = AlertFeed()
        let added = feed.add([rating("a", minutesAgo: 30), rating("b", minutesAgo: 5)], settings: AlertSettings())
        XCTAssertEqual(added.count, 2)
        XCTAssertEqual(feed.unreadCount(AlertSettings()), 2)
        XCTAssertEqual(feed.visible(AlertSettings()).map(\.actor), ["b", "a"])
    }

    func testSameEventIsNotAddedTwice() {
        var feed = AlertFeed()
        feed.add([rating("a", minutesAgo: 30)], settings: AlertSettings())
        feed.markAllRead()
        // Stejne hodnoceni pri dalsim nacteni (i se zmenenymi hvezdami) neni nove.
        let again = feed.add([.rating(spotID: spot, authorID: "a", actor: "a", title: "Letná", stars: 5, date: now)], settings: AlertSettings())
        XCTAssertTrue(again.isEmpty)
        XCTAssertEqual(feed.items.count, 1)
        XCTAssertEqual(feed.unreadCount(AlertSettings()), 0)
    }

    func testMarkAllReadClearsDot() {
        var feed = AlertFeed()
        feed.add([rating("a", minutesAgo: 1)], settings: AlertSettings())
        feed.markAllRead()
        XCTAssertEqual(feed.unreadCount(AlertSettings()), 0)
        XCTAssertEqual(feed.items.count, 1)
    }

    func testTapMarksOnlyThatOneAsSeen() {
        var feed = AlertFeed()
        feed.add([rating("a", minutesAgo: 10), rating("b", minutesAgo: 5)], settings: AlertSettings())
        let first = feed.items[0]
        feed.markRead(first.id)
        XCTAssertEqual(feed.unreadCount(AlertSettings()), 1)
        XCTAssertTrue(feed.items[0].isRead)
        XCTAssertFalse(feed.items[1].isRead)
    }

    func testDisabledKindIsHiddenAndComesBackRead() {
        var settings = AlertSettings()
        settings.set(.rating, on: false)
        var feed = AlertFeed()
        let photo = SpotrAlert.photoToApprove(photoID: "p1", spotID: spot, actor: "Ema", title: "Letná", date: now)
        let added = feed.add([rating("a", minutesAgo: 1), photo], settings: settings)
        XCTAssertEqual(added.map(\.kind), [.photoToApprove])
        XCTAssertEqual(feed.visible(settings).map(\.kind), [.photoToApprove])
        XCTAssertEqual(feed.unreadCount(settings), 1)
        // Po zapnuti je hodnoceni videt, ale ne jako nove.
        settings.set(.rating, on: true)
        XCTAssertEqual(feed.visible(settings).count, 2)
        XCTAssertEqual(feed.unreadCount(settings), 1)
    }

    func testMainSwitchHidesEverything() {
        var settings = AlertSettings()
        var feed = AlertFeed()
        feed.add([rating("a", minutesAgo: 1)], settings: settings)
        settings.isOn = false
        XCTAssertTrue(feed.visible(settings).isEmpty)
        XCTAssertEqual(feed.unreadCount(settings), 0)
        XCTAssertFalse(settings.allows(.crewJoined))
    }

    func testQuietAddIsRead() {
        var feed = AlertFeed()
        let added = feed.add([rating("a", minutesAgo: 1)], settings: AlertSettings(), quiet: true)
        XCTAssertTrue(added.isEmpty)
        XCTAssertEqual(feed.visible(AlertSettings()).count, 1)
        XCTAssertEqual(feed.unreadCount(AlertSettings()), 0)
    }

    func testFeedKeepsOnlyNewest() {
        var feed = AlertFeed()
        let many = (0..<(AlertFeed.limit + 20)).map { rating("r\($0)", minutesAgo: Double($0)) }
        feed.add(many, settings: AlertSettings())
        XCTAssertEqual(feed.items.count, AlertFeed.limit)
        XCTAssertEqual(feed.items.first?.actor, "r0")
    }

    func testReportsOnlyForModerators() {
        XCTAssertFalse(AlertKind.available(isModerator: false).contains(.report))
        XCTAssertTrue(AlertKind.available(isModerator: true).contains(.report))
    }

    func testSettingsSurviveSaving() throws {
        var settings = AlertSettings()
        settings.set(.crewJoined, on: false)
        let data = try JSONEncoder().encode(settings)
        XCTAssertEqual(try JSONDecoder().decode(AlertSettings.self, from: data), settings)
    }

    // MARK: Crew

    func testCrewSeenFirstTimeAnnouncesNobody() {
        XCTAssertTrue(CrewMembership.newMembers(current: ["owner", "kuba"], known: nil, me: "me").isEmpty)
    }

    func testCrewNewMemberWithoutMe() {
        let fresh = CrewMembership.newMembers(current: ["owner", "kuba", "ema", "me"], known: ["owner", "kuba"], me: "me")
        XCTAssertEqual(fresh, ["ema"])
    }

    // MARK: Zebricek

    func testRankCountsRidersAbove() {
        XCTAssertEqual(LeaderRank.rank(above: [], me: "me"), 1)
        // Blokovani v poradi nehraje roli: kazdy jezdec s vic body se pocita.
        XCTAssertEqual(LeaderRank.rank(above: ["a", "b", "c"], me: "me"), 4)
        XCTAssertEqual(LeaderRank.rank(above: ["a", "a", "me"], me: "me"), 2)
    }

    // MARK: Texty

    func testTextsHaveFallbacks() {
        Loc.testLanguage = "en"
        defer { Loc.testLanguage = nil }
        let alert = SpotrAlert.rating(spotID: spot, authorID: "x", actor: "", title: "", stars: 5, date: now)
        XCTAssertFalse(AlertText.title(alert).isEmpty)
        XCTAssertTrue(AlertText.detail(alert).contains("·"))
        let crew = SpotrAlert.crewJoined(crewID: UUID(), memberID: "m", actor: "Lucka", title: "Prague crew", date: now)
        XCTAssertEqual(AlertText.detail(crew), "Lucka · Prague crew")
    }
}
