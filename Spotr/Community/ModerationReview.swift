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

/// Sporne fotky podle filtru fotek. Filtr (session filtr-interier) bude mit treti vysledek "sporne":
/// fotka projde, ale moderator se na ni podiva. Do te doby neni nic sporne (v rezimu Jen sporne nic neceka).
enum ReviewPhotos {
    static func unsure(_ ids: [String]) async -> [String] {
        []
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

    var kind: String {
        if case .report(let kind, _) = source { return kind }
        return "spot"
    }

    var isNewSpot: Bool { source == .newSpot }
    var type: SpotType? { SpotType(rawValue: typeRaw) }
}

extension Community {
    // MARK: - Nastaveni (ModConfig)

    /// Nacte rezim moderace z verejne databaze (posledni zmeneny zaznam `ModConfig`).
    /// Bez zaznamu nebo bez internetu plati posledni znamy (vychozi Jen sporne).
    func refreshReviewConfig() async {
        guard database != nil else { return }
        do {
            let records = try await query(PublicRecord.config, NSPredicate(value: true), desiredKeys: ["reviewMode"], limit: 20)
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

    // MARK: - Moje cekajici spoty

    /// Rozhodnuti moderatoru o mych cekajicich spotech: schvaleno = stitek zmizi, odmitnuto = zverejneni se zrusi.
    func applyMyReviews() {
        guard let context else { return }
        let waiting = ((try? context.fetch(FetchDescriptor<Spot>())) ?? [])
            .filter { $0.isPublished && $0.reviewRaw == ReviewState.pending.rawValue }
        var changed = false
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
    }

    /// Muj spot ceka na moderatora (stitek na karte).
    func isWaitingForReview(_ spot: Spot) -> Bool {
        spot.isPublished && spot.reviewRaw == ReviewState.pending.rawValue
            && ReviewRule.outcome(decision: moderation[spot.id.uuidString], submittedAt: spot.publishedAt) == .waiting
    }

    /// Muj soukromy spot, ktery moderator neschvalil (a od te doby jsem ho znovu neposlal): duvod.
    func rejection(of spot: Spot) -> ModerationDecision? {
        guard !spot.isCommunity, !spot.isPublished, let decision = moderation[spot.id.uuidString], decision.action == .reject else { return nil }
        return decision
    }

    // MARK: - Moderator

    /// Nove spoty ke schvaleni jako upozorneni (jen moderator).
    func reviewAlerts() async throws -> [SpotrAlert] {
        guard database != nil, isModerator else { return [] }
        let records = try await query(PublicRecord.spot, NSPredicate(format: "review == %@", ReviewState.pending.rawValue),
                                      desiredKeys: ["name", "authorName", "review"], limit: 200)
        return records.compactMap { record in
            guard let id = PublicRecord.spotID(fromName: record.recordID.recordName) else { return nil }
            let created = record.creationDate ?? Date()
            guard ReviewRule.needsModerator(review: .pending, decision: moderation[id.uuidString], createdAt: created) else { return nil }
            return .spotToReview(spotID: id, actor: record.text("authorName", .nickname), title: record.text("name", .spotName), date: created)
        }
    }

    /// Nove spoty, ktere cekaji na moderatora (nejstarsi napred).
    func fetchReviewCards() async throws -> [ModCard] {
        #if DEBUG
        if let demoReviewCards {
            return demoReviewCards.filter { ReviewRule.needsModerator(review: .pending, decision: moderation[$0.id], createdAt: $0.date) }
        }
        #endif
        guard database != nil else { return [] }
        let records = try await query(PublicRecord.spot, NSPredicate(format: "review == %@", ReviewState.pending.rawValue),
                                      sort: [NSSortDescriptor(key: "publishedAt", ascending: true)], limit: 200)
        if moderation.isEmpty { await refreshModeration() }
        return records.compactMap { record -> ModCard? in
            guard let id = PublicRecord.spotID(fromName: record.recordID.recordName) else { return nil }
            let created = record.creationDate ?? Date()
            guard ReviewRule.needsModerator(review: .pending, decision: moderation[id.uuidString], createdAt: created) else { return nil }
            let fields = PublicSpotFields(record: record)
            fields.photoIDs.forEach(allowPhoto)
            return ModCard(id: id.uuidString, source: .newSpot, spotID: id.uuidString, targetUserID: Self.creatorID(record, me: myID),
                           name: fields.name, typeRaw: fields.typeRaw, note: fields.note, authorName: fields.authorName,
                           photoIDs: fields.photoIDs, date: created, verified: fields.verified == true)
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

    /// Vsechno, co ceka na moderatora: napred nove spoty, pak nahlaseni.
    func fetchModCards() async throws -> [ModCard] {
        let fresh = try await fetchReviewCards()
        let reported = (try? await fetchReportCards()) ?? []
        return fresh + reported
    }

    /// Rozhodnuti z obrazovky moderace. Novy spot: zaznam `Moderation` a stav u spotu, at ho ostatni hned vidi
    /// (nebo nevidi). Nahlaseni: Nechat / Odstranit jako drive.
    func decide(_ card: ModCard, _ verdict: ModVerdict) async -> Bool {
        let action = card.source.action(for: verdict)
        var reason: ReportReason?
        if case .reject(let why) = verdict { reason = why }
        #if DEBUG
        if demoReviewCards != nil {
            remember(ModerationDecision(action: action, date: Date(), reason: reason), for: card.id)
            return true
        }
        #endif
        guard await moderate(targetID: card.id, kind: card.kind, spotID: card.spotID, targetUserID: card.targetUserID, action: action, reason: reason) else { return false }
        if card.isNewSpot, let uuid = UUID(uuidString: card.spotID) {
            await setReview(action == .approve ? .approved : .rejected, spotID: uuid)
        }
        return true
    }

    /// Prepise stav schvalovani u verejneho spotu (moderator smi zapisovat do `PublicSpot`).
    /// Jen existujici zaznam, at nevznikne prazdny spot.
    private func setReview(_ state: ReviewState, spotID: UUID) async {
        guard let database else { return }
        let id = CKRecord.ID(recordName: PublicRecord.spotName(spotID))
        do {
            let record = try await database.record(for: id)
            record[PublicSpotFields.Key.review] = state.rawValue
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
