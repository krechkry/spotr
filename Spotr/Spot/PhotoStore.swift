import UIKit
import ImageIO
import UniformTypeIdentifiers

/// Fotky spotu jako soubory v telefonu (ne v databazi), ve slozce `Application Support/SpotPhotos`.
///
/// Kazda fotka ma dve kopie: zmensenou na delsi stranu 1600 px a nahled 300 px.
/// Obe vznikaji nove prekreslenim, takze v nich nejsou zadna metadata z originalu (hlavne GPS).
enum PhotoStore {
    static let fullSize: CGFloat = 1600
    static let thumbSize: CGFloat = 300

    enum Variant { case full, thumb }

    static let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("SpotPhotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static func url(for id: String, _ variant: Variant) -> URL {
        folder.appendingPathComponent(variant == .full ? "\(id).jpg" : "\(id)-thumb.jpg")
    }

    /// Verejna kopie fotky vedle originalu (od 2026-12-02): presne ta, co je ve verejne databazi
    /// (1200 px, rozmazane obliceje). Jen v telefonu, do iCloudu ani crew nejde (`PublicCopy`).
    static func publicURL(for id: String, _ variant: Variant) -> URL {
        folder.appendingPathComponent(variant == .full ? "\(id)-public.jpg" : "\(id)-public-thumb.jpg")
    }

    static func hasPublicCopy(_ id: String) -> Bool {
        FileManager.default.fileExists(atPath: publicURL(for: id, .full).path)
    }

    /// Smaze verejne kopie (original zustava), napr. po zruseni zverejneni.
    static func deletePublicCopies(_ ids: [String]) {
        for id in ids {
            try? FileManager.default.removeItem(at: publicURL(for: id, .full))
            try? FileManager.default.removeItem(at: publicURL(for: id, .thumb))
            if VideoRules.isVideo(id) { try? FileManager.default.removeItem(at: publicVideoURL(id)) }
        }
    }

