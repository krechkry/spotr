import Foundation
import ImageIO
import CoreLocation
import UIKit

/// Cteni polohy (GPS) a nahledu z fotky pres ImageIO. Pouziva appka i Share Extension.
///
/// Poloha z fotky slouzi jen k tomu, kam se na zacatku priblizi mapa. Do ulozene kopie fotky
/// se nedostane (viz `PhotoStore`), ulozi se jen poloha spotu, kterou uzivatel potvrdi.
enum PhotoLocation {
    /// Poloha z EXIF GPS, nebo nil, kdyz ve fotce neni (screenshot, vypnuta poloha, odstranena pri sdileni).
    static func coordinate(in source: CGImageSource) -> CLLocationCoordinate2D? {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any],
              let lat = number(gps[kCGImagePropertyGPSLatitude]),
              let lon = number(gps[kCGImagePropertyGPSLongitude])
        else { return nil }
        let latRef = (gps[kCGImagePropertyGPSLatitudeRef] as? String)?.uppercased()
        let lonRef = (gps[kCGImagePropertyGPSLongitudeRef] as? String)?.uppercased()
        let coordinate = CLLocationCoordinate2D(
            latitude: latRef == "S" ? -abs(lat) : lat,
            longitude: lonRef == "W" ? -abs(lon) : lon
        )
        // Nuly bez polohy zapisuji nektere appky misto prazdne hodnoty.
        guard CLLocationCoordinate2DIsValid(coordinate), !(coordinate.latitude == 0 && coordinate.longitude == 0) else { return nil }
        return coordinate
    }

    static func coordinate(in url: URL) -> CLLocationCoordinate2D? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return coordinate(in: source)
    }

    /// Kdy byla fotka vyfocena (EXIF DateTimeOriginal), nebo nil. Jen k serazeni fotek.
    static func captureDate(in url: URL) -> Date? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String
        else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: text)
    }

    /// Maly nahled fotky (spravne otoceny), bez nacitani cele fotky do pameti.
    static func thumbnail(of url: URL, maxPixels: CGFloat = 360) -> UIImage? {
        // Orezany klip videa (od verze 1.1): nahled z plakatu vedle nej (`VideoClip.posterURL`).
        var url = url
        if ["mp4", "mov", "m4v"].contains(url.pathExtension.lowercased()) {
            url = url.deletingPathExtension().appendingPathExtension("poster.jpg")
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    private static func number(_ value: Any?) -> Double? {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s) }
        return nil
    }
}

/// Predavani fotek ze Share Extension do appky pres sdilenou slozku App Group.
///
/// Extension polozi fotky do `Inbox/<cas>-<id>/` (jedna slozka = jedno sdileni, i kdyz je fotek vic)
/// a otevre appku odkazem `spotr://shared`. Appka si slozku vezme (presune k sobe) a otevre
/// pridani spotu. Kdyz se appku otevrit nepodari, fotky v `Inbox/` pockaji do dalsiho otevreni.
enum SharedInbox {
    static let appGroup = "group.cz.krechler.spotr"
    static let openURL = URL(string: "spotr://shared")!

    /// Slozka `Inbox/` ve sdilenem kontejneru, nebo nil, kdyz App Group neni k dispozici (chybi podpis).
    static var folder: URL? {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else { return nil }
        let url = container.appendingPathComponent("Inbox", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Zkopiruje fotky z jednoho sdileni do schranky (poradi zustava). Vraci false, kdyz to nejde.
    @discardableResult
    static func put(_ files: [URL]) -> Bool {
        guard let folder, !files.isEmpty else { return false }
        let fm = FileManager.default
        // Napred do docasne slozky a az pak prejmenovat, at si appka nevezme napul zkopirovane sdileni.
        let name = "\(Date().timeIntervalSince1970)-\(UUID().uuidString)"
        let temp = folder.appendingPathComponent(".\(name)", isDirectory: true)
        do {
            try fm.createDirectory(at: temp, withIntermediateDirectories: true)
            for (i, file) in files.enumerated() {
                let ext = file.pathExtension.isEmpty ? "jpg" : file.pathExtension
                try fm.copyItem(at: file, to: temp.appendingPathComponent(String(format: "%04d.%@", i, ext)))
            }
            try fm.moveItem(at: temp, to: folder.appendingPathComponent(name, isDirectory: true))
            return true
        } catch {
            try? fm.removeItem(at: temp)
            return false
        }
    }

    /// Odkaz nebo text ze sdileni (od 2026-12-09): jeden soubor `.txt` misto fotek.
    static let textExtension = "txt"
    /// Nejdelsi predavany text (sdileni mista je par radku).
    static let maxTextLength = 2000

    /// Polozi do schranky text nebo odkaz ze sdileni. Vraci false, kdyz to nejde.
    @discardableResult
    static func put(text: String) -> Bool {
        let trimmed = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxTextLength))
        guard !trimmed.isEmpty else { return false }
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).\(textExtension)")
        guard (try? trimmed.write(to: temp, atomically: true, encoding: .utf8)) != nil else { return false }
        defer { try? FileManager.default.removeItem(at: temp) }
        return put([temp])
    }

    /// Text ze sdileni, kdyz sdileni neni fotka, ale odkaz nebo text.
    static func text(in files: [URL]) -> String? {
        guard files.count == 1, let file = files.first, file.pathExtension.lowercased() == textExtension,
              let text = try? String(contentsOf: file, encoding: .utf8)
        else { return nil }
        return text
    }

    /// Vezme nejnovejsi sdileni ze schranky: presune jeho fotky do `destination` a vrati je v poradi.
    /// Starsi sdileni (treba z prerusenych pokusu) smaze, aby se schranka neplnila.
    static func takeNewest(into destination: URL) -> [URL] {
        let fm = FileManager.default
        guard let folder,
              let entries = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil),
              !entries.isEmpty
        else { return [] }
        // Slozky zacinajici teckou se teprve kopiruji.
        let ready = entries.filter { !$0.lastPathComponent.hasPrefix(".") }
        let sorted = ready.sorted { $0.lastPathComponent > $1.lastPathComponent }
        guard let newest = sorted.first else { return [] }
        for old in sorted.dropFirst() { try? fm.removeItem(at: old) }

        var isFolder: ObjCBool = false
        fm.fileExists(atPath: newest.path, isDirectory: &isFolder)
        // Starsi verze extension davala jednu fotku primo do `Inbox/`.
        let files = isFolder.boolValue
            ? ((try? fm.contentsOfDirectory(at: newest, includingPropertiesForKeys: nil)) ?? [])
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            : [newest]
        var taken: [URL] = []
        for file in files {
            let target = destination.appendingPathComponent("\(UUID().uuidString).\(file.pathExtension)")
            if (try? fm.moveItem(at: file, to: target)) != nil { taken.append(target) }
        }
        try? fm.removeItem(at: newest)
        return taken
    }
}
