import SwiftUI
import PhotosUI
import Photos
import CoreLocation
import ImageIO
import UniformTypeIdentifiers
import AVFoundation

/// Vybrana polozka z galerie: fotka, nebo video s vybranym usekem (od verze 1.1).
struct GalleryPick: Equatable, Sendable {
    let assetID: String
    /// Zacatek useku videa v sekundach (`VideoTrimView`), nil = fotka.
    var videoStart: Double?

    var isVideo: Bool { videoStart != nil }
}

// Vlastni vyber fotek z galerie (od 1.0.1, logika v `GalleryPickRules`). Mrizka fotek od nejnovejsi,
// otazka "Pokracovat, kde jsi skoncil?" (datum posledni pridane fotky v telefonu) a u karty spotu
// nahore fotky vyfocene kousek od spotu. Pristup ke galerii se vysvetli predem; kdo ho nepovoli,
// dostane systemovy vyber fotek jako driv (`galleryPicker` modifikator).

extension View {
    /// Vyber fotek: vlastni galerie (`GalleryPicker`), bez pristupu systemovy vyber do `systemSelection`.
    /// - Parameters:
    ///   - near: poloha spotu, fotky odtud se ukazou nahore (karta spotu). Nil = jen cela galerie.
    ///   - maxVideos: kolik videi jde vybrat (od verze 1.1, 0 = jen fotky). Videa jen ve vlastni galerii,
    ///     systemovy vyber bez pristupu ke galerii zustava jen na fotky.
    ///   - onPick: vybrane fotky a videa (`PHAsset.localIdentifier`, u videa usek) v poradi vyberu.
    func galleryPicker(isPresented: Binding<Bool>, near: CLLocationCoordinate2D? = nil, maxCount: Int, maxVideos: Int = 0,
                       systemSelection: Binding<[PhotosPickerItem]>, onPick: @escaping ([GalleryPick]) -> Void) -> some View {
        modifier(GalleryPickerModifier(isPresented: isPresented, near: near, maxCount: maxCount, maxVideos: maxVideos,
                                       systemSelection: systemSelection, onPick: onPick))
    }
}

private struct GalleryPickerModifier: ViewModifier {
    @Binding var isPresented: Bool
    let near: CLLocationCoordinate2D?
    let maxCount: Int
    let maxVideos: Int
    @Binding var systemSelection: [PhotosPickerItem]
    let onPick: ([GalleryPick]) -> Void
    @State private var showsGallery = false
    @State private var showsSystem = false

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, wanted in
                guard wanted else { return }
                isPresented = false
                // Pristup odmitnuty: rovnou systemovy vyber, bez probliknuti vlastniho okna.
                if GalleryAccess.step == .systemPicker { showsSystem = true } else { showsGallery = true }
            }
            .sheet(isPresented: $showsGallery) {
                GalleryPicker(near: near, maxCount: maxCount, maxVideos: maxVideos) { ids in
                    showsGallery = false
                    onPick(ids)
                } onSystemPicker: {
                    showsGallery = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { showsSystem = true }
                }
            }
            // `.current` = original bez prevodu, aby zustala poloha v EXIF.
            .photosPicker(isPresented: $showsSystem, selection: $systemSelection, maxSelectionCount: maxCount,
                          selectionBehavior: .ordered, matching: .images, preferredItemEncoding: .current)
    }
}

/// Pristup ke galerii (stejny jako u parovani po importu).
@MainActor
enum GalleryAccess {
    static var step: GalleryAccessRule.Step {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        return GalleryAccessRule.step(authorized: status == .authorized, limited: status == .limited, notDetermined: status == .notDetermined)
    }
}

