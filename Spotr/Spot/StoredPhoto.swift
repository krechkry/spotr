import SwiftUI
import PhotosUI

/// Fotka spotu nactena ze souboru mimo hlavni vlakno, aby se karta neskubala.
struct StoredPhoto: View {
    let id: String
    var variant: PhotoStore.Variant = .full
    @State private var image: UIImage?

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
            .task(id: id) {
                let id = id, variant = variant
                let loaded = await Task.detached(priority: .userInitiated) {
                    PhotoStore.load(id, variant)
                }.value
                withAnimation(.easeOut(duration: 0.15)) { image = loaded }
            }
            .accessibilityLabel("Fotka spotu")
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
