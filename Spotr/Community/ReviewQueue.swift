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

/// Co moderator rozhoduje: novy spot ke schvaleni, nebo nahlaseny obsah (spot, fotka, zapis).
enum ModCardSource: Equatable {
    case newSpot
    case report(kind: String, reportCount: Int)

    /// Zapis do `Moderation` podle rozhodnuti.
    func action(for verdict: ModVerdict) -> ModerationAction {
        switch (self, verdict) {
        case (.newSpot, .approve): .approve
        case (.newSpot, .reject): .reject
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
