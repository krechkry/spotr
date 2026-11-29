import Foundation

/// Cte CSV (i z ceskeho Excelu se strednikem a desetinnou carkou). Sloupce pozna podle nazvu:
/// lat/latitude/sirka a lon/lng/longitude/delka, nebo jeden sloupec se souradnicemi ("50.08, 14.42",
/// WKT, odkaz na Google mapy). Bez hlavicky zkusi najit dva sloupce s cisly, ktere vypadaji jako poloha.
enum CSVParser {
    struct Result {
        var places: [ImportedPlace]
        var skipped: Int
    }

    struct Columns: Equatable {
        var lat: Int?
        var lon: Int?
        var combined: Int?
        var url: Int?
        var name: Int?
        var note: Int?
        var layer: Int?
        var type: Int?
        var color: Int?
        var photo: Int?

        var hasPosition: Bool { (lat != nil && lon != nil) || combined != nil || url != nil }
    }

    static func parse(_ data: Data) -> Result? {
        guard let text = ImportText.decode(data) else { return nil }
        return parse(text: text)
    }

    static func parse(text: String) -> Result? {
        let delimiter = detectDelimiter(text)
        let rows = self.rows(text, delimiter: delimiter).filter { !$0.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty } }
        guard rows.count >= 1 else { return nil }

        var columns = detectColumns(header: rows[0])
        var body = Array(rows.dropFirst())
        if !columns.hasPosition {
            // Bez hlavicky: hledame dva ciselne sloupce v rozsahu polohy.
            guard let guess = guessNumericColumns(rows) else { return nil }
            columns = guess
            body = rows
        }

