import Foundation
import SwiftData
import CloudKit

// Street knowledge verejne (Krystof 2026-12-01: "Streetknowledge je rozhodne neco co musi byt verejne,
// jinak to nedava smysl"). Zapis u verejneho spotu (ABD, video part) je zaznam `PublicKnowledge` se stejnym
// id jako `SpotKnowledge`. Pridat muze kdokoli s iCloudem (i k cizimu spotu), upravit a smazat jen autor
// (CloudKit pusti zapis jen tvurci zaznamu). Autor spotu cizi zapis odstrani nahlasenim s duvodem
// `removedBySpotOwner` (skryje se vsem hned), moderator rozhodnutim Odstranit.

// MARK: - Hodnoty zaznamu (ciste, kvuli testum)

/// Verejna podoba zapisu street knowledge.
struct PublicKnowledgeFields: Equatable, Codable {
    var base: KnowledgeFields
    var geohash: String
    /// Autor spotu, kdyz zapis pridal nekdo jiny (podle nej mu prijde upozorneni). Prazdne u zapisu autora spotu.
    var spotOwnerID: String

    /// - Parameters:
    ///   - anonymous: bez prezdivky a bez id (u mych spotu podle spotu, u cizich podle volby v zapisu).
    ///   - spotOwnerID: autor spotu. Kdyz jsem to ja, upozorneni nechodi.
    init(item: KnowledgeFields, anonymous: Bool, geohash: String, spotOwnerID: String, me: String) {
        var base = item
        base.authorID = anonymous ? "" : me
        base.authorName = anonymous ? "" : TextLimits.clean(item.authorName, .nickname)
        self.base = base
        self.geohash = geohash
        self.spotOwnerID = spotOwnerID == me ? "" : spotOwnerID
    }

    init(record: CKRecord) {
        var base = KnowledgeFields(record: record)
        // Cizi zapisy se oriznou na limity (upravena appka by mohla poslat cokoli).
        base.title = TextLimits.clean(base.title, .knowledgeTitle)
        base.rider = TextLimits.clean(base.rider, .rider)
        base.when = TextLimits.clean(base.when, .when)
        base.url = TextLimits.clean(base.url, .videoURL)
        base.authorName = TextLimits.clean(base.authorName, .nickname)
        self.base = base
        geohash = record["geohash"] as? String ?? ""
        spotOwnerID = record["spotOwnerID"] as? String ?? ""
    }

    var isAnonymous: Bool { base.authorID.isEmpty }

    var fingerprint: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.dateEncodingStrategy = .secondsSince1970
        return SyncHash.of((try? encoder.encode(self)) ?? Data())
    }

    func write(to record: CKRecord) {
        base.write(to: record)
        record["geohash"] = geohash
        record["spotOwnerID"] = spotOwnerID
    }

    /// Ktere moje zapisy patri do verejne databaze: jen u verejnych spotu, ktere moderator neodstranil.
    /// Zapisy v crew zone se zverejni az se spotem.
    static func shouldPublish(isMine: Bool, spotIsPublic: Bool, spotRemoved: Bool, hidden: Bool) -> Bool {
        isMine && spotIsPublic && !spotRemoved && !hidden
    }
}

// MARK: - Community: street knowledge ve verejne databazi

extension Community {
    private static let pushedKey = "community.pushedKnowledge"

    /// Autor spotu (iCloud id): u ciziho verejneho spotu ten, kdo ho zverejnil, u crew spotu jeho autor, jinak ja.
    func owner(of spot: Spot) -> String {
        if spot.isCommunity || spot.isAddedByOther(myID: myID) { return spot.addedByID }
        return myID
    }

