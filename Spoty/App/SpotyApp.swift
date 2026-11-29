import SwiftUI
import SwiftData

@main
struct SpotyApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: Spot.self)
        } catch {
            fatalError("Nepodarilo se otevrit ulozene spoty: \(error)")
        }
        SampleSpots.insertIfEmpty(into: container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if IconSheet.isRequested {
                IconSheet()
            } else {
                ContentView()
            }
            #else
            ContentView()
            #endif
        }
        .modelContainer(container)
    }
}
