import Foundation
import SwiftData
import MapKit

/// Ulozi zkontrolovany import do databaze: nove spoty, slouceni s existujicimi, smazani ukazkovych spotu.
/// Uklada po davkach, at se appka ani pri tisicich spotu nezasekne.
@MainActor
enum ImportCommitter {
    struct Item {
        let place: ImportedPlace
        let types: [SpotType]
        /// Sloucit do tohohle existujiciho spotu, nil = novy spot.
        let mergeInto: UUID?
    }

    struct Summary {
        var added = 0
        var merged = 0
        var skipped = 0
        var photosQueued = 0
        var region: MKCoordinateRegion?
        /// Nove i sloucene spoty (pro seznam z importu).
        var spotIDs: [UUID] = []
        /// Hlaska o seznamu z importu, treba "47 spotu pridano do Streetovinky".
        var listMessage: String?
    }

    static func commit(
        batch: ImportBatch,
        items: [Item],
        skipped: Int,
        deleteSamples: Bool,
        downloadPhotos: Bool,
        context: ModelContext,
        progress: @escaping (Double) -> Void
    ) async -> Summary {
        var summary = Summary(skipped: skipped)
        let now = Date()
        let source = batch.sourceLabel
        let sourceURL = batch.sourceURL ?? batch.fileName ?? batch.title

        // 1. Fotky primo v KMZ ulozit jako soubory (mimo hlavni vlakno).
        let archive = batch.archive
        let embedded: [(UUID, [String])] = items.compactMap { $0.place.embeddedPhotos.isEmpty ? nil : ($0.place.id, $0.place.embeddedPhotos) }
        var savedPhotos: [UUID: [String]] = [:]
        if !embedded.isEmpty {
            savedPhotos = await Task.detached(priority: .userInitiated) {
                let probe = ImportBatch(title: "", format: .kmz, places: [], archive: archive)
                var out: [UUID: [String]] = [:]
                for (id, paths) in embedded {
                    out[id] = paths.compactMap { probe.embeddedData($0) }.compactMap { PhotoStore.save(imageData: $0, imported: true) }
                }
                return out
            }.value
        }
        progress(0.15)

        // 2. Ukazkove spoty pryc (kdyz to clovek chce).
        if deleteSamples {
            let samples = (try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { $0.isSample }))) ?? []
            for s in samples {
                PhotoStore.delete(s.photoIDs)
                context.delete(s)
            }
        }

        // 3. Spoty po davkach.
        let mergeTargets = Set(items.compactMap(\.mergeInto))
        var existing: [UUID: Spot] = [:]
        if !mergeTargets.isEmpty {
            // Cizi verejny spot nikdy (od 2026-12-23): misto se pak ulozi jako novy muj spot.
            for s in (try? context.fetch(FetchDescriptor<Spot>())) ?? [] where mergeTargets.contains(s.id) && !s.isCommunity { existing[s.id] = s }
        }
        var coords: [(Double, Double)] = []
        let chunk = 200
        for (index, item) in items.enumerated() {
            let p = item.place
            let photos = savedPhotos[p.id] ?? []
            let pending = downloadPhotos ? p.photoURLs.map(\.absoluteString) : []
            if let targetID = item.mergeInto, let target = existing[targetID] {
                // Stejna mapa podruhe: fotky uz spot ma (Google navic dava pri kazdem exportu fotkam
                // nove adresy, takze by se stahly znovu). Fotky se pridaji, jen kdyz spot zadne nema.
                let sameSource = target.importSourceURL == sourceURL
                let hasPhotos = !target.photoIDs.isEmpty || !target.pendingPhotoURLs.isEmpty
                if sameSource && hasPhotos {
                    PhotoStore.delete(photos)
                    merge(p, types: item.types, photos: [], pending: [], into: target, source: source, sourceURL: sourceURL, at: now)
                } else {
                    merge(p, types: item.types, photos: photos, pending: pending, into: target, source: source, sourceURL: sourceURL, at: now)
                }
                summary.merged += 1
                summary.spotIDs.append(target.id)
                summary.photosQueued += target.pendingPhotoURLs.count
                coords.append((target.latitude, target.longitude))
            } else {
                let spot = Spot(
                    // Nazvy a popisy z cizich map se oriznou na stejne limity jako pri psani.
                    name: TextLimits.clean(p.name.isEmpty ? (item.types.first ?? .other).name : p.name, .spotName),
                    type: item.types.first ?? .other,
                    note: TextLimits.clean(p.note, .spotNote),
                    latitude: p.latitude,
                    longitude: p.longitude
                )
                spot.extraTypes = Array(item.types.dropFirst())
                if !spot.type.isPark, let bust = BustGuess.level(for: p.note) { spot.bust = bust }
                spot.photoIDs = photos
                spot.pendingPhotoURLs = pending
                spot.importSource = source
                spot.importSourceURL = sourceURL
                spot.importedAt = now
                // Import se sam nezverejni nikdy (od 2026-12-05): fotky z mapy se pocitaji jako fotka spotu,
                // takze by byla hotova cela mapa naraz. Ven jde jen tlacitkem Zverejnit v Upravit.
                spot.autoPublish = false
                context.insert(spot)
                summary.spotIDs.append(spot.id)
                summary.added += 1
                summary.photosQueued += pending.count
                coords.append((p.latitude, p.longitude))
            }
            if (index + 1) % chunk == 0 {
                try? context.save()
                progress(0.15 + 0.85 * Double(index + 1) / Double(max(items.count, 1)))
                await Task.yield()
            }
        }
        try? context.save()
        progress(1)
        summary.region = region(for: coords)
        return summary
    }

    /// Seznam z importu: naimportovane (i sloucene) spoty pohromade. Soukromy seznam se stejnym
    /// jmenem se pouzije znovu (stejna mapa podruhe), jinak vznikne novy.
    static func makeList(named name: String, spotIDs: [UUID], context: ModelContext) -> String? {
        let trimmed = ListActions.cleanName(name)
        guard !trimmed.isEmpty, !spotIDs.isEmpty else { return nil }
        let lists = (try? context.fetch(FetchDescriptor<SpotList>())) ?? []
        let list = lists.first { !$0.isJoined && $0.name.compare(trimmed, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
            ?? ListActions.create(name: trimmed, in: context)
        let wanted = Set(spotIDs)
        let spots = ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).filter { wanted.contains($0.id) }
        let result = ListActions.add(spots, to: list, myID: CloudSync.shared.myID, in: context)
        return ListActions.message(result, listName: list.name)
    }

    /// Slouceni: existujici spot si necha polohu i typ (kdyz neni Ostatni), doplni se prazdne veci,
    /// popis se prida na konec a fotky k ostatnim.
    private static func merge(_ p: ImportedPlace, types: [SpotType], photos: [String], pending: [String],
                              into spot: Spot, source: String, sourceURL: String, at now: Date) {
        if spot.name.trimmingCharacters(in: .whitespaces).isEmpty, !p.name.isEmpty { spot.name = TextLimits.clean(p.name, .spotName) }
        let note = TextLimits.clean(p.note.trimmingCharacters(in: .whitespacesAndNewlines), .spotNote)
        if !note.isEmpty, !spot.note.contains(note) {
            spot.note = TextLimits.clean(spot.note.isEmpty ? note : spot.note + "\n\n" + note, .spotNote)
        }
        if spot.bust == .unknown, !spot.type.isPark, let bust = BustGuess.level(for: note) { spot.bust = bust }
        if spot.type == .other, let first = types.first, first != .other {
            spot.type = first
        }
        let known = Set(spot.allTypes)
        let extra = types.filter { !known.contains($0) && $0 != .other }
        if !extra.isEmpty { spot.extraTypes = spot.extraTypes + extra }
        spot.photoIDs += photos
        let pendingNew = pending.filter { !spot.pendingPhotoURLs.contains($0) && !spot.downloadedPhotoURLs.contains($0) }
        spot.pendingPhotoURLs += pendingNew
        if spot.importSource.isEmpty {
            spot.importSource = source
            spot.importSourceURL = sourceURL
        }
        spot.importedAt = now
    }

    /// Vyrez mapy pres naimportovane spoty. Odlehle body (5 % z kazde strany) se ignoruji,
    /// at jeden spot v jine zemi neodzoomuje mapu na celou Evropu.
    static func region(for coords: [(Double, Double)]) -> MKCoordinateRegion? {
        guard !coords.isEmpty else { return nil }
        let lats = coords.map(\.0).sorted()
        let lons = coords.map(\.1).sorted()
        let cut = coords.count >= 20 ? coords.count / 20 : 0
        let lat0 = lats[cut], lat1 = lats[lats.count - 1 - cut]
        let lon0 = lons[cut], lon1 = lons[lons.count - 1 - cut]
        let center = CLLocationCoordinate2D(latitude: (lat0 + lat1) / 2, longitude: (lon0 + lon1) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max((lat1 - lat0) * 1.25, 0.01), longitudeDelta: max((lon1 - lon0) * 1.25, 0.01))
        return MKCoordinateRegion(center: center, span: span)
    }
}