/// Okno s mrizkou fotek z galerie.
struct GalleryPicker: View {
    let near: CLLocationCoordinate2D?
    let maxCount: Int
    /// Kolik videi jde vybrat (`VideoRules.remaining`), 0 = videa se neukazuji.
    var maxVideos = 0
    var onPick: ([GalleryPick]) -> Void
    var onSystemPicker: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var step: GalleryAccessRule.Step = GalleryAccess.step
    @State private var assets: PHFetchResult<PHAsset>?
    @State private var isLimited = false
    /// Vybrane fotky v poradi tukani.
    @State private var selection: [String] = []
    @State private var nearby: [PHAsset] = []
    @State private var isFindingNearby = false
    /// Kde jezdec skoncil: pozice v galerii a datum posledni pridane fotky.
    @State private var resumeIndex: Int?
    @State private var resumeDate: Date?
    @State private var asksResume = false
    @State private var scrollTarget: Int?
    /// Videa: delka (sekundy) vybranych, videa k orezu a vybrane useky.
    @State private var videoDurations: [String: Double] = [:]
    @State private var trimPath: [String] = []
    @State private var trimStarts: [String: Double] = [:]
    @State private var showsVideoLimit = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 4)

    var body: some View {
        NavigationStack(path: $trimPath) {
            Group {
                switch step {
                case .gallery: gallery
                case .explain: explanation
                case .systemPicker: Color.clear.onAppear(perform: onSystemPicker)
                }
            }
            .navigationTitle(near != nil ? "Add photos and videos" : maxVideos > 0 ? "Choose photos and videos" : "Choose photos")
            .navigationBarTitleDisplayMode(.inline)
            // Orez delsich videi na 8 s, jedno po druhem (`VideoTrimView`).
            .navigationDestination(for: String.self) { assetID in
                let queue = videosToTrim
                let next = queue.firstIndex(of: assetID).map { $0 + 1 < queue.count } ?? false
                VideoTrimView(assetID: assetID, hasNext: next) { start in
                    trimStarts[assetID] = start
                    if let index = queue.firstIndex(of: assetID), index + 1 < queue.count {
                        trimPath.append(queue[index + 1])
                    } else {
                        deliver()
                    }
                }
            }
            .alert("Up to \(VideoRules.maxPerSpot) videos per spot", isPresented: $showsVideoLimit) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Spot videos are short, up to \(Int(VideoRules.maxDuration)) seconds, without sound. To add another one, remove a video in Edit.")
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                if step == .gallery {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(selection.isEmpty ? String(localized: "Add") : String(localized: "Add (\(selection.count))")) { finish() }
                            .fontWeight(.bold)
                            .disabled(selection.isEmpty)
                    }
                }
            }
        }
        .fontDesign(.rounded)
        .task { if step == .gallery { load() } }
    }

    // MARK: Vysvetleni pristupu

    private var explanation: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "photo.stack.fill")
                .font(.system(size: 54))
                .foregroundStyle(Color.accentColor)
            Text(near == nil ? "Pick up where you left off" : "Photos from this spot first")
                .font(.title2.weight(.heavy))
                .multilineTextAlignment(.center)
            Text(near == nil
                 ? "With access to your photos, Spotr opens the gallery at the last photo you added, so you don't have to scroll through thousands of photos again. It also shows photos taken at a spot first."
                 : "With access to your photos, Spotr shows the photos you took at this spot first. It also opens the gallery at the last photo you added.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text("Photos and their location stay on this iPhone. Spotr only saves the photos you pick, without location.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            Button {
                Task { await requestAccess() }
            } label: {
                Text("Allow access to photos")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            Button("Not now, use the system picker", action: onSystemPicker)
                .font(.subheadline.weight(.semibold))
        }
        .padding(24)
    }

    private func requestAccess() async {
        _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        step = GalleryAccess.step
        if step == .gallery { load() }
    }

    // MARK: Mrizka

    private var gallery: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if isLimited { limitedBanner }
                    if near != nil { nearbySection }
                    if let resumeIndex, let resumeDate, GalleryResume.shouldOffer(index: resumeIndex) {
                        Button {
                            scrollTarget = resumeIndex
                        } label: {
                            Label("Continue where you left off, \(resumeDate.formatted(date: .numeric, time: .omitted))", systemImage: "arrow.down.to.line")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(Color.accentColor.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 12)
                    }
                    if near != nil {
                        Text("All photos")
                            .font(.headline)
                            .padding(.horizontal, 16)
                            .padding(.top, 6)
                    }
                    if let assets {
                        if assets.count == 0 {
                            Text("No photos in the gallery.")
                                .foregroundStyle(.secondary)
                                .padding(16)
                        }
                        LazyVGrid(columns: columns, spacing: 2) {
                            ForEach(0..<assets.count, id: \.self) { index in
                                cell(assets.object(at: index), isResume: index == resumeIndex && GalleryResume.shouldOffer(index: resumeIndex))
                                    .id(index)
                            }
                        }
                    } else {
                        ProgressView().frame(maxWidth: .infinity).padding(40)
                    }
                }
                .padding(.top, 8)
            }
            .onChange(of: scrollTarget) { _, target in
                guard let target else { return }
                withAnimation { proxy.scrollTo(target, anchor: .center) }
                scrollTarget = nil
            }
        }
        .alert("Continue where you left off?", isPresented: $asksResume) {
            Button("Continue") { scrollTarget = resumeIndex }
            Button("Start from the newest", role: .cancel) {}
        } message: {
            if let resumeDate {
                Text("The last photo you added is from \(resumeDate.formatted(date: .long, time: .omitted)).")
            }
        }
    }

    private var limitedBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "photo.badge.exclamationmark")
                .foregroundStyle(.orange)
            Text("Spotr only sees the photos you allowed.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer(minLength: 4)
            Button("Choose more") { selectMore() }
                .font(.footnote.weight(.bold))
        }
        .padding(12)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .padding(.horizontal, 12)
    }

    @ViewBuilder
    private var nearbySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Taken at this spot")
                .font(.headline)
                .padding(.horizontal, 16)
            if isFindingNearby {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Looking for photos taken here...")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
            } else if nearby.isEmpty {
                Text("No photos with location from this spot. Pick from all photos below.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
            } else {
                LazyVGrid(columns: columns, spacing: 2) {
                    ForEach(nearby, id: \.localIdentifier) { asset in
                        cell(asset, isResume: false)
                    }
                }
            }
        }
    }

    private func cell(_ asset: PHAsset, isResume: Bool) -> some View {
        let id = asset.localIdentifier
        let number = selection.firstIndex(of: id).map { $0 + 1 }
        return Button {
            toggle(asset)
        } label: {
            GalleryCell(asset: asset, number: number, isResume: isResume)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(asset.mediaType == .video
                                 ? String(localized: "Video, \(VideoRules.durationText(asset.duration))")
                                 : asset.creationDate?.formatted(date: .long, time: .shortened) ?? String(localized: "Photo")))
        .accessibilityAddTraits(number != nil ? .isSelected : [])
    }

    private func toggle(_ asset: PHAsset) {
        let id = asset.localIdentifier
        if let index = selection.firstIndex(of: id) {
            selection.remove(at: index)
            videoDurations[id] = nil
        } else if selection.count < maxCount {
            if asset.mediaType == .video {
                // Nejvys 2 videa na spot (`VideoRules.maxPerSpot`).
                guard videoDurations.count < maxVideos else { showsVideoLimit = true; return }
                videoDurations[id] = asset.duration
            }
            selection.append(id)
        }
    }

    /// Vybrana videa delsi nez 8 s v poradi vyberu: projdou orezem.
    private var videosToTrim: [String] {
        selection.filter { videoDurations[$0].map(VideoRules.needsTrim) ?? false }
    }

    // MARK: Nacteni

    private func load() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        isLimited = status == .limited
        let options = PHFetchOptions()
        // Videa jen tam, kde jdou pridat (od verze 1.1).
        options.predicate = maxVideos > 0 || near != nil
            ? NSPredicate(format: "mediaType == %d OR mediaType == %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
            : NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let result = PHAsset.fetchAssets(with: options)
        assets = result
        // Kde jezdec skoncil (jen kdyz neco pridal timhle vyberem).
        if let saved = UserDefaults.standard.object(forKey: GalleryResume.key) as? Date, result.count > 0 {
            let index = GalleryResume.index(of: saved, count: result.count) { result.object(at: $0).creationDate }
            resumeIndex = index
            resumeDate = saved
            // U karty spotu se napred ukazou fotky z mista, otazka jen pri pridavani spotu.
            if near == nil, GalleryResume.shouldOffer(index: index) { asksResume = true }
        }
        if let near { findNearby(near, in: result) }
        #if DEBUG
        debugAutoPick()
        #endif
    }

    /// Fotky kousek od spotu: jen poloha z metadat galerie, obrazky se nenacitaji (rychle i u tisicu fotek).
    private func findNearby(_ near: CLLocationCoordinate2D, in result: PHFetchResult<PHAsset>) {
        isFindingNearby = true
        Task {
            let ids = await Task.detached(priority: .userInitiated) { () -> [String] in
                var photos: [GalleryNearby.Photo] = []
                result.enumerateObjects { asset, _, _ in
                    guard let location = asset.location else { return }
                    photos.append(GalleryNearby.Photo(id: asset.localIdentifier, latitude: location.coordinate.latitude,
                                                      longitude: location.coordinate.longitude, accuracy: location.horizontalAccuracy))
                }
                return GalleryNearby.photos(photos, latitude: near.latitude, longitude: near.longitude)
            }.value
            let found = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
            var byID: [String: PHAsset] = [:]
            found.enumerateObjects { asset, _, _ in byID[asset.localIdentifier] = asset }
            nearby = ids.compactMap { byID[$0] }
            isFindingNearby = false
        }
    }

    /// Omezeny pristup: systemovy vyber dalsich fotek, pak znovu nacist.
    private func selectMore() {
        guard let root = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first?.keyWindow?.rootViewController else { return }
        var top = root
        while let presented = top.presentedViewController { top = presented }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top) { _ in
            Task { @MainActor in load() }
        }
    }

    /// Hotovo: napred orez delsich videi, pak vratit vyber.
    private func finish() {
        if let first = videosToTrim.first(where: { trimStarts[$0] == nil }) {
            trimPath = [first]
        } else {
            deliver()
        }
    }

    /// Zapamatovat datum posledni vybrane fotky (jen v telefonu) a vratit vyber.
    private func deliver() {
        let picked = selection
        let found = PHAsset.fetchAssets(withLocalIdentifiers: picked, options: nil)
        var dates: [String: Date] = [:]
        found.enumerateObjects { asset, _, _ in dates[asset.localIdentifier] = asset.creationDate }
        if let date = GalleryResume.dateToRemember(selected: picked.map { dates[$0] }) {
            UserDefaults.standard.set(date, forKey: GalleryResume.key)
        }
        onPick(picked.map { id in
            GalleryPick(assetID: id, videoStart: videoDurations[id] == nil ? nil : (trimStarts[id] ?? 0))
        })
    }

    #if DEBUG
    /// `-galleryAutoAdd <pocet>`: po 3 s vybere tolik prvnich fotek (napred z mista spotu) a sam Prida.
    private func debugAutoPick() {
        let args = ProcessInfo.processInfo.arguments
        // `-galleryResumeYes`: sam odpovi Pokracovat (mrizka se posune na posledni pridanou fotku).
        if args.contains("-galleryResumeYes"), asksResume {
            Task {
                try? await Task.sleep(for: .seconds(2))
                asksResume = false
                scrollTarget = resumeIndex
            }
        }
        guard let i = args.firstIndex(of: "-galleryAutoAdd"), i + 1 < args.count, let count = Int(args[i + 1]) else { return }
        Task {
            try? await Task.sleep(for: .seconds(3))
            var ids = nearby.map(\.localIdentifier)
            if let assets { for index in 0..<min(assets.count, count) { ids.append(assets.object(at: index).localIdentifier) } }
            let found = PHAsset.fetchAssets(withLocalIdentifiers: Array(ids.prefix(count)), options: nil)
            found.enumerateObjects { asset, _, _ in
                if !selection.contains(asset.localIdentifier) { toggle(asset) }
            }
            try? await Task.sleep(for: .seconds(1.5))
            finish()
        }
    }
    #endif
}

