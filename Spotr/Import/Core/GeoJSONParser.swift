import Foundation

/// Cte GeoJSON: body, vice bodu a plochy (bod uprostred). Cary se preskoci.
/// Zvladne i "Ulozena mista" z Google Takeout (vlastnosti `Title`, `location.name`, `Google Maps URL`).
enum GeoJSONParser {
    struct Result {
        var title: String
        var places: [ImportedPlace]
        var skipped: Int
    }

    static func parse(_ data: Data) -> Result? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String
        else { return nil }
        var places: [ImportedPlace] = []
        var skipped = 0
        let title = (json["name"] as? String) ?? (json["title"] as? String) ?? ""

        func handle(feature: [String: Any]) {
            let props = feature["properties"] as? [String: Any] ?? [:]
            let points = positions(feature["geometry"] as? [String: Any])
            var coords = points
            if coords.isEmpty || coords.allSatisfy({ !GeoMath.isValid($0.0, $0.1) }) {
                // Takeout: nekdy chybi geometrie, ale v odkazu je poloha
                let url = string(props, ["Google Maps URL", "google_maps_url", "url"]) ?? ""
                if let c = ImportText.coordinate(in: url) { coords = [(c.lat, c.lon)] }
            }
            let valid = coords.filter { GeoMath.isValid($0.0, $0.1) }
            guard !valid.isEmpty else {
                skipped += 1
                return
            }
            let location = props["location"] as? [String: Any] ?? [:]
            let name = string(props, ["name", "Name", "title", "Title", "nazev", "název", "label"])
                ?? string(location, ["name", "Business Name"]) ?? ""
            var note = string(props, ["description", "Description", "desc", "note", "notes", "Note", "popis", "comment"]) ?? ""
            note = ImportText.cleanDescription(note).text
            if note.isEmpty, let address = string(location, ["address", "Address"]) { note = address }
            let layer = string(props, ["folder", "layer", "category", "kategorie", "group", "list", "vrstva"]) ?? ""
            let hint = string(props, ["type", "typ", "kind", "druh"]) ?? ""
            let color = string(props, ["marker-color", "color", "colour", "barva"]).flatMap(normalizeColor)
            var photos: [URL] = []
            for key in ["photo", "photos", "image", "images", "img", "foto", "gx_media_links"] {
                for link in strings(props[key]) where link.lowercased().hasPrefix("http") {
                    if let url = URL(string: link), !photos.contains(url) { photos.append(url) }
                }
            }
            for (i, c) in valid.enumerated() {
                places.append(ImportedPlace(
                    name: valid.count > 1 && !name.isEmpty ? "\(name) \(i + 1)" : name,
                    note: note,
                    latitude: c.0,
                    longitude: c.1,
                    layer: layer,
                    colorHex: color,
                    photoURLs: Array(photos.prefix(10)),
                    typeHint: hint
                ))
            }
        }

        switch type {
        case "FeatureCollection":
            for f in json["features"] as? [[String: Any]] ?? [] { handle(feature: f) }
        case "Feature":
            handle(feature: json)
        default:
            handle(feature: ["geometry": json])
        }
        return Result(title: title, places: places, skipped: skipped)
    }

    /// Body geometrie jako (lat, lon). Plocha = jeden bod uprostred, cara = nic.
    private static func positions(_ geometry: [String: Any]?) -> [(Double, Double)] {
        guard let g = geometry, let type = g["type"] as? String else { return [] }
        let coords = g["coordinates"]
        switch type {
        case "Point":
            return position(coords).map { [$0] } ?? []
        case "MultiPoint":
            return (coords as? [Any] ?? []).compactMap(position)
        case "Polygon":
            let ring = ((coords as? [Any])?.first as? [Any] ?? []).compactMap(position)
            return KMLParser.centroid(ring).map { [$0] } ?? []
        case "MultiPolygon":
            let ring = (((coords as? [Any])?.first as? [Any])?.first as? [Any] ?? []).compactMap(position)
            return KMLParser.centroid(ring).map { [$0] } ?? []
        case "GeometryCollection":
            return (g["geometries"] as? [[String: Any]] ?? []).flatMap { positions($0) }
        default:
            return []
        }
    }

    /// GeoJSON pozice je [lon, lat].
    private static func position(_ any: Any?) -> (Double, Double)? {
        guard let a = any as? [Any], a.count >= 2,
              let lon = (a[0] as? NSNumber)?.doubleValue, let lat = (a[1] as? NSNumber)?.doubleValue
        else { return nil }
        return (lat, lon)
    }

    private static func string(_ dict: [String: Any], _ keys: [String]) -> String? {
        for k in keys {
            if let s = dict[k] as? String, !s.trimmingCharacters(in: .whitespaces).isEmpty {
                return s.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if let n = dict[k] as? NSNumber { return n.stringValue }
        }
        return nil
    }

    private static func strings(_ any: Any?) -> [String] {
        if let s = any as? String { return s.split(whereSeparator: { $0 == " " || $0 == "," || $0 == "\n" }).map(String.init) }
        if let a = any as? [Any] { return a.flatMap { strings($0) } }
        return []
    }

    /// "#e8413a", "e8413a", "#E41" -> "E8413A"
    static func normalizeColor(_ s: String) -> String? {
        var hex = s.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).uppercased()
        if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
        guard hex.count == 6, hex.allSatisfy(\.isHexDigit) else { return nil }
        return hex
    }
}
