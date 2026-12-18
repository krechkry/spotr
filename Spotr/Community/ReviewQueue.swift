import Foundation

// Fronta ke schvaleni novych verejnych spotu (od 2026-12-02, Krystof: "musime pridat tu moderaci").
// Kombo s filtrem fotek: filtr rozhodne jasne pripady (blok / ok), sporne jdou k moderatorovi.
// Tady je jen cista logika bez iCloudu a UI, at jde testovat. Zapojeni v `ModerationReview.swift`.

/// Ktere nove verejne spoty cekaji na moderatora. Nastavuje se ve verejne databazi (zaznam `ModConfig`),
/// at jde zmenit bez noveho buildu.
enum ReviewMode: String, CaseIterable, Identifiable {
    /// Jen sporne: aspon jedna fotka, kde si filtr neni jisty (vychozi).
    case unsure
    /// Vsechny nove verejne spoty.
    case all

    var id: String { rawValue }

    /// Text ze zaznamu. Neznama nebo chybejici hodnota = vychozi (jen sporne).
    static func parse(_ text: String?) -> ReviewMode {
        text.flatMap { ReviewMode(rawValue: $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) } ?? .unsure
    }

    var name: String {
        switch self {
        case .unsure: String(localized: "Only unsure ones", comment: "Moderation mode: only spots the photo filter isn't sure about")
        case .all: String(localized: "All new spots", comment: "Moderation mode")
        }
    }
}

/// Stav schvalovani u verejneho spotu (pole `review` v `PublicSpot`).
enum ReviewState: String {
    case pending
    case approved
    case rejected
    /// Jen v telefonu autora: rozhodne se pri nahrani (`Spot.reviewRaw`).
    case check
}

enum ReviewRule {
    /// Pujde novy spot k moderatorovi?
    /// - Parameters:
    ///   - unsurePhotos: kolik zverejnenych fotek filtr oznacil jako sporne.
    ///   - wasRejected: moderator ho uz jednou odmitl (poslany znovu jde vzdy ke schvaleni).
    static func needsReview(mode: ReviewMode, unsurePhotos: Int, wasRejected: Bool) -> Bool {
        wasRejected || mode == .all || unsurePhotos > 0
    }

    /// Muj cekajici spot znovu podle dnesnich pravidel (od 2026-12-06, Viden): kdyz by ted k moderatorovi
    /// nesel (filtr uz zadnou fotku nema za spornou, rezim Jen sporne, nikdo ho neodmitl), autor ho sam
    /// pusti (`review` = "approved"). Pomaha spotum z importu, ktere cekaly jen kvuli fotkam bez udaju fotoaparatu.
    static func releasesWaiting(mode: ReviewMode, unsurePhotos: Int, wasRejected: Bool, decision: ModerationDecision?) -> Bool {
        guard decision == nil else { return false } // moderator uz rozhodl, plati jeho rozhodnuti
        return !needsReview(mode: mode, unsurePhotos: unsurePhotos, wasRejected: wasRejected)
    }

    /// Ceka spot na moderatora (ostatni ho nevidi)? Schvaleni nebo Nechat ma prednost pred polem ve spotu
    /// (autor ho mohl prepsat, nez se o schvaleni dozvedel).
    static func isWaiting(review: ReviewState?, decision: ModerationDecision?) -> Bool {
        guard review == .pending || review == .rejected else { return false }
        return decision?.action.clears != true
    }

    /// Patri spot do fronty moderatora? Ceka a nikdo ho jeste nerozhodl. Odmitnuty spot, ktery autor
    /// poslal znovu (zaznam vznikl po odmitnuti), ceka znovu.
    static func needsModerator(review: ReviewState?, decision: ModerationDecision?, createdAt: Date) -> Bool {
        guard review == .pending else { return false }
        guard let decision else { return true }
        if decision.action == .reject { return decision.date < createdAt }
        return !decision.action.clears && !decision.action.removes
    }

    enum Outcome: Equatable {
        case waiting
        case approved
        case rejected(ReportReason?)
    }

    /// Co se stalo s mym cekajicim spotem. Odmitnuti z doby pred poslednim zverejnenim neplati.
    static func outcome(decision: ModerationDecision?, submittedAt: Date?) -> Outcome {
        guard let decision else { return .waiting }
        if decision.action.clears { return .approved }
        if decision.action == .reject, decision.date >= (submittedAt ?? .distantPast) { return .rejected(decision.reason) }
        return .waiting
    }
}

