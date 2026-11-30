import XCTest
import SwiftData
@testable import Spotr

/// Crew jako skupina: vic seznamu v jedne zone, clenstvi v zone crew, prevod starych crew seznamu.
@MainActor
final class CrewTests: XCTestCase {
    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: Spot.self, SpotList.self, SpotCrew.self, ListEntry.self, SpotRating.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        return ModelContext(container)
    }

    private func spots(_ count: Int, in context: ModelContext) -> [Spot] {
        (0..<count).map { i in
            let spot = Spot(name: "Spot \(i)", type: .railFlat, latitude: 50 + Double(i) / 1000, longitude: 14.4)
            context.insert(spot)
            return spot
        }
    }

    func testCrewIDComesFromZoneName() {
        let crew = SpotCrew(name: "Praha BMX")
        XCTAssertEqual(SpotList.crewID(fromZoneName: crew.zoneName), crew.id)
        XCTAssertNil(SpotList.crewID(fromZoneName: "Spots"))
        XCTAssertFalse(crew.isJoined)
    }

    func testTwoListsInOneCrewShareTheSpot() throws {
        let context = try makeContext()
        let all = spots(2, in: context)
        let crew = ListActions.createCrew(name: "Crew", nickname: "K", in: context)
        let trip = ListActions.createList(name: "Trip", in: crew, nickname: "K", in: context)
        let plazas = ListActions.createList(name: "Plazas", in: crew, nickname: "K", in: context)

        XCTAssertEqual(ListActions.add(all[0], to: trip, myID: "me", in: context), .added)
        XCTAssertEqual(all[0].zone, crew.zone)
        // Stejny spot i do druheho seznamu stejne crew.
        XCTAssertEqual(ListActions.add(all[0], to: plazas, myID: "me", in: context), .added)
        XCTAssertEqual(ListActions.add(all[0], to: plazas, myID: "me", in: context), .alreadyThere)
        let entries = try context.fetch(FetchDescriptor<ListEntry>())
        XCTAssertEqual(entries.count, 2)
        XCTAssertTrue(entries.allSatisfy { $0.zone == crew.zone })
        XCTAssertEqual(ListActions.spotIDs(in: crew, spots: all), [all[0].id])

        // Odebrani z jednoho seznamu: spot zustava v crew (je v druhem seznamu).
        ListActions.remove(all[0], from: trip, myID: "me", in: context)
        XCTAssertEqual(all[0].zone, crew.zone)
        // Odebrani z posledniho seznamu: muj spot se vrati do moji zony.
        ListActions.remove(all[0], from: plazas, myID: "me", in: context)
        XCTAssertEqual(all[0].zone, .main)
    }

    func testSpotFromOtherCrewCantJoin() throws {
        let context = try makeContext()
        let all = spots(1, in: context)
        let first = ListActions.createCrew(name: "Prvni", nickname: "", in: context)
        let second = ListActions.createCrew(name: "Druha", nickname: "", in: context)
        let a = ListActions.createList(name: "A", in: first, nickname: "", in: context)
        let b = ListActions.createList(name: "B", in: second, nickname: "", in: context)
        ListActions.add(all[0], to: a, myID: "me", in: context)
        XCTAssertEqual(ListActions.add(all[0], to: b, myID: "me", in: context), .inOtherCrew("Prvni"))
    }

    func testPrivateListMovesToCrew() throws {
        let context = try makeContext()
        let all = spots(3, in: context)
        let list = ListActions.create(name: "Praha street", in: context)
        for spot in all { ListActions.add(spot, to: list, myID: "me", in: context) }
        let other = ListActions.createCrew(name: "Jina", nickname: "", in: context)
        all[2].zone = other.zone
        let crew = ListActions.createCrew(name: "Crew", nickname: "", in: context)

        ListActions.moveToCrew(list, crew: crew, myID: "me", in: context)
        XCTAssertEqual(list.zone, crew.zone)
        XCTAssertEqual(all[0].zone, crew.zone)
        XCTAssertEqual(all[2].zone, other.zone)
        let entries = try context.fetch(FetchDescriptor<ListEntry>())
        XCTAssertEqual(Set(entries.map(\.spotID)), [all[0].id, all[1].id])
        XCTAssertTrue(entries.allSatisfy { $0.zone == crew.zone })
    }

    func testLegacyCrewListBecomesCrew() throws {
        let context = try makeContext()
        let all = spots(3, in: context)
        // Crew seznam z buildu 5: zona "crew-<id seznamu>", spoty lezi v zone, bez ListEntry.
        let legacy = SpotList(name: "BCN trip")
        legacy.zoneName = SpotList.crewZoneName(for: legacy.id)
        legacy.zoneOwner = "_owner"
        legacy.shareURL = "https://www.icloud.com/share/x"
        legacy.ownerNickname = "Honza"
        context.insert(legacy)
        all[0].zone = legacy.zone
        all[1].zone = legacy.zone

        XCTAssertTrue(ListActions.migrateLegacyCrews(in: context))
        let crews = try context.fetch(FetchDescriptor<SpotCrew>())
        XCTAssertEqual(crews.count, 1)
        XCTAssertEqual(crews.first?.id, legacy.id)
        XCTAssertEqual(crews.first?.name, "BCN trip")
        XCTAssertEqual(crews.first?.zone, legacy.zone)
        XCTAssertTrue(crews.first?.isJoined ?? false)
        let entries = try context.fetch(FetchDescriptor<ListEntry>())
        XCTAssertEqual(ListActions.spotIDs(in: legacy, spots: all, entries: entries), [all[0].id, all[1].id])
        // Podruhe uz se nic nemeni.
        XCTAssertFalse(ListActions.migrateLegacyCrews(in: context))
    }

    func testCrewFilterIsRemembered() throws {
        var filter = SpotFilter()
        filter.crewID = UUID()
        XCTAssertTrue(filter.isActive)
        XCTAssertEqual(filter.activeCount, 1)
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "CrewTests"))
        defaults.removePersistentDomain(forName: "CrewTests")
        filter.save(to: defaults)
        XCTAssertEqual(SpotFilter.load(from: defaults).crewID, filter.crewID)
    }
}
