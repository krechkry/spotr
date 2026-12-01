import SwiftUI
import PhotosUI
import SwiftData
import CloudKit

// Obrazek crew (2026-12-01, po buildu 12). Krystof: "Crews by mely mit svuj obrazek."
//
// Fotka z galerie oriznuta do kruhu (stejny orez jako profilovka). Lezi v telefonu jako soubor a v iCloudu
// jako asset `image` u zaznamu Crew ve sdilene zone, takze ji vidi vsichni clenove. Menit ji muze kazdy
// clen (zona crew je pro cleny zapisovatelna, stejne jako seznamy). Pri soubezne zmene vyhrava novejsi
// (`imageDate`). Bez fotky oranzova ikonka crew.

/// Soubory obrazku crew v telefonu.
@MainActor
enum CrewImage {
    nonisolated static func url(for id: UUID) -> URL {
        let folder = URL.applicationSupportDirectory.appending(path: "CrewImages", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "\(id.uuidString).jpg")
    }

    private static var cache: [String: UIImage] = [:]

    /// Obrazek crew, nebo nil (bez fotky). Cte `imageHash`, takze se zobrazeni obnovi samo.
    static func image(for crew: SpotCrew) -> UIImage? {
        let hash = crew.imageHash
        guard !hash.isEmpty else { return nil }
        let key = "\(crew.id.uuidString)-\(hash)"
        if let image = cache[key] { return image }
        guard let data = try? Data(contentsOf: url(for: crew.id)), let image = UIImage(data: data) else { return nil }
        cache[key] = image
        return image
    }

    /// Nova fotka z vyberu (uz oriznuta do ctverce). Odesle se do iCloudu s ostatnimi zmenami crew.
    static func set(_ picked: UIImage, for crew: SpotCrew, in context: ModelContext) {
        guard let data = ProfilePhoto.squareJPEG(picked), store(data, for: crew) else { return }
        crew.imageDate = Date()
        try? context.save()
    }

    static func remove(from crew: SpotCrew, in context: ModelContext) {
        deleteFile(for: crew.id)
        crew.imageHash = ""
        crew.imageDate = Date()
        try? context.save()
    }

    @discardableResult
    static func store(_ data: Data, for crew: SpotCrew) -> Bool {
        guard UIImage(data: data) != nil, (try? data.write(to: url(for: crew.id), options: .atomic)) != nil else { return false }
        crew.imageHash = ProfilePhoto.hash(of: data)
        return true
    }

    static func deleteFile(for id: UUID) {
        try? FileManager.default.removeItem(at: url(for: id))
    }

    /// Obrazek ze zaznamu Crew z iCloudu, kdyz je novejsi nez muj (bez `imageDate` = nikdo ho nemenil).
    static func merge(_ record: CKRecord, into crew: SpotCrew) {
        guard let remoteDate = record["imageDate"] as? Date, remoteDate > (crew.imageDate ?? .distantPast) else { return }
        if let url = (record["image"] as? CKAsset)?.fileURL, let data = try? Data(contentsOf: url) {
            guard store(data, for: crew) else { return }
        } else {
            deleteFile(for: crew.id)
            crew.imageHash = ""
        }
        crew.imageDate = remoteDate
    }

    /// Pole obrazku do zaznamu Crew. Posila se, jen kdyz nekdo obrazek nekdy nastavil, at crew bez
    /// obrazku jde ulozit i se schematem bez techto poli.
    static func write(_ crew: SpotCrew, to record: CKRecord) {
        guard let date = crew.imageDate else { return }
        if crew.imageHash.isEmpty {
            record["image"] = nil
        } else if FileManager.default.fileExists(atPath: url(for: crew.id).path) {
            record["image"] = CKAsset(fileURL: url(for: crew.id))
        } else {
            return
        }
        record["imageDate"] = date
    }
}

/// Obrazek crew v kruhu, nebo oranzova ikonka crew.
struct CrewAvatar: View {
    let crew: SpotCrew
    var size: CGFloat = 30

    var body: some View {
        if let image = CrewImage.image(for: crew) {
            Image(uiImage: image)
                .resizable()
                .allowedDynamicRange(.standard)
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(Color.black.opacity(0.06), lineWidth: 1))
                .accessibilityHidden(true)
        } else {
            CrewIcon(size: size)
        }
    }
}

/// Obrazek nahore v detailu crew: vybrat z galerie, oriznout, nebo vratit ikonku.
struct CrewImageSection: View {
    let crew: SpotCrew
    @Environment(\.modelContext) private var context
    @State private var item: PhotosPickerItem?
    @State private var picked: PickedImage?

    var body: some View {
        Section {
            HStack(spacing: 16) {
                CrewAvatar(crew: crew, size: 76)
                VStack(alignment: .leading, spacing: 10) {
                    PhotosPicker(selection: $item, matching: .images, photoLibrary: .shared()) {
                        Text(crew.imageHash.isEmpty ? "Choose a crew photo" : "Change photo")
                            .font(.subheadline.weight(.semibold))
                    }
                    if !crew.imageHash.isEmpty {
                        Button("Remove photo", role: .destructive) { CrewImage.remove(from: crew, in: context) }
                            .font(.subheadline)
                    }
                }
                .buttonStyle(.borderless)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
        } footer: {
            Text("Everyone in the crew sees the photo and can change it.")
        }
        .onChange(of: item) { _, new in
            guard let new else { return }
            Task {
                if let data = try? await new.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    picked = PickedImage(image: AvatarCropper.standard(image))
                }
                item = nil
            }
        }
        .fullScreenCover(item: $picked) { picked in
            AvatarCropper(image: picked.image) { cropped in
                if let cropped { CrewImage.set(cropped, for: crew, in: context) }
                self.picked = nil
            }
        }
    }
}
