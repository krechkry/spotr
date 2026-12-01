import SwiftUI
import SwiftData
import CoreLocation

// Uspechy jako skilltree (2026-12-01). Krystof: "Muj cil neni aby lidi prispivali pravidelne.
// Nechci aby ta appka byla otravna. Chci aby si zakladali crews, aby cestovali (...) a aby byli
// s kamosema a shredili, aby to sdileli." a "chci aby vyplnovali spoty komplet a udrzovali je aktualni".
//
// Pravidla: zadny streak, nic nevyprsi a nic neklesa, pocita se co clovek udelal, ne jak casto.
// Importy se do cestovani nepocitaji (nejdou nafarmit). Kazda vetev ma vlastni level = kolik
// odznaku v ni mam, vetve se mezi sebou neporovnavaji. Rozhodnuti a duvody: docs/decisions.md.

/// Vetev skilltree. Kazda ma barvu z mapy a vlastni cestu odznaku.
enum SkillBranch: String, CaseIterable, Identifiable {
    case crew, trips, spots, knowledge, sharing

    var id: String { rawValue }

    var name: String {
        switch self {
        case .crew: String(localized: "Crew", comment: "Skill branch")
        case .trips: String(localized: "Trips", comment: "Skill branch")
        case .spots: String(localized: "Spot care", comment: "Skill branch: spots filled in and up to date")
        case .knowledge: String(localized: "Street knowledge", comment: "Skill branch")
        case .sharing: String(localized: "Sharing", comment: "Skill branch")
        }
    }

    /// Jedna veta: co se v teto vetvi pocita.
    var about: String {
        switch self {
        case .crew: String(localized: "Riding with your people.")
        case .trips: String(localized: "Spots far from home. Imports don't count.")
        case .spots: String(localized: "Spots filled in and up to date.")
        case .knowledge: String(localized: "ABDs and video parts.")
        case .sharing: String(localized: "Spots that reach other riders.")
        }
    }

    var color: Color {
        switch self {
        case .crew: Color(red: 0.95, green: 0.53, blue: 0.13)
        case .trips: SpotrColors.box
        case .spots: SpotrColors.drop
        case .knowledge: SpotrColors.trans
        case .sharing: SpotrColors.rail
        }
    }

    /// Ikonka vetve = ikonka jejiho typickeho odznaku.
    var glyph: String {
        switch self {
        case .crew: "badge-crewUp"
        case .trips: "badge-longHaul"
        case .spots: "badge-statusCheck"
        case .knowledge: "badge-videoPart"
        case .sharing: "badge-passItOn"
        }
    }

    var badges: [Badge] { Badge.allCases.filter { $0.branch == self } }

    /// Level vetve = pocet ziskanych odznaku v ni (nikdy neklesa, odznak se neodebira).
    func level(_ stats: BadgeStats) -> Int { badges.filter { $0.isEarned(by: stats) }.count }
}

/// Odznaky. Poradi v ramci vetve = cesta od snadneho k tezsimu.
enum Badge: String, CaseIterable, Identifiable {
    case profile
    case crewUp, plusOne, fullCrew, session
    case outOfTown, tripList, tour, longHaul
    case dialed, filledIn, statusCheck, freshShot, spotBook
    case abd, videoPart, bedna, noLabels
    case passItOn, onTheMap, guestShot, topSpot

    var id: String { rawValue }

    /// Profil je start, nepatri do zadne vetve.
    var branch: SkillBranch? {
        switch self {
        case .profile: nil
        case .crewUp, .plusOne, .fullCrew, .session: .crew
        case .outOfTown, .tripList, .tour, .longHaul: .trips
        case .dialed, .filledIn, .statusCheck, .freshShot, .spotBook: .spots
        case .abd, .videoPart, .bedna, .noLabels: .knowledge
        case .passItOn, .onTheMap, .guestShot, .topSpot: .sharing
        }
    }

