import XCTest
@testable import Spotr

/// Skateparky a pumptracky (od 2026-12-05): skupiny, filtr, udaje o parku, import, duplicity,
/// body a hledani v mapovych datech. Vsechno vymyslena data.
final class ParkTests: XCTestCase {

    // MARK: Skupiny a typy

    func testGroups() {
        XCTAssertEqual(SpotGroup.allCases, [.skatepark, .pumptrack, .street])
        XCTAssertEqual(SpotGroup.skatepark.types, [.skatepark])
        XCTAssertEqual(SpotGroup.pumptrack.types, [.pumptrackAsphalt, .pumptrackDirt])
        XCTAssertEqual(SpotGroup.street.types.count, 13)
        XCTAssertTrue(SpotGroup.street.types.allSatisfy { !$0.isPark })
        // Kazdy typ je prave v jedne skupine.
        XCTAssertEqual(SpotGroup.allCases.flatMap(\.types).count, SpotType.allCases.count)
        XCTAssertEqual(SpotType.skatepark.category, .skatepark)
        XCTAssertEqual(SpotType.pumptrackDirt.category, .pumptrack)
        XCTAssertEqual(SpotType.railDown.group, .street)
    }

    func testRawValuesStayStable() {
        // Ulozene v databazi, iCloudu a ve verejne databazi: nesmi se zmenit.
        XCTAssertEqual(SpotType.skatepark.rawValue, "skatepark")
        XCTAssertEqual(SpotType.pumptrackAsphalt.rawValue, "pumptrack-asphalt")
        XCTAssertEqual(SpotType.pumptrackDirt.rawValue, "pumptrack-dirt")
        for type in SpotType.allCases { XCTAssertEqual(SpotType(rawValue: type.rawValue), type) }
        XCTAssertNil(SpotType(rawValue: "kicker-ramp-2030"))
    }

