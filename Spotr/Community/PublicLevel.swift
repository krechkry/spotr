import Foundation

// Level jen z verejnych informaci (od 2026-12-06, Krystof). Body se pocitaji jen z toho, co je ve verejne
// databazi a co jezdec opravdu vytvoril (`creatorUserRecordID`), takze si level kohokoli muze overit kdokoli.
// Soukrome spoty, crew a importy body nedavaji (odznaky za ne zustavaji). Anonymne zverejnene veci nemaji
// id autora, takze se nepocitaji (jako drive).
//
// Tady je jen cista logika bez iCloudu (testy `PublicLevelTests`). Stahovani je v `PublicLevelSync.swift`.

/// Co jezdec prispel do verejne databaze (pocty, ze kterych jsou body).
struct PublicActivity: Equatable, Codable {
    /// Street spoty, ktere vidi vsichni (ne cekajici na schvaleni, ne odstranene moderatorem).
    var spots = 0
    /// Skateparky a pumptracky (najde je kazdy, davaji min).
    var parks = 0
    /// Street spoty vyplnene 5 z 5 (k typu, nazvu a fotce i popis a nejlepsi doba).
    var completeSpots = 0
    /// Spoty "Overeno na miste".
    var verifiedSpots = 0
    /// Spoty, ktere ostatni ohodnotili jako Top.
    var topSpots = 0
    /// Moje fotky u cizich spotu, ktere autor schvalil.
    var guestPhotos = 0
    /// ABD a video party.
    var knowledge = 0
    /// Hodnocene cizi spoty.
    var ratings = 0
    /// Spoty, u kterych jsem nahlasil stav (stoji, zmetalovany, zboureny).
    var statusSpots = 0
    /// Moje navrhy uprav ciziho spotu, ktere prijal autor, role Moderator nebo hlasovani (od verze 1.2).
    /// Starsi ulozeny JSON pole nema, cte se jako 0 (`init(from:)` nize).
    var acceptedEdits = 0

    var points: Int { PublicPoints.total(self) }
    var level: Int { RiderLevel.level(for: points) }
}

/// Body za verejne prispevky. Prahy levelu zustavaji (`RiderLevel`: 5 x n x (n - 1)).
/// Poradny spot (fotka, 5 z 5, overeny na miste) = 22 bodu, LVL 21 (2100 bodu) asi 95 takovych spotu.
enum PublicPoints {
    struct Rule: Identifiable {
        let id: String
        let points: Int
        let text: String
    }

    /// Zverejneny street spot (vzdy s fotkou). Drive 10 za spot s fotkou + 5 za zverejneni.
    static let spot = 15
    /// Zverejneny skatepark nebo pumptrack (drive 3 + 2).
    static let park = 5
    static let completeSpot = 5
    static let verifiedSpot = 2
    static let topSpot = 10
    static let guestPhoto = 3
    static let knowledge = 3
    static let rating = 1
    static let status = 2
    /// Stropy za veci, ktere jdou udelat rychle a ve velkem (hodnoceni, stav), at z nich nikdo nema moderatora.
    static let ratingCap = 100
    static let statusCap = 200
    /// Prijaty navrh upravy ciziho spotu (od verze 1.2, `EditDecision`), strop 100 bodu (50 navrhu).
    static let acceptedEdit = 2
    static let editCap = 100

    static func total(_ a: PublicActivity) -> Int {
        var p = a.spots * spot + a.parks * park
        p += a.completeSpots * completeSpot + a.verifiedSpots * verifiedSpot + a.topSpots * topSpot
        p += a.guestPhotos * guestPhoto + a.knowledge * knowledge
        p += min(a.ratings * rating, ratingCap) + min(a.statusSpots * status, statusCap)
        p += min(a.acceptedEdits * acceptedEdit, editCap)
        return p
    }

    /// Za co jsou body, pro vysvetleni v Uspesich.
    static var rules: [Rule] {
        [
            Rule(id: "spot", points: spot, text: String(localized: "Spot shared with the community (with your photo)")),
            Rule(id: "complete", points: completeSpot, text: String(localized: "Shared spot filled in 5 out of 5, extra")),
            Rule(id: "verified", points: verifiedSpot, text: String(localized: "Shared spot verified on site, extra")),
            Rule(id: "top", points: topSpot, text: String(localized: "Your shared spot gets Top")),
            Rule(id: "park", points: park, text: String(localized: "Skate/bikepark or pumptrack shared with the community")),
            Rule(id: "guest", points: guestPhoto, text: String(localized: "Your photo approved on someone else's spot")),
            Rule(id: "knowledge", points: knowledge, text: String(localized: "ABD or video part")),
            Rule(id: "status", points: status, text: String(localized: "Status update of a spot, \(statusCap) points max in total")),
            Rule(id: "rating", points: rating, text: String(localized: "Rating someone else's spot, \(ratingCap) points max in total")),
            Rule(id: "edit", points: acceptedEdit, text: String(localized: "Your suggested edit accepted, \(editCap) points max in total")),
        ]
    }
}

/// Zaznamy jezdce z verejne databaze, uz zjednodusene (jen ty, ktere opravdu vytvoril on).
struct PublicRiderRecords: Equatable {
    struct SpotRow: Equatable {
        var id: String
        var typeRaw = ""
        var photoIDs: [String] = []
        var note = ""
        var bestTime = ""
        var bestTimeTags: [String] = []
        var verified = false
        /// Ceka na schvaleni nebo je odstraneny: nevidi ho vsichni, nepocita se.
        var isHidden = false
    }
    struct PhotoRow: Equatable {
        var id: String
        var spotID: String
    }

