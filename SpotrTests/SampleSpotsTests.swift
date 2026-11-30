import XCTest
import SwiftData
@testable import Spotr

/// Ukazkove spoty se pri spusteni mazou, vlastni a importovane spoty zustavaji.
@MainActor
final class SampleSpotsTests: XCTestCase {
    func testRemovesOnlySampleSpots() throws {
        let container = try ModelContainer(for: Spot.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = container.mainContext

        let sample = Spot(name: "Rail 1", type: .railFlat, latitude: 50.1, longitude: 14.4, isSample: true)
        let sampleWithPhoto = Spot(name: "Ledge 2", type: .boxFlat, latitude: 50.2, longitude: 14.5, isSample: true)
        sampleWithPhoto.photoIDs = ["test-photo"]
        let mine = Spot(name: "Moje schody", type: .stairs, latitude: 50.3, longitude: 14.6)
        let imported = Spot(name: "Z mapy", type: .gap, latitude: 50.4, longitude: 14.7)
        imported.importSource = "Google My Maps: Test"
        for spot in [sample, sampleWithPhoto, mine, imported] { context.insert(spot) }
        try context.save()

        SampleSpots.removeAll(from: context)

        let left = try context.fetch(FetchDescriptor<Spot>())
        XCTAssertEqual(Set(left.map(\.name)), ["Ledge 2", "Moje schody", "Z mapy"])
        // Ukazkovy spot s pridanou fotkou zustane jako vlastni.
        XCTAssertFalse(left.contains(where: \.isSample))

        // Druhe spusteni uz nic nemeni.
        SampleSpots.removeAll(from: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Spot>()), 3)
    }
}
