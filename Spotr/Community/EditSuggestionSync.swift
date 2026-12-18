import CloudKit
import Foundation
import Observation
import SwiftData

// Navrhnout upravu ciziho spotu: verejna databaze (krok 2 ze 4, od 2026-12-18).
// Zapis navrhu `EditSuggestion`, stazeni a stazeni zpet (smazani) mého navrhu, moje otevrene navrhy
// v telefonu (`community.editSuggestions`) a funkce pro kroky 3 (autor) a 4 (moderace): navrhy k mym spotum,
// navrhy po 7 dnech, hlasy `editvote.` a stav kazdeho navrhu (`EditItem`).
// Cista logika navrhu je v `EditSuggestion.swift`, formular a radek na karte v `EditSuggestionViews.swift`.

// MARK: - Moje otevrene navrhy (v telefonu)

/// Muj odeslany navrh, ktery jeste nikdo nerozhodl. Jen v telefonu (UserDefaults), at karta ukaze
/// "Tvuj navrh ceka na autora" a appka se pozdeji zepta, jak dopadl (krok 3).
struct MyEditSuggestion: Codable, Equatable, Identifiable {
    let id: UUID
    let spotID: UUID
    /// Tvurce verejneho spotu: podle nej se hleda jeho hlas `editvote.<navrh>.<autor>`.
    let spotOwnerID: String
    /// Nazev spotu v dobe navrhu (upozorneni, kdyz spot uz neni v mezipameti).
    let spotName: String
    /// Navrh jako text pole `changes` (`EditChanges.json`).
    let changes: String
    let createdAt: Date

    var parsedChanges: EditChanges? { EditChanges.parse(changes) }

    init(id: UUID, spotID: UUID, spotOwnerID: String, spotName: String, changes: String, createdAt: Date) {
        self.id = id
        self.spotID = spotID
        self.spotOwnerID = spotOwnerID
        self.spotName = spotName
        self.changes = changes
        self.createdAt = createdAt
    }

    init(_ s: EditSuggestion, spotName: String) {
        self.init(id: s.id, spotID: s.spotID, spotOwnerID: s.spotOwnerID, spotName: spotName, changes: s.changes.json, createdAt: s.createdAt)
    }
}

/// Seznam mych otevrenych navrhu: ke kazdemu spotu nejvys jeden (novy nahradi stary).
enum MyEditList {
    static let key = "community.editSuggestions"

    /// Prida navrh. Starsi navrh ke stejnemu spotu vypadne (ten appka smaze i z verejne databaze).
    static func adding(_ s: MyEditSuggestion, to list: [MyEditSuggestion]) -> [MyEditSuggestion] {
        list.filter { $0.spotID != s.spotID && $0.id != s.id } + [s]
    }

    /// Muj otevreny navrh ke spotu (nejnovejsi).
    static func open(for spotID: UUID, in list: [MyEditSuggestion]) -> MyEditSuggestion? {
        list.filter { $0.spotID == spotID }.max { $0.createdAt < $1.createdAt }
    }

    static func encode(_ list: [MyEditSuggestion]) -> Data? { try? JSONEncoder().encode(list) }

    /// Z UserDefaults. Poskozeny nebo cizi obsah = prazdny seznam.
    static func decode(_ data: Data?) -> [MyEditSuggestion] {
        guard let data, let list = try? JSONDecoder().decode([MyEditSuggestion].self, from: data) else { return [] }
        return list
    }
}

// MARK: - Pravidla poslani

enum EditSuggestRule {
    /// Navrhnout upravu jde jen u ciziho verejneho spotu, ne u meho (ani kdyz se mi vrati z verejne databaze).
    static func canSuggest(isCommunity: Bool, ownerID: String, me: String) -> Bool {
        isCommunity && !ownerID.isEmpty && (me.isEmpty || ownerID != me)
    }

    /// Spot se od meho navrhu zmenil tak, ze z nej nic neplati (autor mezitim upravil vsechna navrzena pole).
    static func isStale(_ mine: MyEditSuggestion, current: EditSnapshot) -> Bool {
        guard let changes = mine.parsedChanges else { return true }
        return EditApplyRule.isStale(changes, current: current)
    }

    /// Ceka navrh jeste na autora, nebo uz na moderaci (po 7 dnech)?
    static func isWithModerators(_ mine: MyEditSuggestion, now: Date = Date()) -> Bool {
        now >= mine.createdAt.addingTimeInterval(EditDecision.ownerWindow)
    }
}

/// Proc se navrh neposlal.
enum EditSendFailure: Error, Equatable {
    /// Bez iCloudu.
    case notSignedIn
    /// Typ `EditSuggestion` jeste neni v produkcnim schematu (Krystof ho nasadi): "Zkus to pozdeji".
    case notReady
    /// Sit nebo pretizeny iCloud.
    case network
    case other

