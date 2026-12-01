import SwiftUI
import SwiftData

/// Co je potreba vedet pro odznaky: prispevky do komunity (z verejne databaze) a moje veci
/// v telefonu (profil, seznamy, crew, hodnoceni, street knowledge, typy a mista mych spotu).
struct BadgeStats: Equatable {
    var contributions = Contributions()
    var streak = 0
    var profileDone = false
    var listEntries = 0
    var crews = 0
    var ratings = 0
    var knowledge = 0
    /// Ruzne typy spotu na moji mape (jen hlavni typ).
    var spotTypes = 0
    /// Ruzna mesta (dlazdice geohash 4, zhruba 20 x 40 km) s mymi spoty.
    var cities = 0

    /// Spocita, co jde z databaze v telefonu. Komunitni spoty od ostatnich a ukazkove se nepocitaji.
    @MainActor
    static func collect(context: ModelContext, myID: String, nickname: String, sports: [Sport],
                        contributions: Contributions?, streak: Int) -> BadgeStats {
        var stats = BadgeStats()
        stats.contributions = contributions ?? Contributions()
        stats.streak = streak
        stats.profileDone = !nickname.trimmingCharacters(in: .whitespaces).isEmpty && !sports.isEmpty
        stats.listEntries = (try? context.fetchCount(FetchDescriptor<ListEntry>())) ?? 0
        stats.crews = (try? context.fetchCount(FetchDescriptor<SpotCrew>())) ?? 0
        let me = myID.isEmpty ? "me" : myID
        let ratings = (try? context.fetch(FetchDescriptor<SpotRating>())) ?? []
        stats.ratings = ratings.filter { $0.authorID == me || $0.authorID == myID }.count
        let knowledge = (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? []
        stats.knowledge = knowledge.filter { $0.authorID == me || $0.authorID == myID || $0.authorID.isEmpty }.count
        let spots = ((try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { !$0.isCommunity && !$0.isSample }))) ?? [])
            .filter { !$0.isAddedByOther(myID: myID) }
        stats.spotTypes = Set(spots.map(\.typeRaw)).count
        stats.cities = Set(spots.map { Geohash.encode(latitude: $0.latitude, longitude: $0.longitude, precision: 4) }).count
        return stats
    }
}

/// Odznaky (2026-12-01, puvodne 7 za prispevky z faze 3). Poradi = cesta: prvni jsou snadne
/// (profil, seznam, street knowledge), aby clovek hned neco ziskal a vedel, kam dal.
/// Dalsi v poradi, ktery jeste nemam, se ukazuje v profilu jako "Dalsi odznak".
enum Badge: String, CaseIterable, Identifiable {
    case profile, collector, firstSpot, bedna, crew, judge, spotCheck, firstPhoto
    case allRounder, traveller, onARoll, storyteller, spotHunter, photographer
    case watchdog, machine, mapper, legend

    var id: String { rawValue }

    /// Kreslena ikonka: vlastni silueta z `design/generate_icons.py` (`badge-<id>`) nebo systemovy symbol.
    enum Glyph {
        case asset(String)
        case symbol(String)
    }

    var name: String {
        switch self {
        case .profile: String(localized: "Profile done", comment: "Badge")
        case .collector: String(localized: "Collector", comment: "Badge")
        case .firstSpot: String(localized: "First spot", comment: "Badge")
        case .bedna: String(localized: "Street scholar", comment: "Badge for street knowledge, Czech: Bedna")
        case .crew: String(localized: "Crew", comment: "Badge")
        case .judge: String(localized: "Judge", comment: "Badge")
        case .spotCheck: String(localized: "Spot check", comment: "Badge")
        case .firstPhoto: String(localized: "First photo", comment: "Badge")
        case .allRounder: String(localized: "All-rounder", comment: "Badge")
        case .traveller: String(localized: "Traveller", comment: "Badge")
        case .onARoll: String(localized: "On a roll", comment: "Badge")
        case .storyteller: String(localized: "Storyteller", comment: "Badge")
        case .spotHunter: String(localized: "Spot hunter", comment: "Badge")
        case .photographer: String(localized: "Photographer", comment: "Badge")
        case .watchdog: String(localized: "Watchdog", comment: "Badge")
        case .machine: String(localized: "Machine", comment: "Badge")
        case .mapper: String(localized: "Mapper", comment: "Badge")
        case .legend: String(localized: "Local legend", comment: "Badge")
        }
    }

