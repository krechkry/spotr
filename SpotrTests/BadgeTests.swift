import XCTest
import CoreLocation
@testable import Spotr

/// Level z bodu za celou dobu, odznaky s urovnemi, Cestovatel podle mest, zemi a kontinentu.
final class BadgeTests: XCTestCase {
    func testEveryBadgeHasBranchExceptProfile() {
        XCTAssertNil(Badge.profile.branch)
        for badge in Badge.allCases where badge != .profile {
            XCTAssertNotNil(badge.branch, "\(badge)")
            XCTAssertEqual(badge.tiers, badge.tiers.sorted(), "\(badge): urovne od nejmensi")
            XCTAssertEqual(Set(badge.tiers).count, badge.tiers.count, "\(badge): zadna uroven dvakrat")
        }
        XCTAssertEqual(SkillBranch.trips.badges, [.firstShot, .tour, .abroad, .continents])
        XCTAssertTrue(SkillBranch.crew.badges.contains(.founder))
        XCTAssertTrue(SkillBranch.crew.badges.contains(.favorite))
    }

    func testNothingEarnedAtStartAndProfileFirst() {
        XCTAssertEqual(Badge.earned(by: BadgeStats()), [])
        XCTAssertEqual(BadgeStats().points, 0)
        var s = BadgeStats()
        s.profileDone = true
        XCTAssertEqual(Badge.earned(by: s), [.profile])
        for branch in SkillBranch.allCases { XCTAssertEqual(branch.level(s), 0) }
    }

    func testBadgeLevelsGoToBigNumbers() {
        var s = BadgeStats()
        s.completeSpots = 9
        XCTAssertEqual(Badge.dialed.level(s), 1)
        XCTAssertEqual(Badge.dialed.nextNeed(s), 10)
        s.completeSpots = 1000
        XCTAssertEqual(Badge.dialed.level(s), 5)
        XCTAssertNil(Badge.dialed.nextNeed(s))
        // Pos dal a Na mape maji kazdy 4 urovne.
        XCTAssertEqual(Badge.passItOn.maxLevel, 4)
        XCTAssertEqual(Badge.onTheMap.maxLevel, 4)
        // Street knowledge az do stovek.
        s.videoParts = 100
        s.abds = 10
        XCTAssertEqual(Badge.videoPart.level(s), 4)
        XCTAssertEqual(Badge.abd.level(s), 2)
        XCTAssertEqual(SkillBranch.knowledge.level(s), 6)
    }

    func testCommunityFounderAndFavorite() {
        var s = BadgeStats()
        s.crews = 3
        s.realCrews = 2
        s.ownCrewMembers = 2
        XCTAssertFalse(Badge.favorite.isEarned(by: s), "Prazdna crew se nepocita")
        XCTAssertFalse(Badge.founder.isEarned(by: s))
        s.realCrews = 3
        s.ownCrewMembers = 3
        XCTAssertTrue(Badge.favorite.isEarned(by: s))
        XCTAssertTrue(Badge.founder.isEarned(by: s))
    }

    // MARK: - Body a level

    func testLevelThresholds() {
        XCTAssertEqual(RiderLevel.level(for: 0), 1)
        XCTAssertEqual(RiderLevel.level(for: 9), 1)
        XCTAssertEqual(RiderLevel.level(for: 10), 2, "Prvni spot s fotkou = level 2")
        XCTAssertEqual(RiderLevel.level(for: 100), 5)
        XCTAssertEqual(RiderLevel.level(for: 450), 10)
        XCTAssertEqual(RiderLevel.level(for: 12_250), 50)
        let p = RiderLevel.progress(40)
        XCTAssertEqual(p.level, 3)
        XCTAssertEqual(p.have, 10)
        XCTAssertEqual(p.need, 30)
    }

    func testImportCantMakeAKing() {
        var importer = BadgeStats()
        importer.importedSpots = 3211
        XCTAssertEqual(importer.points, RiderPoints.importCap)
        // Dvacet vlastnich spotu s fotkou porazi jakkoli velky import.
        var rider = BadgeStats()
        rider.photoSpots = 20
        XCTAssertGreaterThan(rider.points, importer.points)
        XCTAssertLessThan(RiderLevel.level(for: importer.points), 5)
    }

    func testPointsForCareAndCommunity() {
        var s = BadgeStats()
        s.photoSpots = 1
        s.completeSpots = 1
        s.statusUpdates = 2
        s.abds = 1
        s.videoParts = 1
        s.realCrews = 1
        s.joinedPeople = 2
        s.shares = 1
        s.published = 1
        XCTAssertEqual(s.points, 10 + 5 + 4 + 6 + 10 + 10 + 2 + 5)
        XCTAssertEqual(RiderPoints.rules.count, 18)
    }