    var spots: [SpotRow] = []
    /// Moje fotky (i u mych spotu).
    var photos: [PhotoRow] = []
    /// Fotky u cizich spotu podle verejneho zaznamu spotu (id spotu -> fotky u spotu = schvalene).
    var foreignSpotPhotos: [String: Set<String>] = [:]
    /// Moje zapisy street knowledge, ktere nejsou odstranene.
    var knowledge = 0
    /// Spoty, ktere jsem hodnotil (bez mych vlastnich).
    var ratedSpots: Set<String> = []
    /// Spoty, u kterych jsem nahlasil stav.
    var statusSpots: Set<String> = []
    /// Hvezdy od ostatnich u mych spotu (id spotu -> hvezdy, bez mych vlastnich hodnoceni).
    var ratingsOnMySpots: [String: [Int]] = [:]
    /// Moje prijate navrhy uprav (od verze 1.2, `EditDecision.Outcome.isAccepted`, bez navrhu k mym spotum).
    var acceptedEdits = 0
}

extension PublicActivity {
    /// Pocty z verejnych zaznamu jezdce. Fotka u ciziho spotu se pocita, jen kdyz ji autor spotu schvalil
    /// (je v jeho seznamu fotek).
    static func make(_ r: PublicRiderRecords) -> PublicActivity {
        var a = PublicActivity()
        let visible = r.spots.filter { !$0.isHidden && !$0.photoIDs.isEmpty }
        let isPark: (PublicRiderRecords.SpotRow) -> Bool = { SpotType(rawValue: $0.typeRaw)?.isPark ?? false }
        let street = visible.filter { !isPark($0) }
        a.spots = street.count
        a.parks = visible.count - street.count
        a.completeSpots = street.filter {
            !$0.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && (!$0.bestTime.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !$0.bestTimeTags.isEmpty)
        }.count
        a.verifiedSpots = street.filter(\.verified).count
        a.topSpots = street.filter { Highlight.isTop(RatingSummary.make(r.ratingsOnMySpots[$0.id] ?? [])) }.count
        let mine = Set(r.spots.map(\.id))
        a.guestPhotos = r.photos.filter { !mine.contains($0.spotID) && (r.foreignSpotPhotos[$0.spotID]?.contains($0.id) ?? false) }.count
        a.knowledge = r.knowledge
        a.ratings = r.ratedSpots.subtracting(mine).count
        a.statusSpots = r.statusSpots.count
        a.acceptedEdits = r.acceptedEdits
        return a
    }
}

extension PublicActivity {
    /// Cteni ulozeneho JSONu (`UserDefaults`): chybejici pole = 0, at jde nacist i zaznam ze starsi verze
    /// (bez `acceptedEdits`). V extension, at zustane obycejny `init` s vychozimi hodnotami.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func int(_ key: CodingKeys) throws -> Int { try c.decodeIfPresent(Int.self, forKey: key) ?? 0 }
        self.init(spots: try int(.spots), parks: try int(.parks), completeSpots: try int(.completeSpots),
                  verifiedSpots: try int(.verifiedSpots), topSpots: try int(.topSpots), guestPhotos: try int(.guestPhotos),
                  knowledge: try int(.knowledge), ratings: try int(.ratings), statusSpots: try int(.statusSpots),
                  acceptedEdits: try int(.acceptedEdits))
    }
}

// MARK: - Moderace od LVL 21

enum ModeratorAccess {
    /// Od tohoto levelu se jezdci sama odemkne Moderace (hlasovani o novych spornych spotech).
    static let minLevel = 21
    static var minPoints: Int { RiderLevel.threshold(minLevel) }

    static func canVote(points: Int) -> Bool { points >= minPoints }
}

/// Mezipamet overenych levelu ostatnich jezdcu (iCloud id -> body a kdy spocitano). Overeni stoji
/// nekolik dotazu, level skoro nikdy neklesa, proto staci jednou za den.
struct LevelCache: Codable, Equatable {
    struct Entry: Codable, Equatable {
        var points: Int
        var date: Date
    }

    static let maxAge: TimeInterval = 24 * 3600
    /// Kdo jeste nema LVL 21, tomu se to overuje casteji (muze ho prave dosahnout).
    static let maxAgeBelow: TimeInterval = 6 * 3600
    /// Kolik jezdcu si pamatovat (starsi odpadnou).
    static let limit = 500

    private(set) var entries: [String: Entry] = [:]

    /// Body, kdyz jsou dost cerstve. Nil = potreba spocitat znovu.
    func points(of userID: String, now: Date = Date()) -> Int? {
        guard let entry = entries[userID] else { return nil }
        let age = ModeratorAccess.canVote(points: entry.points) ? Self.maxAge : Self.maxAgeBelow
        return now.timeIntervalSince(entry.date) < age ? entry.points : nil
    }

    mutating func store(_ points: Int, for userID: String, now: Date = Date()) {
        entries[userID] = Entry(points: points, date: now)
        if entries.count > Self.limit {
            let oldest = entries.sorted { $0.value.date < $1.value.date }.prefix(entries.count - Self.limit)
            for (key, _) in oldest { entries[key] = nil }
        }
    }
}
