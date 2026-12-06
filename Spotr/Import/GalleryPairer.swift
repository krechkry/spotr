import Photos
import UIKit
import SwiftData
import ImageIO

/// Parovani spotu s fotkami z galerie (od 2026-12-03): pristup ke galerii, pruchod galerii podle polohy,
/// kontrola kandidatu filtrem fotek a ulozeni vybranych fotek jako vlastnich. Logika je v `GalleryPairing`.
///
/// Soukromi: poloha fotek se cte jen z metadat galerie a porovnava jen v telefonu. Nikam se neuklada
/// ani neposila, spot dostane jen zmensenou kopii fotky bez metadat (`PhotoStore`).
@MainActor
@Observable
final class GalleryPairer {
    enum Phase: Equatable {
        /// Nabidka "Sparovat?" (nic se nedeje, dokud clovek neťukne).
        case offer
        /// Galerie zakazana nebo omezena rodicovskou kontrolou.
        case noAccess
        /// Prochazeni galerie podle polohy.
        case scanning(done: Int, total: Int)
        /// Kontrola kandidatu filtrem fotek.
        case checking(done: Int, total: Int)
        /// Navrhy po spotech k odskrtani.
        case results
        case saving(done: Int, total: Int)
        case finished(photos: Int, spots: Int)
    }

    struct SpotInfo: Identifiable {
        let id: UUID
        let name: String
        let type: SpotType
    }

    private(set) var phase: Phase = .offer
    /// Spoty bez vlastni fotky, ke kterym se fotky hledaji.
    let spots: [SpotInfo]
    private let points: [GalleryPairing.SpotPoint]
    private(set) var offers: [UUID: [GalleryPairing.Offer]] = [:]
    private(set) var order: [UUID] = []
    /// Vybrane fotky (id fotky v galerii). Fotka patri vzdy jen k jednomu spotu.
    var selected: Set<String> = []
    /// Galerie je omezena na vybrane fotky (clovek muze pridat dalsi).
    private(set) var isLimited = false
    private var verdicts: [String: PhotoVerdict] = [:]
    private var task: Task<Void, Never>?
    /// Zruseni kontroly: ukazat, co se uz naslo.
    private var stopChecking = false

    #if DEBUG
    /// `-pairNoVision`: bez rozpoznani obrazku (Vision v simulatoru nefunguje), vsechny fotky jako dobre.
    private let skipVision = ProcessInfo.processInfo.arguments.contains("-pairNoVision")
    #else
    private let skipVision = false
    #endif

    init(spots: [Spot]) {
        let wanted = spots.filter {
            GalleryPairing.needsPhoto(isCommunity: $0.isCommunity, isSample: $0.isSample, hasOwnPhoto: $0.hasOwnPhoto)
        }
        self.spots = wanted.map { SpotInfo(id: $0.id, name: $0.name, type: $0.type) }
        points = wanted.map { GalleryPairing.SpotPoint(id: $0.id, latitude: $0.latitude, longitude: $0.longitude) }
    }

    var isWorking: Bool {
        switch phase {
        case .scanning, .checking, .saving: true
        default: false
        }
    }

    func spot(_ id: UUID) -> SpotInfo? { spots.first { $0.id == id } }

    var selectedCount: Int { selected.count }

    // MARK: Pristup

    /// Zadost o pristup az po ťuknuti na Sparovat. Omezeny pristup staci (projdou jen vybrane fotky).
    func start() {
        Task {
            var status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            if status == .notDetermined {
                status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            }
            switch status {
            case .authorized, .limited:
                isLimited = status == .limited
                scan()
            default:
                phase = .noAccess
            }
        }
    }

