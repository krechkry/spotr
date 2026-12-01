import SwiftUI
import CryptoKit

// Profilovka (2026-12-01, build 11). Krystof: "Prosim bud moznost dat si profilovku nebo misto ni
// pouzit ikonku typka co jede na tom vehicle co si uzivatel vybral."
//
// Vychozi je postava na hlavnim sportu (`rider-<sport>` z `design/generate_icons.py`). Vlastni fotka
// je volitelna, ulozena v telefonu a v mem iCloudu (zaznam Profile, pole `avatar`), takze ji vidim
// jen ja na svych zarizenich. Komunita (verejna databaze) vidi vzdy ikonku jezdce: verejne fotky
// lidi by potrebovaly moderaci.

/// Moje profilovka v kruhu: vlastni fotka, nebo postava na hlavnim sportu.
struct RiderAvatar: View {
    var size: CGFloat = 64
    private var sync: CloudSync { .shared }
    private var photo: ProfilePhoto { .shared }

    var body: some View {
        Group {
            if let image = photo.image {
                Image(uiImage: image)
                    .resizable()
                    .allowedDynamicRange(.standard)
                    .scaledToFill()
            } else {
                RiderIcon(sport: sync.sports.first ?? .bmx, size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.black.opacity(0.06), lineWidth: 1))
        .accessibilityHidden(true)
    }
}

/// Postava na sportu v barevnem kruhu (vychozi profilovka, i pro ostatni jezdce).
struct RiderIcon: View {
    let sport: Sport
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            Circle().fill(SpotrColors.box.opacity(0.12))
            Image("rider-\(sport.rawValue)")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .foregroundStyle(SpotrColors.box)
                .frame(width: size * 0.8, height: size * 0.8)
                .offset(y: -size * 0.02)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Moje profilovka v telefonu (soubor) a kdy se naposled zmenila (kvuli iCloudu z vic zarizeni).
@MainActor @Observable
final class ProfilePhoto {
    static let shared = ProfilePhoto()

    private(set) var image: UIImage?
    /// Otisk souboru (prazdny = bez fotky). Kdyz se zmeni, profil se nahraje znovu.
    private(set) var hash: String

    @ObservationIgnored private let defaults = UserDefaults.standard

    private enum Keys {
        static let hash = "profile.photoHash"
        static let date = "profile.photoDate"
    }

    /// Fotka je v iCloudu (po smazani v telefonu se musi smazat i tam).
    nonisolated static let syncedKey = "profile.photoSynced"

    /// Velikost ulozene fotky (ctverec).
    static let side: CGFloat = 512

    private init() {
        hash = UserDefaults.standard.string(forKey: Keys.hash) ?? ""
        if !hash.isEmpty, let data = try? Data(contentsOf: Self.fileURL) {
            image = UIImage(data: data)
        } else {
            hash = ""
        }
    }

    nonisolated static var fileURL: URL {
        let folder = URL.applicationSupportDirectory.appending(path: "Profile", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "photo.jpg")
    }

    var date: Date { defaults.object(forKey: Keys.date) as? Date ?? .distantPast }

    /// Soubor pro iCloud, kdyz fotka je.
    var uploadURL: URL? { hash.isEmpty ? nil : Self.fileURL }

    /// Nova fotka z vyberu (uz oriznuta do ctverce).
    func set(_ picked: UIImage) {
        guard let data = Self.squareJPEG(picked) else { return }
        store(data, date: Date())
        CloudSync.shared.scheduleScan()
    }

    func remove() {
        try? FileManager.default.removeItem(at: Self.fileURL)
        image = nil
        hash = ""
        defaults.removeObject(forKey: Keys.hash)
        defaults.set(Date(), forKey: Keys.date)
        CloudSync.shared.scheduleScan()
    }

    /// Fotka z iCloudu (z jineho zarizeni). Nil = v iCloudu smazana.
    func applyRemote(_ data: Data?, date: Date) {
        guard date > self.date else { return }
        if let data {
            guard Self.hash(of: data) != hash else { return }
            store(data, date: date)
        } else if !hash.isEmpty {
            try? FileManager.default.removeItem(at: Self.fileURL)
            image = nil
            hash = ""
            defaults.removeObject(forKey: Keys.hash)
            defaults.set(date, forKey: Keys.date)
        }
    }

    private func store(_ data: Data, date: Date) {
        guard (try? data.write(to: Self.fileURL, options: .atomic)) != nil, let loaded = UIImage(data: data) else { return }
        image = loaded
        hash = Self.hash(of: data)
        defaults.set(hash, forKey: Keys.hash)
        defaults.set(date, forKey: Keys.date)
    }

    /// Ctverec `side` x `side` jako JPEG (profilovka i obrazek crew).
    static func squareJPEG(_ picked: UIImage) -> Data? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        let square = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            picked.draw(in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        return square.jpegData(compressionQuality: 0.85)
    }

    nonisolated static func hash(of data: Data) -> String {
        SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined()
    }
}