    var name: String {
        switch self {
        case .profile: String(localized: "Profile", comment: "Badge")
        case .crewUp: String(localized: "Crew up", comment: "Badge")
        case .plusOne: String(localized: "Plus one", comment: "Badge")
        case .fullCrew: String(localized: "Full squad", comment: "Badge")
        case .session: String(localized: "Session", comment: "Badge")
        case .outOfTown: String(localized: "Out of town", comment: "Badge")
        case .tripList: String(localized: "Trip list", comment: "Badge")
        case .tour: String(localized: "Tour", comment: "Badge")
        case .longHaul: String(localized: "Long haul", comment: "Badge")
        case .dialed: String(localized: "Dialed", comment: "Badge: spot filled in completely")
        case .filledIn: String(localized: "Filled in", comment: "Badge")
        case .statusCheck: String(localized: "Status check", comment: "Badge")
        case .freshShot: String(localized: "Fresh shot", comment: "Badge")
        case .spotBook: String(localized: "Spot book", comment: "Badge")
        case .abd: String(localized: "ABD", comment: "Badge")
        case .videoPart: String(localized: "Video part", comment: "Badge")
        case .bedna: String(localized: "Walking archive", comment: "Badge, Czech: Bedna (slang for a clever head)")
        case .noLabels: String(localized: "No labels", comment: "Badge: street knowledge for more sports")
        case .passItOn: String(localized: "Pass it on", comment: "Badge")
        case .onTheMap: String(localized: "On the map", comment: "Badge")
        case .guestShot: String(localized: "Guest shot", comment: "Badge")
        case .topSpot: String(localized: "Top spot", comment: "Badge")
        }
    }

    /// Podminka jednou vetou.
    var requirement: String {
        switch self {
        case .profile: String(localized: "Pick a nickname and what you ride.", comment: "Badge requirement")
        case .crewUp: String(localized: "Start a crew or join one.", comment: "Badge requirement")
        case .plusOne: String(localized: "Someone joins your crew through your invite.", comment: "Badge requirement")
        case .fullCrew: String(localized: "Be in a crew of 5 or more.", comment: "Badge requirement")
        case .session: String(localized: "3 people from your crew rate the same spot.", comment: "Badge requirement")
        case .outOfTown: String(localized: "Add or save a spot 100 km from where most of your spots are.", comment: "Badge requirement")
        case .tripList: String(localized: "Make a list with 5 spots outside your city.", comment: "Badge requirement")
        case .tour: String(localized: "Have spots in 5 different cities.", comment: "Badge requirement")
        case .longHaul: String(localized: "Add or save a spot 1000 km from home.", comment: "Badge requirement")
        case .dialed: String(localized: "Fill in a spot 6 out of 6.", comment: "Badge requirement")
        case .filledIn: String(localized: "Fill in what's missing on a spot that was already on the map.", comment: "Badge requirement")
        case .statusCheck: String(localized: "Report if a spot is still there, skatestopped or demolished.", comment: "Badge requirement")
        case .freshShot: String(localized: "Add a new photo to a spot older than half a year.", comment: "Badge requirement")
        case .spotBook: String(localized: "Have 10 spots filled in 6 out of 6.", comment: "Badge requirement")
        case .abd: String(localized: "Log a trick that's already been done on a spot.", comment: "Badge requirement")
        case .videoPart: String(localized: "Add a video part to a spot.", comment: "Badge requirement")
        case .bedna: String(localized: "Street knowledge on 10 different spots.", comment: "Badge requirement")
        case .noLabels: String(localized: "Street knowledge for 2 different sports.", comment: "Badge requirement")
        case .passItOn: String(localized: "Send a spot or a crew invite with Share.", comment: "Badge requirement")
        case .onTheMap: String(localized: "Share a spot with the community.", comment: "Badge requirement")
        case .guestShot: String(localized: "Approve a photo someone added to your spot.", comment: "Badge requirement")
        case .topSpot: String(localized: "Your shared spot gets Top from other riders.", comment: "Badge requirement")
        }
    }

    /// Vlastni silueta z `design/generate_icons.py`.
    var glyph: String { "badge-\(rawValue)" }

    var color: Color { branch?.color ?? SpotrColors.box }

    var glyphColor: Color { color == SpotrColors.drop ? SpotrColors.darkGlyph : .white }

