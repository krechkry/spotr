import Foundation

/// Cte KML (Google My Maps, Google Earth). Prochazi XML postupne (`XMLParser`), takze zvladne
/// i velke mapy bez velke pameti.
///
/// Bere: nazev, popis (HTML na text, obrazky na fotky), polohu bodu, vrstvu (slozku),
/// barvu pinu ze stylu a fotky z `gx_media_links`. Plochy se prevedou na bod uprostred, cary a trasy se preskoci.
final class KMLParser: NSObject, XMLParserDelegate {
    struct Result {
        var title: String
        var places: [ImportedPlace]
        var skipped: Int
    }

    static func parse(_ data: Data, archive: [String: Data] = [:]) -> Result? {
        let delegate = KMLParser()
        delegate.archive = archive
        let parser = XMLParser(data: data)
        parser.shouldProcessNamespaces = false
        parser.shouldResolveExternalEntities = false
        parser.delegate = delegate
        let ok = parser.parse()
        guard delegate.sawKML else { return nil }
        if !ok && delegate.raw.isEmpty { return nil }
        return delegate.finish()
    }

    // MARK: Stav cteni

    private var archive: [String: Data] = [:]
    private var sawKML = false
    private var path: [String] = []
    private var text = ""

    private var documentName: String?
    /// Jmena otevrenych slozek (vrstev), posledni je nejbliz.
    private var folderNames: [String?] = []

    /// id stylu -> barva "RRGGBB"
    private var styleColors: [String: String] = [:]
    /// id StyleMap -> id stylu pro "normal"
    private var styleMaps: [String: String] = [:]
    private var currentStyleID: String?
    private var currentStyleMapID: String?
    private var pairKey = ""
    private var pairStyle = ""
    private var iconColor: String?
    private var otherColor: String?

    private struct RawPlacemark {
        var name = ""
        var description = ""
        var styleURL = ""
        var inlineColor: String?
        var layer = ""
        var point: (Double, Double)?
        var polygon: [(Double, Double)] = []
        var hasLine = false
        var media: [String] = []
        var extra: [(String, String)] = []
    }

    private var current: RawPlacemark?
    private var dataName: String?
    private var raw: [RawPlacemark] = []

    private var element: String { path.last ?? "" }
    private var parent: String { path.count > 1 ? path[path.count - 2] : "" }

    private static func local(_ name: String) -> String {
        if let i = name.lastIndex(of: ":") { return String(name[name.index(after: i)...]) }
        return name
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        let el = Self.local(name)
        path.append(el)
        text = ""
        switch el {
        case "kml":
            sawKML = true
        case "Document" where !sawKML:
            sawKML = true
        case "Folder":
            folderNames.append(nil)
        case "Style":
            if current == nil {
                currentStyleID = attributes["id"]
            }
            iconColor = nil
            otherColor = nil
        case "StyleMap":
            currentStyleMapID = attributes["id"]
        case "Pair":
            pairKey = ""
            pairStyle = ""
        case "Placemark":
            current = RawPlacemark()
            current?.layer = folderNames.compactMap { $0 }.last ?? ""
        case "Data":
            dataName = attributes["name"]
        case "SimpleData":
            dataName = attributes["name"]
        case "LineString", "Track", "MultiTrack":
            if current != nil, !path.contains("Polygon") { current?.hasLine = true }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let s = String(data: CDATABlock, encoding: .utf8) { text += s }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let el = Self.local(name)
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parentEl = parent

        switch el {
        case "name":
            if current != nil, parentEl == "Placemark" {
                current?.name = value
            } else if parentEl == "Folder", !folderNames.isEmpty {
                folderNames[folderNames.count - 1] = value
            } else if parentEl == "Document", documentName == nil {
                documentName = value
            }
        case "description":
            if current != nil, parentEl == "Placemark" { current?.description = text }
        case "styleUrl":
            if current != nil, parentEl == "Placemark" {
                current?.styleURL = value
            } else if parentEl == "Pair" {
                pairStyle = value
            }
        case "key":
            if parentEl == "Pair" { pairKey = value }
        case "Pair":
            if let id = currentStyleMapID, pairKey == "normal" {
                styleMaps[id] = pairStyle.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            }
        case "StyleMap":
            currentStyleMapID = nil
        case "color":
            if let rgb = Self.rgb(fromKML: value) {
                if parentEl == "IconStyle" { iconColor = rgb } else if otherColor == nil { otherColor = rgb }
            }
        case "Style":
            let color = iconColor ?? otherColor
            if current != nil {
                current?.inlineColor = color
            } else if let id = currentStyleID, let color {
                styleColors[id] = color
            }
            currentStyleID = nil
        case "coordinates":
            if current != nil {
                let coords = Self.coordinates(value)
                if path.contains("Polygon") {
                    if path.contains("outerBoundaryIs"), current?.polygon.isEmpty == true { current?.polygon = coords }
                } else if path.contains("Point") {
                    if current?.point == nil, let first = coords.first { current?.point = first }
                }
            }
        case "coord":
            // gx:Track - trasa, preskakuje se
            break
        case "value":
            if current != nil, let n = dataName {
                appendData(name: n, value: value)
            }
        case "SimpleData":
            if current != nil, let n = dataName { appendData(name: n, value: value) }
            dataName = nil
        case "Data":
            dataName = nil
        case "Placemark":
            if let p = current { raw.append(p) }
            current = nil
        case "Folder":
            if !folderNames.isEmpty { folderNames.removeLast() }
        default:
            break
        }
        path.removeLast()
        text = ""
    }

    private func appendData(name: String, value: String) {
        guard !value.isEmpty else { return }
        if name == "gx_media_links" {
            current?.media += value.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init)
        } else {
            current?.extra.append((name, value))
        }
    }