    /// Z chyby CloudKitu. Neznamy typ zaznamu v Production hlasi CloudKit jako Unknown Item (dotaz),
    /// nebo Invalid Arguments / Server Rejected Request se zpravou o typu (zapis).
    static func classify(_ error: Error) -> EditSendFailure {
        guard let ck = error as? CKError else { return .other }
        if ck.code == .partialFailure, let first = ck.partialErrorsByItemID?.values.first {
            return classify(first)
        }
        return classify(code: ck.code, message: ck.localizedDescription)
    }

    static func classify(code: CKError.Code, message: String) -> EditSendFailure {
        switch code {
        case .notAuthenticated, .permissionFailure:
            return .notSignedIn
        case .unknownItem:
            return .notReady
        case .invalidArguments, .serverRejectedRequest:
            let text = message.lowercased()
            return text.contains("type") || text.contains("schema") ? .notReady : .other
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy:
            return .network
        default:
            return .other
        }
    }

    /// Hlaska pro jezdce.
    var message: String {
        switch self {
        case .notSignedIn: String(localized: "Sign in to iCloud to suggest edits.")
        case .notReady: String(localized: "Suggesting edits isn't ready yet. Try again later.")
        case .network: String(localized: "Couldn't send the suggestion. Check your connection and try again.")
        case .other: String(localized: "Couldn't send the suggestion. Try again later.")
        }
    }
}

// MARK: - Navrh se stavem (kroky 3 a 4)

/// Navrh s hlasy a tim, jak dopadl. Pro autora (krok 3) a moderaci (krok 4).
struct EditItem: Equatable, Identifiable {
    var suggestion: EditSuggestion
    /// Hlasy `editvote.` k navrhu (autor spotu i jezdci, hlasujici = tvurce zaznamu).
    var votes: [ReviewVote]
    var outcome: EditDecision.Outcome

    var id: UUID { suggestion.id }

    /// Stav kazdeho navrhu.
    /// - Parameters:
    ///   - votes: hlasy podle id navrhu.
    ///   - decision: rozhodnuti role Moderator podle id navrhu (`Community.moderation[id]`).
    ///   - allowed: jezdci s overenym LVL 21+.
    static func make(_ suggestions: [EditSuggestion], votes: [UUID: [ReviewVote]],
                     decision: (UUID) -> ModerationDecision?, allowed: Set<String>, now: Date = Date()) -> [EditItem] {
        suggestions.map { s in
            let v = votes[s.id] ?? []
            return EditItem(suggestion: s, votes: v, outcome: EditDecision.outcome(s, decision: decision(s.id), votes: v, allowed: allowed, now: now))
        }
    }

    /// Otevrene navrhy, ktere se smi ukazat (limity proti spamu `EditLimits`, bez zablokovanych jezdcu).
    static func visible(_ items: [EditItem], blocked: Set<String>) -> [EditItem] {
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let shown = EditLimits.visible(items.map(\.suggestion),
                                       isOpen: { byID[$0.id]?.outcome.isOpen ?? false },
                                       rejectedByOwner: { byID[$0.id]?.outcome.isRejectedByOwner ?? false },
                                       blocked: blocked)
        return shown.compactMap { byID[$0.id] }
    }
}

/// Jak dopadl muj navrh (krok 3: upozorneni navrhovateli).
struct MyEditResult: Equatable {
    var mine: MyEditSuggestion
    /// Nil = navrh z verejne databaze zmizel (smazal ho moderator, nebo jsem ho stahl na jinem telefonu).
    var outcome: EditDecision.Outcome?
}

// MARK: - Verejna databaze

/// Navrhy uprav ve verejne databazi. Pouziva `Community.shared` (databaze, moje id, prezdivka, dotazy).
@MainActor
@Observable
final class EditSuggestionCenter {
    static let shared = EditSuggestionCenter()

    /// Moje otevrene navrhy (v telefonu).
    private(set) var mine: [MyEditSuggestion] {
        didSet { UserDefaults.standard.set(MyEditList.encode(mine), forKey: MyEditList.key) }
    }

    @ObservationIgnored private var lastRefresh: [UUID: Date] = [:]

    private init() {
        mine = MyEditList.decode(UserDefaults.standard.data(forKey: MyEditList.key))
    }

    private var community: Community { Community.shared }

    // MARK: Moje navrhy

    /// Muj otevreny navrh k tomuto spotu.
    func waiting(for spot: Spot) -> MyEditSuggestion? {
        MyEditList.open(for: spot.id, in: mine)
    }

    /// Muzu u spotu navrhnout upravu (cizi verejny spot, ne muj)?
    func canSuggest(_ spot: Spot) -> Bool {
        EditSuggestRule.canSuggest(isCommunity: spot.isCommunity, ownerID: spot.addedByID, me: community.myID)
    }