    /// Kolik mam a kolik je potreba.
    func progress(_ s: BadgeStats) -> (have: Int, need: Int) {
        switch self {
        case .profile: (s.profileDone ? 1 : 0, 1)
        case .crewUp: (s.crews, 1)
        case .plusOne: (s.invitesAccepted, 1)
        case .fullCrew: (s.biggestCrew, 5)
        case .session: (s.crewSessions, 1)
        case .outOfTown: (s.farthestKm >= 100 ? 1 : 0, 1)
        case .tripList: (s.tripListSpots, 5)
        case .tour: (s.cities, 5)
        case .longHaul: (s.farthestKm >= 1000 ? 1 : 0, 1)
        case .dialed: (s.completeSpots, 1)
        case .filledIn: (s.filledIn, 1)
        case .statusCheck: (s.statusUpdates, 1)
        case .freshShot: (s.freshShots, 1)
        case .spotBook: (s.completeSpots, 10)
        case .abd: (s.abds, 1)
        case .videoPart: (s.videoParts, 1)
        case .bedna: (s.knowledgeSpots, 10)
        case .noLabels: (s.knowledgeSports, 2)
        case .passItOn: (s.shares, 1)
        case .onTheMap: (s.published, 1)
        case .guestShot: (s.guestShots, 1)
        case .topSpot: (s.topSpots, 1)
        }
    }

    func isEarned(by stats: BadgeStats) -> Bool {
        let p = progress(stats)
        return p.have >= p.need
    }

    static func earned(by stats: BadgeStats) -> [Badge] { allCases.filter { $0.isEarned(by: stats) } }
}

/// Co se pro odznaky pocita. Vsechno z telefonu (moje spoty, seznamy, crew, hodnoceni, street
/// knowledge, zapis `AchievementLog`) a z poctu ve verejne databazi (zverejnene spoty, updaty stavu).
struct BadgeStats: Equatable {
    var profileDone = false
    // Crew
    var crews = 0
    /// Moje crew, do ktere se nekdo pridal na pozvanku (pocet takovych crew).
    var invitesAccepted = 0
    var biggestCrew = 0
    /// Spoty v crew, ktere ohodnotili aspon 3 lidi z crew.
    var crewSessions = 0
    // Cestovani (bez importu)
    var farthestKm = 0
    var cities = 0
    /// Nejvic spotu mimo moje mesto v jednom seznamu.
    var tripListSpots = 0
    // Spoty
    var completeSpots = 0
    var filledIn = 0
    var statusUpdates = 0
    var freshShots = 0
    // Street knowledge
    var abds = 0
    var videoParts = 0
    var knowledgeSpots = 0
    var knowledgeSports = 0
    // Sdileni
    var shares = 0
    var published = 0
    var guestShots = 0
    var topSpots = 0

    /// Spocita, co jde z databaze v telefonu a ze zapisu.
    @MainActor
    static func collect(context: ModelContext, myID: String, nickname: String, sports: [Sport],
                        contributions: Contributions?, log: AchievementLog.Snapshot) -> BadgeStats {
        var s = BadgeStats()
        let me = myID.isEmpty ? "me" : myID
        let isMe: (String) -> Bool = { $0.isEmpty || $0 == me || $0 == myID }
        s.profileDone = !nickname.trimmingCharacters(in: .whitespaces).isEmpty && !sports.isEmpty

        // Crew
        let crews = (try? context.fetch(FetchDescriptor<SpotCrew>())) ?? []
        s.crews = crews.count
        s.invitesAccepted = crews.filter { !$0.isJoined && $0.memberCount >= 2 }.count
        s.biggestCrew = crews.map(\.memberCount).max() ?? 0
        let crewZones = Set(crews.map(\.zoneName))
        let ratings = (try? context.fetch(FetchDescriptor<SpotRating>())) ?? []
        var raters: [UUID: Set<String>] = [:]
        for r in ratings where crewZones.contains(r.zoneName) && (1...5).contains(r.stars) {
            raters[r.spotID, default: []].insert(r.authorID)
        }
        s.crewSessions = raters.values.filter { $0.count >= 3 }.count

        // Cestovani: domov = mesto (geohash 4) s nejvic mymi spoty (i z importu), daleko = muj spot
        // pridany v appce nebo spot ulozeny do seznamu, ale nikdy z importu.
        let all = (try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { !$0.isSample }))) ?? []
        let mine = all.filter { !$0.isCommunity && !$0.isAddedByOther(myID: myID) }
        let mineIDs = Set(mine.map(\.id))
        let entries = (try? context.fetch(FetchDescriptor<ListEntry>())) ?? []
        let byID = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let listed = Set(entries.map(\.spotID))
        let travel = all.filter { $0.importSource.isEmpty && (listed.contains($0.id) || mineIDs.contains($0.id)) }
        let lists = Dictionary(grouping: entries, by: \.listID).values.map { group in
            group.compactMap { byID[$0.spotID] }.filter { $0.importSource.isEmpty }.map(\.coordinate)
        }
        let trip = TravelStats.compute(home: mine.map(\.coordinate), visited: travel.map(\.coordinate), lists: lists)
        s.farthestKm = trip.farthestKm
        s.cities = trip.cities
        s.tripListSpots = trip.bestTripList

        // Spoty
        s.completeSpots = mine.filter { SpotCompleteness(spot: $0).isComplete }.count
        s.filledIn = log.filledIn
        s.statusUpdates = max(log.statusUpdates, contributions?.updates ?? 0)
        s.freshShots = log.freshShots

        // Street knowledge (jen moje zapisy)
        let knowledge = ((try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? []).filter { isMe($0.authorID) }
        s.abds = knowledge.filter { $0.kindRaw == KnowledgeKind.abd.rawValue }.count
        s.videoParts = knowledge.filter { $0.kindRaw == KnowledgeKind.video.rawValue }.count
        s.knowledgeSpots = Set(knowledge.map(\.spotID)).count
        s.knowledgeSports = Set(knowledge.map(\.sportRaw)).count

        // Sdileni
        s.shares = log.shares
        let published = mine.filter { $0.publishedAt != nil }
        s.published = max(published.count, contributions?.spots ?? 0)
        s.guestShots = log.guestShots
        var community: [UUID: [Int]] = [:]
        for r in ratings where r.zoneName == SyncZone.community.name && !isMe(r.authorID) {
            community[r.spotID, default: []].append(r.stars)
        }
        s.topSpots = published.filter { Highlight.isTop(RatingSummary.make(community[$0.id] ?? [])) }.count
        return s
    }
}

