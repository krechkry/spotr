import XCTest
import CoreLocation
import SwiftData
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

    func testPrivateThingsGiveNoPoints() {
        // Od 2026-12-06 jsou body jen z verejne databaze: soukrome spoty, crew a import nedavaji nic.
        XCTAssertEqual(PublicActivity().points, 0)
        XCTAssertEqual(PublicPoints.rules.count, 10)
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

    /// Skateparky a pumptracky s vlastni fotkou se od 2026-12-22 pocitaji do Cestovatele (i kontinent),
    /// z importu ne, a do street odznaku dal ne. Vymyslena mista a souradnice.
    @MainActor
    func testParkWithPhotoCountsForTravelButNotStreetBadges() throws {
        let container = try ModelContainer(
            for: Spot.self, SpotList.self, SpotCrew.self, ListEntry.self, SpotRating.self, SpotKnowledge.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        let context = ModelContext(container)
        func add(_ name: String, _ type: SpotType, _ lat: Double, _ lon: Double, city: String, country: String,
                 photo: Bool = true, importSource: String = "", age: Double) -> Spot {
            let spot = Spot(name: name, type: type, latitude: lat, longitude: lon)
            spot.createdAt = Date().addingTimeInterval(-age)
            if photo { spot.photoIDs = ["photo-\(name)"] }
            spot.importSource = importSource
            spot.placeCity = city
            spot.placeCountry = country
            spot.placeKey = spot.placeLookupKey
            context.insert(spot)
            return spot
        }
        _ = add("Rail A", .railFlat, 50, 14, city: "Town A", country: "CZ", age: 3000)
        _ = add("Rail B", .railFlat, 50.2, 14, city: "Town A", country: "CZ", age: 2000)
        let park = add("Park A", .skatepark, 30, -8, city: "Town B", country: "MA", age: 1000)
        park.publishedAt = Date()
        _ = add("Pump A", .pumptrackDirt, -30, 25, city: "Town C", country: "ZA", importSource: "My Maps", age: 500)
        _ = add("Pump B", .pumptrackAsphalt, 10, 10, city: "Town D", country: "NG", photo: false, age: 400)
        try context.save()

        let s = BadgeStats.collect(context: context, myID: "me", nickname: "", sports: [],
                                   contributions: nil, log: AchievementLog.Snapshot())
        XCTAssertTrue(park.countsForTravel(myID: "me"), "PlaceResolver dohleda mesto i u parku")
        XCTAssertEqual(s.travelSpots, 3, "Dva street spoty a park s fotkou, import a park bez fotky ne")
        XCTAssertEqual(s.visitedContinents, [.europe, .africa], "Park v Africe = Afrika")
        XCTAssertEqual(s.abroadSpots, 1, "Park v cizine = Za hranicemi")
        XCTAssertEqual(s.cities, 2)
        XCTAssertEqual(Badge.abroad.level(s), 1)
        XCTAssertEqual(Badge.continents.level(s), 1)
        XCTAssertEqual(Badge.firstShot.level(s), 1)
        // Street odznaky bez parku.
        XCTAssertEqual(s.photoSpots, 2)
        XCTAssertEqual(s.published, 0, "Zverejneny park se do Na mape nepocita")
        XCTAssertEqual(s.parkSpots, 1)
        XCTAssertEqual(s.plainParks, 1)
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
