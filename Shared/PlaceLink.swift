import Foundation

/// Odkaz nebo text s jednim mistem (ne seznam): poloha a pripadne jmeno. Cista logika bez site
/// a bez MapKitu (testy `PlaceLinkTests`). Rozbaleni zkracenych odkazu a dohledani jmena je
/// v `LinkImporter.target(of:)`.
///
/// Krystof (2026-12-09): "Kdyz nekdo proste sdili z map link na konkretni misto (ne seznam), tak by
/// to mel import mapy taky pozrat a pridat to jako jednotlivy misto."
///
/// Umi:
/// - Google Maps: `?q=lat,lng`, `?ll=`, `?query=`, `/maps/@lat,lng,zoom`, `/maps/place/Nazev/@lat,lng`
///   i s `!3d<lat>!4d<lng>` (presna poloha mista ma prednost pred stredem mapy `@`), `/maps/search/lat,+lng`,
///   souhlas s cookies v EU (`consent.google.com?continue=`),
/// - Apple Maps: `?ll=`, `?coordinate=`, `?q=`, `?address=`, `?name=`,
/// - zkracene odkazy (`maps.app.goo.gl`, `goo.gl/maps`, `maps.apple/p/`): napred rozbalit,
/// - `geo:` odkazy a hole souradnice v textu (desetinne, se stupni, minutami a N/E),
/// - text sdileni, kde je jmeno mista a pod nim odkaz.
enum PlaceLink {
    struct Place: Equatable {
        var latitude: Double
        var longitude: Double
        /// Jmeno mista z odkazu nebo z textu sdileni (nil = jen poloha, treba pripnuty spendlik).
        var name: String?
    }

    enum Parsed: Equatable {
        /// Poloha je znama.
        case place(Place)
        /// Jen jmeno nebo adresa: dohledat (`MKLocalSearch`). `near` = okoli z odkazu, kdyz ho ma.
        /// `name` = jmeno z textu sdileni, ma prednost pred jmenem z hledani.
        case search(query: String, near: Place?, name: String?)
        /// Zkraceny odkaz: napred rozbalit pres presmerovani, pak znovu `parse(url:sharedText:)`.
        case shortLink(URL)
    }

    /// Nejdelsi jmeno, ktere se z textu sdileni vezme (delsi radek nebude jmeno, ale veta).
    static let maxNameLength = 80

    // MARK: Text

    /// Odkaz nebo cely text sdileni. Prvni odkaz, ktery neco rekne, vyhrava; pak `geo:` a hole souradnice.
    static func parse(_ text: String) -> Parsed? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        for url in urls(in: trimmed) {
            if let parsed = parse(url: url, sharedText: trimmed) { return parsed }
        }
        // Souradnice jen mimo odkazy (My Maps ma v odkazu taky `ll=`, to ale neni jedno misto).
        let plain = trimmed.replacingOccurrences(of: #"https?://\S+"#, with: " ", options: [.regularExpression, .caseInsensitive])
        if let geo = geoURI(in: plain) { return geo.withName(nameFromText(trimmed)) }
        if let c = coordinates(in: plain) {
            return .place(Place(latitude: c.latitude, longitude: c.longitude, name: nameFromText(trimmed)))
        }
        return nil
    }

    /// Jeden odkaz (treba po rozbaleni zkraceneho). `sharedText` = text sdileni, odkud se vezme jmeno,
    /// kdyz ho odkaz nema.
    static func parse(url: URL, sharedText: String = "") -> Parsed? {
        if isShortLink(url) { return .shortLink(url) }
        let parsed: Parsed?
        switch provider(of: url) {
        case .google: parsed = parseGoogle(url)
        case .apple: parsed = parseApple(url)
        case .geo: parsed = geoURI(in: url.absoluteString)
        case nil: parsed = nil
        }
        return parsed?.withName(nameFromText(sharedText))
    }

    /// Zkraceny odkaz, ktery se musi napred rozbalit (presmerovani na plnou adresu).
    static func isShortLink(_ url: URL) -> Bool {
        let host = (url.host ?? "").lowercased()
        if host == "maps.app.goo.gl" || host == "g.co" || host == "apple.co" { return true }
        if host == "goo.gl" || host == "www.goo.gl" { return url.path.hasPrefix("/maps") || url.path.hasPrefix("/app") }
        if host.hasSuffix(".goo.gl") { return true }
        // Novy tvar odkazu z Apple Map (iOS 18): maps.apple/p/<id>
        if host == "maps.apple" { return true }
        return false
    }

