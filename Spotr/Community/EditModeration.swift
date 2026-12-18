import CloudKit
import CoreLocation
import Foundation

// Navrhnout upravu: moderace a body (krok 4 ze 4, od 2026-12-18). Navrh, na ktery autor spotu 7 dni nereagoval,
// prijde do Moderace jako karta "Navrh upravy":
// - role Moderator rozhodne hned: zaznam `Moderation` (`targetKind` "edit") a pri schvaleni prepise `PublicSpot`
//   jen u poli, kde je porad hodnota "from" (`EditApplyRule`, ulozeni s `.ifServerRecordUnchanged`, pri kolizi znovu),
// - jezdec s LVL 21+ hlasuje (`editvote.<navrh>.<hlasujici>`, `VoteRule`: 48 h od predani moderaci, prevaha,
//   remiza ceka na roli),
// - navrh schvaleny hlasy role jen zapise do spotu (tlacitko Zapsat), dokud ho nezapekla appka autora.
// Body: prijaty navrh = 2 body, strop 100 (`PublicPoints`), pocita `riderRecords` pres `EditPoints`.
//
// Cista logika (testy `EditModerationTests`) je nahore, napojeni na verejnou databazi dole.

// MARK: - Karty v moderaci

enum EditModRule {
    /// Co s navrhem na obrazovce moderace.
    enum Role: Equatable {
        /// Role Moderator rozhodne (navrh je v moderaci, i behem hlasovani a pri remize).
        case decide
        /// Jezdec s LVL 21+ hlasuje.
        case vote
        /// Schvaleno hlasy jezdcu, role ho zapise do `PublicSpot` (appka autora ho jeste nezapekla).
        case write
    }

    /// Karta pro jeden navrh. Nil = na obrazovku moderace nepatri.
    static func role(for item: EditItem, me: String, isModerator: Bool) -> Role? {
        if isModerator {
            switch item.outcome {
            case .inModeration: return .decide
            case .accepted(by: .riders): return .write
            default: return nil
            }
        }
        return EditDecision.needsVote(from: me, suggestion: item.suggestion, votes: item.votes, outcome: item.outcome) ? .vote : nil
    }

    struct Card: Equatable {
        var item: EditItem
        var role: Role
        /// Dnesni hodnoty verejneho spotu.
        var current: EditSnapshot
    }

    /// Navrhy na obrazovku moderace (nejstarsi napred). Otevrene a viditelne (limity proti spamu, bez zablokovanych,
    /// `EditItem.visible`), pro roli i schvalene hlasy (Zapsat). Bez:
    /// - navrhu k vlastnimu spotu (tvurce verejneho spotu `creators` = navrhovatel, `spotOwnerID` v navrhu neplati),
    /// - mych navrhu a navrhu k mym spotum (o tech rozhoduji jako autor),
    /// - spotu, ktery uz ve verejne databazi neni (`current` nil),
    /// - zastaralych (z navrhu uz nic neplati: autor mezitim pole zmenil, nebo uz navrh zapekl).
    static func cards(_ items: [EditItem], me: String, isModerator: Bool, blocked: Set<String>,
                      creators: [UUID: String], current: (UUID) -> EditSnapshot?) -> [Card] {
        let open = EditItem.visible(items, blocked: blocked)
        let written = isModerator
            ? items.filter { $0.outcome == .accepted(by: .riders) && !$0.suggestion.isOwnSpot && !blocked.contains($0.suggestion.authorID) }
            : []
        return (open + written).compactMap { item -> Card? in
            let s = item.suggestion
            let creator = creators[s.spotID] ?? s.spotOwnerID
            guard creator != s.authorID, s.authorID != me, creator != me,
                  let snapshot = current(s.spotID), !EditApplyRule.isStale(s.changes, current: snapshot),
                  let role = role(for: item, me: me, isModerator: isModerator) else { return nil }
            return Card(item: item, role: role, current: snapshot)
        }
        .sorted { (EditDecision.handoff($0.item.suggestion), $0.item.id.uuidString) < (EditDecision.handoff($1.item.suggestion), $1.item.id.uuidString) }
    }
}

// MARK: - Role Moderator prepise PublicSpot