    /// Nahraje moje zapisy u verejnych spotu a smaze ty, ktere uz verejne byt nemaji
    /// (smazany zapis, zruseni zverejneni spotu, odstraneni moderatorem). Bezi s `syncPublished`.
    /// Vraci, jestli neco selhalo (kolo zverejnovani se pak samo zopakuje, `PublishRetry`, od 1.2.1).
    @discardableResult
    func syncPublicKnowledge() async -> Bool {
        guard let database, let context, !myID.isEmpty else { return false }
        var failed = false
        let me = myID
        var spots: [UUID: Spot] = [:]
        for spot in (try? context.fetch(FetchDescriptor<Spot>())) ?? [] { spots[spot.id] = spot }
        let items = (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? []
        var pushed = UserDefaults.standard.dictionary(forKey: Self.pushedKey) as? [String: String] ?? [:]

        // Napred vsechno spocitat bez cekani, pak teprve nahravat: behem nahravani se spot nebo zapis
        // muze smazat a smazany objekt nejde cist (pad buildu 28). Nahrava se uz jen z hodnot.
        var wanted = Set<String>()
        var uploads: [(key: String, fingerprint: String, record: CKRecord)] = []
        for item in items {
            guard let spot = spots[item.spotID] else { continue }
            let key = item.id.uuidString
            guard PublicKnowledgeFields.shouldPublish(isMine: item.authorID == me || item.authorID == "me",
                                                      spotIsPublic: spot.isPublic, spotRemoved: isRemoved(spot),
                                                      hidden: moderation[key]?.action.removes == true) else { continue }
            wanted.insert(key)
            let anonymous = spot.isCommunity ? item.isAnonymous : spot.publishedAnonymously
            var base = item.fields
            base.authorName = nickname
            let fields = PublicKnowledgeFields(item: base, anonymous: anonymous, geohash: Geohash.encode(latitude: spot.latitude, longitude: spot.longitude),
                                               spotOwnerID: owner(of: spot), me: me)
            guard pushed[key] != fields.fingerprint else { continue }
            let record = CKRecord(recordType: PublicRecord.knowledge, recordID: CKRecord.ID(recordName: PublicRecord.knowledgeName(item.id)))
            fields.write(to: record)
            uploads.append((key, fields.fingerprint, record))
        }
        for upload in uploads {
            do {
                try await save(upload.record)
                pushed[upload.key] = upload.fingerprint
            } catch {
                failed = true
                print("Public knowledge failed: \(error)")
            }
        }
        for key in pushed.keys where !wanted.contains(key) {
            guard let uuid = UUID(uuidString: key) else { pushed[key] = nil; continue }
            do {
                _ = try await database.modifyRecords(saving: [], deleting: [CKRecord.ID(recordName: PublicRecord.knowledgeName(uuid))])
                pushed[key] = nil
            } catch {
                failed = true
                print("Public knowledge delete failed: \(error)")
            }
        }
        UserDefaults.standard.set(pushed, forKey: Self.pushedKey)
        return failed
    }

    /// Muj smazany zapis smaze hned i z verejne databaze (od 1.0.1). Bez toho by se zapis, ktery telefon
    /// nemel v seznamu nahranych (treba obnoveny z jineho telefonu), pri dalsim stazeni karty vratil.
    func deletePublicKnowledge(_ id: UUID) {
        var pushed = UserDefaults.standard.dictionary(forKey: Self.pushedKey) as? [String: String] ?? [:]
        pushed[id.uuidString] = nil
        UserDefaults.standard.set(pushed, forKey: Self.pushedKey)
        guard let database else { return }
        Task {
            do {
                _ = try await database.modifyRecords(saving: [], deleting: [CKRecord.ID(recordName: PublicRecord.knowledgeName(id))])
            } catch {
                print("Public knowledge delete failed: \(error)")
            }
        }
    }

    /// Stahne zapisy k verejnemu spotu (pri otevreni karty, nejvys jednou za minutu).
    func loadKnowledge(for spot: Spot) async {
        guard database != nil, let context, !spot.isDeleted, spot.modelContext != nil, spot.isPublic else { return }
        let now = Date()
        if let last = knowledgeFetched[spot.id], now.timeIntervalSince(last) < 60 { return }
        knowledgeFetched[spot.id] = now
        let spotID = spot.id
        do {
            let records = try await query(PublicRecord.knowledge, NSPredicate(format: "spotID == %@", spotID.uuidString))
            // Karta mohla mezitim zmizet i se spotem (smazany, uklid dlazdic): pak nic neukladat.
            guard context.liveSpot(spotID) != nil else { return }
            let local = (try? context.fetch(FetchDescriptor<SpotKnowledge>(predicate: #Predicate { $0.spotID == spotID }))) ?? []
            merge(records, into: local, spotID: spotID, context: context)
        } catch {
            knowledgeFetched[spotID] = nil
            print("Knowledge fetch failed: \(error)")
        }
    }

    /// Ulozi stazene zapisy jako mezipamet (zona `.community`). Moje soukrome a crew zapisy (stejne id) nechava.
    private func merge(_ records: [CKRecord], into local: [SpotKnowledge], spotID: UUID, context: ModelContext) {
        let me = myID
        var byID: [UUID: SpotKnowledge] = [:]
        for item in local { byID[item.id] = item }
        let pushed = UserDefaults.standard.dictionary(forKey: Self.pushedKey) as? [String: String] ?? [:]
        var seen = Set<UUID>()
        for record in records {
            guard let id = PublicRecord.knowledgeID(fromName: record.recordID.recordName) else { continue }
            seen.insert(id)
            let creator = Self.creatorID(record, me: me)
            if blockedUsers[creator] != nil { continue }
            if let existing = byID[id], existing.zone != .community { continue }
            let fields = PublicKnowledgeFields(record: record)
            let item: SpotKnowledge
            if let existing = byID[id] {
                item = existing
            } else {
                item = SpotKnowledge(spotID: spotID, kind: .abd, sport: .bmx, zone: .community)
                item.id = id
                context.insert(item)
                byID[id] = item
            }
            item.apply(fields.base)
            item.spotID = spotID
            // Autor = kdo zaznam vytvoril (i u anonymnich), podle nej jde poznat moje zapisy a blokovat.
            item.authorID = creator
            item.isAnonymous = fields.isAnonymous
            item.zone = .community
        }
        // Zapisy, ktere ve verejne databazi uz nejsou (autor je smazal). Moje jeste nenahrane nechat.
        for item in local where item.zone == .community && !seen.contains(item.id) {
            if item.authorID == me && pushed[item.id.uuidString] == nil { continue }
            context.delete(item)
        }
        try? context.save()
    }

    /// Je zapis skryty? (Nahlaseny, odstraneny autorem spotu nebo moderatorem, nebo od zablokovaneho jezdce.)
    func isHidden(_ item: SpotKnowledge) -> Bool {
        hiddenIDs.contains(item.id.uuidString) || blockedUsers[item.authorID] != nil
    }

    /// Muj zapis (muzu upravit a smazat).
    func isMine(_ item: SpotKnowledge) -> Bool {
        item.authorID.isEmpty || item.authorID == "me" || item.authorID == myID
    }

    /// Autor spotu odstrani cizi zapis u sveho verejneho spotu: skryje se vsem hned (nic se nemaze).
    func removeKnowledge(_ item: SpotKnowledge, at spot: Spot) {
        guard canRemoveAsOwner(item, at: spot) else { return }
        report(kind: "knowledge", targetID: item.id.uuidString, spot: spot, targetUserID: item.authorID, reason: .removedBySpotOwner)
    }

    /// Muzu cizi zapis odstranit jako autor spotu? (Jen u mych verejnych spotu.)
    func canRemoveAsOwner(_ item: SpotKnowledge, at spot: Spot) -> Bool {
        spot.isPublic && !isMine(item) && item.zone == .community && owner(of: spot) == myID
    }

    // MARK: Upozorneni

    /// Nove ABD a video party od ostatnich u mych spotu.
    func knowledgeAlerts() async throws -> [SpotrAlert] {
        guard database != nil, !myID.isEmpty else { return [] }
        let me = myID
        let records = try await query(PublicRecord.knowledge, NSPredicate(format: "spotOwnerID == %@", me),
                                      desiredKeys: ["spotID", "authorID", "authorName", "createdAt"], limit: 400)
        let names = spotNames()
        return records.compactMap { record in
            guard let itemID = PublicRecord.knowledgeID(fromName: record.recordID.recordName),
                  let spotID = UUID(uuidString: record["spotID"] as? String ?? "") else { return nil }
            let creator = Self.creatorID(record, me: me)
            guard creator != me, blockedUsers[creator] == nil, !hiddenIDs.contains(itemID.uuidString) else { return nil }
            return .knowledge(itemID: itemID, spotID: spotID, actor: record.text("authorName", .nickname), title: names[spotID] ?? "",
                              date: record["createdAt"] as? Date ?? record.creationDate ?? Date())
        }
    }

    /// Moje verejne zapisy u cizich spotu (treba z jineho telefonu): at je Street knowledge pocita do bodu
    /// a odznaku i bez otevreni karty. Zapisy u mych spotu prijdou s mym iCloudem, tady se preskakuji.
    func restoreMyPublicKnowledge() async {
        guard database != nil, let context, !myID.isEmpty else { return }
        let me = myID
        guard let records = try? await query(PublicRecord.knowledge, NSPredicate(format: "authorID == %@", me)) else { return }
        let ids = Set(((try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? []).map(\.id))
        var added = false
        for record in records {
            guard let id = PublicRecord.knowledgeID(fromName: record.recordID.recordName), !ids.contains(id) else { continue }
            let fields = PublicKnowledgeFields(record: record)
            guard !fields.spotOwnerID.isEmpty, let spotID = UUID(uuidString: fields.base.spotID) else { continue }
            let item = SpotKnowledge(spotID: spotID, kind: .abd, sport: .bmx, zone: .community)
            item.id = id
            item.apply(fields.base)
            item.authorID = me
            context.insert(item)
            added = true
        }
        if added { try? context.save() }
    }
}
