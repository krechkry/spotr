import SwiftUI
import SwiftData
import CoreLocation

// Level, body a uspechy (2026-12-01, oprava po buildu 10). Krystof: "ja chci furt jako hlavni vec
// level a body. Jen jsem nechtel cilit na retention."
//
// Pravidla: level = body za celou dobu, nic nevyprsi a nic neklesa, zadne tydny v rade. Od 2026-12-06
// jsou body jen z verejne databaze (`PublicActivity` v `PublicLevel.swift`), at si level kohokoli muze
// overit kdokoli (moderace od LVL 21). Uspechy jsou odznaky s urovnemi v peti kategoriich (Komunita,
// Cestovatel, Udrzbar, Street knowledge, Sdileni) a pocitaji se dal z telefonu, body ale nedavaji.
// Rozhodnuti a duvody: docs/decisions.md.

/// Kategorie uspechu. Kazda ma barvu z mapy a vlastni odznaky.
enum SkillBranch: String, CaseIterable, Identifiable {
    case crew, trips, spots, knowledge, sharing

    var id: String { rawValue }

    var name: String {
        switch self {
        case .crew: String(localized: "Community", comment: "Achievement category: crews")
        case .trips: String(localized: "Traveller", comment: "Achievement category: spots in other cities and countries")
        case .spots: String(localized: "Caretaker", comment: "Achievement category: spots filled in and up to date")
        case .knowledge: String(localized: "Street knowledge", comment: "Skill branch")
        case .sharing: String(localized: "Sharing", comment: "Skill branch")
        }
    }