    /// Bikepark z verze 1.0 (telefon, iCloud, crew, verejna databaze, odkaz) je od 1.1 Skate/bikepark.
    func testOldBikeparkIsSkateBikepark() throws {
        XCTAssertEqual(SpotType(rawValue: "bikepark"), .skatepark)
        XCTAssertFalse(SpotType.allCases.contains { $0.rawValue == "bikepark" })
        XCTAssertEqual(try JSONDecoder().decode([SpotType].self, from: Data(#"["bikepark","bank"]"#.utf8)), [.skatepark, .bank])

        let spot = Spot(name: "Old", type: .other, latitude: 50, longitude: 14)
        spot.typeRaw = "bikepark"
        XCTAssertEqual(spot.type, .skatepark)
        XCTAssertEqual(spot.type.group, .skatepark)
        XCTAssertTrue(spot.type.isPark)
        // Zverejneny spot se jen kvuli nazvu znovu nenahrava, uprava ulozi nove id (starsi verze ho znaji).
        XCTAssertEqual(PublicSpotFields.make(from: spot, authorID: "", authorName: "").typeRaw, "bikepark")
        spot.type = .skatepark
        XCTAssertEqual(spot.typeRaw, "skatepark")

        // Dalsi typ: pumptrack s bikeparkem.
        let pump = Spot(name: "Pump", type: .pumptrackDirt, latitude: 50, longitude: 14)
        pump.extraTypesRaw = ["bikepark"]
        XCTAssertEqual(pump.extraTypes, [.skatepark])
        // Hlavni typ bikepark se mezi dalsimi neopakuje.
        spot.typeRaw = "bikepark"
        spot.extraTypesRaw = ["skatepark", "pumptrack-dirt"]
        XCTAssertEqual(spot.extraTypes, [.pumptrackDirt])
    }

    func testSavedFilterWithBikepark() throws {
        func load(_ types: String) throws -> Set<SpotType> {
            try JSONDecoder().decode(SpotFilter.self, from: Data(#"{"types":[\#(types)],"sources":[]}"#.utf8)).types
        }
        XCTAssertEqual(try load(#""bikepark""#), [.skatepark])
        XCTAssertEqual(try load(#""bikepark","rail-flat""#), [.skatepark, .railFlat])
        // Cele Pumptracky z 1.0 zustanou jen Pumptracky.
        XCTAssertEqual(try load(#""pumptrack-asphalt","pumptrack-dirt","bikepark""#), [.pumptrackAsphalt, .pumptrackDirt])
        XCTAssertEqual(try load(#""pumptrack-asphalt","pumptrack-dirt","bikepark","skatepark""#), [.pumptrackAsphalt, .pumptrackDirt, .skatepark])
        // Neznamy typ z novejsi verze filtr nerozbije.
        XCTAssertEqual(try load(#""future","gap""#), [.gap])
        var filter = SpotFilter()
        filter.types = [.skatepark, .bank]
        XCTAssertEqual(try JSONDecoder().decode(SpotFilter.self, from: JSONEncoder().encode(filter)), filter)
    }

    func testExtraTypesOnlyFromSameGroup() {
        XCTAssertEqual(SpotGroup.extraChoices(for: .skatepark), [])
        XCTAssertEqual(SpotGroup.extraChoices(for: .pumptrackDirt), [.pumptrackAsphalt])
        XCTAssertFalse(SpotGroup.extraChoices(for: .railFlat).contains(.skatepark))
        XCTAssertEqual(SpotGroup.extraChoices(for: nil), SpotGroup.street.types)

        var details = SpotDetails()
        details.setType(.railFlat)
        details.extraTypes = [.stairs, .gap]
        details.setType(.skatepark)
        XCTAssertEqual(details.extraTypes, [])
        XCTAssertTrue(details.isPark)
    }

    func testUnknownTypeFromNewerVersionIsKept() {
        // Starsi build (nebo tahle verze s typem z budoucnosti) ukaze neznamy typ jako Random jib a neprepise ho.
        let spot = Spot(name: "X", type: .other, latitude: 50, longitude: 14)
        spot.typeRaw = "kicker-ramp-2030"
        XCTAssertEqual(spot.type, .other)
        spot.type = .other
        XCTAssertEqual(spot.typeRaw, "kicker-ramp-2030")
        spot.extraTypesRaw = ["stairs", "future-type"]
        spot.extraTypes = [.stairs, .gap]
        XCTAssertEqual(spot.extraTypesRaw, ["stairs", "gap", "future-type"])
        spot.type = .bank
        XCTAssertEqual(spot.typeRaw, "bank")
    }

    // MARK: Filtr

    func testGroupToggle() {
        var filter = SpotFilter()
        XCTAssertEqual(filter.state(of: .pumptrack), .allByDefault)
        filter.toggle(SpotGroup.pumptrack)
        XCTAssertEqual(filter.types, [.pumptrackAsphalt, .pumptrackDirt])
        XCTAssertEqual(filter.state(of: .pumptrack), .selected)
        XCTAssertEqual(filter.state(of: .street), .off)
        XCTAssertEqual(filter.activeCount, 1)
        filter.toggle(SpotType.pumptrackDirt)
        XCTAssertEqual(filter.state(of: .pumptrack), .partial)
        XCTAssertEqual(filter.activeCount, 1)
        // Cast vybrana: tuk vybere celou skupinu.
        filter.toggle(SpotGroup.pumptrack)
        XCTAssertEqual(filter.state(of: .pumptrack), .selected)
        filter.toggle(SpotGroup.pumptrack)
        XCTAssertTrue(filter.types.isEmpty)
        XCTAssertEqual(filter.state(of: .street), .allByDefault)

        filter.toggle(SpotGroup.skatepark)
        XCTAssertEqual(filter.state(of: .skatepark), .selected)
        XCTAssertEqual(filter.activeCount, 1)
        XCTAssertTrue(filter.matches(types: [.skatepark], isSample: false, source: ""))
        XCTAssertFalse(filter.matches(types: [.railFlat], isSample: false, source: ""))
    }

    // MARK: Udaje o parku

    func testParkInfoRoundTrip() {
        let info = ParkInfo(cover: .indoor, fee: .paid, hours: "Mo-Fr 14:00-21:00", website: "hala.example", address: "Testova 1, Praha", source: .osm)
        XCTAssertEqual(ParkInfo(raw: info.raw), info)
        XCTAssertEqual(ParkInfo().raw, "")
        XCTAssertTrue(ParkInfo(raw: "").isEmpty)
        XCTAssertTrue(ParkInfo(raw: "{broken").isEmpty)
        // Nezname hodnoty z novejsi verze nespadnou.
        let future = ParkInfo(raw: #"{"c":"roof-only","f":"free","x":1}"#)
        XCTAssertNil(future.cover)
        XCTAssertEqual(future.fee, .free)
    }

    func testParkInfoLimitsAndFill() {
        var info = ParkInfo(hours: String(repeating: "a", count: 500))
        info = info.cleaned
        XCTAssertEqual(info.hours.count, TextKind.openingHours.limit)
        let mine = ParkInfo(fee: .free, website: "")
        let found = ParkInfo(cover: .outdoor, fee: .paid, website: "park.example", source: .apple)
        let filled = mine.filling(from: found)
        XCTAssertEqual(filled.fee, .free)
        XCTAssertEqual(filled.cover, .outdoor)
        XCTAssertEqual(filled.website, "park.example")
    }

    func testWebsiteURL() {
        XCTAssertEqual(ParkInfo(website: "park.example").websiteURL?.absoluteString, "https://park.example")
        XCTAssertEqual(ParkInfo(website: "http://park.example/a").websiteURL?.absoluteString, "http://park.example/a")
        XCTAssertNil(ParkInfo(website: "not a site").websiteURL)
        XCTAssertNil(ParkInfo(website: "javascript:alert(1)").websiteURL)
        XCTAssertNil(ParkInfo(website: "localhost").websiteURL)
    }

    func testSyncFieldOnlyWhenFilled() {
        let spot = Spot(name: "Park", type: .skatepark, latitude: 50, longitude: 14)
        XCTAssertNil(spot.syncFields(isPrivate: true).parkInfo)
        spot.park = ParkInfo(fee: .free)
        XCTAssertEqual(spot.syncFields(isPrivate: true).parkInfo, spot.parkInfoRaw)
        XCTAssertNil(PublicSpotFields.make(from: Spot(name: "R", type: .railFlat, latitude: 0, longitude: 0), authorID: "", authorName: "").parkInfo)
        XCTAssertEqual(PublicSpotFields.make(from: spot, authorID: "", authorName: "").parkInfo, spot.parkInfoRaw)
    }

    // MARK: Povinne udaje

    func testParkReadyWithoutDescription() {
        let state = SpotCompleteness(hasType: true, name: "Skatepark", hasPhoto: true, note: "", hasBestTime: false)
        XCTAssertTrue(state.isReady)
        XCTAssertFalse(state.items.first { $0.id == "description" }!.isRequired)
    }

    // MARK: Import

    func testImportGuessesParks() {
        XCTAssertEqual(TypeGuess.types(for: "Pumptrack Braník"), [.pumptrackAsphalt])
        XCTAssertEqual(TypeGuess.types(for: "Hliněný pumptrack u lesa"), [.pumptrackDirt])
        XCTAssertEqual(TypeGuess.types(for: "pump track dirt"), [.pumptrackDirt])
        XCTAssertEqual(TypeGuess.types(for: "Bike park Klínovec"), [.skatepark])
        XCTAssertEqual(TypeGuess.types(for: "Bikepark a dirt jumpy"), [.skatepark])
        XCTAssertEqual(TypeGuess.types(for: "dirt jumps"), [.pumptrackDirt])
        XCTAssertEqual(TypeGuess.types(for: "Dirtjumpy u řeky"), [.pumptrackDirt])
        XCTAssertEqual(TypeGuess.types(for: "Skatepark Štvanice with rails"), [.skatepark])
        XCTAssertEqual(TypeGuess.types(for: "Ledge u skateparku"), [.boxFlat])
        XCTAssertEqual(TypeGuess.types(for: "rail next to pumptrack"), [.railFlat])
        XCTAssertNil(SkateparkGuess.parkType(text: "Hubba 8 stairs"))
    }

    // MARK: Duplicity

    func testParkDuplicateRadius() {
        let id = UUID()
        // Asi 100 m severne.
        let park = DuplicateCheck.Existing(id: id, latitude: 50.0009, longitude: 14, isPark: true)
        let street = DuplicateCheck.Existing(id: UUID(), latitude: 50.0009, longitude: 14)
        XCTAssertEqual(DuplicateCheck.candidates(latitude: 50, longitude: 14, hashes: [], among: [park], newIsPark: true).map(\.id), [id])
        XCTAssertTrue(DuplicateCheck.candidates(latitude: 50, longitude: 14, hashes: [], among: [park]).isEmpty)
        XCTAssertTrue(DuplicateCheck.candidates(latitude: 50, longitude: 14, hashes: [], among: [street], newIsPark: true).isEmpty)
        let far = DuplicateCheck.Existing(id: UUID(), latitude: 50.002, longitude: 14, isPark: true)
        XCTAssertTrue(DuplicateCheck.candidates(latitude: 50, longitude: 14, hashes: [], among: [far], newIsPark: true).isEmpty)
    }

    // MARK: Body

    func testParkPoints() {
        // Body jen z verejne databaze (od 2026-12-06): zverejneny street spot 15, park 5.
        XCTAssertEqual(PublicActivity(spots: 1).points, PublicPoints.spot)
        XCTAssertEqual(PublicActivity(parks: 1).points, PublicPoints.park)
        XCTAssertLessThan(PublicPoints.park, PublicPoints.spot)
        // Parky se do street odznaku nepocitaji.
        var park = BadgeStats()
        park.parkSpots = 1
        park.publishedParks = 1
        XCTAssertEqual(Badge.firstShot.level(park), 0)
        XCTAssertEqual(Badge.onTheMap.level(park), 0)
    }

    // MARK: Hledani v mapovych datech

    func testOSMTags() {
        XCTAssertEqual(ParkLookupRules.osmType(tags: ["leisure": "skatepark"]), .skatepark)
        XCTAssertEqual(ParkLookupRules.osmType(tags: ["leisure": "track", "sport": "bmx", "name": "Pumptrack Hostivař", "surface": "asphalt"]), .pumptrackAsphalt)
        XCTAssertEqual(ParkLookupRules.osmType(tags: ["leisure": "track", "sport": "bmx;pumptrack", "surface": "dirt"]), .pumptrackDirt)
        XCTAssertEqual(ParkLookupRules.osmType(tags: ["leisure": "track", "sport": "bmx"]), .pumptrackDirt)
        XCTAssertEqual(ParkLookupRules.osmType(tags: ["leisure": "track", "sport": "bmx", "surface": "asphalt"]), .pumptrackAsphalt)
        XCTAssertEqual(ParkLookupRules.osmType(tags: ["leisure": "pitch", "sport": "bmx", "surface": "concrete"]), .skatepark)
        XCTAssertEqual(ParkLookupRules.osmType(tags: ["sport": "mtb", "name": "Dirt jumps"]), .pumptrackDirt)
        XCTAssertEqual(ParkLookupRules.osmType(tags: ["name": "Bikepark Test"]), .skatepark)
        XCTAssertNil(ParkLookupRules.osmType(tags: ["shop": "bicycle", "name": "Bike park shop"]))
        XCTAssertNil(ParkLookupRules.osmType(tags: ["leisure": "park", "name": "Letná"]))

        let info = ParkLookupRules.osmInfo(tags: [
            "leisure": "skatepark", "covered": "no", "fee": "no", "opening_hours": "Mo-Su 08:00-22:00",
            "website": "https://park.example", "addr:street": "Testova", "addr:housenumber": "5", "addr:city": "Praha",
        ])
        XCTAssertEqual(info.cover, .outdoor)
        XCTAssertEqual(info.fee, .free)
        XCTAssertEqual(info.hours, "Mo-Su 08:00-22:00")
        XCTAssertEqual(info.website, "https://park.example")
        XCTAssertEqual(info.address, "Testova 5, Praha")
        XCTAssertEqual(info.source, .osm)
        XCTAssertEqual(ParkLookupRules.osmInfo(tags: ["building": "yes", "fee": "yes"]).cover, .indoor)
        XCTAssertEqual(ParkLookupRules.osmInfo(tags: ["building": "yes", "fee": "yes"]).fee, .paid)
    }

    func testParseOverpass() {
        let json = """
        {"elements":[
          {"type":"way","id":11,"center":{"lat":50.0003,"lon":14.0},"tags":{"leisure":"skatepark","name":"Test park"}},
          {"type":"node","id":12,"lat":50.0001,"lon":14.0001,"tags":{"shop":"sports","name":"Skate shop"}},
          {"type":"node","id":13,"lat":50.0,"lon":14.0}
        ]}
        """
        let parsed = ParkLookupRules.parseOverpass(Data(json.utf8))
        XCTAssertEqual(parsed.map(\.id), ["osm:way/11"])
        XCTAssertEqual(parsed.first?.name, "Test park")
        XCTAssertTrue(ParkLookupRules.parseOverpass(Data("nonsense".utf8)).isEmpty)
        let query = ParkLookupRules.overpassQuery(latitude: 50, longitude: 14)
        XCTAssertTrue(query.contains("around:150,50.000000,14.000000"))
    }

    func testMergeAppleAndOSM() {
        let osm = ParkCandidate(id: "osm:way/1", name: "", type: .skatepark, latitude: 50.0004, longitude: 14,
                                info: ParkInfo(fee: .free, hours: "24/7", source: .osm))
        let apple = ParkCandidate(id: "apple:a", name: "Skatepark Test", type: .skatepark, latitude: 50.0005, longitude: 14,
                                  info: ParkInfo(website: "park.example", address: "Testova 1", source: .apple))
        let farApple = ParkCandidate(id: "apple:b", name: "Far park", type: .skatepark, latitude: 50.01, longitude: 14, info: ParkInfo())
        let result = ParkLookupRules.candidates(apple: [apple, farApple], osm: [osm], latitude: 50, longitude: 14)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].name, "Skatepark Test")
        XCTAssertEqual(result[0].info.fee, .free)
        XCTAssertEqual(result[0].info.website, "park.example")
        XCTAssertEqual(result[0].info.source, .osm)
        // Bez nazvu se nenabizi.
        XCTAssertTrue(ParkLookupRules.candidates(apple: [], osm: [osm], latitude: 50, longitude: 14).isEmpty)
    }

    func testApplyCandidate() {
        let candidate = ParkCandidate(id: "x", name: "Pumptrack Test", type: .pumptrackAsphalt, latitude: 0, longitude: 0,
                                      info: ParkInfo(fee: .free, source: .osm))
        let fresh = ParkLookupRules.apply(candidate, name: "", type: nil, park: ParkInfo())
        XCTAssertEqual(fresh.name, "Pumptrack Test")
        XCTAssertEqual(fresh.type, .pumptrackAsphalt)
        XCTAssertEqual(fresh.park.fee, .free)
        // Jezdcuv nazev a podtyp ze stejne skupiny zustanou.
        let kept = ParkLookupRules.apply(candidate, name: "Moje pumpa", type: .pumptrackDirt, park: ParkInfo(fee: .paid))
        XCTAssertEqual(kept.name, "Moje pumpa")
        XCTAssertEqual(kept.type, .pumptrackDirt)
        XCTAssertEqual(kept.park.fee, .paid)
        XCTAssertEqual(ParkLookupRules.apply(candidate, name: "", type: .railFlat, park: ParkInfo()).type, .pumptrackAsphalt)
    }

    func testAppleType() {
        XCTAssertEqual(ParkLookupRules.appleType(name: "Pumptrack Letňany", isSkateParkCategory: false), .pumptrackAsphalt)
        XCTAssertEqual(ParkLookupRules.appleType(name: "Mystic", isSkateParkCategory: true), .skatepark)
        XCTAssertNil(ParkLookupRules.appleType(name: "Pumpa Shell", isSkateParkCategory: false))
    }
}
