import AVFoundation
import ImageIO
import CoreLocation

/// Videa spotu jako soubory vedle fotek (od verze 1.1). Video ma v `PhotoStore` i plakat (prvni snimek)
/// jako fotku se stejnym id (`full` a `thumb`), takze nahledy, pin a starsi verze appky ukazou aspon ten.
///
/// - original `<id>.mp4`: muj telefon, muj iCloud a crew (orezany 8 s, 720p, bez zvuku a polohy)
/// - verejna kopie `<id>-public.mp4`: stejne video s rozmazanymi obliceji, presne to, co je ve verejne databazi
extension PhotoStore {
    static func videoURL(_ id: String) -> URL {
        folder.appendingPathComponent("\(id).\(VideoRules.fileExtension)")
    }

    static func publicVideoURL(_ id: String) -> URL {
        folder.appendingPathComponent("\(id)-public.\(VideoRules.fileExtension)")
    }

    static func hasVideo(_ id: String) -> Bool {
        FileManager.default.fileExists(atPath: videoURL(id).path)
    }

    /// Video, ktere se ma prehrat (`PhotoShown` jako u fotek): verejna kopie, kdyz je v telefonu, jinak original.
    static func videoFile(_ id: String, shown: PhotoShown) -> URL? {
        let fm = FileManager.default
        if shown != .original, fm.fileExists(atPath: publicVideoURL(id).path) { return publicVideoURL(id) }
        return fm.fileExists(atPath: videoURL(id).path) ? videoURL(id) : nil
    }

    /// Ulozi orezany klip (`VideoClip`) jako video spotu s plakatem. Klip se presune (je to docasna kopie).
    /// Vraci id videa, nebo nil, kdyz klip nebo plakat chybi.
    static func saveVideo(clipAt clip: URL) -> String? {
        let poster = VideoClip.posterURL(for: clip)
        guard FileManager.default.fileExists(atPath: clip.path),
              let source = CGImageSourceCreateWithURL(poster as CFURL, nil) else { return nil }
        let id = VideoRules.newID()
        guard savePoster(source, id: id) else { return nil }
        do {
            try? FileManager.default.removeItem(at: videoURL(id))
            try FileManager.default.copyItem(at: clip, to: videoURL(id))
        } catch {
            delete([id])
            return nil
        }
        PhotoFacts.markOrigin(id, imported: false)
        return id
    }

    /// Plakat videa do `full` a `thumb` (bez metadat, prekresleny).
    static func savePoster(_ source: CGImageSource, id: String) -> Bool {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: thumbSize,
        ]
        guard let full = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              VideoExporter.writePoster(full, to: url(for: id, .full)),
              VideoExporter.writePoster(thumb, to: url(for: id, .thumb))
        else { return false }
        return true
    }

    /// Video stazene z iCloudu nebo z verejne databaze (uz orezane, jen se zkopiruje).
    static func replaceVideo(_ id: String, with file: URL, asPublicCopy: Bool = false) {
        let target = asPublicCopy ? publicVideoURL(id) : videoURL(id)
        try? FileManager.default.removeItem(at: target)
        try? FileManager.default.copyItem(at: file, to: target)
    }

    /// Verejna kopie videa: obliceje a hlavy postav rozmazane v kazdem snimku (`FaceBlur`), jinak stejne.
    /// Plakat verejne kopie je jeji prvni snimek. Vraci false, kdyz original v telefonu neni.
    static func makePublicVideo(_ id: String, debugRegions: [CGRect]? = nil) async -> Bool {
        guard hasVideo(id) else { return false }
        let fm = FileManager.default
        let temp = fm.temporaryDirectory.appending(path: "public-\(UUID().uuidString).\(VideoRules.fileExtension)")
        defer { try? fm.removeItem(at: temp) }
        guard let result = try? await VideoExporter.export(asset: AVURLAsset(url: videoURL(id)), range: nil, to: temp,
                                                            blurFaces: true, debugRegions: debugRegions)
        else { return false }
        try? fm.removeItem(at: publicVideoURL(id))
        guard (try? fm.moveItem(at: temp, to: publicVideoURL(id))) != nil else { return false }
        if let poster = result.poster {
            _ = VideoExporter.writePoster(poster, to: publicURL(for: id, .full))
            let small = publicURL(for: id, .thumb)
            if let source = CGImageSourceCreateWithURL(publicURL(for: id, .full) as CFURL, nil),
               let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                   kCGImageSourceCreateThumbnailFromImageAlways: true,
                   kCGImageSourceThumbnailMaxPixelSize: thumbSize,
               ] as CFDictionary) {
                _ = VideoExporter.writePoster(thumb, to: small)
            }
        }
        return true
    }
}

/// Orezany klip pred ulozenim ke spotu (docasny soubor v `NewSpotPhoto.tempFolder`) s plakatem vedle.
enum VideoClip {
    static func posterURL(for clip: URL) -> URL {
        clip.deletingPathExtension().appendingPathExtension("poster.jpg")
    }

    /// Vyexportuje usek videa do docasneho klipu s plakatem. Nil, kdyz export selze.
    static func make(from asset: AVAsset, range: ClosedRange<Double>?) async -> URL? {
        let clip = NewSpotPhoto.tempFolder.appendingPathComponent("\(UUID().uuidString).\(VideoRules.fileExtension)")
        do {
            let result = try await VideoExporter.export(asset: asset, range: range, to: clip)
            guard let poster = result.poster, VideoExporter.writePoster(poster, to: posterURL(for: clip)) else {
                discard(clip)
                return nil
            }
            return clip
        } catch {
            print("Video export failed: \(error)")
            discard(clip)
            return nil
        }
    }

    static func discard(_ clip: URL) {
        try? FileManager.default.removeItem(at: clip)
        try? FileManager.default.removeItem(at: posterURL(for: clip))
    }

    /// Poloha z metadat videa (jen soubor z Macu v Debug, v galerii je poloha u videa primo).
    static func location(of asset: AVAsset) async -> CLLocationCoordinate2D? {
        let items = (try? await asset.load(.metadata)) ?? []
        for item in items where item.commonKey == .commonKeyLocation || item.identifier == .quickTimeMetadataLocationISO6709 {
            if let text = try? await item.load(.stringValue), let found = VideoRules.parseISO6709(text) {
                return CLLocationCoordinate2D(latitude: found.latitude, longitude: found.longitude)
            }
        }
        return nil
    }

    #if DEBUG
    /// Videa ze slozky na Macu jako by se vybrala v galerii (`-addVideos`, `-editAddPhotos`), orezana od
    /// `-videoStart <s>` (jinak od zacatku). Jen zkouseni v simulatoru.
    static func clips(fromFolder folder: URL) async -> [(file: URL, location: CLLocationCoordinate2D?)] {
        let args = ProcessInfo.processInfo.arguments
        let start = args.firstIndex(of: "-videoStart").flatMap { $0 + 1 < args.count ? Double(args[$0 + 1]) : nil } ?? 0
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter(VideoRules.isVideoFile)
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        var result: [(URL, CLLocationCoordinate2D?)] = []
        for file in files {
            let asset = AVURLAsset(url: file)
            let duration = (try? await asset.load(.duration).seconds) ?? 0
            if let clip = await make(from: asset, range: VideoRules.window(start: start, duration: duration)) {
                result.append((clip, await location(of: asset)))
            }
        }
        return result
    }
    #endif
}
