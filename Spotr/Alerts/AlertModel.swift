import Foundation

// Centrum upozorneni (zvonek na mape, 2026-12-01): ciste vypocty bez iCloudu a UI, at jdou testovat.
// Jen veci, ktere se tykaji mych spotu a crew. Zadne pripominky typu "dlouho jsi nic nepridal".

/// Druh upozorneni. Kazdy jde v menu > Upozorneni vypnout zvlast.
enum AlertKind: String, Codable, CaseIterable, Identifiable {
    /// Nekdo ohodnotil muj verejny spot.
    case rating
    /// Nekdo pridal fotku k memu spotu, ceka na schvaleni.
    case photoToApprove
    /// Moje fotka u ciziho spotu byla schvalena.
    case photoApproved
    /// Nekdo se pridal do me crew.
    case crewJoined
    /// Obsah se 3+ nahlasenimi ceka na rozhodnuti (jen pro moderatora).
    case report
    /// Moderator odstranil muj spot z komunity.
    case spotRemoved
    /// Nekdo pridal ABD nebo video part k memu spotu.
    case knowledge
    /// Novy verejny spot ceka na schvaleni (jen pro moderatora, od 2026-12-02).
    case spotToReview
    /// Moderator schvalil muj novy spot.
    case spotApproved
    /// Moderator muj novy spot neschvalil (s duvodem).
    case spotRejected
    /// U meho schvaleneho spotu neprosla nektera fotka (od verze 1.1).
    case photoRejected
    /// Nekdo navrhuje upravu meho spotu (od verze 1.2).
    case editSuggested
    /// Moderace schvalila navrh upravy meho spotu a appka ho zapsala do spotu (lokalni, od verze 1.2).
    case editApplied
    /// Muj navrh upravy ciziho spotu prijal autor nebo moderace (od verze 1.2).
    case editAccepted
    /// Muj navrh upravy ciziho spotu neprosel (od verze 1.2).
    case editRejected
    /// Navrh upravy ciziho spotu je 7 dni bez autora a ceka na moderaci (jen pro moderatory, od verze 1.2).
    case editToReview

    var id: String { rawValue }

    /// Jen pro moderatory.
    var isForModerators: Bool { self == .report || self == .spotToReview || self == .editToReview }

    /// Druhy, ktere vidi kazdy. Nahlaseni jen role Moderator, nove spoty ke schvaleni i jezdci s LVL 21+
    /// (hlasuji, od 2026-12-06).
    static func available(isModerator: Bool, canVote: Bool = false) -> [AlertKind] {
        allCases.filter { kind in
            switch kind {
            case .report: isModerator
            case .spotToReview: isModerator || canVote
            case .editToReview: isModerator || (canVote && EditDecision.ridersVote)
            default: true
            }
        }
    }
}

/// Jedno upozorneni v seznamu.
struct SpotrAlert: Codable, Identifiable, Equatable {
    /// Stabilni klic (stejna udalost = stejne id, at se neopakuje).
    let id: String
    let kind: AlertKind
    let date: Date
    /// Prezdivka toho, kdo to udelal (prazdne = nekdo).
    var actor: String = ""
    /// Spot, ktereho se to tyka.
    var spotID: UUID?
    /// Nazev spotu nebo crew.
    var title: String = ""
    /// Hvezdy (jen hodnoceni).
    var stars: Int = 0
    /// Crew (jen crew).
    var crewID: UUID?
    /// Pocet nahlaseni (moderace) nebo fotek, ktere neprosly. Volitelne, at jde nacist seznam ze starsich buildu.
    var count: Int?
    /// Duvod odmitnuti (`ReportReason.rawValue`, jen odmitnuty spot).
    var reason: String?
    /// Novy spot ke schvaleni: kolikate 48 h bez rozhodnuti (pripominka, od 2026-12-06). Nil = prvni upozorneni.
    var round: Int?
    /// Po 48 h stejne hlasu ano jako ne: rozhodne role Moderator.
    var isTie: Bool?
    /// Spot schvalili nebo zamitli hlasy jezdcu s LVL 21+ (ne role Moderator).
    var byVotes: Bool?
    /// Navrh upravy spotu (`EditSuggestion`, od verze 1.2). Volitelne, at jde nacist seznam ze starsich buildu.
    var editID: UUID?
    /// Navrh rozhodla moderace (role Moderator nebo jezdci s LVL 21+), ne autor spotu.
    var byModerators: Bool?
    /// Zobrazene v seznamu (po zavreni seznamu nebo po tuknuti). Nove jsou tucne s teckou.
    var isRead = false

