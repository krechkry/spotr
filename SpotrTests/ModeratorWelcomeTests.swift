import XCTest
@testable import Spotr

/// Oslava moderatora (2026-12-06): kdy se ukaze, jen jednou na ucet a telefon, nahradi oznameni LVL 21.
final class ModeratorWelcomeTests: XCTestCase {
    private let lvl21 = ModeratorAccess.minPoints
    private let lvl20 = ModeratorAccess.minPoints - 1

    func testNoWelcomeBelowLevel21WithoutRole() {
        XCTAssertNil(ModeratorWelcomeRule.welcome(isRole: false, points: lvl20, accountID: "me", shown: []))
        XCTAssertNil(ModeratorWelcomeRule.welcome(isRole: false, points: 0, accountID: "me", shown: []))
    }

    func testWelcomeAtLevel21() {
        let w = ModeratorWelcomeRule.welcome(isRole: false, points: lvl21, accountID: "me", shown: [])
        XCTAssertEqual(w, ModeratorWelcome(level: 21, isRole: false))
    }

    func testWelcomeShowsCurrentLevelWhenSkippingAhead() {
        let w = ModeratorWelcomeRule.welcome(isRole: false, points: RiderLevel.threshold(23), accountID: "me", shown: [])
        XCTAssertEqual(w?.level, 23)
    }

    func testRoleWithoutLevel() {
        let w = ModeratorWelcomeRule.welcome(isRole: true, points: 40, accountID: "me", shown: [])
        XCTAssertEqual(w, ModeratorWelcome(level: nil, isRole: true))
    }

    func testRoleAndLevel() {
        let w = ModeratorWelcomeRule.welcome(isRole: true, points: lvl21, accountID: "me", shown: [])
        XCTAssertEqual(w, ModeratorWelcome(level: 21, isRole: true))
    }

    func testOnlyOncePerAccount() {
        XCTAssertNil(ModeratorWelcomeRule.welcome(isRole: true, points: lvl21, accountID: "me", shown: ["me"]))
        // Jiny ucet na stejnem telefonu ji uvidi.
        XCTAssertNotNil(ModeratorWelcomeRule.welcome(isRole: true, points: lvl21, accountID: "friend", shown: ["me"]))
    }

    func testWaitsForAccount() {
        XCTAssertNil(ModeratorWelcomeRule.welcome(isRole: true, points: lvl21, accountID: "", shown: []))
    }

    func testMemoryRemembersAccounts() {
        let defaults = UserDefaults(suiteName: "ModeratorWelcomeTests")!
        defaults.removePersistentDomain(forName: "ModeratorWelcomeTests")
        let memory = ModeratorWelcomeMemory(defaults: defaults)
        XCTAssertTrue(memory.shown.isEmpty)
        memory.markShown("me")
        memory.markShown("me")
        memory.markShown("")
        XCTAssertEqual(memory.shown, ["me"])
        XCTAssertNil(ModeratorWelcomeRule.welcome(isRole: false, points: lvl21, accountID: "me", shown: memory.shown))
        memory.reset()
        XCTAssertTrue(memory.shown.isEmpty)
    }

    func testLevelWelcomeReplacesLevelToast() {
        let queue: [Milestone] = [.badge(.profile, level: 1), .moderator(ModeratorWelcome(level: 21, isRole: false)), .riderLevel(21)]
        XCTAssertEqual(ModeratorWelcomeRule.merged(queue), [.badge(.profile, level: 1), .moderator(ModeratorWelcome(level: 21, isRole: false))])
    }

    func testRoleWelcomeKeepsLevelToast() {
        let queue: [Milestone] = [.moderator(ModeratorWelcome(level: nil, isRole: true)), .riderLevel(8)]
        XCTAssertEqual(ModeratorWelcomeRule.merged(queue), queue)
    }

    func testLowerLevelToastStays() {
        let queue: [Milestone] = [.riderLevel(20), .moderator(ModeratorWelcome(level: 21, isRole: false)), .riderLevel(22)]
        XCTAssertEqual(ModeratorWelcomeRule.merged(queue), [.riderLevel(20), .moderator(ModeratorWelcome(level: 21, isRole: false))])
    }

    func testWelcomeOnlyOnceInQueue() {
        let w = ModeratorWelcome(level: nil, isRole: true)
        XCTAssertEqual(ModeratorWelcomeRule.merged([.moderator(w), .moderator(w)]), [.moderator(w)])
    }

    /// Oslava moderatora musi tuky chytat sama (build 33: na telefonu nesla odkliknout, tuky sly do mapy).
    func testModeratorWelcomeCatchesTouches() {
        XCTAssertFalse(CelebrationTouches.passesThrough(.moderator(ModeratorWelcome(level: 28, isRole: false))))
        XCTAssertFalse(CelebrationTouches.passesThrough(.moderator(ModeratorWelcome(level: nil, isRole: true))))
    }

    /// Prouzek s odznakem nebo levelem mapu neblokuje.
    func testToastsPassTouchesThrough() {
        XCTAssertTrue(CelebrationTouches.passesThrough(.riderLevel(5)))
        XCTAssertTrue(CelebrationTouches.passesThrough(.badge(.profile, level: 1)))
    }
}
