import XCTest
import SwiftData
@testable import Spotr

/// Hromadne pridani spotu do seznamu a seznam z importu.
@MainActor
final class ListTests: XCTestCase {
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

    func testBulkAddToPrivateList() throws {
        let context = try makeContext()
        let all = spots(5, in: context)
        let list = ListActions.create(name: "Praha street", in: context)
        ListActions.add(all[0], to: list, myID: "me", in: context)

        let result = ListActions.add(all, to: list, myID: "me", in: context)
        XCTAssertEqual(result, ListActions.BulkResult(added: 4, alreadyThere: 1, skipped: 0))
        let entries = try context.fetch(FetchDescriptor<ListEntry>())
        XCTAssertEqual(Set(entries.map(\.spotID)), Set(all.map(\.id)))
        // Druhe pridani uz nic nepridava.
        XCTAssertEqual(ListActions.add(all, to: list, myID: "me", in: context).added, 0)
    }

    func testBulkAddToCrewListSkipsOtherCrewAndForeignSpots() throws {
        let context = try makeContext()
        let all = spots(4, in: context)
        let crew = ListActions.create(name: "Crew", in: context)
        crew.zoneName = SpotList.crewZoneName(for: crew.id)
        all[1].zone = SyncZone(name: "crew-other", owner: "")
        all[2].addedByID = "someone-else"

        let result = ListActions.add(all, to: crew, myID: "me", in: context)
        XCTAssertEqual(result, ListActions.BulkResult(added: 2, alreadyThere: 0, skipped: 2))
        XCTAssertEqual(all[0].zone.name, crew.zoneName)
        XCTAssertEqual(all[3].zone.name, crew.zoneName)
        XCTAssertEqual(all[1].zone.name, "crew-other")
    }

    func testImportListReusesListWithSameName() throws {
        let context = try makeContext()
        let all = spots(3, in: context)
        _ = ImportCommitter.makeList(named: "Streetovinky", spotIDs: all.prefix(2).map(\.id), context: context)
        _ = ImportCommitter.makeList(named: "streetovinky ", spotIDs: all.map(\.id), context: context)

        let lists = try context.fetch(FetchDescriptor<SpotList>())
        XCTAssertEqual(lists.map(\.name), ["Streetovinky"])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<ListEntry>()), 3)
        XCTAssertNil(ImportCommitter.makeList(named: "  ", spotIDs: all.map(\.id), context: context))
    }

    func testBulkMessageInBothLanguages() {
        defer { Loc.testLanguage = nil }
        let result = ListActions.BulkResult(added: 12, alreadyThere: 3, skipped: 0)
        Loc.testLanguage = "en"
        XCTAssertEqual(ListActions.message(result, listName: "Praha"), "12 spots added to Praha, already there: 3")
        Loc.testLanguage = "cs"
        XCTAssertEqual(ListActions.message(result, listName: "Praha"), "Přidáno do Praha: 12 spotů, už tam bylo: 3")
    }

    func testListColorIsStableAndSpread() {
        let id = UUID()
        XCTAssertEqual(ListColor.index(id), ListColor.index(id), "Stejny seznam = stejna barva vsude")
        let used = Set((0..<200).map { _ in ListColor.index(UUID()) })
        XCTAssertGreaterThan(used.count, 5, "Barvy se rozlozi do palety")
        XCTAssertTrue(used.allSatisfy { (0..<ListColor.palette.count).contains($0) })
    }
}