    /// Omezeny pristup: systemovy vyber dalsich fotek, pak znovu projit.
    func selectMorePhotos() {
        guard let root = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first?.keyWindow?.rootViewController else { return }
        var top = root
        while let presented = top.presentedViewController { top = presented }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top) { [weak self] _ in
            Task { @MainActor in self?.scan() }
        }
    }

    // MARK: Pruchod galerii

    private func scan() {
        task?.cancel()
        stopChecking = false
        offers = [:]
        order = []
        selected = []
        verdicts = [:]
        phase = .scanning(done: 0, total: 0)
        let points = points
        task = Task { [weak self] in
            let candidates = await Self.collect(points: points) { done, total in
                Task { @MainActor [weak self] in
                    guard let self, case .scanning = self.phase else { return }
                    self.phase = .scanning(done: done, total: total)
                }
            }
            guard let candidates, !Task.isCancelled else { return }
            await self?.check(candidates)
        }
    }

    /// Projde vsechny fotky v galerii a podle polohy z metadat najde kandidaty ke spotum.
    /// Obrazky se pri tom nenacitaji (rychle i u desitek tisic fotek). Nil = zruseno.
    nonisolated private static func collect(points: [GalleryPairing.SpotPoint],
                                            progress: @escaping @Sendable (Int, Int) -> Void) async -> [UUID: [GalleryPairing.Candidate]]? {
        await Task.detached(priority: .userInitiated) { () -> [UUID: [GalleryPairing.Candidate]]? in
            var collector = GalleryPairing.Collector(spots: points)
            let options = PHFetchOptions()
            options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
            let assets = PHAsset.fetchAssets(with: options)
            let total = assets.count
            progress(0, total)
            for index in 0..<total {
                if index % 500 == 0 {
                    if Task.isCancelled { return nil }
                    progress(index, total)
                }
                let asset = assets.object(at: index)
                let location = asset.location
                if GalleryPairing.skipsAsset(isScreenshot: asset.mediaSubtypes.contains(.photoScreenshot), hasLocation: location != nil) { continue }
                guard let location else { continue }
                collector.add(GalleryPairing.PhotoPoint(
                    id: asset.localIdentifier,
                    latitude: location.coordinate.latitude,
                    longitude: location.coordinate.longitude,
                    date: asset.creationDate,
                    accuracy: location.horizontalAccuracy
                ))
            }
            progress(total, total)
            return collector.candidates
        }.value
    }

    // MARK: Kontrola filtrem

    private func check(_ candidates: [UUID: [GalleryPairing.Candidate]]) async {
        // Spoty v poradi, jak prisly (vysledky se pak seradi podle `spotOrder`).
        let spotIDs = points.map(\.id).filter { !(candidates[$0] ?? []).isEmpty }
        phase = .checking(done: 0, total: spotIDs.count)
        for (index, spotID) in spotIDs.enumerated() {
            if Task.isCancelled { return }
            if stopChecking { break }
            var checked: [(candidate: GalleryPairing.Candidate, check: GalleryPairing.Check)] = []
            for candidate in candidates[spotID] ?? [] {
                if Task.isCancelled || stopChecking || GalleryPairing.hasEnough(checked.map(\.check)) { break }
                let verdict = await verdict(for: candidate.photoID)
                if let verdict { verdicts[candidate.photoID] = verdict }
                checked.append((candidate, GalleryPairing.check(verdict)))
            }
            let spotOffers = GalleryPairing.offers(checked)
            if !spotOffers.isEmpty {
                offers[spotID] = spotOffers
                selected.formUnion(spotOffers.filter(\.preselected).map(\.photoID))
            }
            phase = .checking(done: index + 1, total: spotIDs.count)
        }
        if Task.isCancelled { return }
        order = GalleryPairing.spotOrder(offers)
        phase = .results
    }

    /// Kontrola jedne fotky z galerie stejnym filtrem jako pri zverejneni (`PhotoCheckRules`).
    /// Zmensena kopie (1024 px) staci a u fotek v iCloudu se nestahuje cely original.
    private func verdict(for assetID: String) async -> PhotoVerdict? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetID], options: nil).firstObject else { return nil }
        if asset.mediaSubtypes.contains(.photoScreenshot) { return .blocked(.screenshot) }
        if skipVision { return .ok }
        guard let image = await Self.image(asset, size: 1024), let cgImage = image.cgImage else { return nil }
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        return await Task.detached(priority: .userInitiated) {
            PhotoGate.analyze(cgImage, orientation: orientation)?.verdict(noCameraInfo: false)
        }.value
    }

    /// Zastavi kontrolu a ukaze, co se uz naslo. Behem pruchodu galerii zpet na nabidku.
    func cancel() {
        switch phase {
        case .scanning:
            task?.cancel()
            phase = .offer
        case .checking:
            stopChecking = true
        default:
            break
        }
    }

    func cancelAll() {
        task?.cancel()
    }

    // MARK: Vyber a ulozeni

    func toggle(_ photoID: String) {
        if selected.contains(photoID) { selected.remove(photoID) } else { selected.insert(photoID) }
    }

    /// Ulozi vybrane fotky ke spotum jako vlastni (`PhotoStore`, `ownPhotoIDs`). Fotka z galerie jde
    /// na zacatek (je to skutecna fotka spotu). Obliceje se rozmazou az pri zverejneni, jako vzdy.
    func save(context: ModelContext) {
        let plan: [(UUID, [String])] = order.compactMap { spotID in
            let ids = (offers[spotID] ?? []).map(\.photoID).filter(selected.contains)
            return ids.isEmpty ? nil : (spotID, ids)
        }
        let total = plan.reduce(0) { $0 + $1.1.count }
        guard total > 0 else { return }
        phase = .saving(done: 0, total: total)
        task = Task {
            var done = 0
            var savedPhotos = 0
            var savedSpots = 0
            for (spotID, assetIDs) in plan {
                guard context.liveSpot(spotID) != nil else { done += assetIDs.count; continue }
                var newIDs: [String] = []
                for assetID in assetIDs {
                    if let id = await Self.store(assetID) {
                        if let verdict = verdicts[assetID] { PhotoFacts.store(verdict, for: id) }
                        newIDs.append(id)
                    }
                    done += 1
                    phase = .saving(done: done, total: total)
                }
                guard !newIDs.isEmpty else { continue }
                // Spot znovu po ukladani fotek: mezitim ho mohl jezdec smazat (`ModelContext.liveSpot`).
                guard let spot = context.liveSpot(spotID) else {
                    PhotoStore.delete(newIDs)
                    continue
                }
                spot.photoIDs.insert(contentsOf: newIDs, at: 0)
                savedPhotos += newIDs.count
                savedSpots += 1
                if savedSpots % 20 == 0 { try? context.save() }
            }
            try? context.save()
            phase = .finished(photos: savedPhotos, spots: savedSpots)
            // Spoty z importu se samy nezverejni (od 2026-12-05, `AutoPublishRule`). Muj spot slouceny s importem
            // ma taky zdroj importu, takze tady se nezverejni nic. Volani zustava pro jistotu, nic nestoji.
            await Community.shared.publishReadySpots()
        }
    }

    /// Original fotky z galerie (i z iCloudu) ulozeny jako vlastni fotka spotu. Vraci id v `PhotoStore`.
    nonisolated private static func store(_ assetID: String) async -> String? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetID], options: nil).firstObject else { return nil }
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .highQualityFormat
        options.version = .current
        let data: Data? = await withCheckedContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, _ in
                continuation.resume(returning: data)
            }
        }
        guard let data else { return nil }
        return await Task.detached(priority: .userInitiated) { PhotoStore.save(imageData: data) }.value
    }

    /// Zmensena fotka z galerie (nahled v nabidce, kontrola filtrem). U fotek v iCloudu se stahne mensi verze.
    nonisolated static func image(_ asset: PHAsset, size: CGFloat) async -> UIImage? {
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .highQualityFormat
        options.resizeMode = .fast
        options.version = .current
        return await withCheckedContinuation { continuation in
            // Pojistka: obsluha se nesmi zavolat dvakrat (s nahledem nizsi kvality), continuation jen jednou.
            let once = ResumeOnce()
            PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: size, height: size),
                                                  contentMode: .aspectFit, options: options) { image, info in
                if (info?[PHImageResultIsDegradedKey] as? Bool) == true { return }
                if once.claim() { continuation.resume(returning: image) }
            }
        }
    }

    /// Nahled podle id fotky v galerii.
    nonisolated static func thumbnail(_ assetID: String) async -> UIImage? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetID], options: nil).firstObject else { return nil }
        return await image(asset, size: 300)
    }
}

/// Continuation se smi obnovit jen jednou.
private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    func claim() -> Bool {
        lock.withLock {
            if done { return false }
            done = true
            return true
        }
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