/// Jedna fotka v mrizce: nahled, cislo poradi vyberu, znacka "Tady jsi skoncil".
private struct GalleryCell: View {
    let asset: PHAsset
    let number: Int?
    let isResume: Bool
    @State private var image: UIImage?

    var body: some View {
        Color(uiColor: .secondarySystemFill)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .clipped()
            .overlay {
                if number != nil {
                    Rectangle().strokeBorder(Color.accentColor, lineWidth: 3)
                }
            }
            .overlay(alignment: .topTrailing) {
                ZStack {
                    Circle()
                        .fill(number != nil ? Color.accentColor : Color.black.opacity(0.18))
                    Circle()
                        .strokeBorder(.white, lineWidth: 1.5)
                    if let number {
                        Text("\(number)")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 24, height: 24)
                .padding(5)
            }
            .overlay(alignment: .bottomTrailing) {
                if asset.mediaType == .video {
                    HStack(spacing: 3) {
                        Image(systemName: "video.fill")
                        Text(VideoRules.durationText(asset.duration))
                    }
                    .font(.caption2.weight(.heavy).monospacedDigit())
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 2)
                    .padding(5)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if isResume {
                    Text("Last added")
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.accentColor, in: Capsule())
                        .padding(4)
                }
            }
            .contentShape(Rectangle())
            .task(id: asset.localIdentifier) {
                image = await GalleryThumbnails.image(asset)
            }
    }
}

