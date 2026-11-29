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

    /// Maly nahled fotky (spravne otoceny), bez nacitani cele fotky do pameti.
    static func thumbnail(of url: URL, maxPixels: CGFloat = 360) -> UIImage? {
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
/// Extension zkopiruje fotku do `Inbox/` a otevre appku odkazem `spotr://shared`.
/// Appka si fotku vezme (presune k sobe) a otevre dolazovani pinu. Kdyz se appku otevrit
/// nepodari, fotka v `Inbox/` pocka a appka si ji vezme pri dalsim otevreni.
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

    /// Zkopiruje fotku do schranky. Vraci false, kdyz to nejde.
    @discardableResult
    static func put(_ file: URL) -> Bool {
        guard let folder else { return false }
        let ext = file.pathExtension.isEmpty ? "jpg" : file.pathExtension
        let target = folder.appendingPathComponent("\(Date().timeIntervalSince1970)-\(UUID().uuidString).\(ext)")
        do {
            try FileManager.default.copyItem(at: file, to: target)
            return true
        } catch {
            return false
        }
    }

    /// Vezme nejnovejsi fotku ze schranky: presune ji do `destination` slozky a vrati novou cestu.
    /// Starsi fotky (treba z prerusenych pokusu) smaze, aby se schranka neplnila.
    static func takeNewest(into destination: URL) -> URL? {
        guard let folder,
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil),
              !files.isEmpty
        else { return nil }
        let sorted = files.sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in sorted.dropFirst() { try? FileManager.default.removeItem(at: old) }
        let newest = sorted[0]
        let target = destination.appendingPathComponent(newest.lastPathComponent)
        do {
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: newest, to: target)
            return target
        } catch {
            try? FileManager.default.removeItem(at: newest)
            return nil
        }
    }
}