enum EditPublicWrite {
    /// Zapise pouzita pole navrhu do zaznamu `PublicSpot` (jen jejich klice, ostatni pole zaznamu zustanou).
    /// Po zmene hlavniho typu i dalsi typy (`EditApplyRule` vyhodi typy z jine skupiny), po posunu dlazdice
    /// a pripadne "Overeno na miste" (po posunu nad 100 m zmizi).
    static func write(_ result: EditApplyRule.Result, previous: EditSnapshot, to record: CKRecord) {
        typealias Key = PublicSpotFields.Key
        let v = result.values
        for field in result.applied {
            switch field {
            case .name: record[Key.name] = v.name
            case .type:
                record[Key.type] = v.typeRaw
                record[Key.extraTypes] = v.extraTypesRaw
            case .extraTypes: record[Key.extraTypes] = v.extraTypesRaw
            case .note: record[Key.note] = v.note
            case .bestTimeTags:
                record[Key.bestTimeTags] = v.bestTimeTags.isEmpty ? nil : v.bestTimeTags
                record[Key.bestTime] = v.bestTime
            case .bust: record[Key.bust] = v.bustRaw
            case .parkInfo: record[Key.parkInfo] = v.parkInfoRaw.isEmpty ? nil : v.parkInfoRaw
            case .location:
                record[Key.location] = CLLocation(latitude: v.latitude, longitude: v.longitude)
                record[Key.geohash] = Geohash.encode(latitude: v.latitude, longitude: v.longitude)
                if previous.verified, !v.verified { record[Key.verified] = Int64(0) }
            }
        }
    }
}

// MARK: - Body za prijate navrhy

enum EditPoints {
    /// Kolik navrhu jezdce bylo prijato (2 body za kazdy, strop v `PublicPoints`). Prijaty = rozhodnuti role
    /// Moderator approve, platny hlas ano od tvurce verejneho spotu, nebo vyhrane hlasovani jezdcu s LVL 21+.
    /// Bez bodu: zastarale a nerozhodnute (zustanou otevrene), odmitnute, k vlastnimu spotu.
    /// - Parameters:
    ///   - suggestions: navrhy, ktere jezdec opravdu vytvoril.
    ///   - spotCreators: tvurce verejneho spotu (`PublicSpot`) podle id spotu. `spotOwnerID` v navrhu pise navrhovatel,
    ///     proto se nahradi skutecnym tvurcem. Chybi (spot smazany) = hlas autora nejde overit, plati moderace.
    ///   - votes: hlasy `editvote.` podle id navrhu (hlasujici = tvurce zaznamu).
    ///   - allowed: hlasujici s overenym LVL 21+.
    static func accepted(_ suggestions: [EditSuggestion], riderID: String, spotCreators: [UUID: String], votes: [UUID: [ReviewVote]],
                         decision: (UUID) -> ModerationDecision?, allowed: Set<String>, now: Date = Date()) -> Int {
        var seen = Set<UUID>()
        return suggestions.filter { s in
            guard s.authorID == riderID, seen.insert(s.id).inserted else { return false }
            var checked = s
            checked.spotOwnerID = spotCreators[s.spotID] ?? ""
            guard checked.spotOwnerID != riderID else { return false }
            return EditDecision.outcome(checked, decision: decision(s.id), votes: votes[s.id] ?? [], allowed: allowed, now: now).isAccepted
        }.count
    }
}

// MARK: - Kontrola mych verejnych spotu a nezapecene navrhy

/// `Community.checkPublishedSpots` porovnava polohu `PublicSpot` s mym spotem a pri neshode ho nahraje znovu.
/// Kdyz role Moderator prepsala polohu podle schvaleneho navrhu a moje appka ho jeste nezapekla (stazeni navrhu
/// k mym spotum selhalo), vratila by tim zmenu zpatky. Polohu proto porovna, jen kdyz navrhy znam.
enum EditBakeGuard {
    /// Jak dopadlo posledni stazeni navrhu k mym spotum (`EditSuggestionCenter.refreshForMySpots`).
    enum OwnerFetch: Equatable {
        /// Jeste nebezelo.
        case unknown
        /// Stazene, schvalene navrhy zapecene.
        case ok
        /// Typ `EditSuggestion` jeste neni v produkcnim schematu: zadne navrhy neexistuji.
        case notReady
        /// Sit nebo jina chyba: nevim.
        case failed
    }

    static func checksLocation(_ fetch: OwnerFetch) -> Bool {
        fetch == .ok || fetch == .notReady
    }

    static func fetchState(for error: Error) -> OwnerFetch {
        EditSendFailure.classify(error) == .notReady ? .notReady : .failed
    }
}

// MARK: - Verejna databaze