    /// Je to odkaz do Google nebo Apple Map (i kdyz z nej nejde polohu zjistit)? Kvuli hlasce.
    static func isMapLink(_ url: URL) -> Bool {
        isShortLink(url) || provider(of: url) != nil
    }

    /// Vsechny odkazy v textu v poradi (sdileni muze mit jmeno, adresu a pod tim odkaz).
    static func urls(in text: String) -> [URL] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        let found: [URL] = detector.matches(in: text, range: range).compactMap { match in
            guard let url = match.url, let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return nil }
            return url
        }
        if found.isEmpty, !text.contains(where: \.isWhitespace), let url = URL(string: text),
           let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
            return [url]
        }
        return found
    }

    /// Jmeno mista z textu sdileni: prvni radek, ktery neni odkaz, souradnice ani "Pripnuty spendlik".
    static func nameFromText(_ text: String) -> String? {
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let lower = line.lowercased()
            if lower.contains("http://") || lower.contains("https://") || lower.hasPrefix("geo:") || lower.contains("www.") { continue }
            if coordinates(in: line) != nil { continue }
            if isPlaceholder(line) { continue }
            guard line.count <= maxNameLength else { return nil }
            return line
        }
        return nil
    }

    /// Jmena, ktera mapy davaji mistum bez jmena. Ta se do nazvu spotu nepredvyplni.
    static func isPlaceholder(_ name: String) -> Bool {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let placeholders: Set<String> = [
            "dropped pin", "pinned location", "marked location", "shared location", "my location", "current location",
            "umístěný špendlík", "označený špendlík", "umiestnený špendlík", "označené místo", "sdílená poloha",
            "moje poloha", "aktuální poloha", "špendlík",
        ]
        return key.isEmpty || placeholders.contains(key)
    }

    // MARK: Souradnice

    /// Souradnice v textu: `50.0875, 14.4213`, `50.0875 14.4213`, `50.0875N, 14.4213E`, `N 50.0875 E 14.4213`,
    /// `50°05'15.0"N 14°25'16.7"E` i `50°5.25'N 14°25.28'E`. Mimo rozsah nebo 0,0 = nil.
    static func coordinates(in text: String) -> (latitude: Double, longitude: Double)? {
        if let dms = degreesMinutes(in: text) { return dms }
        let pattern = #"(?<![\d.\w])([NS])?\s*(-?\d{1,2}\.\d+)\s*°?\s*([NS])?(?:\s*[,;]\s*|\s+)([EW])?\s*(-?\d{1,3}\.\d+)\s*°?\s*([EW])?(?![\d.])"#
        guard let g = groups(pattern, in: text),
              var lat = Double(g[1]), var lon = Double(g[4])
        else { return nil }
        if g[0].uppercased() == "S" || g[2].uppercased() == "S" { lat = -abs(lat) }
        if g[3].uppercased() == "W" || g[5].uppercased() == "W" { lon = -abs(lon) }
        return valid(lat, lon)
    }

    /// Stupne, minuty a vteriny (jak je ukazuje Google Mapy u pripnuteho spendliku).
    private static func degreesMinutes(in text: String) -> (latitude: Double, longitude: Double)? {
        let part = #"(\d{1,3})\s*°\s*(\d{1,2}(?:\.\d+)?)\s*['′’](?:\s*(\d{1,2}(?:\.\d+)?)\s*(?:["″”]|''))?\s*"#
        let pattern = part + #"([NS])[\s,;]*"# + part + #"([EW])"#
        guard let g = groups(pattern, in: text) else { return nil }
        func value(_ d: String, _ m: String, _ s: String) -> Double? {
            guard let d = Double(d), let m = Double(m), m < 60 else { return nil }
            let s = Double(s) ?? 0
            guard s < 60 else { return nil }
            return d + m / 60 + s / 3600
        }
        guard var lat = value(g[0], g[1], g[2]), var lon = value(g[4], g[5], g[6]) else { return nil }
        if g[3].uppercased() == "S" { lat = -lat }
        if g[7].uppercased() == "W" { lon = -lon }
        return valid(lat, lon)
    }

    private static func valid(_ lat: Double, _ lon: Double) -> (latitude: Double, longitude: Double)? {
        guard abs(lat) <= 90, abs(lon) <= 180, !(lat == 0 && lon == 0) else { return nil }
        return (lat, lon)
    }

    /// Souradnice "lat,lng" v parametru odkazu (i `loc:lat,lng` a `lat,+lng`).
    private static func coordinateValue(_ value: String?) -> Place? {
        guard var v = value?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
        if v.lowercased().hasPrefix("loc:") { v = String(v.dropFirst(4)) }
        v = v.replacingOccurrences(of: "+", with: " ")
        let simple = #"^\s*(-?\d{1,3}(?:\.\d+)?)\s*,\s*(-?\d{1,3}(?:\.\d+)?)"#
        if let g = groups(simple, in: v), let lat = Double(g[0]), let lon = Double(g[1]), let c = valid(lat, lon) {
            return Place(latitude: c.latitude, longitude: c.longitude)
        }
        if let c = coordinates(in: v) { return Place(latitude: c.latitude, longitude: c.longitude) }
        return nil
    }

    // MARK: Google

    private enum Provider { case google, apple, geo }

    private static func provider(of url: URL) -> Provider? {
        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "geo" { return .geo }
        if scheme == "comgooglemaps" { return .google }
        if scheme == "maps" { return .apple }
        let host = (url.host ?? "").lowercased()
        if host == "maps.apple.com" || host.hasSuffix(".maps.apple.com") { return .apple }
        let isGoogle = host.hasPrefix("google.") || host.contains(".google.")
        if isGoogle && (host.hasPrefix("maps.") || host.hasPrefix("consent.") || url.path.hasPrefix("/maps")) { return .google }
        return nil
    }

    private static func parseGoogle(_ url: URL) -> Parsed? {
        let host = (url.host ?? "").lowercased()
        let items = queryItems(url)
        // Souhlas s cookies v EU: puvodni adresa je v parametru continue.
        if host.hasPrefix("consent.") {
            guard let next = items["continue"].flatMap(URL.init(string:)) else { return nil }
            return parse(url: next)
        }
        let path = url.path
        // My Maps a seznamy nejsou jedno misto (ty bere import).
        if path.hasPrefix("/maps/d/") || path.hasPrefix("/maps/placelists") { return nil }
        let full = url.absoluteString.removingPercentEncoding ?? url.absoluteString
        let segments = url.pathComponents

        var name: String?
        var exact: Place?
        var query: String?

        // Presna poloha mista v datech odkazu: !3d<lat>!4d<lng> (posledni vyskyt je to misto).
        if let g = lastGroups(#"!3d(-?\d{1,2}(?:\.\d+)?)!4d(-?\d{1,3}(?:\.\d+)?)"#, in: full),
           let lat = Double(g[0]), let lon = Double(g[1]), let c = valid(lat, lon) {
            exact = Place(latitude: c.latitude, longitude: c.longitude)
        }
        // /maps/place/<jmeno nebo souradnice>/...
        if let i = segments.firstIndex(of: "place"), i + 1 < segments.count, !segments[i + 1].hasPrefix("@") {
            let text = decodePathText(segments[i + 1])
            if let c = coordinateValue(text) {
                exact = exact ?? c
            } else if !text.isEmpty, !isPlaceholder(text) {
                name = text
                query = text
            }
        }
        // /maps/search/<text>
        if let i = segments.firstIndex(of: "search"), i + 1 < segments.count, !segments[i + 1].hasPrefix("@") {
            let text = decodePathText(segments[i + 1])
            if let c = coordinateValue(text) { exact = exact ?? c } else if !text.isEmpty { query = query ?? text }
        }
        // Parametry: q, query, ll, center, destination, daddr.
        for key in ["q", "query", "ll", "destination", "daddr", "center", "sll"] {
            guard let value = items[key], !value.isEmpty else { continue }
            if let c = coordinateValue(value) {
                exact = exact ?? c
            } else if ["q", "query", "destination", "daddr"].contains(key) {
                let text = value.replacingOccurrences(of: "+", with: " ").trimmingCharacters(in: .whitespaces)
                if !isPlaceholder(text) { query = query ?? text }
            }
        }
        // Stred mapy @lat,lng,zoom: kdyz nic presnejsiho neni.
        var center: Place?
        if let g = groups(#"/@(-?\d{1,2}(?:\.\d+)?),(-?\d{1,3}(?:\.\d+)?)"#, in: full),
           let lat = Double(g[0]), let lon = Double(g[1]), let c = valid(lat, lon) {
            center = Place(latitude: c.latitude, longitude: c.longitude)
        }

        if var place = exact {
            place.name = name
            return .place(place)
        }
        // Jmeno mista se stredem mapy: Google centruje mapu na misto, staci.
        if var place = center, name != nil || query == nil {
            place.name = name
            return .place(place)
        }
        if let query { return .search(query: query, near: center, name: name) }
        return nil
    }

    /// Text z cesty odkazu: `Letensk%C3%A9+sady` -> `Letenske sady`.
    private static func decodePathText(_ segment: String) -> String {
        let spaced = segment.replacingOccurrences(of: "+", with: " ")
        return (spaced.removingPercentEncoding ?? spaced).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Apple

    private static func parseApple(_ url: URL) -> Parsed? {
        let items = queryItems(url)
        func text(_ key: String) -> String? {
            guard let v = items[key]?.replacingOccurrences(of: "+", with: " ").trimmingCharacters(in: .whitespaces),
                  !v.isEmpty, !isPlaceholder(v), coordinateValue(v) == nil
            else { return nil }
            return v
        }
        let name = text("name") ?? text("q")
        if var place = coordinateValue(items["coordinate"]) ?? coordinateValue(items["ll"])
            ?? coordinateValue(items["q"]) ?? coordinateValue(items["daddr"]) {
            place.name = name
            return .place(place)
        }
        let near = coordinateValue(items["sll"]) ?? coordinateValue(items["center"])
        if let query = text("address") ?? text("q") ?? text("name") ?? text("daddr") {
            return .search(query: query, near: near, name: name)
        }
        return nil
    }

    // MARK: geo:

    /// `geo:50.0875,14.4213`, `geo:50.0875,14.4213?q=...`, `geo:0,0?q=50.0875,14.4213(Jmeno)`, `geo:0,0?q=Jmeno`.
    private static func geoURI(in text: String) -> Parsed? {
        guard let g = groups(#"geo:(-?\d{1,3}(?:\.\d+)?),(-?\d{1,3}(?:\.\d+)?)[^\s?]*(?:\?(\S*))?"#, in: text) else { return nil }
        var query = ""
        if !g[2].isEmpty, let q = URLComponents(string: "x:?" + g[2])?.queryItems?.first(where: { $0.name == "q" })?.value {
            query = q.replacingOccurrences(of: "+", with: " ")
        }
        // Jmeno v zavorce za souradnicemi v q: "50.08,14.42(Letna)".
        var name: String?
        if let open = query.firstIndex(of: "("), let close = query.lastIndex(of: ")"), open < close {
            let inside = query[query.index(after: open)..<close].trimmingCharacters(in: .whitespaces)
            if !inside.isEmpty, !isPlaceholder(inside) { name = inside }
            query = String(query[..<open])
        }
        if let lat = Double(g[0]), let lon = Double(g[1]), let c = valid(lat, lon) {
            return .place(Place(latitude: c.latitude, longitude: c.longitude, name: name))
        }
        if var place = coordinateValue(query) {
            place.name = name
            return .place(place)
        }
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty || isPlaceholder(q) ? nil : .search(query: q, near: nil, name: name)
    }

    // MARK: Pomocne

    private static func queryItems(_ url: URL) -> [String: String] {
        var out: [String: String] = [:]
        for item in URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? [] {
            if out[item.name.lowercased()] == nil, let value = item.value { out[item.name.lowercased()] = value }
        }
        return out
    }

    /// Skupiny prvni shody (prazdny text u skupiny, ktera se nechytila).
    static func groups(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
        else { return nil }
        return groups(of: m, in: text)
    }

    private static func lastGroups(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).last
        else { return nil }
        return groups(of: m, in: text)
    }

    private static func groups(of m: NSTextCheckingResult, in text: String) -> [String] {
        (1..<m.numberOfRanges).map { i in
            Range(m.range(at: i), in: text).map { String(text[$0]) } ?? ""
        }
    }
}

private extension PlaceLink.Parsed {
    /// Doplni jmeno z textu sdileni, kdyz ho odkaz nema.
    func withName(_ fallback: String?) -> PlaceLink.Parsed {
        guard let fallback else { return self }
        switch self {
        case .place(var place):
            if place.name == nil { place.name = fallback }
            return .place(place)
        case .search(let query, let near, let name):
            return .search(query: query, near: near, name: name ?? fallback)
        case .shortLink:
            return self
        }
    }
}
