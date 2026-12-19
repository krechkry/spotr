import SwiftUI
import SwiftData
import CloudKit
import UserNotifications

@main
struct SpotrApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    let container: ModelContainer

    init() {
        do {
            // Databaze spotu zustava ve vlastni slozce appky. Bez pevne cesty by ji SwiftData kvuli
            // App Group (sdilena slozka pro "Sdilet > Spotr") presunula do sdilene slozky a appka
            // by prestala videt dosud ulozene spoty.
            // iCloud resi `CloudSync` (CKSyncEngine), ne SwiftData: ta umi jen soukromou databazi bez sdileni.
            try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            let url = URL.applicationSupportDirectory.appending(path: "default.store")
            container = try ModelContainer(
                for: Spot.self, SpotList.self, SpotCrew.self, ListEntry.self, SpotRating.self, SpotKnowledge.self,
                configurations: ModelConfiguration(url: url, cloudKitDatabase: .none)
            )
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
        // `-demoManySpots <pocet>`: tisice vymyslenych spotu na mereni vykonu mapy.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-demoManySpots") {
            let count = i + 1 < args.count ? Int(args[i + 1]) ?? 5000 : 5000
            // `-demoManyDelay <s>`: spoty prijdou az po chvili, jako stazene dlazdice komunity po startu.
            if let d = args.firstIndex(of: "-demoManyDelay"), d + 1 < args.count, let delay = Double(args[d + 1]) {
                let context = container.mainContext
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { DemoManySpots.make(count: count, in: context) }
            } else {
                DemoManySpots.make(count: count, in: container.mainContext)
            }
        }
        #else
        SampleSpots.removeAll(from: container.mainContext)
        #endif
        CloudSync.shared.start(container: container)
        Community.shared.start(container: container)
        BadgeTracker.shared.start(container: container)
        PlaceResolver.shared.start(container: container)
        #if DEBUG
        // `-demoCacheFill <pocet>`: plna mezipamet komunity se starymi dlazdicemi a fotkami (uklid, misto v Ucet).
        // `-cacheCleanNow`: uklid mezipameti hned pri spusteni (jinak az po prvnim stazeni dlazdic, bez iCloudu nikdy).
        if let i = args.firstIndex(of: "-demoCacheFill") {
            let count = i + 1 < args.count ? Int(args[i + 1]) ?? 1000 : 1000
            DemoCacheFill.make(count: count, in: container.mainContext)
        }
        if args.contains("-cacheCleanNow") {
            let start = Date()
            let removed = Community.shared.cleanCache(all: false)
            print("Community cache: removed \(removed) spots in \(Int(Date().timeIntervalSince(start) * 1000)) ms")
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            Group {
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
            // Jen svetly vzhled (2026-12-01), pojistka k UIUserInterfaceStyle = Light v Info.plist.
            .preferredColorScheme(.light)
        }
        .modelContainer(container)
    }
}

/// Push od iCloudu (zmeny od crew) a otevreni odkazu na crew seznam.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// Tuk na upozorneni na zamcene obrazovce: appka otevre centrum upozorneni.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        await MainActor.run { AlertCenter.shared.openRequested = true }
    }

    /// Kdyz je appka otevrena, banner se neukazuje: staci cervena tecka na zvonku.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        []
    }

    /// Push o nove fotce, hodnoceni nebo nahlaseni (komunita). Ostatni pushe si bere CKSyncEngine sam.
    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        let handled = await MainActor.run { Community.shared.handlePush(userInfo) }
        return handled ? .newData : .noData
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    /// Appka nebezela a otevrela se odkazem na crew seznam.
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let metadata = connectionOptions.cloudKitShareMetadata {
            MainActor.assumeIsolated { CloudSync.shared.accept(metadata) }
        }
    }

    /// Odkaz na crew seznam, kdyz appka uz bezi.
    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        MainActor.assumeIsolated { CloudSync.shared.accept(cloudKitShareMetadata) }
    }
}