/// Rozhodnuti na obrazovce moderace (tlacitka dole): fajfka schvalit / nechat, krizek odmitnout / odstranit s duvodem.
enum ModVerdict: Equatable {
    case approve
    case reject(ReportReason)
}

/// Co moderator rozhoduje: novy spot ke schvaleni, nahlaseny obsah (spot, fotka, zapis), fotka,
/// u ktere jezdec prebil filtr fotek (od verze 1.2, `PhotoCheckRule`), nebo navrh upravy ciziho spotu,
/// na ktery autor 7 dni nereagoval (od verze 1.2, `EditModRule`).
enum ModCardSource: Equatable {
    case newSpot
    case report(kind: String, reportCount: Int)
    case photoCheck
    case editSuggestion

    /// Zapis do `Moderation` podle rozhodnuti. Fotka ke kontrole a navrh upravy jako novy spot: schvalit / zamitnout.
    func action(for verdict: ModVerdict) -> ModerationAction {
        switch (self, verdict) {
        case (.newSpot, .approve), (.photoCheck, .approve), (.editSuggestion, .approve): .approve
        case (.newSpot, .reject), (.photoCheck, .reject), (.editSuggestion, .reject): .reject
        case (.report, .approve): .restore
        case (.report, .reject): .remove
        }
    }
}

/// Balicek karet na obrazovce moderace. Posledni rozhodnuti se zapise az s dalsim (nebo pri zavreni),
/// takze Zpet ho jen vrati a nic se nemusi vracet ve verejne databazi.
struct ModDeck<Card: Identifiable> {
    private(set) var cards: [Card]
    private(set) var index = 0
    /// Posledni rozhodnuti, jeste nezapsane (jde vratit).
    private(set) var last: (card: Card, verdict: ModVerdict)?
    /// Kolik je rozhodnuto (i to nezapsane).
    private(set) var decided = 0

    init(_ cards: [Card]) { self.cards = cards }

    var current: Card? { index < cards.count ? cards[index] : nil }
    var next: Card? { index + 1 < cards.count ? cards[index + 1] : nil }
    var isDone: Bool { index >= cards.count }
    var canUndo: Bool { last != nil }

    /// Zmena aktualni karty na miste (rozhodnuti o jedne fotce, `PhotoReview`).
    mutating func updateCurrent(_ change: (inout Card) -> Void) {
        guard index < cards.count else { return }
        change(&cards[index])
    }

    /// Rozhodne aktualni kartu. Vrati predchozi rozhodnuti, ktere je ted potreba zapsat.
    mutating func decide(_ verdict: ModVerdict) -> (card: Card, verdict: ModVerdict)? {
        guard let card = current else { return nil }
        let toCommit = last
        last = (card, verdict)
        index += 1
        decided += 1
        return toCommit
    }

    /// Zpet: posledni karta se vrati, jeji rozhodnuti se zahodi.
    @discardableResult
    mutating func undo() -> Bool {
        guard last != nil, index > 0 else { return false }
        last = nil
        index -= 1
        decided -= 1
        return true
    }

    /// Zavreni obrazovky: vrati posledni rozhodnuti k zapsani.
    mutating func finish() -> (card: Card, verdict: ModVerdict)? {
        defer { last = nil }
        return last
    }
}

// MARK: - Napred fotky, pak cely spot (od verze 1.1, 2026-12-12)

// Krystof: "make moderators approve Photos first (yes/no) and after lemme approve the whole spot."
// U noveho spotu se napred rozhodne o kazde fotce a videu zvlast, pak o celem spotu. Zamitnuta fotka se
// nezverejni, spot muze projit s ostatnimi. Kdyz neprojde zadna, neprojde ani spot.

/// Rozhodovani o fotkach jednoho noveho spotu. Zapise se az s rozhodnutim o celem spotu.
/// Spot s jednou fotkou ma jen jeden krok (fotka a spot zaroven), at to nejsou dve stejna tuknuti.
struct PhotoReview: Equatable {
    enum Step: Equatable {
        /// Jeste zbyva rozhodnout o nektere fotce.
        case photos
        /// Fotky jsou hotove (nebo je jen jedna), rozhoduje se o celem spotu.
        case spot
    }

    let photoIDs: [String]
    /// Projde (true) nebo neprojde (false). Chybi = jeste nerozhodnuto.
    private(set) var decisions: [String: Bool] = [:]
    /// Poradi rozhodnuti pro Zpet: ktera fotka a jak byla rozhodnuta predtim.
    private var history: [Change] = []

    private struct Change: Equatable {
        let index: Int
        let previous: Bool?
    }

