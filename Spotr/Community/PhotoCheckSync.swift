import Foundation
import CloudKit

// Prebite fotky ve verejne databazi (od verze 1.2, 2026-12-17). Cista pravidla v `PhotoOverrule.swift`.
//
// - Novy spot nebo muj spot, ktery ceka na schvaleni: prebita fotka je sporna, jde se spotem do fronty
//   ke schvaleni jako ostatni sporne fotky (nic navic).
// - Muj uz schvaleny verejny spot: fotka se nahraje (`PublicPhoto`, rozmazane obliceje), ale do seznamu
//   fotek spotu ne, takze ji nikdo jiny nevidi. Zaznam `ModQueue` "photocheck.<fotka>.<duvod>" ji ukaze
//   moderatorovi (role Moderator). Schvali = autor ji prida ke spotu, zamitne = zustane jen u autora.
// - Cizi spot: fotka jde autorovi spotu ke schvaleni jako drive a navic zaznam ve fronte moderatora.
//   Zamitnuta fotka je skryta vsem (`Moderation`, umi i verze 1.0).
// Bez noveho pole a typu zaznamu: `ModQueue` a `Moderation` uz ve schematu jsou.

extension Community {
    /// Moje fotky ve fronte moderatora (jen u schvalenych spotu): fotka -> spot a jmeno zaznamu ve fronte.
    struct PhotoCheckEntry: Codable, Equatable {
        var spotID: String
        var queueName: String
    }

    private static let photoChecksKey = "community.photoChecks"