    static func rating(spotID: UUID, authorID: String, actor: String, title: String, stars: Int, date: Date) -> SpotrAlert {
        SpotrAlert(id: "rating.\(spotID.uuidString).\(authorID)", kind: .rating, date: date, actor: actor, spotID: spotID, title: title, stars: stars)
    }

    static func photoToApprove(photoID: String, spotID: UUID, actor: String, title: String, date: Date) -> SpotrAlert {
        SpotrAlert(id: "photo.\(photoID)", kind: .photoToApprove, date: date, actor: actor, spotID: spotID, title: title)
    }

    static func photoApproved(photoID: String, spotID: UUID, title: String, date: Date) -> SpotrAlert {
        SpotrAlert(id: "approved.\(photoID)", kind: .photoApproved, date: date, spotID: spotID, title: title)
    }

    static func crewJoined(crewID: UUID, memberID: String, actor: String, title: String, date: Date) -> SpotrAlert {
        SpotrAlert(id: "crew.\(crewID.uuidString).\(memberID)", kind: .crewJoined, date: date, actor: actor, title: title, crewID: crewID)
    }

    /// Jedno upozorneni na kazde kolo nahlaseni (zaznam "k moderaci").
    static func report(queueName: String, spotID: UUID?, title: String, count: Int, date: Date) -> SpotrAlert {
        SpotrAlert(id: "report.\(queueName)", kind: .report, date: date, spotID: spotID, title: title, count: count)
    }

    static func knowledge(itemID: UUID, spotID: UUID, actor: String, title: String, date: Date) -> SpotrAlert {
        SpotrAlert(id: "knowledge.\(itemID.uuidString)", kind: .knowledge, date: date, actor: actor, spotID: spotID, title: title)
    }

    static func spotRemoved(spotID: UUID, title: String, date: Date) -> SpotrAlert {
        SpotrAlert(id: "removed.\(spotID.uuidString)", kind: .spotRemoved, date: date, spotID: spotID, title: title)
    }

    /// Jedno upozorneni na kazde poslani ke schvaleni (zaznam spotu vznikne pri kazdem zverejneni znovu).
    /// S `round` pripominka: po kazdych 48 h bez rozhodnuti nove upozorneni nahore (jine id, cas kola).
    static func spotToReview(spotID: UUID, actor: String, title: String, date: Date, round: Int = 0, tie: (Int, Int)? = nil) -> SpotrAlert {
        let base = "review.\(spotID.uuidString).\(Int(date.timeIntervalSince1970))"
        guard round > 0 else {
            return SpotrAlert(id: base, kind: .spotToReview, date: date, actor: actor, spotID: spotID, title: title)
        }
        return SpotrAlert(id: "\(base).r\(round)", kind: .spotToReview, date: VoteRule.reminderDate(submittedAt: date, round: round),
                          actor: actor, spotID: spotID, title: title, round: round, isTie: tie != nil ? true : nil)
    }

    static func spotApproved(spotID: UUID, title: String, date: Date, byVotes: Bool = false) -> SpotrAlert {
        SpotrAlert(id: "spotok.\(spotID.uuidString).\(Int(date.timeIntervalSince1970))", kind: .spotApproved, date: date, spotID: spotID, title: title,
                   byVotes: byVotes ? true : nil)
    }

    /// Jedno upozorneni na rozhodnuti, i kdyz neproslo vic fotek (`count`).
    static func photosRejected(spotID: UUID, title: String, count: Int, date: Date) -> SpotrAlert {
        SpotrAlert(id: "photosno.\(spotID.uuidString).\(Int(date.timeIntervalSince1970))", kind: .photoRejected, date: date, spotID: spotID, title: title, count: count)
    }

    /// Navrh upravy meho spotu (jedno upozorneni na navrh).
    static func editSuggested(editID: UUID, spotID: UUID, actor: String, title: String, date: Date) -> SpotrAlert {
        SpotrAlert(id: "edit.\(editID.uuidString)", kind: .editSuggested, date: date, actor: actor, spotID: spotID, title: title, editID: editID)
    }

    /// Schvaleny navrh zapsany do meho spotu (appka ho zapekla).
    static func editApplied(editID: UUID, spotID: UUID, actor: String, title: String, date: Date, byVotes: Bool) -> SpotrAlert {
        SpotrAlert(id: "editok.\(editID.uuidString)", kind: .editApplied, date: date, actor: actor, spotID: spotID, title: title,
                   byVotes: byVotes ? true : nil, editID: editID)
    }

