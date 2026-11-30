import SwiftUI
import SwiftData

@main
struct SpotrApp: App {
    let container: ModelContainer

    init() {
        do {
            // Databaze spotu zustava ve vlastni slozce appky. Bez pevne cesty by ji SwiftData kvuli
            // App Group (sdilena slozka pro "Sdilet > Spotr") presunula do sdilene slozky a appka
            // by prestala videt dosud ulozene spoty.
            try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            let url = URL.applicationSupportDirectory.appending(path: "default.store")
            container = try ModelContainer(for: Spot.self, configurations: ModelConfiguration(url: url))
        } catch {
            fatalError("Nepodarilo se otevrit ulozene spoty: \(error)")
        }
        #if DEBUG
        // Jen simulator: `-sampleSpots` vrati ukazkove spoty do prazdne databaze (na zkouseni bez importu).
        if ProcessInfo.processInfo.arguments.contains("-sampleSpots") {
            SampleSpots.insertIfEmpty(into: container.mainContext)
        } else {
            SampleSpots.removeAll(from: container.mainContext)
        }
        #else
        SampleSpots.removeAll(from: container.mainContext)
        #endif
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