    var photoChecks: [String: PhotoCheckEntry] {
        get {
            guard let data = UserDefaults.standard.data(forKey: Self.photoChecksKey) else { return [:] }
            return (try? JSONDecoder().decode([String: PhotoCheckEntry].self, from: data)) ?? [:]
        }
        set {
            UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: Self.photoChecksKey)
        }
    }

    /// Fotky spotu, ktere cekaji na moderatora (nahrane, ale ve spotu jeste nejsou).
    func heldPhotoChecks(spotKey: String) -> [String] {
        photoChecks.filter { $0.value.spotID == spotKey }.map(\.key).sorted()
    }

    /// Moderator o nektere moji fotce ve fronte rozhodl: je potreba ji pridat ke spotu nebo uklidit.
    var hasDecidedPhotoChecks: Bool {
        photoChecks.keys.contains { moderation[$0] != nil }
    }

    /// Zalozi zaznam ve fronte moderatora. Vraci jmeno zaznamu, nil = nepovedlo se (zkusi se pri dalsim kole).
    @discardableResult
    func queuePhotoCheck(_ photoID: String, spotID: UUID, geohash: String) async -> String? {
        guard database != nil else { return nil }
        let reason = await PhotoGate.verdict(for: photoID).unsureReason
        let name = PhotoCheckRule.queueName(photoID: photoID, reason: reason)
        let record = CKRecord(recordType: PublicRecord.queue, recordID: CKRecord.ID(recordName: name))
        record["targetID"] = photoID
        record["targetKind"] = "photo"
        record["spotID"] = spotID.uuidString
        record["targetUserID"] = myID
        record["geohash"] = geohash
        // Neni to nahlaseni: 0 (moderator ve verzi 1.2 vidi "Fotka ke kontrole").
        record["reportCount"] = Int64(0)
        record["createdAt"] = Date()
        do {
            try await save(record)
            return name
        } catch {
            print("Photo check not queued: \(error)")
            return nil
        }
    }

    /// Rozdeli fotky mojeho verejneho spotu podle `PhotoCheckRule`: ktere nahrat normalne a ktere moderator
    /// schvalil (uz nahrane, staci je pridat ke spotu). Prebite fotky u schvaleneho spotu tady rovnou posle
    /// moderatorovi.
    func routePhotoChecks(_ photos: [String], spotID: UUID, reviewRaw: String, anonymous: Bool, geohash: String) async
        -> PhotoCheckRoute {
        let target = PhotoCheckRule.target(isCommunity: false, reviewRaw: reviewRaw)
        var route = PhotoCheckRoute()
        for photo in photos {
            let entry = photoChecks[photo]
            switch PhotoCheckRule.step(overruled: PhotoFacts.isOverruled(photo), target: target, queued: entry != nil,
                                       decision: moderation[photo]?.action) {
            case .upload:
                route.upload.append(photo)
            case .uploadForCheck:
                var queued = false
                do {
                    try await uploadPhoto(photo, spotID: spotID, ownerID: "", anonymous: anonymous, geohash: geohash)
                    publicCopySucceeded(photo)
                    if let name = await queuePhotoCheck(photo, spotID: spotID, geohash: geohash) {
                        photoChecks[photo] = PhotoCheckEntry(spotID: spotID.uuidString, queueName: name)
                        queued = true
                    }
                    route.sentForCheck(uploaded: true, queued: queued)
                } catch {
                    print("Photo check upload failed: \(error)")
                    // Kolo zverejnovani se samo zopakuje (`PublishRetry`, od buildu 50). Fotka, ze ktere opakovane
                    // nejde vyrobit verejna kopie, se vynecha (`PublicCopyFailures`) a kolo uz kvuli ni neopakuje.
                    if !publicCopyFailed(photo, error) {
                        route.sentForCheck(uploaded: false, queued: false)
                    }
                }
            case .publish:
                route.approved.append(photo)
                photoChecks[photo] = nil
                if let entry { await deleteRecords([CKRecord.ID(recordName: entry.queueName)]) }
            case .waiting, .drop:
                break
            }
        }
        return route
    }

    /// Fotky ve fronte, ktere uz u spotu nejsou, nebo je moderator zamitl: verejna kopie i zaznam ve fronte pryc.
    func cleanPhotoChecks(spotKey: String, photoIDs: [String]) async {
        let gone = photoChecks.filter { photo, entry in
            entry.spotID == spotKey && (!photoIDs.contains(photo) || moderation[photo]?.action.hides == true)
        }
        guard !gone.isEmpty else { return }
        var records: [CKRecord.ID] = []
        for (photo, entry) in gone {
            records.append(CKRecord.ID(recordName: PublicRecord.photoName(photo)))
            records.append(CKRecord.ID(recordName: entry.queueName))
        }
        await deleteRecords(records)
        var all = photoChecks
        for photo in gone.keys { all[photo] = nil }
        photoChecks = all
        PhotoStore.deletePublicCopies(Array(gone.keys))
    }

    /// Spot uz neni verejny: zaznamy ve fronte pryc (fotky smaze `syncPublished` se spotem).
    func dropPhotoChecks(spotKey: String) async {
        let gone = photoChecks.filter { $0.value.spotID == spotKey }
        guard !gone.isEmpty else { return }
        await deleteRecords(gone.values.map { CKRecord.ID(recordName: $0.queueName) })
        var all = photoChecks
        for photo in gone.keys { all[photo] = nil }
        photoChecks = all
    }

    private func deleteRecords(_ ids: [CKRecord.ID]) async {
        guard let database, !ids.isEmpty else { return }
        _ = try? await database.modifyRecords(saving: [], deleting: ids)
    }

    // MARK: - Moderator

    /// Prebite fotky, o kterych jeste nikdo nerozhodl (nejstarsi napred). Jen role Moderator: o samotne fotce
    /// se nehlasuje (hlasy jezdcu s LVL 21+ jsou jen o novych spotech).
    func fetchPhotoCheckCards() async throws -> [ModCard] {
        guard isModerator else { return [] }
        #if DEBUG
        if let demoPhotoChecks { return demoPhotoChecks.filter { PhotoCheckRule.needsModerator(decision: moderation[$0.id]) } }
        #endif
        guard database != nil else { return [] }
        let records = try await query(PublicRecord.queue, NSPredicate(value: true), desiredKeys: ["targetID", "spotID", "targetUserID", "createdAt"],
                                      sort: [NSSortDescriptor(key: "createdAt", ascending: false)], limit: 200)
        if moderationFetched == nil { await refreshModeration() }
        var cards: [ModCard] = []
        for record in records.reversed() {
            guard let parsed = PhotoCheckRule.parse(queueName: record.recordID.recordName),
                  PhotoCheckRule.needsModerator(decision: moderation[parsed.photoID]),
                  !cards.contains(where: { $0.id == parsed.photoID }) else { continue }
            let spotID = record["spotID"] as? String ?? ""
            let summary = await fetchSpotSummary(spotID)
            allowPhoto(parsed.photoID)
            cards.append(ModCard(id: parsed.photoID, source: .photoCheck, spotID: spotID,
                                 targetUserID: record["targetUserID"] as? String ?? "",
                                 name: summary?.name ?? String(localized: "Spot"), typeRaw: summary?.typeRaw ?? "",
                                 note: summary?.note ?? "", authorName: summary?.authorName ?? "",
                                 photoIDs: [parsed.photoID], date: record["createdAt"] as? Date ?? record.creationDate ?? Date(),
                                 verified: summary?.verified == true, filterReason: parsed.reason))
        }
        return cards
    }
}