/// Cestovani jako cisty vypocet (testovatelny): domov, nejvzdalenejsi spot, pocet mest, trip list.
enum TravelStats {
    struct Result: Equatable {
        var farthestKm = 0
        var cities = 0
        var bestTripList = 0
    }

    /// Mimo mesto = dal nez 50 km od domova.
    static let outsideKm = 50.0

    /// - Parameters:
    ///   - home: moje spoty (i z importu), podle nich se urci domov (mesto s nejvic spoty).
    ///   - visited: spoty, ktere se pocitaji do cestovani (bez importu).
    ///   - lists: spoty v kazdem seznamu (bez importu).
    static func compute(home: [CLLocationCoordinate2D], visited: [CLLocationCoordinate2D], lists: [[CLLocationCoordinate2D]]) -> Result {
        var result = Result()
        result.cities = Set(visited.map(cell)).count
        guard let center = homeCenter(home) else { return result }
        let homeLoc = CLLocation(latitude: center.latitude, longitude: center.longitude)
        let km: (CLLocationCoordinate2D) -> Double = { CLLocation(latitude: $0.latitude, longitude: $0.longitude).distance(from: homeLoc) / 1000 }
        result.farthestKm = Int(visited.map(km).max() ?? 0)
        result.bestTripList = lists.map { $0.filter { km($0) > outsideKm }.count }.max() ?? 0
        return result
    }

    /// Mesto = dlazdice geohash 4 (zhruba 20 x 40 km).
    static func cell(_ c: CLLocationCoordinate2D) -> String {
        Geohash.encode(latitude: c.latitude, longitude: c.longitude, precision: 4)
    }

    /// Stred mesta s nejvic spoty (prumer spotu v nem). Nil = zadne spoty.
    static func homeCenter(_ spots: [CLLocationCoordinate2D]) -> CLLocationCoordinate2D? {
        let groups = Dictionary(grouping: spots, by: cell)
        guard let best = groups.max(by: { $0.value.count == $1.value.count ? $0.key > $1.key : $0.value.count < $1.value.count })?.value else { return nil }
        let lat = best.map(\.latitude).reduce(0, +) / Double(best.count)
        let lon = best.map(\.longitude).reduce(0, +) / Double(best.count)
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}

/// Co se neda spocitat z databaze, zapisuje appka ve chvili, kdy se to stane (v telefonu, mimo git
/// i iCloud). Sady id, takze opakovanim stejne veci se nic nenafarmi.
enum AchievementLog {
    enum Kind: String {
        /// Doplnene udaje u spotu, ktery uz v mape byl (id spotu).
        case filledIn
        /// Nahlaseny stav spotu (id spotu).
        case statusUpdate
        /// Nova fotka ke spotu starsimu nez pul roku (id spotu).
        case freshShot
        /// Sdileni spotu nebo pozvanky (id spotu nebo crew).
        case share
        /// Schvalena fotka od nekoho jineho k mymu spotu (id fotky).
        case guestShot
    }