    /// Posle navrh (jen zmenena pole) autorovi spotu. Vzdy pod prezdivkou. Starsi muj navrh ke stejnemu
    /// spotu se smaze. Volat az po odsouhlaseni pravidel komunity (`CommunityRulesSheet`).
    func send(spot: Spot, changes: EditChanges, comment: String) async -> Result<Void, EditSendFailure> {
        guard !spot.isDeleted, spot.modelContext != nil, canSuggest(spot) else { return .failure(.other) }
        let clean = EditChanges.parse(changes.json) ?? EditChanges()
        guard !clean.isEmpty else { return .failure(.other) }
        let spotID = spot.id, ownerID = spot.addedByID, spotName = spot.name
        let geohash = Geohash.encode(latitude: spot.latitude, longitude: spot.longitude)
        let suggestion = EditSuggestion(spotID: spotID, spotOwnerID: ownerID, authorID: community.myID, authorName: community.nickname,
                                        changes: clean, comment: EditText.clean(comment, .editComment), createdAt: Date(), geohash: geohash)
        let replaced = mine.filter { $0.spotID == spotID }
        #if DEBUG
        if isDemo {
            try? await Task.sleep(for: .milliseconds(600))
            remember(MyEditSuggestion(suggestion, spotName: spotName))
            return .success(())
        }
        #endif
        guard let database = community.database, !community.myID.isEmpty else { return .failure(.notSignedIn) }
        let record = CKRecord(recordType: PublicRecord.edit, recordID: CKRecord.ID(recordName: suggestion.recordName))
        suggestion.write(to: record)
        do {
            try await community.save(record)
        } catch {
            print("Edit suggestion failed: \(error)")
            return .failure(EditSendFailure.classify(error))
        }
        remember(MyEditSuggestion(suggestion, spotName: spotName))
        // Nahrazene navrhy (novy nahradil stary): smazat, at autor nevidi dva.
        if !replaced.isEmpty {
            _ = try? await database.modifyRecords(saving: [], deleting: replaced.map { CKRecord.ID(recordName: PublicRecord.editName($0.id)) })
        }
        return .success(())
    }

    /// Vysledek stazeni navrhu zpet.
    enum WithdrawResult: Equatable {
        case withdrawn
        /// Mezitim ho uz nekdo rozhodl, nic se nesmazalo.
        case alreadyDecided
        case failed
    }

    /// Stahne muj nerozhodnuty navrh (smaze ho z verejne databaze). Rozhodnuty se nemaze (kvuli bodum a hlasum).
    func withdraw(_ s: MyEditSuggestion) async -> WithdrawResult {
        #if DEBUG
        if isDemo {
            forget(s.id)
            return .withdrawn
        }
        #endif
        guard let database = community.database, !community.myID.isEmpty else { return .failed }
        let recordID = CKRecord.ID(recordName: PublicRecord.editName(s.id))
        do {
            if let result = await state(of: [s]).first, let outcome = result.outcome, !outcome.isOpen {
                forget(s.id)
                return .alreadyDecided
            }
            let (_, deleted) = try await database.modifyRecords(saving: [], deleting: [recordID])
            if case .failure(let error) = deleted[recordID], (error as? CKError)?.code != .unknownItem { throw error }
            forget(s.id)
            return .withdrawn
        } catch {
            print("Withdraw suggestion failed: \(error)")
            return .failed
        }
    }

    /// Stahne moje navrhy z verejne databaze (cele zaznamy). Chybejici = smazany.
    func fetchMine(_ ids: [UUID]) async throws -> [UUID: EditSuggestion] {
        guard let database = community.database, !ids.isEmpty else { return [:] }
        let me = community.myID
        var found: [UUID: EditSuggestion] = [:]
        for chunk in Self.chunks(ids.map { CKRecord.ID(recordName: PublicRecord.editName($0)) }, 100) {
            let results = try await database.records(for: chunk)
            for (_, result) in results {
                guard let record = try? result.get(),
                      let s = EditSuggestion(record: record, creatorID: Community.creatorID(record, me: me)) else { continue }
                found[s.id] = s
            }
        }
        return found
    }