    init(_ photoIDs: [String] = []) {
        var seen = Set<String>()
        self.photoIDs = photoIDs.filter { seen.insert($0).inserted }
    }

    /// Fotky se rozhoduji zvlast (dve a vic).
    var isPerPhoto: Bool { photoIDs.count > 1 }
    var step: Step { isPerPhoto && decisions.count < photoIDs.count ? .photos : .spot }
    var rejected: [String] { photoIDs.filter { decisions[$0] == false } }
    var passedCount: Int { photoIDs.count - rejected.count }
    /// Neprosla zadna fotka: spot schvalit nejde, zbyva jen vybrat duvod.
    var isAllRejected: Bool { isPerPhoto && rejected.count == photoIDs.count }
    var canUndo: Bool { !history.isEmpty }
    /// Prvni fotka, ktera prosla (titulni po schvaleni).
    var firstPassedIndex: Int { photoIDs.firstIndex { decisions[$0] != false } ?? 0 }

    func decision(at index: Int) -> Bool? {
        photoIDs.indices.contains(index) ? decisions[photoIDs[index]] : nil
    }

    /// Rozhodne zobrazenou fotku (i znovu, kdyz se k ni moderator swipem vratil).
    /// Vrati fotku, ktera se ma ukazat dal: dalsi nerozhodnuta, po posledni ta, ktera bude titulni.
    mutating func decide(_ passes: Bool, at index: Int) -> Int {
        guard isPerPhoto, photoIDs.indices.contains(index) else { return index }
        history.append(Change(index: index, previous: decisions[photoIDs[index]]))
        decisions[photoIDs[index]] = passes
        let order = Array(photoIDs.indices.dropFirst(index + 1)) + Array(photoIDs.indices.prefix(index))
        return order.first { decisions[photoIDs[$0]] == nil } ?? firstPassedIndex
    }

    /// Zpet: vrati posledni rozhodnuti o fotce a rekne, kterou ukazat.
    mutating func undo() -> Int? {
        guard let last = history.popLast() else { return nil }
        decisions[photoIDs[last.index]] = last.previous
        return last.index
    }
}

/// Hlas o jedne fotce (zaznam `ReviewVote` jako u spotu, jmeno `vote.<fotka>.<hlasujici>`, pole `spotID` = spot).
/// Stejny typ zaznamu i stejna pole, takze schema se nemeni. Verze 1.0 hlas podle jmena priradi k necemu,
/// co nehleda, a ignoruje ho.
struct PhotoVote: Equatable {
    let photoID: String
    let voterID: String
    let choice: VoteChoice
    let date: Date

    static func recordName(photoID: String, voterID: String) -> String { "vote.\(photoID).\(voterID)" }

    /// Id fotky a hlasujiciho ze jmena zaznamu. Nil = hlas o celem spotu (jmeno nese id spotu) nebo neznamy tvar.
    static func parse(recordName: String, spotID: String) -> (photoID: String, voterID: String)? {
        let parts = recordName.split(separator: ".", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "vote", !parts[1].isEmpty, !parts[2].isEmpty, String(parts[1]) != spotID else { return nil }
        return (String(parts[1]), String(parts[2]))
    }
}

/// Vysledek hlasovani o fotkach: stejna vetsina a stejnych 48 h jako u spotu (`VoteRule`).
enum PhotoVoteRule {
    struct Count: Equatable {
        var yes = 0
        var no = 0
    }

    /// Hlasy o fotkach, ktere se pocitaji: od posledniho poslani a jen od jezdcu, kteri maji platny hlas o spotu
    /// (`votes` uz prosly pres `VoteRule.valid`: LVL 21+, ne autor). Kazdy u fotky jednou, posledni plati.
    static func valid(_ photoVotes: [PhotoVote], votes: [ReviewVote], submittedAt: Date) -> [PhotoVote] {
        let voters = Set(votes.map(\.voterID))
        var latest: [String: PhotoVote] = [:]
        for vote in photoVotes where vote.date >= submittedAt && voters.contains(vote.voterID) {
            let key = vote.photoID + "|" + vote.voterID
            if (latest[key]?.date ?? .distantPast) <= vote.date { latest[key] = vote }
        }
        return latest.values.sorted { $0.date < $1.date }
    }

    /// Hlasy u jedne fotky. Kdo o fotce nehlasoval (starsi verze appky, jedina fotka), tomu se ano u spotu pocita
    /// jako ano i u fotky. Samotne ne u spotu o fotce nic nerika (treba spatna poloha).
    static func count(_ photoID: String, votes: [ReviewVote], photoVotes: [PhotoVote]) -> Count {
        var result = Count()
        for vote in votes {
            let choice = photoVotes.last { $0.photoID == photoID && $0.voterID == vote.voterID }?.choice
                ?? (vote.choice == .yes ? .yes : nil)
            switch choice {
            case .yes: result.yes += 1
            case .no: result.no += 1
            case nil: break
            }
        }
        return result
    }

