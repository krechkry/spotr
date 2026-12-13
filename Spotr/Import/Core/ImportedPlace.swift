import Foundation

/// Jedno misto nactene ze souboru nebo odkazu, jeste neulozene jako spot.
struct ImportedPlace: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var note: String = ""
    var latitude: Double
    var longitude: Double
    /// Vrstva nebo slozka z puvodni mapy (My Maps vrstva, kategorie v CSV...). Prazdne = bez vrstvy.
    var layer: String = ""
    /// Barva pinu v puvodni mape jako "RRGGBB" (velkymi pismeny), nil = bez barvy.
    var colorHex: String? = nil
    /// Fotky na webu (stahnou se po importu na pozadi).
    var photoURLs: [URL] = []
    /// Fotky primo v souboru (cesty uvnitr KMZ).
    var embeddedPhotos: [String] = []
    /// Dalsi text, podle ktereho jde odhadnout typ (napr. `<type>` v GPX nebo sloupec "typ" v CSV).
    var typeHint: String = ""

    /// Skupina pro prevod na typy: stejna vrstva a stejna barva.
    var groupKey: String { "\(layer)|\(colorHex ?? "")" }
}

enum ImportFormat: String {
    case kml, kmz, gpx, geojson, csv, googleList

    var label: String {
        switch self {
        case .kml: "KML"
        case .kmz: "KMZ"
        case .gpx: "GPX"
        case .geojson: "GeoJSON"
        case .csv: "CSV"
        case .googleList: String(localized: "Google Maps list")
        }
    }
}

/// Vysledek nacteni jednoho souboru nebo odkazu.
struct ImportBatch {
    /// Jmeno mapy nebo souboru.
    var title: String
    var format: ImportFormat
    var places: [ImportedPlace]
    /// Kolik polozek se preskocilo (bez polohy, cary, trasy).
    var skipped: Int = 0
    /// Soubory uvnitr KMZ (fotky), podle cesty.
    var archive: [String: Data] = [:]
    /// Odkaz, ze ktereho import prisel (nebo nil u souboru).
    var sourceURL: String? = nil
    /// Jmeno souboru (u importu ze souboru).
    var fileName: String? = nil
    /// Neoficialni cesta, kterou muze Google kdykoli rozbit.
    var isExperimental = false

    /// Citelny popis zdroje pro spot, treba "Google My Maps: Prague street spots".
    var sourceLabel: String {
        switch format {
        case .googleList: String(localized: "Google Maps list: \(title)")
        case .kml, .kmz: sourceURL != nil ? "Google My Maps: \(title)" : "\(format.label): \(title)"
        default: "\(format.label): \(title)"
        }
    }

    /// Najde fotku v archivu KMZ (cesta muze byt relativni nebo jen jmeno souboru).
    func embeddedData(_ path: String) -> Data? {
        if let data = archive[path] { return data }
        let clean = path.removingPercentEncoding ?? path
        if let data = archive[clean] { return data }
        let last = (clean as NSString).lastPathComponent.lowercased()
        return archive.first { ($0.key as NSString).lastPathComponent.lowercased() == last }?.value
    }
}

enum ImportError: LocalizedError, Equatable {
    case notRecognized
    case noPlaces
    case noCoordinates(String)
    case notALink
    /// Odkaz do map, ale neda se z nej zjistit poloha (od 2026-12-09).
    case noPlace
    case privateMap
    case download(String)
    case googleList(String)

    var errorDescription: String? {
        switch self {
        case .notRecognized:
            String(localized: "I can't read this file. I can read KML, KMZ, GPX, GeoJSON and CSV with coordinates.")
        case .noPlaces:
            String(localized: "The file has no places with coordinates.")
        case .noCoordinates(let detail):
            detail
        case .notALink:
            String(localized: "This doesn't look like a map link. Paste a link to My Maps, a shared list from Google Maps, or a single place from Google Maps or Apple Maps.")
        case .noPlace:
            String(localized: "Couldn't find where this place is. In Google Maps or Apple Maps, open the place, tap Share and copy the link. Coordinates like 50.0875, 14.4213 work too.")
        case .privateMap:
            String(localized: "The map isn't public. In My Maps, share it with \"Anyone with the link\", or export it as KMZ and open the file.")
        case .download(let detail):
            String(localized: "Couldn't download the map: \(detail)")
        case .googleList(let detail):
            detail
        }
    }
}

/// Pomocne funkce pro polohu.
enum GeoMath {
    /// Vzdalenost dvou bodu v metrech (na kratke vzdalenosti staci rovinna aproximace).
    static func meters(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let r = 6_371_000.0
        let x = (lon2 - lon1) * .pi / 180 * cos((lat1 + lat2) / 2 * .pi / 180)
        let y = (lat2 - lat1) * .pi / 180
        return (x * x + y * y).squareRoot() * r
    }

    /// Je to rozumna poloha? (0,0 byva chybejici hodnota.)
    static func isValid(_ lat: Double, _ lon: Double) -> Bool {
        lat.isFinite && lon.isFinite && abs(lat) <= 90 && abs(lon) <= 180 && !(lat == 0 && lon == 0)
    }
}