    /// Jak dopadly moje navrhy: zaznam navrhu, hlas autora spotu, rozhodnuti role Moderator a u navrhu
    /// v moderaci (po 7 dnech) i hlasy jezdcu s overenym LVL 21+ (od kroku 4).
    func state(of list: [MyEditSuggestion], now: Date = Date()) async -> [MyEditResult] {
        guard let database = community.database, !list.isEmpty else { return [] }
        let me = community.myID
        var suggestions: [UUID: EditSuggestion] = [:]
        var ownerVotes: [UUID: [ReviewVote]] = [:]
        var answered = Set<UUID>()
        for chunk in Self.chunks(list, 50) {
            var ids: [CKRecord.ID] = []
            for s in chunk {
                ids.append(CKRecord.ID(recordName: PublicRecord.editName(s.id)))
                if !s.spotOwnerID.isEmpty {
                    ids.append(CKRecord.ID(recordName: EditVote.recordName(suggestionID: s.id, voterID: s.spotOwnerID)))
                }
            }
            guard let results = try? await database.records(for: ids) else { continue }
            for (id, result) in results {
                switch result {
                case .success(let record):
                    if let s = EditSuggestion(record: record, creatorID: Community.creatorID(record, me: me)) {
                        suggestions[s.id] = s
                        answered.insert(s.id)
                    } else if let vote = Self.vote(from: record, me: me) {
                        ownerVotes[vote.suggestionID, default: []].append(vote.vote)
                    }
                case .failure(let error):
                    // Smazany zaznam = odpoved (navrh uz neni). Jina chyba = nevim, nic nemenit.
                    if (error as? CKError)?.code == .unknownItem, let sid = PublicRecord.editID(fromName: id.recordName) {
                        answered.insert(sid)
                    }
                }
            }
        }
        // Navrhy v moderaci: hlasy jezdcu (dotaz podle spotu) a overeni jejich LVL 21+.
        let handedOff = suggestions.values.filter { now >= EditDecision.handoff($0) }
        var riderVotes: [UUID: [ReviewVote]] = [:]
        var allowed = Set<String>()
        if EditDecision.ridersVote, !handedOff.isEmpty {
            riderVotes = await fetchVotes(spotIDs: Array(Set(handedOff.map(\.spotID))))
            let voters = Set(handedOff.flatMap { s in (riderVotes[s.id] ?? []).map(\.voterID).filter { $0 != s.spotOwnerID && $0 != s.authorID } })
            allowed = await community.verifiedVoters(voters)
        }
        return list.compactMap { mine in
            guard answered.contains(mine.id) else { return nil }
            guard let s = suggestions[mine.id] else { return MyEditResult(mine: mine, outcome: nil) }
            let votes = (ownerVotes[s.id] ?? []) + (riderVotes[s.id] ?? [])
            let outcome = EditDecision.outcome(s, decision: community.moderation[s.id.uuidString], votes: votes, allowed: allowed, now: now)
            return MyEditResult(mine: mine, outcome: outcome)
        }
    }

    /// Obnovi moje otevrene navrhy: rozhodnute a smazane vypadnou ze seznamu. Vraci je (krok 3: upozorneni
    /// Autor prijal / odmitl). `spotID` = jen navrh k jednomu spotu (karta), nejvys jednou za minutu.
    @discardableResult
    func refreshMine(spotID: UUID? = nil) async -> [MyEditResult] {
        #if DEBUG
        if isDemo { return [] }
        #endif
        var list = mine
        if let spotID {
            list = list.filter { $0.spotID == spotID }
            if let last = lastRefresh[spotID], Date().timeIntervalSince(last) < 60 { return [] }
            lastRefresh[spotID] = Date()
        }
        let closed = await state(of: list).filter { $0.outcome?.isOpen != true }
        for result in closed { forget(result.mine.id) }
        return closed
    }

    private func remember(_ s: MyEditSuggestion) {
        mine = MyEditList.adding(s, to: mine)
    }

    private func forget(_ id: UUID) {
        mine.removeAll { $0.id == id }
    }

    // MARK: Navrhy k mym spotum (krok 3) a k moderaci (krok 4)

    /// Navrhy k mym verejnym spotum (`spotOwnerID == me`) se stavem. Vsechny, i rozhodnute
    /// (kvuli limitum); co ukazat, vybere `EditItem.visible`.
    func fetchForMySpots(now: Date = Date()) async throws -> [EditItem] {
        #if DEBUG
        if let demoForMySpots { return demoForMySpots }
        #endif
        let me = community.myID
        guard community.database != nil, !me.isEmpty else { return [] }
        let records = try await community.query(PublicRecord.edit, NSPredicate(format: "spotOwnerID == %@", me),
                                                sort: [NSSortDescriptor(key: EditSuggestion.Key.createdAt, ascending: false)], limit: 1000)
        let suggestions = records.compactMap { EditSuggestion(record: $0, creatorID: Community.creatorID($0, me: me)) }
        return await items(suggestions, withRecentFromAuthors: true, now: now)
    }

    /// Navrhy starsi nez 7 dni (autor nereagoval) pro moderaci, se stavem. Nejvys `maxAge` stare.
    /// Moderace ukaze `EditItem.visible` a z nich `EditDecision.needsVote` / `needsModerator`.
    func fetchForModeration(maxAge: TimeInterval = 60 * 86_400, now: Date = Date()) async throws -> [EditItem] {
        #if DEBUG
        if let demoForModeration { return demoForModeration }
        #endif
        let me = community.myID
        guard community.database != nil else { return [] }
        let handoff = now.addingTimeInterval(-EditDecision.ownerWindow)
        let oldest = now.addingTimeInterval(-maxAge)
        let predicate = NSPredicate(format: "createdAt <= %@ AND createdAt >= %@", handoff as NSDate, oldest as NSDate)
        let records = try await community.query(PublicRecord.edit, predicate,
                                                sort: [NSSortDescriptor(key: EditSuggestion.Key.createdAt, ascending: true)], limit: 1000)
        let suggestions = records.compactMap { EditSuggestion(record: $0, creatorID: Community.creatorID($0, me: me)) }
        return await items(suggestions, withRecentFromAuthors: true, now: now)
    }