    /// Co pro odznak udelat.
    var requirement: String {
        switch self {
        case .profile: String(localized: "Pick a nickname and what you ride", comment: "Badge requirement")
        case .collector: String(localized: "Save a spot to a list", comment: "Badge requirement")
        case .firstSpot: String(localized: "Share your first spot", comment: "Badge requirement")
        case .bedna: String(localized: "Add an ABD or a video part to a spot", comment: "Badge requirement")
        case .crew: String(localized: "Start a crew or join one", comment: "Badge requirement")
        case .judge: String(localized: "Rate 5 spots", comment: "Badge requirement")
        case .spotCheck: String(localized: "Post a status update", comment: "Badge requirement")
        case .firstPhoto: String(localized: "Add a photo to a shared spot", comment: "Badge requirement")
        case .allRounder: String(localized: "Have 5 types of spots on your map", comment: "Badge requirement")
        case .traveller: String(localized: "Have spots in 3 different cities", comment: "Badge requirement")
        case .onARoll: String(localized: "Contribute 4 weeks in a row", comment: "Badge requirement")
        case .storyteller: String(localized: "Describe 10 spots", comment: "Badge requirement")
        case .spotHunter: String(localized: "Share 10 spots", comment: "Badge requirement")
        case .photographer: String(localized: "Add 20 photos", comment: "Badge requirement")
        case .watchdog: String(localized: "Post 10 status updates", comment: "Badge requirement")
        case .machine: String(localized: "Contribute 12 weeks in a row", comment: "Badge requirement")
        case .mapper: String(localized: "Share 50 spots", comment: "Badge requirement")
        case .legend: String(localized: "Reach 500 points", comment: "Badge requirement")
        }
    }

    var glyph: Glyph {
        switch self {
        case .profile: .symbol("person.fill.checkmark")
        case .collector: .symbol("bookmark.fill")
        case .firstSpot: .symbol("mappin")
        case .bedna: .asset("badge-bedna")
        case .crew: .symbol("person.3.fill")
        case .judge: .symbol("star.fill")
        case .spotCheck: .symbol("checkmark")
        case .firstPhoto: .symbol("camera.fill")
        case .allRounder: .asset("badge-allrounder")
        case .traveller: .asset("badge-traveller")
        case .onARoll: .symbol("flame.fill")
        case .storyteller: .symbol("text.quote")
        case .spotHunter: .symbol("scope")
        case .photographer: .symbol("camera.aperture")
        case .watchdog: .symbol("eye.fill")
        case .machine: .symbol("bolt.fill")
        case .mapper: .symbol("map.fill")
        case .legend: .symbol("crown.fill")
        }
    }

    /// Barvy z mapy (typy spotu), zluta ma tmavou ikonku jako schody.
    var color: Color {
        switch self {
        case .profile, .firstSpot, .spotHunter, .bedna: SpotrColors.box
        case .collector, .crew, .allRounder, .storyteller: SpotrColors.trans
        case .judge, .traveller, .mapper, .legend: SpotrColors.drop
        case .spotCheck, .watchdog: Color(red: 0.10, green: 0.62, blue: 0.55)
        case .firstPhoto, .photographer: Color(red: 0.91, green: 0.33, blue: 0.55)
        case .onARoll, .machine: SpotrColors.rail
        }
    }

    var glyphColor: Color { color == SpotrColors.drop ? SpotrColors.darkGlyph : .white }

    /// Postup k odznaku: kolik mam a kolik je potreba.
    func progress(_ s: BadgeStats) -> (have: Int, need: Int) {
        let c = s.contributions
        return switch self {
        case .profile: (s.profileDone ? 1 : 0, 1)
        case .collector: (s.listEntries, 1)
        case .firstSpot: (c.spots, 1)
        case .bedna: (s.knowledge, 1)
        case .crew: (s.crews, 1)
        case .judge: (s.ratings, 5)
        case .spotCheck: (c.updates, 1)
        case .firstPhoto: (c.photos, 1)
        case .allRounder: (s.spotTypes, 5)
        case .traveller: (s.cities, 3)
        case .onARoll: (s.streak, 4)
        case .storyteller: (c.notes, 10)
        case .spotHunter: (c.spots, 10)
        case .photographer: (c.photos, 20)
        case .watchdog: (c.updates, 10)
        case .machine: (s.streak, 12)
        case .mapper: (c.spots, 50)
        case .legend: (c.points, 500)
        }
    }