    // MARK: - Cestovatel

    private func place(_ city: String, _ country: String) -> SpotPlace { SpotPlace(city: city, country: country) }

    func testTravelHomeIsMostCommonCountry() {
        let places = [place("Prague", "CZ"), place("Brno", "CZ"), place("Prague", "CZ"), place("Barcelona", "ES"), place("Madrid", "ES")]
        let r = TravelStats.compute(places)
        XCTAssertEqual(r.homeCountry, "CZ")
        XCTAssertEqual(r.cities, 4)
        XCTAssertEqual(r.abroadSpots, 2)
        XCTAssertEqual(r.continents, 1)
    }

    func testTravelTieTakesFirstSpotsCountry() {
        let r = TravelStats.compute([place("Barcelona", "ES"), place("Prague", "CZ")])
        XCTAssertEqual(r.homeCountry, "ES")
        XCTAssertEqual(r.abroadSpots, 1)
    }

    func testTravelContinentsAndBadges() {
        let places = [place("Prague", "CZ"), place("New York", "US"), place("Tokyo", "JP"), place("Sydney", "AU"),
                      place("Cape Town", "ZA"), place("São Paulo", "BR")]
        let r = TravelStats.compute(places)
        XCTAssertEqual(r.continents, 6)
        var s = BadgeStats()
        s.visitedContinents = r.visitedContinents
        XCTAssertEqual(Badge.continents.level(s), 3, "Vsech 6 kontinentu = ultimatni cil")
        s.visitedContinents = [.europe, .asia]
        XCTAssertEqual(Badge.continents.level(s), 1, "Spot na jinem kontinentu")
    }

    func testSameCityNameInTwoCountriesIsTwoCities() {
        let r = TravelStats.compute([place("Paris", "FR"), place("Paris", "US"), place("", "DE")])
        XCTAssertEqual(r.cities, 2)
        XCTAssertEqual(r.abroadSpots, 2)
    }

    func testTravelEmpty() {
        XCTAssertEqual(TravelStats.compute([]), TravelStats.Result())
    }

    func testContinentTable() {
        XCTAssertEqual(Continent.of("cz"), .europe)
        XCTAssertEqual(Continent.of("MX"), .northAmerica)
        XCTAssertEqual(Continent.of("NZ"), .oceania)
        XCTAssertEqual(Continent.of("EG"), .africa)
        XCTAssertNil(Continent.of("AQ"), "Antarktida se nepocita")
        // Hranicni zeme podle hlavniho mesta, Stredni Amerika a Karibik k Severni Americe.
        XCTAssertEqual(Continent.of("RU"), .europe)
        XCTAssertEqual(Continent.of("TR"), .asia)
        XCTAssertEqual(Continent.of("KZ"), .asia)
        XCTAssertEqual(Continent.of("PA"), .northAmerica)
        XCTAssertEqual(Continent.of("CU"), .northAmerica)
        XCTAssertEqual(Continent.of("CO"), .southAmerica)
        XCTAssertEqual(Continent.allCases.count, 6)
        XCTAssertNil(Continent.of("??"))
    }

    func testTravelCountsOnlyOwnSpotsWithOwnPhoto() {
        let spot = Spot(name: "Rail", type: .railFlat, latitude: 50.08, longitude: 14.42)
        XCTAssertFalse(spot.countsForTravel(myID: "me"), "Bez fotky ne")
        spot.photoIDs = ["a"]
        XCTAssertTrue(spot.countsForTravel(myID: "me"))
        spot.importSource = "My Maps"
        XCTAssertFalse(spot.countsForTravel(myID: "me"), "Import ne")
        spot.importSource = ""
        spot.addedByID = "someoneElse"
        XCTAssertFalse(spot.countsForTravel(myID: "me"), "Cizi spot z crew ne")
    }

    func testPlaceIsForgottenWhenSpotMoves() {
        let spot = Spot(name: "Rail", type: .railFlat, latitude: 50.08, longitude: 14.42)
        spot.placeCity = "Prague"
        spot.placeCountry = "CZ"
        spot.placeKey = spot.placeLookupKey
        XCTAssertEqual(spot.place, SpotPlace(city: "Prague", country: "CZ"))
        spot.latitude = 49.19
        spot.longitude = 16.61
        XCTAssertNil(spot.place, "Posunuty spot se dohleda znovu")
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