    // MARK: Vysledek

    private func finish() -> Result {
        var places: [ImportedPlace] = []
        var skipped = 0
        for p in raw {
            guard let c = p.point ?? Self.centroid(p.polygon), GeoMath.isValid(c.0, c.1) else {
                skipped += 1
                continue
            }
            let (lat, lon) = c
            let cleaned = ImportText.cleanDescription(p.description)
            var note = cleaned.text
            let skipKeys: Set<String> = ["name", "nazev", "description", "popis"]
            for (k, v) in p.extra where !skipKeys.contains(ImportText.key(k)) && !note.contains(v) && v != p.name {
                note += (note.isEmpty ? "" : "\n") + "\(k): \(v)"
            }
            var remote: [URL] = []
            var embedded: [String] = []
            for link in cleaned.images + p.media {
                let l = link.trimmingCharacters(in: .whitespaces)
                if l.lowercased().hasPrefix("http"), let url = URL(string: l) {
                    if !remote.contains(url) { remote.append(url) }
                } else if !l.isEmpty, !embedded.contains(l) {
                    embedded.append(l)
                }
            }
            places.append(ImportedPlace(
                name: p.name.isEmpty ? "" : ImportText.decodeEntities(p.name),
                note: note,
                latitude: lat,
                longitude: lon,
                layer: p.layer,
                colorHex: p.inlineColor ?? color(forStyle: p.styleURL),
                photoURLs: Array(remote.prefix(10)),
                embeddedPhotos: Array(embedded.prefix(10))
            ))
        }
        return Result(title: documentName ?? "", places: places, skipped: skipped)
    }

    /// Barva podle odkazu na styl. My Maps ma barvu i ve jmenu stylu ("icon-1899-E65100"), to je zaloha.
    private func color(forStyle url: String) -> String? {
        guard !url.isEmpty else { return nil }
        let id = url.components(separatedBy: "#").last ?? url
        let target = styleMaps[id] ?? id
        let fromStyle = styleColors[target] ?? styleColors[id]
        if let fromStyle, fromStyle != "FFFFFF" { return fromStyle }
        if let m = ImportText.firstGroups(#"-([0-9A-Fa-f]{6})(?:-nodesc)?(?:-normal|-highlight)?$"#, in: id) {
            return m[0].uppercased()
        }
        return fromStyle
    }

    /// KML barva je "aabbggrr", vraci "RRGGBB".
    static func rgb(fromKML s: String) -> String? {
        let hex = s.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).uppercased()
        guard hex.count == 8, hex.allSatisfy(\.isHexDigit) else { return nil }
        let c = Array(hex)
        return String([c[6], c[7], c[4], c[5], c[2], c[3]])
    }

    /// "lon,lat[,alt] lon,lat..." -> [(lat, lon)]
    static func coordinates(_ s: String) -> [(Double, Double)] {
        s.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" || $0 == "\r" }).compactMap { tuple in
            let parts = tuple.split(separator: ",")
            guard parts.count >= 2, let lon = Double(parts[0]), let lat = Double(parts[1]) else { return nil }
            return (lat, lon)
        }
    }

    static func centroid(_ points: [(Double, Double)]) -> (Double, Double)? {
        guard !points.isEmpty else { return nil }
        let lat = points.map(\.0).reduce(0, +) / Double(points.count)
        let lon = points.map(\.1).reduce(0, +) / Double(points.count)
        return (lat, lon)
    }
}
