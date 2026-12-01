import XCTest
import CoreLocation
@testable import Spotr

/// Odznaky ve vetvich: nic neklesa, pocita se co clovek udelal, importy nejdou do cestovani.
final class BadgeTests: XCTestCase {
    private let prague = CLLocationCoordinate2D(latitude: 50.08, longitude: 14.42)
    private let brno = CLLocationCoordinate2D(latitude: 49.19, longitude: 16.61)
    private let barcelona = CLLocationCoordinate2D(latitude: 41.39, longitude: 2.17)

    func testEveryBadgeHasBranchExceptProfile() {
        XCTAssertNil(Badge.profile.branch)
        for badge in Badge.allCases where badge != .profile {
            XCTAssertNotNil(badge.branch, "\(badge)")
        }
        for branch in SkillBranch.allCases {
            XCTAssertTrue((4...5).contains(branch.badges.count), "\(branch) ma 4 az 5 odznaku")
        }
    }

    func testNothingEarnedAtStartAndProfileFirst() {
        XCTAssertEqual(Badge.earned(by: BadgeStats()), [])
        var s = BadgeStats()
        s.profileDone = true
        XCTAssertEqual(Badge.earned(by: s), [.profile])
        for branch in SkillBranch.allCases { XCTAssertEqual(branch.level(s), 0) }
    }

    func testBranchLevelCountsEarnedBadges() {
        var s = BadgeStats()
        s.crews = 1
        s.biggestCrew = 5
        XCTAssertEqual(SkillBranch.crew.level(s), 2, "Parta a Cela banda, Plus jeden jeste ne")
        s.invitesAccepted = 1
        s.crewSessions = 1
        XCTAssertEqual(SkillBranch.crew.level(s), 4)
        s.completeSpots = 10
        XCTAssertTrue(Badge.dialed.isEarned(by: s))
        XCTAssertTrue(Badge.spotBook.isEarned(by: s))
        XCTAssertEqual(Badge.spotBook.progress(BadgeStats(completeSpots: 3)).have, 3)
        s.knowledgeSports = 2
        s.abds = 1
        XCTAssertTrue(Badge.noLabels.isEarned(by: s))
        XCTAssertTrue(Badge.abd.isEarned(by: s))
        XCTAssertFalse(Badge.videoPart.isEarned(by: s))
    }

    func testTravelFromHome() {
        // Domov Praha (nejvic spotu), jeden spot v Brne (asi 185 km) a jeden v Barcelone.
        let home = [prague, prague, prague, brno]
        let result = TravelStats.compute(home: home, visited: [prague, brno], lists: [[brno, prague]])
        XCTAssertGreaterThan(result.farthestKm, 150)
        XCTAssertLessThan(result.farthestKm, 220)
        XCTAssertEqual(result.cities, 2)
        XCTAssertEqual(result.bestTripList, 1, "V seznamu je mimo mesto jen Brno")
        let far = TravelStats.compute(home: home, visited: [barcelona], lists: [])
        XCTAssertGreaterThan(far.farthestKm, 1000)
        var s = BadgeStats()
        s.farthestKm = far.farthestKm
        XCTAssertTrue(Badge.outOfTown.isEarned(by: s))
        XCTAssertTrue(Badge.longHaul.isEarned(by: s))
    }

    func testTravelWithoutHomeOrVisited() {
        XCTAssertEqual(TravelStats.compute(home: [], visited: [barcelona], lists: []).farthestKm, 0)
        XCTAssertEqual(TravelStats.compute(home: [prague], visited: [], lists: []), TravelStats.Result())
    }

    func testFreshShotNeedsOldSpot() {
        let spot = Spot(name: "Old", type: .railFlat, latitude: 50, longitude: 14)
        spot.createdAt = Date().addingTimeInterval(-200 * 86_400)
        XCTAssertTrue(AchievementLog.isOld(spot))
        XCTAssertTrue(AchievementLog.wasAlreadyThere(spot))
        let fresh = Spot(name: "New", type: .railFlat, latitude: 50, longitude: 14)
        XCTAssertFalse(AchievementLog.isOld(fresh))
        XCTAssertFalse(AchievementLog.wasAlreadyThere(fresh))
    }
}
