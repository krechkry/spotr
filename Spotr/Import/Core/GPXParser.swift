import Foundation

/// Cte GPX: body `wpt` (a kdyz zadne nejsou, body tras `rtept`). Prujezdy tras (`trkpt`) se neberou,
/// to jsou tisice bodu jedne jizdy, ne spoty.
final class GPXParser: NSObject, XMLParserDelegate {
    struct Result {
        var title: String
        var places: [ImportedPlace]
        var skipped: Int
    }

    static func parse(_ data: Data) -> Result? {
        let delegate = GPXParser()
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = delegate
        _ = parser.parse()
        guard delegate.sawGPX else { return nil }
        let points = delegate.waypoints.isEmpty ? delegate.routePoints : delegate.waypoints
        return Result(title: delegate.title ?? "", places: points, skipped: delegate.skipped)
    }

    private var sawGPX = false
    private var title: String?
    private var path: [String] = []
    private var text = ""
    private var current: ImportedPlace?
    private var desc = ""
    private var cmt = ""
    private var waypoints: [ImportedPlace] = []
    private var routePoints: [ImportedPlace] = []
    private var skipped = 0

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        let el = name.components(separatedBy: ":").last ?? name
        path.append(el)
        text = ""
        if el == "gpx" { sawGPX = true }
        if el == "wpt" || el == "rtept" {
            desc = ""
            cmt = ""
            if let lat = attributes["lat"].flatMap(Double.init), let lon = attributes["lon"].flatMap(Double.init),
               GeoMath.isValid(lat, lon) {
                current = ImportedPlace(name: "", latitude: lat, longitude: lon)
            } else {
                current = nil
                skipped += 1
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let s = String(data: CDATABlock, encoding: .utf8) { text += s }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let el = name.components(separatedBy: ":").last ?? name
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parentEl = path.count > 1 ? path[path.count - 2] : ""
        if current != nil, parentEl == "wpt" || parentEl == "rtept" {
            switch el {
            case "name": current?.name = value
            case "desc": desc = value
            case "cmt": cmt = value
            case "type": current?.typeHint = value
            case "sym": if current?.typeHint.isEmpty == true { current?.typeHint = value }
            default: break
            }
        } else if el == "name", parentEl == "metadata" || parentEl == "gpx", title == nil {
            title = value
        }
        if (el == "wpt" || el == "rtept"), var place = current {
            let d = ImportText.cleanDescription(desc).text
            let c = ImportText.cleanDescription(cmt).text
            place.note = [d, c == d ? "" : c].filter { !$0.isEmpty }.joined(separator: "\n")
            if el == "wpt" { waypoints.append(place) } else { routePoints.append(place) }
            current = nil
        }
        path.removeLast()
        text = ""
    }
}