    /// Stav navrhu: hlasy, overeni LVL 21+ hlasujicich a rozhodnuti role Moderator. S `withRecentFromAuthors`
    /// se pro limit 10 za 24 h stahnou i dalsi cerstve navrhy tech jezdcu (k jinym spotum).
    func items(_ suggestions: [EditSuggestion], withRecentFromAuthors: Bool = false, now: Date = Date()) async -> [EditItem] {
        guard !suggestions.isEmpty else { return [] }
        var all = suggestions
        if withRecentFromAuthors {
            let known = Set(suggestions.map(\.id))
            all += (try? await recent(from: Array(Set(suggestions.map(\.authorID))), now: now))?.filter { !known.contains($0.id) } ?? []
        }
        let votes = await fetchVotes(spotIDs: Array(Set(all.map(\.spotID))))
        let voters = Set(votes.values.flatMap { $0.map(\.voterID) })
        let allowed = await community.verifiedVoters(voters)
        let moderation = community.moderation
        return EditItem.make(all, votes: votes, decision: { moderation[$0.uuidString] }, allowed: allowed, now: now)
    }

    /// Navrhy techto jezdcu za poslednich 24 h (limit `EditLimits.perDay`).
    func recent(from authors: [String], now: Date = Date()) async throws -> [EditSuggestion] {
        let me = community.myID
        guard community.database != nil, !authors.isEmpty else { return [] }
        var result: [EditSuggestion] = []
        let since = now.addingTimeInterval(-EditLimits.dayWindow) as NSDate
        for chunk in Self.chunks(authors, 50) {
            let records = try await community.query(PublicRecord.edit, NSPredicate(format: "authorID IN %@ AND createdAt >= %@", chunk, since), limit: 1000)
            result += records.compactMap { EditSuggestion(record: $0, creatorID: Community.creatorID($0, me: me)) }
        }
        return result
    }

    /// Hlasy `editvote.` ke spotum (podle id navrhu). Jen hlasy, ktere opravdu vytvoril hlasujici ze jmena.
    func fetchVotes(spotIDs: [UUID]) async -> [UUID: [ReviewVote]] {
        let me = community.myID
        guard community.database != nil, !spotIDs.isEmpty else { return [:] }
        var result: [UUID: [ReviewVote]] = [:]
        for chunk in Self.chunks(spotIDs.map(\.uuidString), 50) {
            do {
                let records = try await community.query(PublicRecord.vote, NSPredicate(format: "spotID IN %@", chunk), desiredKeys: ["spotID", "choice", "reason"])
                for record in records {
                    if let vote = Self.vote(from: record, me: me) { result[vote.suggestionID, default: []].append(vote.vote) }
                }
            } catch {
                print("Edit votes fetch failed: \(error)")
            }
        }
        return result
    }

    /// Hlas o navrhu ze zaznamu `ReviewVote` se jmenem `editvote.<navrh>.<hlasujici>`.
    private static func vote(from record: CKRecord, me: String) -> (suggestionID: UUID, vote: ReviewVote)? {
        guard record.recordType == PublicRecord.vote,
              let name = EditVote.parse(recordName: record.recordID.recordName),
              Community.creatorID(record, me: me) == name.voterID,
              let choice = VoteChoice(rawValue: record["choice"] as? String ?? "") else { return nil }
        let date = record.modificationDate ?? record.creationDate ?? Date()
        return (name.suggestionID, ReviewVote(voterID: name.voterID, choice: choice, reason: ReportReason(rawValue: record["reason"] as? String ?? ""), date: date))
    }

    // MARK: Autor spotu (krok 3)

    /// Navrhy k mym spotum, ktere cekaji na moje rozhodnuti (karta spotu, upozorneni). Jen nabizene
    /// (`EditOwnerRule.offered`): bez zastaralych, zablokovanych a uz rozhodnutych v tomhle telefonu.
    private(set) var forMySpots: [EditItem] = []
    /// Tuk na upozorneni "Navrh upravy": karta spotu otevre nahled tohohle navrhu sama (`EditOwnerRow`).
    var reviewRequest: UUID?

    @ObservationIgnored private var ownerMemory = EditOwnerMemory.decode(UserDefaults.standard.data(forKey: EditOwnerMemory.key))
    @ObservationIgnored private var lastOwnerRefresh: Date?
    /// Jak dopadlo posledni stazeni navrhu k mym spotum. Podle toho `Community.checkPublishedSpots` porovna
    /// i polohu (`EditBakeGuard`, od kroku 4).
    @ObservationIgnored private(set) var ownerFetch = EditBakeGuard.OwnerFetch.unknown

    /// Navrhy k mému spotu (karta).
    func offered(for spotID: UUID) -> [EditItem] {
        forMySpots.filter { $0.suggestion.spotID == spotID }
    }

    func offered(id: UUID) -> EditItem? {
        forMySpots.first { $0.id == id }
    }