    func isEarned(by stats: BadgeStats) -> Bool {
        let p = progress(stats)
        return p.have >= p.need
    }

    static func earned(by stats: BadgeStats) -> [Badge] { allCases.filter { $0.isEarned(by: stats) } }

    /// Dalsi odznak na ceste (prvni nezskany v poradi).
    static func next(for stats: BadgeStats) -> Badge? { allCases.first { !$0.isEarned(by: stats) } }
}

/// Ktere odznaky uz jsem videl (oslava jen jednou) a fronta novych na oslavu.
@MainActor @Observable
final class BadgeTracker {
    static let shared = BadgeTracker()

    private(set) var stats = BadgeStats()
    /// Novy odznak k oslave (ukaze se jeden po druhem).
    private(set) var celebrating: Badge?
    /// Uvod do odznaku po prvnim spusteni (po onboardingu).
    var showIntro = false

    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private var queue: [Badge] = []
    @ObservationIgnored private var seen: Set<String>
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var pending: Task<Void, Never>?

    private static let seenKey = "badges.seen"

    private init() {
        let stored = UserDefaults.standard.stringArray(forKey: Self.seenKey)
        seen = Set(stored ?? [])
        isFirstRun = stored == nil
    }

    /// Jeste nikdy nepocitano: co uz mam (stary uzivatel po aktualizaci), se oslavovat nebude.
    @ObservationIgnored private var isFirstRun: Bool

    var earned: [Badge] { Badge.earned(by: stats) }
    var next: Badge? { Badge.next(for: stats) }

    func start(container: ModelContainer) {
        guard self.container == nil else { return }
        self.container = container
        observer = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { BadgeTracker.shared.scheduleRefresh() }
        }
        refresh()
    }

    /// Prepocet za chvili (vic ulozeni za sebou = jeden prepocet).
    func scheduleRefresh() {
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            refresh()
        }
    }

    func refresh() {
        guard let context = container?.mainContext else { return }
        let sync = CloudSync.shared
        let community = Community.shared
        let new = BadgeStats.collect(context: context, myID: sync.myID, nickname: sync.nickname, sports: sync.sports,
                                     contributions: community.contributions, streak: community.level?.streak ?? 0)
        if new != stats { stats = new }
        let earnedNow = Set(Badge.earned(by: new).map(\.rawValue))
        let fresh = Badge.allCases.filter { earnedNow.contains($0.rawValue) && !seen.contains($0.rawValue) }
        guard !fresh.isEmpty || isFirstRun else { return }
        seen.formUnion(earnedNow)
        UserDefaults.standard.set(Array(seen), forKey: Self.seenKey)
        if isFirstRun {
            // Stary uzivatel po aktualizaci: odznaky uz ma, jen se ulozi. Novy ma zatim nic.
            isFirstRun = false
            return
        }
        // Behem uvodu se profil oslavuje primo v nem.
        queue += fresh.filter { !(showIntro && $0 == .profile) }
        showNextCelebration()
    }

    private func dismissCelebration() {
        celebrating = nil
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            showNextCelebration()
        }
    }

    private func showNextCelebration() {
        guard celebrating == nil, !showIntro, !queue.isEmpty else { return }
        let badge = queue.removeFirst()
        celebrating = badge
        CelebrationWindow.show(badge) { BadgeTracker.shared.dismissCelebration() }
    }

    /// Po onboardingu: uvod do odznaku s prvnim ziskanym (Profil hotovy).
    func onboardingFinished() {
        showIntro = true
        refresh()
    }

    func introFinished() {
        showIntro = false
        showNextCelebration()
    }

    #if DEBUG
    /// Jen simulator (`-celebrate <id>`): ukaze oslavu odznaku.
    func celebrateForDemo(_ badge: Badge) {
        queue.append(badge)
        showNextCelebration()
    }
    #endif
}
