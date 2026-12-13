import SwiftUI
import PhotosUI
import CoreLocation
import UniformTypeIdentifiers
import ImageIO

/// Fotka, ze ktere vznika novy spot: docasna kopie souboru, nahled a poloha z fotky (kdyz ji ma).
///
/// Docasna kopie je original vcetne GPS, proto se po ulozeni nebo zruseni hned maze.
/// Ke spotu se uklada jen nove prekreslena kopie bez metadat (`PhotoStore`).
struct NewSpotPhoto {
    let file: URL
    let thumbnail: UIImage?
    let coordinate: CLLocationCoordinate2D?
    /// Kdy byla fotka vyfocena (jen k serazeni vic fotek).
    var date: Date? = nil
    /// Odkud fotka je podle metadat originalu: fotak, screenshot, nebo obrazek bez udaju fotoaparatu.
    var origin: PhotoOrigin = .camera

    /// Screenshot podle metadat (nema smysl radit "zapni polohu").
    var isScreenshot: Bool { origin == .screenshot }

    /// Docasna slozka pro fotky, ze kterych se zrovna dela spot.
    static let tempFolder: URL = {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("NewSpot", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    /// Precte nahled a polohu z fotky na disku (mimo hlavni vlakno).
    static func read(file: URL) async -> NewSpotPhoto {
        await Task.detached(priority: .userInitiated) {
            let photo = NewSpotPhoto(
                file: file,
                thumbnail: PhotoLocation.thumbnail(of: file),
                coordinate: PhotoLocation.coordinate(in: file),
                date: PhotoLocation.captureDate(in: file),
                origin: CGImageSourceCreateWithURL(file as CFURL, nil).map(PhotoStore.origin) ?? .camera
            )
            // Fotka s polohou: poloha u fotek je zapnuta, tip "Zapni polohu" neni potreba.
            if photo.coordinate != nil { PhotoLocationGuide.noteLocatedPhoto() }
            return photo
        }.value
    }

    /// Nacte fotku z vyberu fotek jako soubor (`loadFileRepresentation`), aby zustala EXIF poloha.
    static func load(_ item: PhotosPickerItem) async -> NewSpotPhoto? {
        guard let picked = try? await item.loadTransferable(type: PickedImageFile.self) else { return nil }
        return await read(file: picked.url)
    }

    /// Smaze docasnou kopii originalu.
    func discard() {
        if VideoRules.isVideoFile(file) { VideoClip.discard(file) } else { try? FileManager.default.removeItem(at: file) }
    }

    /// Spot z videa (od verze 1.1): `file` je orezany klip, nahled jeho plakat, poloha z galerie.
    var isVideo: Bool { VideoRules.isVideoFile(file) }

    /// Smaze vsechny zapomenute docasne kopie (treba po padu appky).
    static func cleanTempFolder() {
        guard let files = try? FileManager.default.contentsOfDirectory(at: tempFolder, includingPropertiesForKeys: nil) else { return }
        for file in files { try? FileManager.default.removeItem(at: file) }
    }
}

/// Fotka z PhotosPickeru jako soubor. Soubor od systemu plati jen chvili, proto se hned kopiruje.
struct PickedImageFile: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .image) { received in
            let ext = received.file.pathExtension.isEmpty ? "jpg" : received.file.pathExtension
            let target = NewSpotPhoto.tempFolder.appendingPathComponent("\(UUID().uuidString).\(ext)")
            try FileManager.default.copyItem(at: received.file, to: target)
            return PickedImageFile(url: target)
        }
    }
}