    /// Stahne navrhy k mym spotum, schvalene moderaci zapise do mych spotu (zapeceni, pred dalsim nahranim,
    /// at je moje appka neprepise zpatky) a vrati upozorneni: nove navrhy a zapecene zmeny (lokalni upozorneni).
    /// Nil = nepovedlo se (sit, nebo typ jeste neni v produkcnim schematu).
    func refreshForMySpots(now: Date = Date()) async -> (suggested: [SpotrAlert], applied: [SpotrAlert])? {
        guard community.context != nil else { return nil }
        let all: [EditItem]
        do {
            all = try await fetchForMySpots(now: now)
        } catch {
            print("Edits for my spots failed: \(error)")
            ownerFetch = EditBakeGuard.fetchState(for: error)
            return nil
        }
        // Po stazeni znovu: spot se mezitim mohl zmenit nebo smazat (`ModelContext.liveSpot`).
        guard let context = community.context else { return nil }
        lastOwnerRefresh = Date()
        var applied: [SpotrAlert] = []
        for item in EditOwnerRule.toBake(all, baked: ownerMemory.bakedSet) {
            guard let spot = context.liveSpot(item.suggestion.spotID), !spot.isCommunity else { continue }
            ownerMemory.bake(item.id)
            let result = EditApplyRule.apply(item.suggestion.changes, to: EditSnapshot(spot: spot))
            guard !result.isStale else { continue }
            result.values.write(to: spot)
            applied.append(.editApplied(editID: item.id, spotID: spot.id, actor: item.suggestion.authorName, title: spot.name,
                                        date: now, byVotes: EditOwnerRule.bakedBy(item.outcome) == .riders))
        }
        // Ulozeni spusti nahrani do verejne databaze (`schedulePublishSync`), uz se zapecenymi hodnotami.
        if !applied.isEmpty { try? context.save() }
        saveOwnerMemory()
        ownerFetch = .ok
        updateOffered(all)
        let names = community.spotNames()
        let suggested = forMySpots.map { item in
            SpotrAlert.editSuggested(editID: item.id, spotID: item.suggestion.spotID, actor: item.suggestion.authorName,
                                     title: names[item.suggestion.spotID] ?? "", date: item.suggestion.createdAt)
        }
        return (suggested, applied)
    }

    /// Karta mého zverejneneho spotu: obnovit navrhy, kdyz to dlouho nikdo neudelal (nejvys jednou za minutu).
    func refreshForMySpotsIfNeeded() async {
        if let last = lastOwnerRefresh, Date().timeIntervalSince(last) < 60 { return }
        lastOwnerRefresh = Date()
        if let result = await refreshForMySpots(), !result.applied.isEmpty {
            AlertCenter.shared.addLocal(result.applied)
        }
    }

    private func updateOffered(_ all: [EditItem]) {
        guard let context = community.context else { forMySpots = []; return }
        forMySpots = EditOwnerRule.offered(all, blocked: Set(community.blockedUsers.keys), decided: ownerMemory.decidedSet) { id in
            context.liveSpot(id).flatMap { $0.isCommunity ? nil : EditSnapshot(spot: $0) }
        }
        // Nejnovejsi nahore (karta, upozorneni).
        .sorted { $0.suggestion.createdAt > $1.suggestion.createdAt }
    }

    /// Jak dopadlo rozhodnuti autora.
    enum DecideResult: Equatable {
        case done
        /// Spot se mezitim zmenil, z navrhu nic neplati (nic se nezapsalo).
        case stale
        case notSignedIn
        case failed
    }

    /// Prijmout navrh: hlas `editvote.<navrh>.<ja>` = ano (body a upozorneni navrhovatele), pak hodnoty do mého
    /// spotu jen tam, kde je porad hodnota "from" (`EditApplyRule`), jako rucni uprava v `SpotEditor`.
    /// Ulozeni spusti `syncPublished` (zmena pujde do `PublicSpot` vsem).
    func accept(_ item: EditItem) async -> DecideResult {
        let id = item.suggestion.spotID
        guard let context = community.context, let spot = context.liveSpot(id), !spot.isCommunity else { return .failed }
        if EditApplyRule.isStale(item.suggestion.changes, current: EditSnapshot(spot: spot)) {
            forgetOffered(item.id)
            return .stale
        }
        if let failure = await saveVote(item.suggestion, choice: .yes) { return failure }
        // Po cekani na iCloud spot znovu: mezitim ho mohl jezdec zmenit nebo smazat.
        guard let live = context.liveSpot(id) else { forgetOffered(item.id); return .failed }
        let result = EditApplyRule.apply(item.suggestion.changes, to: EditSnapshot(spot: live))
        if !result.isStale {
            result.values.write(to: live)
            try? context.save()
        }
        forgetOffered(item.id)
        return result.isStale ? .stale : .done
    }

