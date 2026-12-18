import Foundation
import CloudKit
import SwiftData

// Fronta ke schvaleni novych verejnych spotu a obrazovka moderace (od 2026-12-02).
// Cista pravidla jsou v `ReviewQueue.swift`, obrazovka v `ModerationDeck.swift`.
//
// Jak to funguje ve verejne databazi:
// - Autor zverejni spot. Kdyz jde ke schvaleni (`ReviewRule.needsReview`), `PublicSpot` ma `review = "pending"`
//   a ostatni ho nevidi (`ReviewRule.isWaiting`). Moderatori na to maji push (odber `review-for-moderators`).
// - Moderator rozhodne: zaznam `Moderation` s akci approve / reject (a duvodem) a u spotu prepise `review`.
// - Autorova appka rozhodnuti uvidi (`applyMyReviews`): schvaleno = stitek zmizi, odmitnuto = spot je zase
//   jen jeho (zverejneni se zrusi) a prijde upozorneni s duvodem.

/// Sporne fotky podle filtru fotek (`PhotoVerdict.unsure`): fotka projde, ale moderator se na ni podiva.
enum ReviewPhotos {
    static func unsure(_ ids: [String]) async -> [String] {
        await PhotoGate.unsure(ids)
    }
}

/// Jedna karta na obrazovce moderace: novy spot ke schvaleni nebo nahlaseny obsah.
struct ModCard: Identifiable {
    /// Co se rozhoduje (id spotu, fotky nebo zapisu).
    let id: String
    let source: ModCardSource
    var spotID: String
    /// Kdo obsah vytvoril (iCloud id, dostane upozorneni).
    var targetUserID: String
    var name: String
    var typeRaw = ""
    var note = ""
    var authorName = ""
    var photoIDs: [String] = []
    var date = Date()
    var verified = false
    /// Jen nahlaseni: duvody s pocty a texty u Jine.
    var reasons: [(ReportReason, Int)] = []
    var notes: [String] = []
    /// Jen novy spot: overene hlasy jezdcu s LVL 21+ (ano, ne) a kdy rozhodnou (48 h od poslani).
    var votesYes = 0
    var votesNo = 0
    var decidesAt: Date?
    /// Jen novy spot: rozhodnuti o jednotlivych fotkach (napred fotky, pak cely spot, od verze 1.1) a dosavadni hlasy o nich.
    var photoReview = PhotoReview()
    var photoVotes: [String: PhotoVoteRule.Count] = [:]
    /// Jen fotka ke kontrole: co si myslel filtr fotek (jezdec rekl, ze je to spot, od verze 1.2).
    var filterReason: PhotoBlockReason?
    /// Jen navrh upravy (od verze 1.2): navrh, dnesni hodnoty verejneho spotu (pole, ktera autor mezitim zmenil,
    /// se oznaci) a jestli ho uz schvalily hlasy jezdcu s LVL 21+ a role ho jen zapise do spotu (Zapsat).
    var edit: EditSuggestion?
    var editCurrent: EditSnapshot?
    var editWrite = false

    var kind: String {
        if case .report(let kind, _) = source { return kind }
        switch source {
        case .photoCheck: return "photo"
        case .editSuggestion: return PublicRecord.editTargetKind
        default: return "spot"
        }
    }

    var isNewSpot: Bool { source == .newSpot }
    var isPhotoCheck: Bool { source == .photoCheck }
    var isEdit: Bool { source == .editSuggestion }
    /// Nahlaseny obsah: Nechat / Odstranit (ostatni karty Schvalit / Zamitnout).
    var isReport: Bool { if case .report = source { true } else { false } }
    var type: SpotType? { SpotType(rawValue: typeRaw) }
}

extension Community {
    // MARK: - Nastaveni (ModConfig)

