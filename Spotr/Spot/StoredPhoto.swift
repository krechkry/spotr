import SwiftUI
import PhotosUI
import ImageIO
import CoreLocation

/// Fotka spotu nactena ze souboru mimo hlavni vlakno, aby se karta neskubala.
struct StoredPhoto: View {
    let id: String
    var variant: PhotoStore.Variant = .full
    /// Original, nebo verejna kopie s rozmazanymi obliceji (`Spot.photoShown`).
    var shown: PhotoShown = .original
    @State private var image: UIImage?
    /// Pro jakou fotku a verzi je `image` nactena (hotovo = uz se nema nic menit).
    @State private var loadedKey: String?

    private var key: String { "\(id)|\(shown)" }

    var body: some View {
        Color(uiColor: .secondarySystemFill)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipped()
            // Video (od verze 1.1): plakat se znackou, video samo hraje jen na karte a v prohlizeci (`SpotVideo`).
            .overlay(alignment: variant == .thumb ? .bottomTrailing : .bottomLeading) {
                if VideoRules.isVideo(id) {
                    VideoBadge(compact: variant == .thumb)
                        .padding(variant == .thumb ? 5 : 10)
                }
            }
            // Fotka z iCloudu muze dorazit pozdeji: po kazde stazene fotce se zkusi nacist znovu.
            .task(id: "\(key)|\(loadedKey == key ? 0 : CloudSync.shared.photoRevision + Community.shared.photoRevision)") {
                guard loadedKey != key else { return }
                let id = id, variant = variant, shown = shown
                let (loaded, isPublic) = await Task.detached(priority: .userInitiated) { () -> (UIImage?, Bool) in
                    let isPublic = shown != .original && PhotoStore.hasPublicCopy(id)
                    return (PhotoStore.load(id, variant, shown: shown), isPublic)
                }.value
                withAnimation(.easeOut(duration: 0.15)) { image = loaded }
                if loaded == nil {
                    // Fotka verejneho spotu se stahuje az pri prvnim zobrazeni.
                    Community.shared.requestPhoto(id, variant)
                } else if shown == .publicCopy && !isPublic {
                    // Zatim original, rozmazana verejna kopie se stahne (zverejneno z jineho telefonu).
                    Community.shared.requestPublicCopy(id, variant, shown: shown)
                } else {
                    loadedKey = key
                }
            }
            .accessibilityLabel(VideoRules.isVideo(id) ? "Spot video" : "Spot photo")
    }
}

/// Nacte vybrane fotky z PhotosPickeru a ulozi je pres `PhotoStore`. Vraci id ulozenych fotek.
/// PhotosPicker bezi mimo appku, takze appka nepotrebuje pristup ke galerii.
enum PhotoImport {
    /// Ulozena fotka a poloha z originalu (jen na porovnani s pinem, nikam se neuklada).
    struct Saved {
        let id: String
        let coordinate: CLLocationCoordinate2D?
    }

    static func save(_ items: [PhotosPickerItem]) async -> [String] {
        await saveWithLocation(items).map(\.id)
    }

    static func saveWithLocation(_ items: [PhotosPickerItem]) async -> [Saved] {
        var saved: [Saved] = []
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
            let result = await Task.detached(priority: .userInitiated) { () -> Saved? in
                guard let id = PhotoStore.save(imageData: data) else { return nil }
                let source = CGImageSourceCreateWithData(data as CFData, nil)
                let coordinate = source.flatMap { PhotoLocation.coordinate(in: $0) }
                if coordinate != nil { PhotoLocationGuide.noteLocatedPhoto() }
                return Saved(id: id, coordinate: coordinate)
            }.value
            if let result { saved.append(result) }
        }
        return saved
    }

    #if DEBUG
    /// Fotky ze slozky na Macu jako by se vybraly (`-editAddPhotos <slozka>`, jen zkouseni v simulatoru).
    static func save(folder: String) async -> [Saved] {
        let url = URL(fileURLWithPath: folder)
        let files = ((try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? [])
            .filter { ["jpg", "jpeg", "png", "heic"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        var saved = await Task.detached(priority: .userInitiated) {
            files.compactMap { file -> Saved? in
                guard let id = PhotoStore.save(imageAt: file) else { return nil }
                return Saved(id: id, coordinate: PhotoLocation.coordinate(in: file))
            }
        }.value
        // Videa ze stejne slozky (od verze 1.1), orezana jako v galerii.
        for clip in await VideoClip.clips(fromFolder: url) {
            if let id = PhotoStore.saveVideo(clipAt: clip.file) { saved.append(Saved(id: id, coordinate: clip.location)) }
            VideoClip.discard(clip.file)
        }
        return saved
    }
    #endif
}

/// Otazka "Fotka je odjinud, sedi pin?" (fotka s polohou dal nez 1 km od spotu).
struct FarPhotoQuestion: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
}

extension View {
    /// Upozorneni na fotku odjinud: posunout pin / spot na misto fotky, nebo pokracovat. Nic se nezakazuje.
    func farPhotoAlert(_ question: Binding<FarPhotoQuestion?>, moveTitle: LocalizedStringKey, move: @escaping (CLLocationCoordinate2D) -> Void, keep: @escaping () -> Void = {}) -> some View {
        alert("The photo is from somewhere else. Is the pin right?", isPresented: Binding(get: { question.wrappedValue != nil }, set: { if !$0 { question.wrappedValue = nil } }), presenting: question.wrappedValue) { q in
            Button(moveTitle) { move(q.coordinate) }
            Button("Keep it like this", role: .cancel) { keep() }
        } message: { _ in
            Text("The photo was taken more than 1 km from the pin.")
        }
    }
}