extension Community {
    /// Navrhy uprav na obrazovku moderace (role Moderator: rozhodnout a Zapsat, jezdec s LVL 21+: hlasovat).
    /// Pred nasazenim typu `EditSuggestion` do Production zadne (chyba se nehlasi, zbytek moderace funguje).
    func fetchEditCards(now: Date = Date()) async -> [ModCard] {
        guard canModerate else { return [] }
        let center = EditSuggestionCenter.shared
        let items: [EditItem]
        do {
            items = try await center.fetchForModeration(now: now)
        } catch {
            print("Edit suggestions for moderation failed: \(error)")
            return []
        }
        guard !items.isEmpty else { return [] }
        let me = myID.isEmpty ? "_demoMe" : myID
        var spots: [UUID: PublicSpotFields] = [:]
        var creators: [UUID: String] = [:]
        #if DEBUG
        if center.demoForModeration != nil, let context {
            // Simulator: verejny spot = cizi spot v mezipameti.
            for id in Set(items.map(\.suggestion.spotID)) {
                guard let spot = context.liveSpot(id), spot.isCommunity else { continue }
                var fields = PublicSpotFields.make(from: spot, authorID: spot.addedByID, authorName: spot.addedByName)
                fields.photoIDs = spot.photoIDs
                spots[id] = fields
                creators[id] = spot.addedByID
            }
        }
        #endif
        if spots.isEmpty, let database {
            let ids = Array(Set(items.map(\.suggestion.spotID)))
            for start in stride(from: 0, to: ids.count, by: 100) {
                let chunk = ids[start..<min(start + 100, ids.count)].map { CKRecord.ID(recordName: PublicRecord.spotName($0)) }
                guard let results = try? await database.records(for: chunk) else { continue }
                for (recordID, result) in results {
                    guard let record = try? result.get(), let id = PublicRecord.spotID(fromName: recordID.recordName) else { continue }
                    // Spot odstraneny moderatorem: navrh uz nema smysl.
                    if moderation[id.uuidString]?.action.removes == true { continue }
                    spots[id] = PublicSpotFields(record: record)
                    creators[id] = Self.creatorID(record, me: myID)
                }
            }
        }
        let cards = EditModRule.cards(items, me: me, isModerator: isModerator, blocked: Set(blockedUsers.keys), creators: creators) {
            spots[$0].map(EditSnapshot.init(fields:))
        }
        return cards.compactMap { card in
            let s = card.item.suggestion
            guard let fields = spots[s.spotID] else { return nil }
            let photos = fields.photoIDs.filter { moderation[$0]?.action.hides != true }
            photos.forEach(allowPhoto)
            var mod = ModCard(id: s.id.uuidString, source: .editSuggestion, spotID: s.spotID.uuidString, targetUserID: s.authorID,
                              name: fields.name, typeRaw: fields.typeRaw, note: "", authorName: s.authorName,
                              photoIDs: photos, date: s.createdAt, verified: fields.verified == true)
            mod.edit = s
            mod.editCurrent = card.current
            mod.editWrite = card.role == .write
            // Overene hlasy jezdcu s LVL 21+ a kdy rozhodnou (48 h od predani moderaci).
            if case .inModeration(let result?) = card.item.outcome {
                switch result {
                case .open(let yes, let no), .tie(let yes, let no): (mod.votesYes, mod.votesNo) = (yes, no)
                default: break
                }
                mod.decidesAt = EditDecision.handoff(s).addingTimeInterval(VoteRule.window)
            }
            return mod
        }
    }

    /// Navrhy uprav, ktere cekaji na me v moderaci, jako upozorneni (jen moderatori, bez pushe: presny cas
    /// predani moderaci nejde odebirat). Jedno upozorneni na navrh, s casem predani.
    func editReviewAlerts(now: Date = Date()) async -> [SpotrAlert] {
        guard canModerate else { return [] }
        return await fetchEditCards(now: now).compactMap { card in
            guard let edit = card.edit else { return nil }
            return .editToReview(editID: edit.id, spotID: edit.spotID, actor: edit.authorName, title: card.name, date: EditDecision.handoff(edit))
        }
    }

    /// Rozhodnuti o navrhu na obrazovce moderace. Jezdec s LVL 21+: hlas. Role Moderator: zaznam `Moderation`
    /// a pri schvaleni prepis `PublicSpot` (kdyz se nepovede, navrh zapece appka autora). Schvaleny hlasy: jen zapis.
    func decideEdit(_ card: ModCard, _ verdict: ModVerdict) async -> Bool {
        guard let edit = card.edit else { return false }
        if !isModerator { return await EditSuggestionCenter.shared.vote(on: edit, verdict) }
        var reason: ReportReason?
        if case .reject(let why) = verdict { reason = why }
        let action = card.source.action(for: verdict)
        #if DEBUG
        if EditSuggestionCenter.shared.demoForModeration != nil {
            if !(card.editWrite && action == .approve) { remember(ModerationDecision(action: action, date: Date(), reason: reason), for: card.id) }
            return true
        }
        #endif
        if card.editWrite, action == .approve {
            return await writeEdit(edit) != .failed
        }
        guard await moderate(targetID: card.id, kind: PublicRecord.editTargetKind, spotID: card.spotID, targetUserID: card.targetUserID,
                             action: action, reason: reason) else { return false }
        if action == .approve { _ = await writeEdit(edit) }
        return true
    }