    /// Nacte rezim moderace z verejne databaze (posledni zmeneny zaznam `ModConfig`).
    /// Bez zaznamu nebo bez internetu plati posledni znamy (vychozi Jen sporne).
    func refreshReviewConfig() async {
        guard database != nil else { return }
        do {
            // Jen zaznamy s rezimem (zkusebni zaznam role `rolecheck.*` rezim nema a nepocita se).
            let records = try await query(PublicRecord.config, NSPredicate(value: true), desiredKeys: ["reviewMode"], limit: 20)
                .filter { ($0["reviewMode"] as? String)?.isEmpty == false }
            guard let latest = records.max(by: { ($0.modificationDate ?? .distantPast) < ($1.modificationDate ?? .distantPast) }) else { return }
            let mode = ReviewMode.parse(latest["reviewMode"] as? String)
            if mode != reviewMode { reviewMode = mode }
        } catch {
            print("Review config failed: \(error)")
        }
    }

    /// Moderator zmeni rezim pro vsechny (zaznam `config.review`). Vyzaduje roli Moderator.
    func setReviewMode(_ mode: ReviewMode) async -> Bool {
        #if DEBUG
        if demoReviewCards != nil { reviewMode = mode; return true }
        #endif
        guard let database else { return false }
        let id = CKRecord.ID(recordName: "config.review")
        let record = (try? await database.record(for: id)) ?? CKRecord(recordType: PublicRecord.config, recordID: id)
        record["reviewMode"] = mode.rawValue
        do {
            try await save(record)
            reviewMode = mode
            return true
        } catch {
            notice = String(localized: "Not allowed. Your iCloud account needs the Moderator role.")
            return false
        }
    }

    // MARK: - Role Moderator

    /// Pozna roli Moderator z CloudKit Console sama (Krystof 2026-12-06: "chci abych ja byl moderator
    /// ikdyz nemam lvl 21"). Appka role cist neumi, proto zkusi zapis, ktery smi jen role: zalozi vlastni
    /// zkusebni zaznam `ModConfig` (`rolecheck.<id>`, bez rezimu, pro rezim se nepocita) a hned ho smaze.
    /// Rezim fronty se tim nikdy nezmeni. Povede se = role,
    /// moderatorsky pohled se zapne sam. Odmitnuti opravneni = bez role, sam zapnuty pohled se zase vypne
    /// (zapnuty 7 tuknutimi zustava). Jindy (bez site) se nic nemeni. Nejvys jednou za 12 h.
    func detectModeratorRole(force: Bool = false) async {
        guard let database, !myID.isEmpty else { return }
        let defaults = UserDefaults.standard
        let checkedKey = "community.roleCheckedAt", autoKey = "community.moderatorAuto"
        if !force, let last = defaults.object(forKey: checkedKey) as? Date, Date().timeIntervalSince(last) < 12 * 3600 { return }
        let record = CKRecord(recordType: PublicRecord.config, recordID: CKRecord.ID(recordName: "rolecheck.\(myID)"))
        do {
            let (results, _) = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
            if case .failure(let error) = results[record.recordID] { throw error }
            _ = try? await database.modifyRecords(saving: [], deleting: [record.recordID])
            defaults.set(Date(), forKey: checkedKey)
            if !isModerator {
                isModerator = true
                defaults.set(true, forKey: autoKey)
                AlertCenter.shared.updateSubscriptions()
                // Poprve moderator: oslava s podanim rukou (jednou na ucet a telefon).
                BadgeTracker.shared.refresh()
            }
        } catch let error as CKError where error.code == .permissionFailure || error.code == .notAuthenticated {
            defaults.set(Date(), forKey: checkedKey)
            if isModerator, defaults.bool(forKey: autoKey) {
                isModerator = false
                defaults.set(false, forKey: autoKey)
                AlertCenter.shared.updateSubscriptions()
            }
        } catch {
            // Bez site nebo jina chyba: zkusi se pri dalsim spusteni.
            print("Role check failed: \(error)")
        }
    }

    // MARK: - Moje cekajici spoty