    /// Spoji vysledek o spotu s hlasy o fotkach.
    /// - Fotka s prevahou ne neprojde. Spot muze projit s ostatnimi.
    /// - Neprosla zadna fotka: neprojde ani spot.
    /// - Remiza u fotky: ceka cely spot na roli Moderator (nebo dalsi hlas), stejne jako remiza u spotu.
    static func outcome(_ base: VoteRule.Result, photoIDs: [String], votes: [ReviewVote], photoVotes: [PhotoVote]) -> (result: VoteRule.Result, rejected: [String]) {
        let counts = photoIDs.map { (id: $0, count: count($0, votes: votes, photoVotes: photoVotes)) }
        let rejected = counts.filter { $0.count.no > $0.count.yes }.map(\.id)
        switch base {
        case .open, .tie, .nobody:
            return (base, [])
        case .rejected:
            return (base, rejected)
        case .approved:
            if !photoIDs.isEmpty, rejected.count == photoIDs.count { return (.rejected(nil), rejected) }
            if let tie = counts.first(where: { $0.count.no > 0 && $0.count.no == $0.count.yes })?.count {
                return (.tie(yes: tie.yes, no: tie.no), [])
            }
            return (.approved, rejected)
        }
    }
}

/// Co se deje se zamitnutymi fotkami u autora.
enum RejectedPhotoRule {
    /// Fotky spotu, ktere jeste muzou do komunity.
    static func publishable(_ photoIDs: [String], rejected: (String) -> Bool) -> [String] {
        photoIDs.filter { !rejected($0) }
    }

    /// Soukrome fotky spotu po zverejneni nebo zruseni zverejneni: zamitnute zustanou soukrome vzdy.
    static func privatePhotos(_ photoIDs: [String], includePhotos: Bool, rejected: (String) -> Bool) -> [String] {
        includePhotos ? photoIDs.filter(rejected) : photoIDs
    }

    /// Spot s fotkami, ze kterych neprosla zadna, se znovu poslat neda (je potreba jina fotka).
    static func blocksPublishing(_ photoIDs: [String], rejected: (String) -> Bool) -> Bool {
        !photoIDs.isEmpty && photoIDs.allSatisfy(rejected)
    }

    /// Seznam fotek verejneho spotu bez zamitnutych (zaznam `PublicSpot` po rozhodnuti moderatora).
    static func publicLists(photoIDs: [String], rejectedIDs: [String], rejected: (String) -> Bool) -> (photoIDs: [String], rejectedIDs: [String]) {
        let out = photoIDs.filter(rejected)
        return (photoIDs.filter { !rejected($0) }, rejectedIDs + out.filter { !rejectedIDs.contains($0) })
    }
}

// MARK: - Hlasy jezdcu s LVL 21+ (od 2026-12-06)

// Krystof 2026-12-06: moderace se odemkne sama od LVL 21. Rozhodnuti jezdce je hlas (zaznam `ReviewVote`
// ve verejne databazi), ne konecne rozhodnuti. Vysledek si kazdy telefon spocita sam z hlasu a casu,
// takze nikdo nemusi zapisovat do ciziho spotu (to smi jen role Moderator). Role Moderator dal rozhoduje
// hned a prebije hlasy.

/// Ano / ne u noveho spotu.
enum VoteChoice: String {
    case yes, no
}

/// Jeden hlas (zaznam `ReviewVote`, jmeno `vote.<spot>.<hlasujici>`, jeden jezdec = jeden hlas na spot).
struct ReviewVote: Equatable {
    let voterID: String
    let choice: VoteChoice
    var reason: ReportReason?
    /// Kdy byl hlas naposled ulozen (cas serveru).
    let date: Date

    static func recordName(spotID: String, voterID: String) -> String { "vote.\(spotID).\(voterID)" }

    /// Id spotu a hlasujiciho ze jmena zaznamu (id spotu je UUID, bez tecek).
    static func parse(recordName: String) -> (spotID: String, voterID: String)? {
        let parts = recordName.split(separator: ".", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "vote", UUID(uuidString: String(parts[1])) != nil, !parts[2].isEmpty else { return nil }
        return (String(parts[1]), String(parts[2]))
    }
}

enum VoteRule {
    /// Kolik casu maji moderatori na hlasovani. Pak rozhodnou hlasy, nebo spot znovu vyjede v upozornenich.
    static let window: TimeInterval = 48 * 3600