    /// Jak dopadl muj navrh upravy ciziho spotu.
    static func editDecided(editID: UUID, spotID: UUID, title: String, accepted: Bool, byModerators: Bool, date: Date) -> SpotrAlert {
        SpotrAlert(id: "editme.\(editID.uuidString)", kind: accepted ? .editAccepted : .editRejected, date: date, spotID: spotID, title: title,
                   editID: editID, byModerators: byModerators ? true : nil)
    }

    /// Navrh upravy ceka na moderaci (jedno upozorneni na navrh, s casem predani moderaci).
    static func editToReview(editID: UUID, spotID: UUID, actor: String, title: String, date: Date) -> SpotrAlert {
        SpotrAlert(id: "editreview.\(editID.uuidString)", kind: .editToReview, date: date, actor: actor, spotID: spotID, title: title, editID: editID)
    }

    static func spotRejected(spotID: UUID, title: String, reason: ReportReason?, date: Date, byVotes: Bool = false) -> SpotrAlert {
        SpotrAlert(id: "rejected.\(spotID.uuidString).\(Int(date.timeIntervalSince1970))", kind: .spotRejected, date: date, spotID: spotID, title: title,
                   reason: reason?.rawValue, byVotes: byVotes ? true : nil)
    }
}

/// Co chci dostavat: hlavni vypinac a vypinac pro kazdy druh. Vypnuty druh se nepushuje ani neukazuje.
struct AlertSettings: Codable, Equatable {
    var isOn = true
    var disabled: Set<AlertKind> = []

    func allows(_ kind: AlertKind) -> Bool { isOn && !disabled.contains(kind) }

    mutating func set(_ kind: AlertKind, on: Bool) {
        if on { disabled.remove(kind) } else { disabled.insert(kind) }
    }
}

/// Ulozeny seznam upozorneni (funguje i bez povolenych push notifikaci).
struct AlertFeed: Codable, Equatable {
    private(set) var items: [SpotrAlert] = []

    /// Kolik upozorneni si appka pamatuje (starsi odpadnou).
    static let limit = 100

    /// Prida nove udalosti. Uz zname (stejne id) se nemeni, vypnute druhy prijdou rovnou prectene
    /// (po zapnuti nevyskoci jako nove). `quiet` = vsechno jako prectene (prvni nacteni po instalaci).
    /// Vrati ty, ktere jsou opravdu nove a neprectene (pro lokalni upozorneni).
    @discardableResult
    mutating func add(_ new: [SpotrAlert], settings: AlertSettings, quiet: Bool = false) -> [SpotrAlert] {
        let known = Set(items.map(\.id))
        var added: [SpotrAlert] = []
        var seen = Set<String>()
        for var alert in new where !known.contains(alert.id) && !seen.contains(alert.id) {
            seen.insert(alert.id)
            if quiet || !settings.allows(alert.kind) { alert.isRead = true }
            items.append(alert)
            if !alert.isRead { added.append(alert) }
        }
        items.sort { $0.date > $1.date }
        if items.count > Self.limit { items.removeLast(items.count - Self.limit) }
        return added.filter { a in items.contains { $0.id == a.id } }
    }

    /// Co se ukaze v seznamu: nejnovejsi nahore, jen zapnute druhy.
    func visible(_ settings: AlertSettings) -> [SpotrAlert] {
        items.filter { settings.allows($0.kind) }
    }

    /// Pocet neprectenych (cervena tecka na zvonku).
    func unreadCount(_ settings: AlertSettings) -> Int {
        items.filter { !$0.isRead && settings.allows($0.kind) }.count
    }

    mutating func markAllRead() {
        for i in items.indices { items[i].isRead = true }
    }

    /// Jedno upozorneni zobrazene (tuk v seznamu).
    mutating func markRead(_ id: String) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].isRead = true
    }

    mutating func removeAll() { items = [] }
}

/// Kdo se nove pridal do crew: porovna clenstvi s minulym stavem. Nil v `known` = crew vidim poprve
/// (nikoho neoznamuje, jen si zapamatuje). Ja sam se nikdy neoznamuju.
enum CrewMembership {
    static func newMembers(current: Set<String>, known: Set<String>?, me: String) -> Set<String> {
        guard let known else { return [] }
        return current.subtracting(known).subtracting([me, ""])
    }
}

/// Pripominka noveho spotu ke schvaleni (lokalni upozorneni po 48 h, kdyz nikdo nehlasoval).
struct ReviewReminder: Equatable {
    let spotID: String
    let title: String
    let date: Date

    static let prefix = "review-reminder."
    var identifier: String { Self.prefix + spotID }
}