/// Nahledy do mrizky. Pozadavek se pri rychlem scrollovani zrusi, at se tisice nahledu nehromadi.
enum GalleryThumbnails {
    private static let manager = PHCachingImageManager()

    @MainActor static func image(_ asset: PHAsset) async -> UIImage? {
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        let side = 110 * UIScreen.main.scale
        let box = RequestBox()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                box.id = manager.requestImage(for: asset, targetSize: CGSize(width: side, height: side),
                                              contentMode: .aspectFill, options: options) { image, info in
                    // Nahled nizsi kvality chodi napred, pockat na konecny (nebo na chybu / zruseni).
                    if (info?[PHImageResultIsDegradedKey] as? Bool) == true { return }
                    if box.claim() { continuation.resume(returning: image) }
                }
            }
        } onCancel: {
            box.cancel(manager)
        }
    }

    private final class RequestBox: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        var id: PHImageRequestID = PHInvalidImageRequestID
        func claim() -> Bool { lock.withLock { if done { return false }; done = true; return true } }
        func cancel(_ manager: PHImageManager) {
            let request = lock.withLock { id }
            if request != PHInvalidImageRequestID { manager.cancelImageRequest(request) }
        }
    }
}

/// Vybrane fotky z galerie jako soubory pro appku. Original (i z iCloudu) vcetne polohy, ta se pouzije
/// jen na porovnani s pinem a nikam se neuklada (`PhotoStore` uklada kopii bez metadat).
enum GalleryExport {
    /// Original fotky a jeho typ (pripona souboru).
    static func original(_ assetID: String) async -> (data: Data, ext: String, location: CLLocationCoordinate2D?, date: Date?)? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetID], options: nil).firstObject else { return nil }
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .highQualityFormat
        options.version = .current
        let result: (Data, String?)? = await withCheckedContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, uti, _, _ in
                continuation.resume(returning: data.map { ($0, uti) })
            }
        }
        guard let (data, uti) = result else { return nil }
        let ext = uti.flatMap { UTType($0)?.preferredFilenameExtension } ?? "jpg"
        return (data, ext, asset.location?.coordinate, asset.creationDate)
    }

    /// Video z galerie pro prehrani a export (i z iCloudu). Nil, kdyz to nejde.
    static func avAsset(_ assetID: String) async -> AVAsset? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetID], options: nil).firstObject,
              asset.mediaType == .video else { return nil }
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .highQualityFormat
        options.version = .current
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, _ in
                continuation.resume(returning: avAsset)
            }
        }
    }

    /// Orezany klip videa (`VideoClip`, 8 s, 720p, bez zvuku a polohy) a poloha a datum z galerie
    /// (poloha jen na porovnani s pinem a pro novy spot, do souboru videa se nedostane).
    static func clip(_ pick: GalleryPick) async -> (file: URL, location: CLLocationCoordinate2D?, date: Date?)? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [pick.assetID], options: nil).firstObject,
              let avAsset = await avAsset(pick.assetID) else { return nil }
        let duration = (try? await avAsset.load(.duration).seconds) ?? asset.duration
        guard let file = await VideoClip.make(from: avAsset, range: VideoRules.window(start: pick.videoStart ?? 0, duration: duration)) else { return nil }
        return (file, asset.location?.coordinate, asset.creationDate)
    }

    /// Fotka nebo video pro novy spot. Spot jde zalozit i z videa s polohou, stejne jako z fotky.
    static func newSpotPhoto(_ pick: GalleryPick) async -> NewSpotPhoto? {
        guard pick.isVideo else { return await newSpotPhoto(pick.assetID) }
        guard let clip = await clip(pick) else { return nil }
        if clip.location != nil { PhotoLocationGuide.noteLocatedPhoto() }
        return NewSpotPhoto(file: clip.file, thumbnail: PhotoLocation.thumbnail(of: clip.file), coordinate: clip.location,
                            date: clip.date, origin: .camera)
    }

    /// Fotka pro novy spot (docasna kopie originalu, jako z PhotosPickeru).
    static func newSpotPhoto(_ assetID: String) async -> NewSpotPhoto? {
        guard let original = await original(assetID) else { return nil }
        let file = NewSpotPhoto.tempFolder.appendingPathComponent("\(UUID().uuidString).\(original.ext)")
        guard (try? original.data.write(to: file)) != nil else { return nil }
        var photo = await NewSpotPhoto.read(file: file)
        // Poloha z galerie, kdyz ji soubor nema v EXIF (treba upravena fotka).
        if photo.coordinate == nil, let location = original.location {
            photo = NewSpotPhoto(file: photo.file, thumbnail: photo.thumbnail, coordinate: location,
                                 date: photo.date ?? original.date, origin: photo.origin)
            PhotoLocationGuide.noteLocatedPhoto()
        }
        return photo
    }

    /// Fotka k ulozenemu spotu (karta): ulozena pres `PhotoStore`, poloha jen na porovnani s pinem.
    static func save(_ picks: [GalleryPick]) async -> [PhotoImport.Saved] {
        var saved: [PhotoImport.Saved] = []
        for pick in picks {
            // Video (od verze 1.1): orezany klip se ulozi jako video s plakatem.
            if pick.isVideo {
                guard let clip = await clip(pick) else { continue }
                let id = await Task.detached(priority: .userInitiated) { PhotoStore.saveVideo(clipAt: clip.file) }.value
                VideoClip.discard(clip.file)
                if let id { saved.append(PhotoImport.Saved(id: id, coordinate: clip.location)) }
                continue
            }
            let assetID = pick.assetID
            guard let original = await original(assetID) else { continue }
            let result = await Task.detached(priority: .userInitiated) { () -> PhotoImport.Saved? in
                guard let id = PhotoStore.save(imageData: original.data) else { return nil }
                let exif = CGImageSourceCreateWithData(original.data as CFData, nil).flatMap { PhotoLocation.coordinate(in: $0) }
                return PhotoImport.Saved(id: id, coordinate: exif ?? original.location)
            }.value
            if let result {
                if result.coordinate != nil { PhotoLocationGuide.noteLocatedPhoto() }
                saved.append(result)
            }
        }
        return saved
    }
}