    /// Stav hlasovani o jednom spotu.
    enum Result: Equatable {
        /// Jeste nevyprselo 48 h.
        case open(yes: Int, no: Int)
        case approved
        case rejected(ReportReason?)
        /// Po 48 h stejne ano jako ne: ceka na roli Moderator (dal muze hlasovat kdokoli s LVL 21+).
        case tie(yes: Int, no: Int)
        /// Po 48 h nikdo nehlasoval: spot se sam nezverejni, znovu vyjede moderatorum (kolo 1, 2, ...).
        case nobody(round: Int)
    }

    /// Hlasy, ktere se pocitaji: od posledniho poslani ke schvaleni, ne od autora spotu, jen od jezdcu
    /// s overenym LVL 21+ (`allowed`), kazdy jezdec jednou (posledni hlas).
    static func valid(_ votes: [ReviewVote], submittedAt: Date, authorID: String, allowed: Set<String>) -> [ReviewVote] {
        var latest: [String: ReviewVote] = [:]
        for vote in votes where vote.date >= submittedAt && vote.voterID != authorID && allowed.contains(vote.voterID) {
            if (latest[vote.voterID]?.date ?? .distantPast) <= vote.date { latest[vote.voterID] = vote }
        }
        return latest.values.sorted { $0.date < $1.date }
    }

    /// Rozhodnuti z hlasu. Do 48 h nic. Pak: aspon 1 ano a zadne ne = schvaleno; s "ne" prevaha hlasu
    /// (vic ne = zamitnuto s nejcastejsim duvodem, remiza ceka na roli Moderator); nikdo = znovu moderatorum.
    static func result(_ votes: [ReviewVote], submittedAt: Date, now: Date = Date()) -> Result {
        let yes = votes.filter { $0.choice == .yes }.count
        let no = votes.count - yes
        guard now.timeIntervalSince(submittedAt) >= window else { return .open(yes: yes, no: no) }
        if votes.isEmpty { return .nobody(round: round(submittedAt: submittedAt, now: now)) }
        if no == 0 || yes > no { return .approved }
        if no > yes { return .rejected(topReason(votes.filter { $0.choice == .no })) }
        return .tie(yes: yes, no: no)
    }

    /// Kolikate 48 h od poslani ke schvaleni (1 = prvni pripominka po 48 h).
    static func round(submittedAt: Date, now: Date = Date()) -> Int {
        max(0, Int(now.timeIntervalSince(submittedAt) / window))
    }

    /// Kdy vyjede pripominka daneho kola.
    static func reminderDate(submittedAt: Date, round: Int) -> Date {
        submittedAt.addingTimeInterval(Double(round) * window)
    }

    /// Nejcastejsi duvod u hlasu ne (pri shode ten, ktery prisel driv).
    static func topReason(_ votes: [ReviewVote]) -> ReportReason? {
        var counts: [ReportReason: Int] = [:]
        var order: [ReportReason] = []
        for vote in votes {
            guard let reason = vote.reason else { continue }
            if counts[reason] == nil { order.append(reason) }
            counts[reason, default: 0] += 1
        }
        let best = counts.values.max() ?? 0
        return order.first { counts[$0] == best }
    }
}

extension ReviewRule {
    /// Co se stalo s cekajicim spotem: role Moderator ma prednost (rozhodne hned), jinak hlasy po 48 h.
    /// Odmitnuti moderatorem z doby pred poslednim zverejnenim neplati.
    static func outcome(decision: ModerationDecision?, votes: [ReviewVote], submittedAt: Date, now: Date = Date()) -> Outcome {
        let byModerator = outcome(decision: decision, submittedAt: submittedAt)
        guard byModerator == .waiting else { return byModerator }
        switch VoteRule.result(votes, submittedAt: submittedAt, now: now) {
        case .approved: return .approved
        case .rejected(let reason): return .rejected(reason)
        case .open, .tie, .nobody: return .waiting
        }
    }

    /// Patri spot do balicku jezdce s LVL 21+? Ceka, neni jeho a jeste o nem v tomto kole nehlasoval.
    static func needsVote(from voterID: String, authorID: String, votes: [ReviewVote], result: VoteRule.Result) -> Bool {
        guard voterID != authorID, !votes.contains(where: { $0.voterID == voterID }) else { return false }
        switch result {
        case .open, .tie, .nobody: return true
        case .approved, .rejected: return false
        }
    }
}