    enum EditWriteResult: Equatable {
        case written
        /// Z navrhu uz nic neplati (autor spot zmenil, nebo navrh zapekl).
        case stale
        case failed
    }

    /// Role Moderator zapise schvaleny navrh do `PublicSpot`: stahne zaznam, pouzije jen pole, kde je porad hodnota
    /// "from", a ulozi s `.ifServerRecordUnchanged`. Kdyz zaznam mezitim nekdo zmenil, zkusi to znovu (nejvys 3x).
    /// Zmena je pak hned videt vsem, i na webu. Appka autora ji pozdeji zapece do jeho spotu (`refreshForMySpots`).
    func writeEdit(_ edit: EditSuggestion) async -> EditWriteResult {
        guard let database else { return .failed }
        let id = CKRecord.ID(recordName: PublicRecord.spotName(edit.spotID))
        for _ in 0..<3 {
            do {
                let record = try await database.record(for: id)
                let current = EditSnapshot(fields: PublicSpotFields(record: record))
                let result = EditApplyRule.apply(edit.changes, to: current)
                guard !result.isStale else { return .stale }
                EditPublicWrite.write(result, previous: current, to: record)
                let (saved, _) = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .ifServerRecordUnchanged)
                if case .failure(let error) = saved[id] { throw error }
                updateCachedSpot(edit.spotID, to: result.values)
                return .written
            } catch let error as CKError where error.code == .serverRecordChanged {
                continue
            } catch {
                print("Edit write failed: \(error)")
                return .failed
            }
        }
        return .failed
    }

    /// Cizi spot v mezipameti hned s novymi hodnotami (moderator nemusi cekat na nove stazeni dlazdic).
    private func updateCachedSpot(_ id: UUID, to values: EditSnapshot) {
        guard let context, let spot = context.liveSpot(id), spot.isCommunity else { return }
        values.write(to: spot)
        spot.geohash = Geohash.encode(latitude: values.latitude, longitude: values.longitude)
        try? context.save()
    }

    // MARK: Body

    /// Prijate navrhy jezdce pro body (`PublicRiderRecords.acceptedEdits`). Pred nasazenim typu `EditSuggestion`
    /// do Production 0. `ridersDecide` = pocitat i hlasovani jezdcu s LVL 21+ (overeni jejich levelu uz bez hlasovani
    /// o navrzich, at se overovani nezacykli: A overuje B a B zase A).
    func acceptedEdits(of userID: String, ridersDecide: Bool) async -> Int {
        guard let database else { return 0 }
        let me = myID
        let records: [CKRecord]
        do {
            records = try await query(PublicRecord.edit, NSPredicate(format: "authorID == %@", userID))
        } catch {
            return 0
        }
        let suggestions = records.compactMap { record -> EditSuggestion? in
            guard Self.creatorID(record, me: me) == userID else { return nil }
            return EditSuggestion(record: record, creatorID: userID)
        }
        guard !suggestions.isEmpty else { return 0 }
        // Tvurce verejnych spotu (hlas autora plati jen od nej, navrh k vlastnimu spotu se nepocita).
        var creators: [UUID: String] = [:]
        let spotIDs = Array(Set(suggestions.map(\.spotID)))
        for start in stride(from: 0, to: spotIDs.count, by: 100) {
            let chunk = spotIDs[start..<min(start + 100, spotIDs.count)].map { CKRecord.ID(recordName: PublicRecord.spotName($0)) }
            guard let results = try? await database.records(for: chunk, desiredKeys: ["type"]) else { continue }
            for (recordID, result) in results {
                if let record = try? result.get(), let id = PublicRecord.spotID(fromName: recordID.recordName) {
                    creators[id] = Self.creatorID(record, me: me)
                }
            }
        }
        let votes = await EditSuggestionCenter.shared.fetchVotes(spotIDs: spotIDs)
        var allowed = Set<String>()
        if ridersDecide {
            let voters = Set(votes.values.flatMap { $0.map(\.voterID) }).subtracting(creators.values).subtracting([userID])
            allowed = await verifiedVoters(voters, full: false)
        }
        let moderation = moderation
        return EditPoints.accepted(suggestions, riderID: userID, spotCreators: creators, votes: votes,
                                   decision: { moderation[$0.uuidString] }, allowed: allowed)
    }
}