    /// Odmitnout navrh: hlas `editvote.<navrh>.<ja>` = ne, spot se nemeni. `block` = zaroven zablokovat jezdce
    /// (jeho navrhy, fotky i spoty uz neuvidim, `Community.block`).
    func reject(_ item: EditItem, block: Bool) async -> DecideResult {
        if let failure = await saveVote(item.suggestion, choice: .no) { return failure }
        forgetOffered(item.id)
        if block { community.block(userID: item.suggestion.authorID, name: item.suggestion.authorName) }
        return .done
    }

    /// Muj hlas o navrhu v moderaci (jezdec s LVL 21+, od kroku 4). Jeden na navrh, dalsi ho prepise.
    /// Pocita se jen od overeneho LVL 21+ a od predani moderaci (`EditDecision.riderVotes`).
    func vote(on s: EditSuggestion, _ verdict: ModVerdict) async -> Bool {
        guard community.canVote else { return false }
        switch verdict {
        case .approve: return await saveVote(s, choice: .yes) == nil
        case .reject(let reason): return await saveVote(s, choice: .no, reason: reason) == nil
        }
    }

    /// Ulozi muj hlas o navrhu (autor spotu: Prijmout / Odmitnout, jezdec s LVL 21+: hlas v moderaci). Nil = povedlo se.
    private func saveVote(_ s: EditSuggestion, choice: VoteChoice, reason: ReportReason? = nil) async -> DecideResult? {
        #if DEBUG
        if isDemo {
            try? await Task.sleep(for: .milliseconds(400))
            return nil
        }
        #endif
        let me = community.myID
        guard community.database != nil, !me.isEmpty else { return .notSignedIn }
        let record = CKRecord(recordType: PublicRecord.vote, recordID: CKRecord.ID(recordName: EditVote.recordName(suggestionID: s.id, voterID: me)))
        record["spotID"] = s.spotID.uuidString
        record["voterID"] = me
        record["choice"] = choice.rawValue
        record["reason"] = reason?.rawValue ?? ""
        record["votedAt"] = Date()
        do {
            try await community.save(record)
            return nil
        } catch {
            print("Edit decision failed: \(error)")
            return EditSendFailure.classify(error) == .notSignedIn ? .notSignedIn : .failed
        }
    }

    /// Rozhodnuty navrh: uz ho nenabizet (ani pred tim, nez iCloud hlas zaindexuje).
    private func forgetOffered(_ id: UUID) {
        ownerMemory.decide(id)
        saveOwnerMemory()
        forMySpots.removeAll { $0.id == id }
        if reviewRequest == id { reviewRequest = nil }
    }

    private func saveOwnerMemory() {
        UserDefaults.standard.set(ownerMemory.encoded, forKey: EditOwnerMemory.key)
    }

    private static func chunks<T>(_ items: [T], _ size: Int) -> [[T]] {
        stride(from: 0, to: items.count, by: size).map { Array(items[$0..<min($0 + size, items.count)]) }
    }

    // MARK: Simulator

    #if DEBUG
    /// Jen simulator: navrhy k mym spotum a k moderaci (`-demoEditSuggestions`), pro kroky 3 a 4.
    @ObservationIgnored var demoForMySpots: [EditItem]?
    @ObservationIgnored var demoForModeration: [EditItem]?

    /// Bez iCloudu s `-demoCommunity` nebo `-demoEditSuggestions`: poslani a stazeni jen predstira.
    private var isDemo: Bool {
        let args = ProcessInfo.processInfo.arguments
        return (args.contains("-demoEditSuggestions") || args.contains("-demoCommunity")) && !community.canContribute
    }