    /// Jedna veta: co se v teto kategorii pocita.
    var about: String {
        switch self {
        case .crew: String(localized: "Riding with your people.")
        case .trips: String(localized: "Your own spots with your own photo, in other cities, countries and continents. Imports don't count.")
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

    /// Ikonka kategorie = ikonka jejiho typickeho odznaku.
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

    /// Kolik urovni odznaku v kategorii mam (nikdy neklesa).
    func level(_ stats: BadgeStats) -> Int { badges.map { $0.level(stats) }.reduce(0, +) }

    /// Kolik urovni v kategorii je celkem.
    var maxLevel: Int { badges.map(\.maxLevel).reduce(0, +) }
}

/// Odznaky s urovnemi. Poradi v kategorii = cesta od snadneho k tezsimu.
enum Badge: String, CaseIterable, Identifiable {
    case profile
    case crewUp, plusOne, founder, favorite, fullCrew, session
    case firstShot, tour, abroad, continents
    case dialed, filledIn, statusCheck, freshShot
    case abd, videoPart, noLabels, bedna
    case passItOn, onTheMap, guestShot, topSpot

    var id: String { rawValue }

    /// Profil je start, nepatri do zadne kategorie.
    var branch: SkillBranch? {
        switch self {
        case .profile: nil
        case .crewUp, .plusOne, .founder, .favorite, .fullCrew, .session: .crew
        case .firstShot, .tour, .abroad, .continents: .trips
        case .dialed, .filledIn, .statusCheck, .freshShot: .spots
        case .abd, .videoPart, .noLabels, .bedna: .knowledge
        case .passItOn, .onTheMap, .guestShot, .topSpot: .sharing
        }
    }

    /// Hranice urovni (kolik je potreba na 1., 2., ... uroven). Udrzbar jde do velkych cisel:
    /// "Jsou lidi co budou mit treba 1000 spotu a budou to pouzivat roky."
    var tiers: [Int] {
        switch self {
        case .profile, .crewUp, .plusOne, .firstShot: [1]
        case .founder, .favorite: [3]
        case .fullCrew: [5]
        case .session: [1, 10]
        case .tour: [3, 5, 10, 25]
        case .abroad: [1, 5, 20]
        case .continents: [2, 3, 6]
        case .dialed, .statusCheck: [1, 10, 50, 250, 1000]
        case .filledIn: [1, 10, 50, 250]
        case .freshShot: [1, 10, 50, 200]
        case .abd, .videoPart: [1, 10, 50, 100]
        case .noLabels: [2, 3]
        case .bedna: [10, 50, 200]
        case .passItOn, .onTheMap: [1, 10, 50, 200]
        case .guestShot: [1, 10, 50]
        case .topSpot: [1, 5, 25]
        }
    }

    var maxLevel: Int { tiers.count }

    var name: String {
        switch self {
        case .profile: String(localized: "Profile", comment: "Badge")
        case .crewUp: String(localized: "Crew up", comment: "Badge")
        case .plusOne: String(localized: "Plus one", comment: "Badge")
        case .founder: String(localized: "Founder", comment: "Badge: start a crew and get 3 members")
        case .favorite: String(localized: "Popular", comment: "Badge: be in 3 crews at once")
        case .fullCrew: String(localized: "Full squad", comment: "Badge")
        case .session: String(localized: "Session", comment: "Badge")
        case .firstShot: String(localized: "From the camera roll", comment: "Badge: first spot added from your own photo")
        case .tour: String(localized: "Tour", comment: "Badge")
        case .abroad: String(localized: "Abroad", comment: "Badge: spots in another country")
        case .continents: String(localized: "Continents", comment: "Badge")
        case .dialed: String(localized: "Dialed", comment: "Badge: spot filled in completely")
        case .filledIn: String(localized: "Filled in", comment: "Badge")
        case .statusCheck: String(localized: "Status check", comment: "Badge")
        case .freshShot: String(localized: "Fresh shot", comment: "Badge")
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

    /// Podminka jedne urovne jednou vetou (`need` = hranice z `tiers`).
    func requirement(_ need: Int) -> String {
        switch self {
        case .profile: String(localized: "Pick a nickname and what you ride.", comment: "Badge requirement")
        case .crewUp: String(localized: "Start a crew or join one.", comment: "Badge requirement")
        case .plusOne: String(localized: "Someone joins your crew through your invite.", comment: "Badge requirement")
        case .founder: String(localized: "Start your own crew and get 3 members.", comment: "Badge requirement")
        case .favorite: String(localized: "Be in 3 crews at once.", comment: "Badge requirement")
        case .fullCrew: String(localized: "Be in a crew of 5 or more.", comment: "Badge requirement")
        case .session:
            need == 1
                ? String(localized: "3 people from your crew rate the same spot.", comment: "Badge requirement")
                : String(localized: "3 people from your crew rate the same spot, on \(need) spots.", comment: "Badge requirement, plural")
        case .firstShot: String(localized: "Add your first spot from your own photo.", comment: "Badge requirement")
        case .tour: String(localized: "Have spots in \(need) different cities.", comment: "Badge requirement, plural")
        case .abroad:
            need == 1
                ? String(localized: "Add a spot in another country.", comment: "Badge requirement")
                : String(localized: "Add \(need) spots in other countries.", comment: "Badge requirement, plural")
        case .continents:
            switch need {
            case 2: String(localized: "Add a spot on another continent.", comment: "Badge requirement")
            case 3: String(localized: "Have spots on 3 continents.", comment: "Badge requirement")
            default: String(localized: "Have spots on every continent. The ultimate one.", comment: "Badge requirement")
            }
        case .dialed:
            need == 1
                ? String(localized: "Fill in a spot 5 out of 5.", comment: "Badge requirement")
                : String(localized: "Fill in \(need) spots 5 out of 5.", comment: "Badge requirement, plural")
        case .filledIn:
            need == 1
                ? String(localized: "Fill in what's missing on a spot that was already on the map.", comment: "Badge requirement")
                : String(localized: "Fill in what's missing on \(need) spots that were already on the map.", comment: "Badge requirement, plural")
        case .statusCheck:
            need == 1
                ? String(localized: "Report if a spot is still there, skatestopped or demolished.", comment: "Badge requirement")
                : String(localized: "Report the status of \(need) spots.", comment: "Badge requirement, plural")
        case .freshShot:
            need == 1
                ? String(localized: "Add a new photo to a spot older than half a year.", comment: "Badge requirement")
                : String(localized: "Add new photos to \(need) spots older than half a year.", comment: "Badge requirement, plural")
        case .abd:
            need == 1
                ? String(localized: "Log a trick that's already been done on a spot.", comment: "Badge requirement")
                : String(localized: "Log \(need) tricks that have already been done.", comment: "Badge requirement, plural")
        case .videoPart:
            need == 1
                ? String(localized: "Add a video part to a spot.", comment: "Badge requirement")
                : String(localized: "Add \(need) video parts to spots.", comment: "Badge requirement, plural")
        case .noLabels:
            need == 2
                ? String(localized: "Street knowledge for 2 different sports.", comment: "Badge requirement")
                : String(localized: "Street knowledge for 3 different sports.", comment: "Badge requirement")
        case .bedna: String(localized: "Street knowledge on \(need) different spots.", comment: "Badge requirement, plural")
        case .passItOn:
            need == 1
                ? String(localized: "Send a spot or a crew invite with Share.", comment: "Badge requirement")
                : String(localized: "Send \(need) spots or crew invites with Share.", comment: "Badge requirement, plural")
        case .onTheMap:
            need == 1
                ? String(localized: "Share a spot with the community.", comment: "Badge requirement")
                : String(localized: "Share \(need) spots with the community.", comment: "Badge requirement, plural")
        case .guestShot:
            need == 1
                ? String(localized: "Approve a photo someone added to your spot.", comment: "Badge requirement")
                : String(localized: "Approve \(need) photos others added to your spots.", comment: "Badge requirement, plural")
        case .topSpot:
            need == 1
                ? String(localized: "Your shared spot gets Top from other riders.", comment: "Badge requirement")
                : String(localized: "\(need) of your shared spots get Top from other riders.", comment: "Badge requirement, plural")
        }
    }

    /// Vlastni silueta z `design/generate_icons.py`.
    var glyph: String { "badge-\(rawValue)" }

    var color: Color { branch?.color ?? SpotrColors.box }

    var glyphColor: Color { color == SpotrColors.drop ? SpotrColors.darkGlyph : .white }

    /// Kolik toho mam (cislo, ktere se porovnava s `tiers`).
    func count(_ s: BadgeStats) -> Int {
        switch self {
        case .profile: s.profileDone ? 1 : 0
        case .crewUp: s.crews
        case .plusOne: s.invitesAccepted
        case .founder: s.ownCrewMembers
        case .favorite: s.realCrews
        case .fullCrew: s.biggestCrew
        case .session: s.crewSessions
        case .firstShot: s.travelSpots
        case .tour: s.cities
        case .abroad: s.abroadSpots
        case .continents: s.continents
        case .dialed: s.completeSpots
        case .filledIn: s.filledIn
        case .statusCheck: s.statusUpdates
        case .freshShot: s.freshShots
        case .abd: s.abds
        case .videoPart: s.videoParts
        case .noLabels: s.knowledgeSports
        case .bedna: s.knowledgeSpots
        case .passItOn: s.shares
        case .onTheMap: s.published
        case .guestShot: s.guestShots
        case .topSpot: s.topSpots
        }
    }

    /// Ziskana uroven (0 = jeste nic).
    func level(_ s: BadgeStats) -> Int {
        let have = count(s)
        return tiers.filter { have >= $0 }.count
    }

    /// Dalsi hranice, nil = vsechny urovne hotove.
    func nextNeed(_ s: BadgeStats) -> Int? {
        let have = count(s)
        return tiers.first { have < $0 }
    }

    func isEarned(by stats: BadgeStats) -> Bool { level(stats) > 0 }

    static func earned(by stats: BadgeStats) -> [Badge] { allCases.filter { $0.isEarned(by: stats) } }

    /// Vsechny urovne vsech odznaku (pro "12 z 80").
    static var totalLevels: Int { allCases.map(\.maxLevel).reduce(0, +) }

    static func earnedLevels(_ s: BadgeStats) -> Int { allCases.map { $0.level(s) }.reduce(0, +) }
}

/// Co se pro odznaky pocita (body a level uz ne, ty jsou z verejne databaze). Vsechno z telefonu (moje spoty, seznamy, crew, hodnoceni,
/// street knowledge, zapis `AchievementLog`) a z poctu ve verejne databazi (zverejnene spoty, updaty stavu).
struct BadgeStats: Equatable {
    var profileDone = false
    // Komunita (crew)
    var crews = 0
    /// Crew, ve kterych je se mnou aspon jeden dalsi clovek.
    var realCrews = 0
    /// Moje crew, do ktere se nekdo pridal na pozvanku (pocet takovych crew).
    var invitesAccepted = 0
    /// Nejvic lidi, kteri se pridali do jedne moji crew (bez me).
    var ownCrewMembers = 0
    /// Vsichni lidi, kteri se pridali do mych crew (bez me), pro body.
    var joinedPeople = 0
    var biggestCrew = 0
    /// Spoty v crew, ktere ohodnotili aspon 3 lidi z crew.
    var crewSessions = 0
    // Spoty (jen vlastni street spot s vlastni fotkou, ne import)
    var photoSpots = 0
    /// Cestovatel: moje spoty s vlastni fotkou bez importu, street spoty i skateparky a pumptracky
    /// (od 2026-12-22, `TravelStats.spots`). Pro Z galerie.
    var travelSpots = 0
    /// Moje spoty pridane v appce bez fotky (pro body).
    var plainSpots = 0
    /// Moje spoty z importu (pro body, se stropem).
    var importedSpots = 0
    /// Moje spoty "Overeno na miste" (fotka s polohou u pinu).
    var verifiedSpots = 0
    /// Moje skateparky a pumptracky pridane v appce (od 2026-12-05): s vlastni fotkou a bez ni.
    /// Davaji min bodu a nepocitaji se do street odznaku (5 z 5, Na mape, Top). Do Cestovatele ano
    /// (od 2026-12-22, `TravelStats.spots`).
    var parkSpots = 0
    var plainParks = 0
    /// Moje zverejnene skateparky a pumptracky.
    var publishedParks = 0
    var cities = 0
    var abroadSpots = 0
    /// Kontinenty, kde mam spot (jde videt v Uspesich).
    var visitedContinents: Set<Continent> = []
    var continents: Int { visitedContinents.count }
    // Udrzbar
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

        // Komunita
        let crews = (try? context.fetch(FetchDescriptor<SpotCrew>())) ?? []
        let ownCrews = crews.filter { !$0.isJoined }
        s.crews = crews.count
        s.realCrews = crews.filter { $0.memberCount >= 2 }.count
        s.invitesAccepted = ownCrews.filter { $0.memberCount >= 2 }.count
        s.ownCrewMembers = ownCrews.map { max(0, $0.memberCount - 1) }.max() ?? 0
        s.joinedPeople = ownCrews.map { max(0, $0.memberCount - 1) }.reduce(0, +)
        s.biggestCrew = crews.map(\.memberCount).max() ?? 0
        let crewZones = Set(crews.map(\.zoneName))
        let ratings = (try? context.fetch(FetchDescriptor<SpotRating>())) ?? []
        var raters: [UUID: Set<String>] = [:]
        for r in ratings where crewZones.contains(r.zoneName) && (1...5).contains(r.stars) {
            raters[r.spotID, default: []].insert(r.authorID)
        }
        s.crewSessions = raters.values.filter { $0.count >= 3 }.count

        // Moje spoty: s vlastni fotkou (pridane v appce), bez fotky, z importu.
        let all = (try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { !$0.isSample }))) ?? []
        let mineAll = all.filter { !$0.isCommunity && !$0.isAddedByOther(myID: myID) }
        // Skateparky a pumptracky zvlast (min bodu, ne do street odznaku). Import se pocita stejne.
        let mine = mineAll.filter { !$0.type.isPark }
        let parks = mineAll.filter { $0.type.isPark && $0.importSource.isEmpty }
        s.parkSpots = parks.filter { !$0.photoIDs.isEmpty }.count
        s.plainParks = parks.count - s.parkSpots
        s.publishedParks = parks.filter { $0.publishedAt != nil }.count
        let own = mine.filter { $0.importSource.isEmpty }
        let withPhoto = own.filter { !$0.photoIDs.isEmpty }.sorted { $0.createdAt < $1.createdAt }
        s.photoSpots = withPhoto.count
        s.plainSpots = own.count - withPhoto.count
        s.importedSpots = mineAll.filter { !$0.importSource.isEmpty }.count
        s.verifiedSpots = own.filter(\.verifiedOnSite).count

        // Cestovatel: mesto, zeme a kontinent z polohy spotu (`PlaceResolver`, ulozene u spotu).
        // I skateparky a pumptracky (od 2026-12-22).
        let travel = TravelStats.spots(all, myID: myID)
        s.travelSpots = travel.count
        let places = travel.compactMap(\.place)
        let trip = TravelStats.compute(places)
        s.cities = trip.cities
        s.abroadSpots = trip.abroadSpots
        s.visitedContinents = trip.visitedContinents

        // Udrzbar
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

/// Level z bodu za celou dobu. Hranice 5 x n x (n - 1): level 2 = 10 bodu (prvni spot s fotkou),
/// 3 = 30, 5 = 100, 10 = 450, 20 = 1900, 50 = 12 250. Bez stropu, roste porad, jen pomaleji.
enum RiderLevel {
    /// Kolik bodu je potreba na level `n` (level 1 = 0).
    static func threshold(_ n: Int) -> Int { n <= 1 ? 0 : 5 * n * (n - 1) }

    static func level(for points: Int) -> Int {
        var n = 1
        while threshold(n + 1) <= points { n += 1 }
        return n
    }

    /// Postup k dalsimu levelu: kolik mam od zacatku levelu a kolik je potreba.
    static func progress(_ points: Int) -> (level: Int, have: Int, need: Int) {
        let n = level(for: points)
        let start = threshold(n)
        return (n, points - start, threshold(n + 1) - start)
    }
}

/// Cestovatel jako cisty vypocet (testovatelny): mesta, spoty v cizine a kontinenty.
enum TravelStats {
    struct Result: Equatable {
        var homeCountry: String?
        var cities = 0
        var abroadSpots = 0
        var visitedContinents: Set<Continent> = []
        var continents: Int { visitedContinents.count }
    }

    /// Spoty, ktere se pocitaji do Cestovatele (Z galerie, Tour, Za hranicemi, Kontinenty), od nejstarsiho:
    /// moje spoty pridane v appce s vlastni fotkou, bez importu (`Spot.countsForTravel`). Od 2026-12-22 i
    /// skateparky a pumptracky (Krystof: park v cizine se ma pocitat stejne jako street spot).
    static func spots(_ all: [Spot], myID: String) -> [Spot] {
        all.filter { $0.countsForTravel(myID: myID) }.sorted { $0.createdAt < $1.createdAt }
    }

    /// - Parameter places: misto kazdeho spotu, ktery se pocita (`spots`),
    ///   od nejstarsiho. Domov = zeme s nejvic spoty, pri shode ta, kde je prvni spot.
    static func compute(_ places: [SpotPlace]) -> Result {
        var result = Result()
        let countries = places.map(\.country).filter { !$0.isEmpty }
        guard !countries.isEmpty else { return result }
        var counts: [String: Int] = [:]
        for c in countries { counts[c, default: 0] += 1 }
        let best = counts.values.max() ?? 0
        let home = countries.first { counts[$0] == best }
        result.homeCountry = home
        result.cities = Set(places.filter { !$0.city.isEmpty }.map { "\($0.country)|\($0.city)" }).count
        result.abroadSpots = countries.filter { $0 != home }.count
        result.visitedContinents = Set(countries.compactMap(Continent.of))
        return result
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

/// Co se oznamuje: nova uroven odznaku, nebo novy level jezdce.
enum Milestone: Equatable {
    case badge(Badge, level: Int)
    case riderLevel(Int)
    /// Jezdec poprve ziskal Moderaci (LVL 21 nebo role, od 2026-12-06): velke okno s podanim rukou.
    case moderator(ModeratorWelcome)
}

/// Ktere urovne uz jsem videl (oznameni jen jednou) a fronta novych.
@MainActor @Observable
final class BadgeTracker {
    static let shared = BadgeTracker()

    private(set) var stats = BadgeStats()
    /// Prave oznamene (maly prouzek nahore).
    private(set) var celebrating: Milestone?
    /// Uvod po prvnim spusteni (po onboardingu).
    var showIntro = false
    /// Tuk na Otevrit moderaci v oslave moderatora: mapa otevre menu na strance Moderace.
    var openModerationRequested = false

    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private var queue: [Milestone] = []
    @ObservationIgnored private var seen: Set<String>
    @ObservationIgnored private var seenLevel: Int
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var pending: Task<Void, Never>?
    /// Jeste nikdy nepocitano: co uz mam (stary uzivatel po aktualizaci), se oznamovat nebude.
    @ObservationIgnored private var isFirstRun: Bool

    /// Bezi pridavani spotu: oznameni pocka, az skonci (at nebrzdi praci). Nastavuje `ContentView`.
    @ObservationIgnored var isBusy = false {
        didSet {
            guard oldValue != isBusy, !isBusy else { return }
            Task {
                // Az dojede zavirani formulare.
                try? await Task.sleep(for: .milliseconds(700))
                showNext()
            }
        }
    }
    /// Uz jednou spocitano (do te doby jsou body 0 a nic se nema animovat).
    @ObservationIgnored private(set) var isLoaded = false

    /// Od buildu 11 "odznak.uroven" (v2 byly jen odznaky bez urovni).
    private static let seenKey = "badges.seen.v3"
    private static let levelKey = "badges.seenLevel"
    private static let shownPointsKey = "level.shownPoints"

    /// Body, ktere jsem naposled videl v ukazateli levelu. Ukazatel se od nich doplni na aktualni stav
    /// (jednou, pak uz stoji). Nil = jeste nikdy (stary uzivatel po aktualizaci), pak se nic neanimuje.
    var shownPoints: Int? { UserDefaults.standard.object(forKey: Self.shownPointsKey) as? Int }

    func markShown(_ points: Int) {
        guard isLoaded, points != shownPoints else { return }
        UserDefaults.standard.set(points, forKey: Self.shownPointsKey)
    }

    private init() {
        let stored = UserDefaults.standard.stringArray(forKey: Self.seenKey)
        seen = Set(stored ?? [])
        seenLevel = UserDefaults.standard.integer(forKey: Self.levelKey)
        isFirstRun = stored == nil
    }

    var earned: [Badge] { Badge.earned(by: stats) }
    /// Body a level jen z verejne databaze (od 2026-12-06).
    var points: Int { Community.shared.publicPoints }
    var level: Int { RiderLevel.level(for: points) }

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
        let points = self.points
        if !isLoaded {
            isLoaded = true
            if shownPoints == nil { UserDefaults.standard.set(points, forKey: Self.shownPointsKey) }
        }
        var reached = Set<String>()
        var fresh: [Milestone] = []
        for badge in Badge.allCases {
            let level = badge.level(new)
            guard level > 0 else { continue }
            for l in 1...level {
                let key = "\(badge.rawValue).\(l)"
                reached.insert(key)
                // Jen nejvyssi nova uroven (kdo preskoci dve naraz, uvidi jedno oznameni).
                if !seen.contains(key) && l == level { fresh.append(.badge(badge, level: l)) }
            }
        }
        let riderLevel = RiderLevel.level(for: points)
        let newLevel = riderLevel > max(seenLevel, 1)
        let welcome = pendingModeratorWelcome(points: points)
        guard !fresh.isEmpty || newLevel || !reached.isSubset(of: seen) || isFirstRun || welcome != nil else { return }
        seen.formUnion(reached)
        UserDefaults.standard.set(Array(seen), forKey: Self.seenKey)
        if riderLevel > seenLevel {
            seenLevel = riderLevel
            UserDefaults.standard.set(riderLevel, forKey: Self.levelKey)
        }
        if isFirstRun {
            isFirstRun = false
            if let welcome { queue.append(.moderator(welcome)) }
            showNext()
            return
        }
        // Behem uvodu se profil ukaze primo v nem.
        queue += fresh.filter { !(showIntro && $0 == .badge(.profile, level: 1)) }
        if newLevel { queue.append(.riderLevel(riderLevel)) }
        // Oslava moderatora nahradi oznameni LVL 21 (ukazuje level sama).
        if let welcome { queue.append(.moderator(welcome)) }
        queue = ModeratorWelcomeRule.merged(queue)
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
        guard celebrating == nil, !showIntro, !isBusy, !queue.isEmpty else { return }
        let next = queue.removeFirst()
        celebrating = next
        // Oslava moderatora jen jednou: zapamatuje se, az se opravdu ukaze (ne uz ve fronte).
        if case .moderator = next { ModeratorWelcomeMemory().markShown(Self.accountID) }
        CelebrationWindow.show(next) { BadgeTracker.shared.dismissCelebration() }
    }

    // MARK: - Oslava moderatora

    /// Ucet, pro ktery se pamatuje oslava moderatora (iCloud id). V simulatoru s ukazkovou komunitou
    /// (bez iCloudu) vymysleny ucet, at jde oslava vyzkouset i bez `-celebrateModerator`.
    static var accountID: String {
        let id = CloudSync.shared.myID
        #if DEBUG
        if id.isEmpty, ProcessInfo.processInfo.arguments.contains("-demoCommunity") { return "_demoMe" }
        #endif
        return id
    }

    /// Nova oslava moderatora, kdyz jezdec prave ziskal moderaci (a jeste neni ve fronte ani na obrazovce).
    private func pendingModeratorWelcome(points: Int) -> ModeratorWelcome? {
        if case .moderator = celebrating { return nil }
        if queue.contains(where: { if case .moderator = $0 { true } else { false } }) { return nil }
        return ModeratorWelcomeRule.welcome(isRole: Community.shared.isModerator, points: points,
                                            accountID: Self.accountID, shown: ModeratorWelcomeMemory().shown)
    }

    /// Otevrit moderaci z oslavy: mapa otevre menu na strance Moderace (`ContentView`). Upozorneni na spoty
    /// ke schvaleni: odbery v iCloudu se srovnaji (nove i pro LVL 21+) a kdo jeste nerozhodl o push
    /// upozornenich, toho se iPhone zepta (az po zavreni oslavy, ne pres ni).
    func moderatorWelcomeClosed(openModeration: Bool) {
        if openModeration { openModerationRequested = true }
        Task {
            try? await Task.sleep(for: .milliseconds(openModeration ? 900 : 400))
            let alerts = AlertCenter.shared
            if alerts.settings.allows(.spotToReview) {
                await alerts.requestPermissionIfNeeded()
            }
            alerts.updateSubscriptions()
        }
    }

    /// Body z verejne databaze poprve (po aktualizaci na level jen z verejnych informaci): level muze byt
    /// jiny nez drive z telefonu, proto se nic neoznamuje ani neanimuje, jen se zapamatuje stav.
    func startPublicLevel(points: Int) {
        let level = RiderLevel.level(for: points)
        seenLevel = level
        UserDefaults.standard.set(level, forKey: Self.levelKey)
        UserDefaults.standard.set(points, forKey: Self.shownPointsKey)
    }

    /// Po onboardingu: uvod s prvnim odznakem (Profil), levelem a kategoriemi.
    func onboardingFinished() {
        showIntro = true
        refresh()
    }

    func introFinished() {
        showIntro = false
        showNext()
    }

    #if DEBUG
    /// Jen simulator (`-celebrate <id>` nebo `-celebrate level`): ukaze oznameni.
    func celebrateForDemo(_ milestone: Milestone) {
        queue.append(milestone)
        queue = ModeratorWelcomeRule.merged(queue)
        showNext()
    }
    #endif
}
