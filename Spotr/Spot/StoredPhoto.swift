import SwiftUI
import PhotosUI
import ImageIO
import CoreLocation

/// Fotka spotu nactena ze souboru mimo hlavni vlakno, aby se karta neskubala.
struct StoredPhoto: View {
    let id: String
    var variant: PhotoStore.Variant = .full
    @State private var image: UIImage?
    /// Pro jakou fotku je `image` nactena.
    @State private var loadedID: String?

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
            // Fotka z iCloudu muze dorazit pozdeji: po kazde stazene fotce se zkusi nacist znovu.
            .task(id: "\(id)|\(loadedID == id ? 0 : CloudSync.shared.photoRevision + Community.shared.photoRevision)") {
                guard loadedID != id else { return }
                let id = id, variant = variant
                let loaded = await Task.detached(priority: .userInitiated) {
                    PhotoStore.load(id, variant)
                }.value
                withAnimation(.easeOut(duration: 0.15)) { image = loaded }
                if loaded != nil {
                    loadedID = id
                } else {
                    // Fotka verejneho spotu se stahuje az pri prvnim zobrazeni.
                    Community.shared.requestPhoto(id, variant)
                }
            }
            .accessibilityLabel("Spot photo")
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
                if coordinate != nil { PhotoLocationGuide.noteLocatedPhoto(date: nil) }
                return Saved(id: id, coordinate: coordinate)
            }.value
            if let result { saved.append(result) }
        }
        return saved
    }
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