    struct Snapshot: Equatable {
        var filledIn = 0, statusUpdates = 0, freshShots = 0, shares = 0, guestShots = 0
    }

    private static func key(_ kind: Kind) -> String { "achievements.\(kind.rawValue)" }

    @MainActor
    static func record(_ kind: Kind, _ id: String) {
        var set = Set(UserDefaults.standard.stringArray(forKey: key(kind)) ?? [])
        guard set.insert(id).inserted else { return }
        UserDefaults.standard.set(Array(set), forKey: key(kind))
        BadgeTracker.shared.scheduleRefresh()
    }

    static func count(_ kind: Kind) -> Int { UserDefaults.standard.stringArray(forKey: key(kind))?.count ?? 0 }

    static var snapshot: Snapshot {
        Snapshot(filledIn: count(.filledIn), statusUpdates: count(.statusUpdate), freshShots: count(.freshShot),
                 shares: count(.share), guestShots: count(.guestShot))
    }

    /// Spot je "stary" pro Cerstvou fotku (pul roku od pridani nebo zverejneni).
    static func isOld(_ spot: Spot, now: Date = Date()) -> Bool {
        let born = min(spot.createdAt, spot.publishedAt ?? spot.createdAt)
        return now.timeIntervalSince(born) > 182 * 86_400
    }

    /// Spot uz byl v mape pred upravou (ne prave pridany), pro Doplneno.
    static func wasAlreadyThere(_ spot: Spot, now: Date = Date()) -> Bool {
        now.timeIntervalSince(spot.createdAt) > 3600
    }
}

/// Ktere odznaky uz jsem videl (oznameni jen jednou) a fronta novych.
@MainActor @Observable
final class BadgeTracker {
    static let shared = BadgeTracker()

    private(set) var stats = BadgeStats()
    /// Novy odznak, prave oznameny (maly prouzek nahore).
    private(set) var celebrating: Badge?
    /// Uvod do odznaku po prvnim spusteni (po onboardingu).
    var showIntro = false

    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private var queue: [Badge] = []
    @ObservationIgnored private var seen: Set<String>
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var pending: Task<Void, Never>?
    /// Jeste nikdy nepocitano: co uz mam (stary uzivatel po aktualizaci), se oznamovat nebude.
    @ObservationIgnored private var isFirstRun: Bool

    private static let seenKey = "badges.seen.v2"

    private init() {
        let stored = UserDefaults.standard.stringArray(forKey: Self.seenKey)
        seen = Set(stored ?? [])
        isFirstRun = stored == nil
    }

    var earned: [Badge] { Badge.earned(by: stats) }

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
        let new = BadgeStats.collect(context: context, myID: sync.myID, nickname: sync.nickname, sports: sync.sports,
                                     contributions: Community.shared.contributions, log: AchievementLog.snapshot)
        if new != stats { stats = new }
        let earnedNow = Set(Badge.earned(by: new).map(\.rawValue))
        let fresh = Badge.allCases.filter { earnedNow.contains($0.rawValue) && !seen.contains($0.rawValue) }
        guard !fresh.isEmpty || isFirstRun else { return }
        seen.formUnion(earnedNow)
        UserDefaults.standard.set(Array(seen), forKey: Self.seenKey)
        if isFirstRun {
            isFirstRun = false
            return
        }
        // Behem uvodu se profil ukaze primo v nem.
        queue += fresh.filter { !(showIntro && $0 == .profile) }
        showNext()
    }

    private func dismissCelebration() {
        celebrating = nil
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            showNext()
        }
    }

    private func showNext() {
        guard celebrating == nil, !showIntro, !queue.isEmpty else { return }
        let badge = queue.removeFirst()
        celebrating = badge
        CelebrationWindow.show(badge) { BadgeTracker.shared.dismissCelebration() }
    }

    /// Po onboardingu: uvod s prvnim odznakem (Profil) a vetvemi.
    func onboardingFinished() {
        showIntro = true
        refresh()
    }

    func introFinished() {
        showIntro = false
        showNext()
    }

    #if DEBUG
    /// Jen simulator (`-celebrate <id>`): ukaze oznameni odznaku.
    func celebrateForDemo(_ badge: Badge) {
        queue.append(badge)
        showNext()
    }
    #endif
}