    /// `-demoEditSuggestions` (s `-sampleSpots -demoCommunity`): moje cekajici navrhy (Stalin ledges ceka na
    /// autora, Vinohrady hubba 8 dni na moderaci, Karlin bank zastaraly) a navrhy od ostatnich k memu
    /// zverejnenemu spotu a k moderaci.
    func makeDemo(in context: ModelContext) {
        let spots = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        let now = Date()
        let day: TimeInterval = 86_400
        func foreign(_ name: String) -> Spot? { spots.first { $0.isCommunity && $0.name.contains(name) } }
        var list: [MyEditSuggestion] = []
        func add(_ spot: Spot?, daysAgo: Double, _ edit: (inout EditSnapshot) -> Void) {
            guard let spot else { return }
            let old = EditSnapshot(spot: spot)
            var new = old
            edit(&new)
            list.append(MyEditSuggestion(id: UUID(), spotID: spot.id, spotOwnerID: spot.addedByID, spotName: spot.name,
                                         changes: EditDiff.changes(from: old, to: new).json, createdAt: now.addingTimeInterval(-daysAgo * day)))
        }
        add(foreign("Stalin"), daysAgo: 2) { $0.name = "Stalin marble ledges"; $0.bustRaw = BustLevel.chill.rawValue }
        add(foreign("Vinohrady"), daysAgo: 8) { $0.bestTimeTags = [BestTimeTag.weekend.rawValue] }
        if let karlin = foreign("Karlín") {
            // Zastaraly: navrh pocita se starym nazvem, autor ho mezitim zmenil.
            let changes = EditChanges(name: EditChange(from: "Karlin bank old", to: "Karlín bank to wall"))
            list.append(MyEditSuggestion(id: UUID(), spotID: karlin.id, spotOwnerID: karlin.addedByID, spotName: karlin.name,
                                         changes: changes.json, createdAt: now.addingTimeInterval(-3 * day)))
        }
        mine = list

        // Navrhy od ostatnich k memu zverejnenemu spotu (krok 3) a jeden 8 dni stary k moderaci (krok 4).
        let me = Community.shared.myID.isEmpty ? "_demoMe" : Community.shared.myID
        if let published = spots.first(where: { !$0.isCommunity && $0.publishedAt != nil }) {
            let old = EditSnapshot(spot: published)
            var new = old
            new.name = old.name + " rail"
            new.longitude += 25 / 71_000
            let fresh = EditSuggestion(spotID: published.id, spotOwnerID: me, authorID: "_demoRider1", authorName: "Ema",
                                       changes: EditDiff.changes(from: old, to: new), comment: "Was there yesterday, the rail is a bit further.",
                                       createdAt: now.addingTimeInterval(-3 * 3600), geohash: published.geohash)
            var later = old
            later.note = "Rail got waxed, security only at night."
            let waiting = EditSuggestion(spotID: published.id, spotOwnerID: me, authorID: "_demoRider2", authorName: "Petr",
                                         changes: EditDiff.changes(from: old, to: later), createdAt: now.addingTimeInterval(-8 * day),
                                         geohash: published.geohash)
            demoForMySpots = EditItem.make([fresh, waiting], votes: [:], decision: { _ in nil }, allowed: [], now: now)
        }
        demoForModeration = demoModeration(spots: spots, now: now)
    }

    /// Navrhy k cizim spotum pro obrazovku moderace (krok 4, s `-openReview`):
    /// - Jakub, Letna handrail, 8 dni bez autora: nazev, posun o 30 m a vyhazovani (role rozhodne, LVL 21+ hlasuje),
    /// - Ondra, Stalin ledges, 10 dni: nejlepsi doba, schvaleno hlasy dvou jezdcu s LVL 21+ (role ma Zapsat),
    /// - Lucka, Smichov wallride, 3 dny: jeste ceka na autora (v moderaci neni).
    private func demoModeration(spots: [Spot], now: Date) -> [EditItem] {
        let day: TimeInterval = 86_400
        func foreign(_ name: String) -> Spot? { spots.first { $0.isCommunity && $0.name.contains(name) } }
        var suggestions: [EditSuggestion] = []
        var votes: [UUID: [ReviewVote]] = [:]
        if let letna = foreign("Letná") {
            let old = EditSnapshot(spot: letna)
            var new = old
            new.name = "Letná kinked handrail"
            new.latitude += 30 / 111_000
            new.bustRaw = BustLevel.instant.rawValue
            suggestions.append(EditSuggestion(spotID: letna.id, spotOwnerID: letna.addedByID, authorID: "_demoRider8", authorName: "Jakub",
                                              changes: EditDiff.changes(from: old, to: new), comment: "The rail starts by the second lamp, not at the top.",
                                              createdAt: now.addingTimeInterval(-8 * day - 2 * 3600), geohash: letna.geohash))
        }
        if let stalin = foreign("Stalin") {
            let old = EditSnapshot(spot: stalin)
            var new = old
            new.bestTimeTags = [BestTimeTag.morning.rawValue, BestTimeTag.weekend.rawValue]
            let s = EditSuggestion(spotID: stalin.id, spotOwnerID: stalin.addedByID, authorID: "_demoRider9", authorName: "Ondra",
                                   changes: EditDiff.changes(from: old, to: new), createdAt: now.addingTimeInterval(-10 * day), geohash: stalin.geohash)
            suggestions.append(s)
            let voted = EditDecision.handoff(s).addingTimeInterval(3600)
            votes[s.id] = [ReviewVote(voterID: "_demoEditVoterA", choice: .yes, date: voted),
                           ReviewVote(voterID: "_demoEditVoterB", choice: .yes, date: voted.addingTimeInterval(600))]
        }
        if let wall = foreign("Smíchov") {
            let old = EditSnapshot(spot: wall)
            var new = old
            new.note = "Brick wall, quick spot. Bring wax."
            suggestions.append(EditSuggestion(spotID: wall.id, spotOwnerID: wall.addedByID, authorID: "_demoRider10", authorName: "Lucka",
                                              changes: EditDiff.changes(from: old, to: new), createdAt: now.addingTimeInterval(-3 * day), geohash: wall.geohash))
        }
        let voters: Set<String> = ["_demoEditVoterA", "_demoEditVoterB"]
        for voter in voters { Community.shared.demoVoterPoints[voter] = RiderLevel.threshold(23) }
        return EditItem.make(suggestions, votes: votes, decision: { Community.shared.moderation[$0.uuidString] }, allowed: voters, now: now)
    }
    #endif
}