    /// Ulozi fotku z libovolnych dat obrazku (JPEG, HEIC, PNG...). Vraci id fotky, nebo nil, kdyz to neni obrazek.
    /// - Parameter imported: fotka z importovane mapy (od 2026-12-05 se pocita jako fotka spotu, jen ne pro parovani s galerii).
    static func save(imageData: Data, imported: Bool = false) -> String? {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil) else { return nil }
        return save(source, imported: imported)
    }

    /// Ulozi fotku ze souboru (napr. docasna kopie z vyberu fotek nebo ze sdileni).
    /// Orezany klip videa (`VideoClip`, od verze 1.1) se ulozi jako video s plakatem.
    /// Fotka, u ktere jezdec filtr prebil uz pri pridani (`PhotoGate.overrule(newPhotos:)`), si to pamatuje i ulozena.
    static func save(imageAt url: URL) -> String? {
        let id: String?
        if VideoRules.isVideoFile(url) {
            id = saveVideo(clipAt: url)
        } else {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            id = save(source, imported: false)
        }
        if let id, PhotoGate.isOverruled(newPhoto: url) {
            PhotoFacts.markOverruled([id])
            #if DEBUG
            // `-addNotSpot`: filtr fotku "zablokoval" (jen predstirane), at to plati i pri zverejneni.
            if ProcessInfo.processInfo.arguments.contains("-addNotSpot") { PhotoFacts.store(.blocked(.home), for: id) }
            #endif
        }
        return id
    }

    private static func save(_ source: CGImageSource, imported: Bool) -> String? {
        guard let full = downscaled(source, maxPixels: fullSize),
              let thumb = downscaled(source, maxPixels: thumbSize),
              let fullData = jpeg(full, quality: 0.82),
              let thumbData = jpeg(thumb, quality: 0.75)
        else { return nil }
        let id = UUID().uuidString
        do {
            try fullData.write(to: url(for: id, .full), options: .atomic)
            try thumbData.write(to: url(for: id, .thumb), options: .atomic)
        } catch {
            delete([id])
            return nil
        }
        // Screenshot a obrazek bez fotoaparatu jdou poznat jen z originalu (ulozena kopie metadata nema):
        // zapamatovat si to pro komunitu.
        switch origin(source) {
        case .screenshot: PhotoFacts.markScreenshot(id)
        case .noCamera: PhotoFacts.markNoCamera(id)
        case .camera: break
        }
        PhotoFacts.markOrigin(id, imported: imported)
        return id
    }

    /// Odkud fotka je podle metadat originalu (`PhotoOrigin`, `ScreenshotHint`). Bez metadat vubec: bez fotoaparatu.
    static func origin(_ source: CGImageSource) -> PhotoOrigin {
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] ?? [:]
        let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any]
        let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        let width = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
        let height = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        let exposure = [kCGImagePropertyExifExposureTime, kCGImagePropertyExifFNumber, kCGImagePropertyExifISOSpeedRatings]
            .contains { exif?[$0] != nil }
        return PhotoOrigin.classify(
            userComment: exif?[kCGImagePropertyExifUserComment] as? String,
            cameraMake: tiff?[kCGImagePropertyTIFFMake] as? String,
            cameraModel: tiff?[kCGImagePropertyTIFFModel] as? String,
            hasExposure: exposure,
            width: width, height: height
        )
    }

    /// Fotky ve verejne databazi jsou mensi (kvuli limitum CloudKitu, asi 200 az 300 kB).
    static let publicSize: CGFloat = 1200

    /// Zmensena kopie ulozene fotky do souboru (bez metadat). Vraci false, kdyz fotka v telefonu neni.
    static func writeCopy(_ id: String, maxPixels: CGFloat, quality: CGFloat, to target: URL) -> Bool {
        guard let source = CGImageSourceCreateWithURL(url(for: id, .full) as CFURL, nil),
              let image = downscaled(source, maxPixels: maxPixels),
              let data = jpeg(image, quality: quality)
        else { return false }
        return (try? data.write(to: target, options: .atomic)) != nil
    }

    static func delete(_ ids: [String]) {
        PhotoFacts.forget(ids)
        for id in ids {
            try? FileManager.default.removeItem(at: url(for: id, .full))
            try? FileManager.default.removeItem(at: url(for: id, .thumb))
            if VideoRules.isVideo(id) { try? FileManager.default.removeItem(at: videoURL(id)) }
        }
        deletePublicCopies(ids)
    }

    /// Fotka je v telefonu (u fotek z iCloudu muze chvili trvat, nez se stahne).
    static func exists(_ id: String) -> Bool {
        FileManager.default.fileExists(atPath: url(for: id, .full).path)
    }

    /// Fotka stazena z iCloudu (uz je zmensena a bez metadat, jen se zkopiruje).
    static func replace(_ id: String, _ variant: Variant, with file: URL) {
        let target = url(for: id, variant)
        try? FileManager.default.removeItem(at: target)
        try? FileManager.default.copyItem(at: file, to: target)
    }

    static func load(_ id: String, _ variant: Variant) -> UIImage? {
        UIImage(contentsOfFile: url(for: id, variant).path)
    }

    /// Nacte fotku tak, jak se ma ukazat (`PhotoShown`): verejnou kopii, kdyz je v telefonu, jinak original.
    static func load(_ id: String, _ variant: Variant, shown: PhotoShown) -> UIImage? {
        if shown != .original, let copy = UIImage(contentsOfFile: publicURL(for: id, variant).path) { return copy }
        return load(id, variant)
    }

    /// Zmenseni pres ImageIO: setri pamet u velkych fotek a rovnou otoci fotku podle orientace.
    private static func downscaled(_ source: CGImageSource, maxPixels: CGFloat) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// JPEG bez metadat: do cile se zapise jen obraz, zadne EXIF ani GPS.
    private static func jpeg(_ image: CGImage, quality: CGFloat) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }
}