    /// Rozhodnuti moderatoru o mych cekajicich spotech: schvaleno = stitek zmizi, odmitnuto = zverejneni se zrusi.
    /// Zamitnute fotky zustanou jen u me (`rememberRejectedPhotos`).
    func applyMyReviews() {
        guard let context else { return }
        let mine = ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).filter { !$0.isCommunity }
        var changed = false
        for spot in mine {
            let rejected = spot.photoIDs.filter { moderation[$0]?.action == .reject }
            if rememberRejectedPhotos(rejected, of: spot) { changed = true }
        }
        let waiting = mine.filter { $0.isPublished && $0.reviewRaw == ReviewState.pending.rawValue }
        for spot in waiting {
            switch ReviewRule.outcome(decision: moderation[spot.id.uuidString], submittedAt: spot.publishedAt) {
            case .waiting:
                continue
            case .approved:
                spot.reviewRaw = ""
                changed = true
            case .rejected:
                unpublish(spot)
            }
        }
        if changed { try? context.save() }
        // Moderator rozhodl o prebite fotce u schvaleneho spotu: pridat ke spotu, nebo uklidit (od verze 1.2).
        if hasDecidedPhotoChecks { schedulePublishSync() }
    }

    /// Fotka neprosla moderaci (role Moderator nebo hlasy): do komunity uz nikdy nepujde, autorovi zustava.
    func isPhotoRejected(_ id: String) -> Bool {
        rejectedPhotos.contains(id) || moderation[id]?.action == .reject
    }

    /// Fotky mojeho zverejneneho spotu, ktere neprosly moderaci (karta je ukaze se stitkem, ostatni je nevidi).
    func rejectedPhotos(of spot: Spot) -> [String] {
        spot.isCommunity ? [] : spot.photoIDs.filter(isPhotoRejected)
    }

    /// Zapamatuje si zamitnute fotky mojeho spotu. V telefonu i u spotu jako "jen pro me" (`privatePhotoIDs`),
    /// takze plati i po aktualizaci, na jinem mem zarizeni a po znovu zverejneni. Z verejne databaze je smaze
    /// dalsi kolo `syncPublished`. Vraci, jestli se spot zmenil.
    @discardableResult
    func rememberRejectedPhotos(_ ids: [String], of spot: Spot) -> Bool {
        let new = ids.filter { !rejectedPhotos.contains($0) }
        if !new.isEmpty { storeRejectedPhotos(rejectedPhotos.union(new)) }
        let missing = ids.filter { !spot.privatePhotoIDs.contains($0) }
        if !missing.isEmpty { spot.privatePhotoIDs.append(contentsOf: missing) }
        return !new.isEmpty || !missing.isEmpty
    }

    /// Muj spot ceka na moderatora (stitek na karte).
    func isWaitingForReview(_ spot: Spot) -> Bool {
        spot.isPublished && spot.reviewRaw == ReviewState.pending.rawValue
            && ReviewRule.outcome(decision: moderation[spot.id.uuidString], submittedAt: spot.publishedAt) == .waiting
    }

    /// Muj soukromy spot, ktery moderator nebo hlasy neschvalili (a od te doby jsem ho znovu neposlal): duvod.
    func rejection(of spot: Spot) -> ModerationDecision? {
        guard !spot.isCommunity, !spot.isPublished else { return nil }
        if let decision = moderation[spot.id.uuidString], decision.action == .reject { return decision }
        return voteRejections[spot.id.uuidString]
    }

    // MARK: - Moderator

    /// Cekajici nove spoty ve verejne databazi (nejstarsi napred), bez tech, ktere rozhodla role Moderator.
    private func pendingSpotRecords(desiredKeys: [String]? = nil) async throws -> [CKRecord] {
        let records = try await query(PublicRecord.spot, NSPredicate(format: "review == %@", ReviewState.pending.rawValue),
                                      desiredKeys: desiredKeys, sort: [NSSortDescriptor(key: "publishedAt", ascending: true)], limit: 200)
        if moderationFetched == nil { await refreshModeration() }
        return records.filter { record in
            guard let id = PublicRecord.spotID(fromName: record.recordID.recordName) else { return false }
            return ReviewRule.needsModerator(review: .pending, decision: moderation[id.uuidString], createdAt: record.creationDate ?? Date())
        }
    }

    /// Nove spoty ke schvaleni jako upozorneni (role Moderator a jezdci s LVL 21+). Kdyz po 48 h nikdo
    /// nehlasoval, spot vyjede znovu nahoru jako nove upozorneni (kazdych 48 h, dokud nikdo nerozhodne).
    /// Remiza po 48 h znovu vyjede jen roli Moderator (rozhoduje ona).
    func reviewAlerts(now: Date = Date()) async throws -> [SpotrAlert] {
        guard database != nil, canModerate else { return [] }
        let me = myID
        let records = try await pendingSpotRecords(desiredKeys: ["name", "authorName", "review", "publishedAt", "photoIDs"])
        let subjects = records.compactMap { record -> ReviewSubject? in
            guard let id = PublicRecord.spotID(fromName: record.recordID.recordName) else { return nil }
            return ReviewSubject(spotID: id.uuidString, authorID: Self.creatorID(record, me: me), submittedAt: record.creationDate ?? now,
                                 photoIDs: record["photoIDs"] as? [String] ?? [])
        }
        let tallies = await tallies(subjects, now: now)
        var alerts: [SpotrAlert] = []
        var reminders: [ReviewReminder] = []
        for (record, subject) in zip(records, subjects) {
            guard subject.authorID != me, let uuid = UUID(uuidString: subject.spotID), let tally = tallies[subject.spotID] else { continue }
            let iVoted = tally.votes.contains { $0.voterID == me }
            guard isModerator || ReviewRule.needsVote(from: me, authorID: subject.authorID, votes: tally.votes, result: tally.result) || iVoted else { continue }
            let title = record.text("name", .spotName)
            let actor = record.text("authorName", .nickname)
            alerts.append(.spotToReview(spotID: uuid, actor: actor, title: title, date: subject.submittedAt))
            let reminds: Bool
            switch tally.result {
            case .nobody(let round):
                reminds = true
                alerts.append(.spotToReview(spotID: uuid, actor: actor, title: title, date: subject.submittedAt, round: round))
            case .tie(let yes, let no):
                reminds = isModerator
                if isModerator {
                    let round = VoteRule.round(submittedAt: subject.submittedAt, now: now)
                    alerts.append(.spotToReview(spotID: uuid, actor: actor, title: title, date: subject.submittedAt, round: round, tie: (yes, no)))
                }
            case .open:
                reminds = tally.votes.isEmpty
            case .approved, .rejected:
                reminds = false
            }
            if reminds, !iVoted {
                let next = VoteRule.round(submittedAt: subject.submittedAt, now: now) + 1
                reminders.append(ReviewReminder(spotID: subject.spotID, title: title, date: VoteRule.reminderDate(submittedAt: subject.submittedAt, round: next)))
            }
        }
        AlertCenter.shared.scheduleReviewReminders(reminders)
        // Navrhy uprav po 7 dnech bez autora (od verze 1.2). Chyba se nehlasi (typ jeste nemusi byt v Production).
        alerts += await editReviewAlerts(now: now)
        return alerts
    }

    /// Nove spoty, ktere cekaji na rozhodnuti (nejstarsi napred). Role Moderator vidi vsechny nerozhodnute,
    /// jezdec s LVL 21+ jen ty, o kterych jeste nehlasoval (a ne svoje).
    func fetchReviewCards(now: Date = Date()) async throws -> [ModCard] {
        let me = myID.isEmpty ? "_demoMe" : myID
        var cards: [ModCard] = []
        var subjects: [ReviewSubject] = []
        #if DEBUG
        if let demoReviewCards {
            cards = demoReviewCards.filter { ReviewRule.needsModerator(review: .pending, decision: moderation[$0.id], createdAt: $0.date) }
            subjects = cards.map { ReviewSubject(spotID: $0.spotID, authorID: $0.targetUserID, submittedAt: $0.date, photoIDs: $0.photoIDs) }
        }
        #endif
        if subjects.isEmpty, database != nil {
            for record in try await pendingSpotRecords() {
                guard let id = PublicRecord.spotID(fromName: record.recordID.recordName) else { continue }
                let created = record.creationDate ?? now
                var fields = PublicSpotFields(record: record)
                // Uz zamitnute fotky (spot poslany znovu ze starsi verze appky) se znovu nerozhoduji.
                fields.photoIDs.removeAll { moderation[$0]?.action.hides == true }
                let author = Self.creatorID(record, me: myID)
                cards.append(ModCard(id: id.uuidString, source: .newSpot, spotID: id.uuidString, targetUserID: author,
                                     name: fields.name, typeRaw: fields.typeRaw, note: fields.note, authorName: fields.authorName,
                                     photoIDs: fields.photoIDs, date: created, verified: fields.verified == true))
                subjects.append(ReviewSubject(spotID: id.uuidString, authorID: author, submittedAt: created, photoIDs: fields.photoIDs))
            }
        }
        let tallies = await tallies(subjects, now: now)
        return zip(cards, subjects).compactMap { card, subject in
            var counted = card
            counted.photoReview = PhotoReview(card.photoIDs)
            counted.photoIDs = counted.photoReview.photoIDs // bez dvojic, at sedi cisla fotek
            guard let tally = tallies[subject.spotID] else { return counted }
            if isModerator {
                // Role Moderator: vsechno, co hlasy jeste nerozhodly.
                if case .approved = tally.result { return nil }
                if case .rejected = tally.result { return nil }
            } else if !ReviewRule.needsVote(from: me, authorID: subject.authorID, votes: tally.votes, result: tally.result) {
                return nil
            }
            card.photoIDs.forEach(allowPhoto)
            if counted.photoReview.isPerPhoto, !tally.votes.isEmpty {
                for id in card.photoIDs { counted.photoVotes[id] = PhotoVoteRule.count(id, votes: tally.votes, photoVotes: tally.photoVotes) }
            }
            counted.votesYes = tally.yes
            counted.votesNo = tally.no
            counted.decidesAt = VoteRule.reminderDate(submittedAt: subject.submittedAt, round: 1)
            return counted
        }
    }

    /// Nahlaseny obsah, ktery ceka na rozhodnuti (3+ nahlaseni), jako karty.
    func fetchReportCards() async throws -> [ModCard] {
        let groups = try await fetchReports().filter(\.needsDecision)
        var cards: [ModCard] = []
        for group in groups {
            let summary = await fetchSpotSummary(group.spotID) ?? demoSummary(group.spotID)
            summary?.photoIDs.forEach(allowPhoto)
            var card = ModCard(id: group.targetID, source: .report(kind: group.kind, reportCount: group.openReports.count),
                               spotID: group.spotID, targetUserID: group.targetUserID,
                               name: summary?.name ?? localName(group.spotID) ?? String(localized: "Spot"),
                               typeRaw: summary?.typeRaw ?? "", note: summary?.note ?? "", authorName: summary?.authorName ?? "",
                               photoIDs: summary?.photoIDs ?? [], date: group.lastDate, verified: summary?.verified == true,
                               reasons: group.reasonCounts, notes: group.notes)
            switch group.kind {
            case "photo":
                allowPhoto(group.targetID)
                card.photoIDs = [group.targetID]
            case "knowledge":
                let title = await fetchKnowledgeTitle(group.targetID) ?? localName(group.targetID) ?? ""
                card.note = card.name
                card.name = title
            default:
                break
            }
            cards.append(card)
        }
        return cards
    }

    /// Vsechno, co ceka na moderatora: napred nove spoty, pak prebite fotky ke kontrole (od verze 1.2),
    /// navrhy uprav po 7 dnech bez autora (od verze 1.2, `fetchEditCards`), pak nahlaseni
    /// (fotky ke kontrole a nahlaseni jen role Moderator, navrhy uprav i jezdci s LVL 21+).
    func fetchModCards() async throws -> [ModCard] {
        let fresh = try await fetchReviewCards()
        let edits = await fetchEditCards()
        guard isModerator else { return fresh + edits }
        let checks = (try? await fetchPhotoCheckCards()) ?? []
        let reported = (try? await fetchReportCards()) ?? []
        return fresh + checks + edits + reported
    }

    /// Rozhodnuti z obrazovky moderace. Novy spot: zaznam `Moderation` a stav u spotu, at ho ostatni hned vidi
    /// (nebo nevidi). Nahlaseni: Nechat / Odstranit jako drive.
    ///
    /// Zamitnuta fotka = vlastni zaznam `Moderation` (`targetKind` "photo", akce reject). Skryte fotky podle nej
    /// umi i verze 1.0 a zadne nove pole neni potreba. Zapisou se pred rozhodnutim o spotu: kdyz se nektera
    /// neulozi, spot se neschvali a karta prijde znovu, takze zamitnuta fotka nemuze nikam uniknout.
    func decide(_ card: ModCard, _ verdict: ModVerdict) async -> Bool {
        // Navrh upravy (od verze 1.2): hlas, nebo rozhodnuti role a zapis do `PublicSpot` (`EditModeration.swift`).
        if card.isEdit { return await decideEdit(card, verdict) }
        // Jezdec s LVL 21+ bez role: rozhodnuti je hlas, rozhodnou hlasy po 48 h.
        if !isModerator, card.isNewSpot { return await vote(card, verdict) }
        let action = card.source.action(for: verdict)
        var reason: ReportReason?
        if case .reject(let why) = verdict { reason = why }
        #if DEBUG
        if demoReviewCards != nil {
            for photo in card.photoReview.rejected { remember(ModerationDecision(action: .reject, date: Date()), for: photo) }
            remember(ModerationDecision(action: action, date: Date(), reason: reason), for: card.id)
            return true
        }
        #endif
        if card.isNewSpot {
            for photo in card.photoReview.rejected {
                guard await moderate(targetID: photo, kind: "photo", spotID: card.spotID, targetUserID: card.targetUserID, action: .reject) else { return false }
            }
        }
        guard await moderate(targetID: card.id, kind: card.kind, spotID: card.spotID, targetUserID: card.targetUserID, action: action, reason: reason) else { return false }
        if card.isNewSpot, let uuid = UUID(uuidString: card.spotID) {
            await setReview(action == .approve ? .approved : .rejected, spotID: uuid)
        }
        return true
    }

    /// Prepise stav schvalovani u verejneho spotu (moderator smi zapisovat do `PublicSpot`).
    /// Zamitnute fotky z neho zaroven vyradi, at je nevidi ani starsi verze appky (nahledy, titulni fotka).
    /// Jen existujici zaznam, at nevznikne prazdny spot.
    private func setReview(_ state: ReviewState, spotID: UUID) async {
        guard let database else { return }
        let id = CKRecord.ID(recordName: PublicRecord.spotName(spotID))
        do {
            let record = try await database.record(for: id)
            record[PublicSpotFields.Key.review] = state.rawValue
            let photos = record[PublicSpotFields.Key.photoIDs] as? [String] ?? []
            let lists = RejectedPhotoRule.publicLists(photoIDs: photos, rejectedIDs: record[PublicSpotFields.Key.rejectedPhotoIDs] as? [String] ?? [],
                                                      rejected: { moderation[$0]?.action.hides == true })
            if lists.photoIDs != photos {
                record[PublicSpotFields.Key.photoIDs] = lists.photoIDs
                record[PublicSpotFields.Key.rejectedPhotoIDs] = lists.rejectedIDs
            }
            try await save(record)
        } catch {
            // Rozhodnuti v `Moderation` plati i tak (ostatni ho ctou pri stahovani dlazdic).
            print("Review state not saved: \(error)")
        }
    }

    private func demoSummary(_ spotID: String) -> PublicSpotFields? {
        #if DEBUG
        guard demoReviewCards != nil, let context, let uuid = UUID(uuidString: spotID), let spot = spot(uuid, in: context) else { return nil }
        var fields = PublicSpotFields.make(from: spot, authorID: spot.addedByID, authorName: spot.addedByName)
        fields.photoIDs = spot.photoIDs
        return fields
        #else
        return nil
        #endif
    }
}