        var places: [ImportedPlace] = []
        var skipped = 0
        let width = body == rows ? 0 : rows[0].count
        for var row in body {
            // Neuzavreny odkaz s carkami (".../@50.08,14.42,17z") rozdeli bunku: zbytek patri do posledniho sloupce.
            if width > 0, row.count > width {
                row = Array(row[..<(width - 1)]) + [row[(width - 1)...].joined(separator: String(delimiter))]
            }
            func cell(_ i: Int?) -> String {
                guard let i, i < row.count else { return "" }
                return row[i].trimmingCharacters(in: .whitespacesAndNewlines)
            }
            var coord: (lat: Double, lon: Double)?
            if let la = ImportText.number(cell(columns.lat)), let lo = ImportText.number(cell(columns.lon)), GeoMath.isValid(la, lo) {
                coord = (la, lo)
            }
            if coord == nil { coord = ImportText.coordinate(in: cell(columns.combined)) }
            if coord == nil { coord = ImportText.coordinate(in: cell(columns.url)) }
            guard let c = coord else {
                skipped += 1
                continue
            }
            var photos: [URL] = []
            for link in cell(columns.photo).split(whereSeparator: { $0 == " " || $0 == "," || $0 == "|" }) {
                if link.lowercased().hasPrefix("http"), let url = URL(string: String(link)) { photos.append(url) }
            }
            places.append(ImportedPlace(
                name: cell(columns.name),
                note: ImportText.cleanDescription(cell(columns.note)).text,
                latitude: c.lat,
                longitude: c.lon,
                layer: cell(columns.layer),
                colorHex: GeoJSONParser.normalizeColor(cell(columns.color)),
                photoURLs: Array(photos.prefix(10)),
                typeHint: cell(columns.type)
            ))
        }
        return Result(places: places, skipped: skipped)
    }

    // MARK: Sloupce

    private static let latNames: Set<String> = ["lat", "latitude", "y", "sirka", "zemepisnasirka", "gpslat", "gpslatitude", "latdd", "breite", "ycoord"]
    private static let lonNames: Set<String> = ["lon", "lng", "long", "longitude", "x", "delka", "zemepisnadelka", "gpslon", "gpslng", "gpslongitude", "londd", "lange", "xcoord"]
    private static let combinedNames: Set<String> = ["coordinates", "coordinate", "coords", "coord", "gps", "souradnice", "souradnicegps", "location", "poloha", "wkt", "latlon", "latlng", "latlong", "position", "geometry", "point", "misto"]
    private static let urlNames: Set<String> = ["url", "link", "odkaz", "googlemapsurl", "mapsurl", "googlemaps", "mapa"]
    private static let nameNames: Set<String> = ["name", "title", "nazev", "jmeno", "spot", "label", "nazevspotu", "placename", "nadpis"]
    private static let noteNames: Set<String> = ["description", "desc", "note", "notes", "popis", "poznamka", "poznamky", "comment", "komentar", "details", "info"]
    private static let layerNames: Set<String> = ["folder", "layer", "category", "kategorie", "group", "skupina", "list", "seznam", "vrstva", "slozka"]
    private static let typeNames: Set<String> = ["type", "typ", "kind", "druh", "obstacle", "prekazka"]
    private static let colorNames: Set<String> = ["color", "colour", "barva", "markercolor"]
    private static let photoNames: Set<String> = ["photo", "photos", "image", "images", "img", "foto", "fotka", "fotky", "picture", "obrazek"]

    static func detectColumns(header: [String]) -> Columns {
        var c = Columns()
        for (i, raw) in header.enumerated() {
            let k = ImportText.key(raw)
            func take(_ slot: inout Int?, _ names: Set<String>) -> Bool {
                guard slot == nil, names.contains(k) else { return false }
                slot = i
                return true
            }
            if take(&c.lat, latNames) || take(&c.lon, lonNames) || take(&c.combined, combinedNames) || take(&c.url, urlNames)
                || take(&c.name, nameNames) || take(&c.note, noteNames) || take(&c.layer, layerNames)
                || take(&c.type, typeNames) || take(&c.color, colorNames) || take(&c.photo, photoNames) { continue }
            // Volnejsi shoda: "Latitude (WGS84)", "lng_dd" apod.
            if c.lat == nil, k.hasPrefix("lat"), !k.contains("lon"), !k.contains("lng") { c.lat = i }
            else if c.lon == nil, k.hasPrefix("lon") || k.hasPrefix("lng") { c.lon = i }
        }
        return c
    }

    private static func guessNumericColumns(_ rows: [[String]]) -> Columns? {
        let sample = Array(rows.prefix(50))
        let width = sample.map(\.count).max() ?? 0
        var candidates: [(index: Int, maxAbs: Double)] = []
        for i in 0..<width {
            let values = sample.compactMap { i < $0.count ? ImportText.number($0[i]) : nil }
            guard values.count >= max(1, sample.count * 8 / 10) else { continue }
            let maxAbs = values.map { abs($0) }.max() ?? 0
            // Poloha ma desetinna mista, cele cislo (id, pocet) neni souradnice.
            let fractional = values.filter { $0 != $0.rounded() }.count
            guard maxAbs <= 180, fractional >= values.count / 2 else { continue }
            candidates.append((i, maxAbs))
        }
        guard candidates.count >= 2 else {
            // Jeden sloupec "lat, lon" v jedne bunce
            for i in 0..<width {
                let hits = sample.filter { i < $0.count && ImportText.coordinate(in: $0[i]) != nil }.count
                if hits >= max(1, sample.count * 8 / 10) { return Columns(combined: i) }
            }
            return nil
        }
        let a = candidates[0], b = candidates[1]
        // Kdyz jeden sloupec presahuje 90, musi to byt delka.
        if a.maxAbs > 90 && b.maxAbs <= 90 { return Columns(lat: b.index, lon: a.index) }
        return Columns(lat: a.index, lon: b.index)
    }

    // MARK: Cteni radku

    static func detectDelimiter(_ text: String) -> Character {
        let firstLine = text.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? text
        var counts: [Character: Int] = [",": 0, ";": 0, "\t": 0]
        var inQuotes = false
        for ch in firstLine {
            if ch == "\"" { inQuotes.toggle() }
            if !inQuotes, counts[ch] != nil { counts[ch]! += 1 }
        }
        if counts["\t"]! > 0 && counts["\t"]! >= counts[","]! && counts["\t"]! >= counts[";"]! { return "\t" }
        return counts[";"]! > counts[","]! ? ";" : ","
    }

    /// CSV podle RFC 4180: uvozovky, zdvojene uvozovky, nove radky uvnitr bunky.
    static func rows(_ text: String, delimiter: Character) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var iterator = text.makeIterator()
        var pending: Character? = nil
        while let ch = pending ?? iterator.next() {
            pending = nil
            if inQuotes {
                if ch == "\"" {
                    if let next = iterator.next() {
                        if next == "\"" { field.append("\"") } else { inQuotes = false; pending = next }
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(ch)
                }
            } else if ch == "\"" && field.isEmpty {
                inQuotes = true
            } else if ch == delimiter {
                row.append(field)
                field = ""
            } else if ch == "\n" || ch == "\r\n" || ch == "\r" {
                row.append(field)
                rows.append(row)
                row = []
                field = ""
            } else {
                field.append(ch)
            }
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }
}
