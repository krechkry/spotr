import SwiftUI
import PhotosUI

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
    static func save(_ items: [PhotosPickerItem]) async -> [String] {
        var ids: [String] = []
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
            let id = await Task.detached(priority: .userInitiated) {
                PhotoStore.save(imageData: data)
            }.value
            if let id { ids.append(id) }
        }
        return ids
    }
}
