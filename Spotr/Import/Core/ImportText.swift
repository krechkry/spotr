import Foundation

/// Uklid textu z map: popisy v My Maps jsou HTML s obrazky, CSV ma ruzne nazvy sloupcu.
enum ImportText {
    /// Z HTML popisu udela obycejny text a vytahne odkazy na obrazky (`<img src>`).
    static func cleanDescription(_ input: String) -> (text: String, images: [String]) {
        let html = input.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        guard html.contains("<") || html.contains("&") else {
            return (html.trimmingCharacters(in: .whitespacesAndNewlines), [])
        }
        let images = matches(of: #"<img[^>]*?src\s*=\s*["']([^"']+)["']"#, in: html).map(decodeEntities)
        var text = html
        text = replace(#"<\s*(br|/p|/div|/li|/h[1-6])[^>]*>"#, in: text, with: "\n")
        text = replace(#"<[^>]+>"#, in: text, with: "")
        text = decodeEntities(text)
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        var result: [String] = []
        for line in lines {
            if line.isEmpty, result.last?.isEmpty ?? true { continue }
            result.append(line)
        }
        while result.last?.isEmpty == true { result.removeLast() }
        return (result.joined(separator: "\n"), images)
    }

    static func decodeEntities(_ s: String) -> String {
        guard s.contains("&") else { return s }
        var out = s
        let named = ["&nbsp;": " ", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&apos;": "'"]
        for (k, v) in named { out = out.replacingOccurrences(of: k, with: v) }
        out = replaceNumericEntities(out)
        return out.replacingOccurrences(of: "&amp;", with: "&")
    }

    private static func replaceNumericEntities(_ s: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "&#(x?)([0-9a-fA-F]+);") else { return s }
        let ns = s as NSString
        var out = ""
        var last = 0
        for m in regex.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let hex = ns.substring(with: m.range(at: 1)) == "x"
            let num = ns.substring(with: m.range(at: 2))
            if let code = UInt32(num, radix: hex ? 16 : 10), let scalar = Unicode.Scalar(code) {
                out.append(Character(scalar))
            }
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        return out
    }

    /// Mala pismena bez diakritiky a jen pismena a cisla. Na porovnani nazvu sloupcu.
    static func key(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en"))
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
    }

    /// Mala pismena bez diakritiky, ostatni znaky jako mezera. Na hledani slov v nazvu spotu.
    static func words(_ s: String) -> String {
        let folded = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en")).lowercased()
        return String(folded.map { $0.isLetter || $0.isNumber ? $0 : " " })
    }

    // MARK: Souradnice v textu

    /// Najde polohu v textu: "50.08, 14.42", WKT "POINT (14.42 50.08)" nebo odkaz na Google / Apple mapy.
    static func coordinate(in text: String) -> (lat: Double, lon: Double)? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        // Google odkaz s presnym mistem: !3d<lat>!4d<lon>
        if let m = firstGroups(#"!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)"#, in: s), let c = pair(m[0], m[1]) { return c }
        // WKT: POINT (lon lat)
        if let m = firstGroups(#"(?i)POINT\s*\(\s*(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)"#, in: s), let c = pair(m[1], m[0]) { return c }
        // Odkazy: @lat,lon / q=lat,lon / ll=lat,lon / query=lat,lon / destination=lat,lon
        if let m = firstGroups(#"(?:@|[?&](?:q|ll|query|destination|sll|daddr)=)(-?\d+(?:\.\d+)?)(?:,|%2C)\s*(-?\d+(?:\.\d+)?)"#, in: s),
           let c = pair(m[0], m[1]) { return c }
        if s.contains("://") { return nil }
        // Dve cisla s desetinnou teckou
        if let m = firstGroups(#"^\s*(-?\d{1,3}\.\d+)\s*[,; ]\s*(-?\d{1,3}\.\d+)\s*$"#, in: s), let c = pair(m[0], m[1]) { return c }
        // Ceske Excely: desetinna carka, oddelene strednikem nebo mezerou
        if let m = firstGroups(#"^\s*(-?\d{1,3},\d+)\s*[; ]\s*(-?\d{1,3},\d+)\s*$"#, in: s), let c = pair(m[0], m[1]) { return c }
        return nil
    }

    /// Cislo s desetinnou teckou nebo carkou.
    static func number(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty else { return nil }
        return Double(t)
    }

    private static func pair(_ a: String, _ b: String) -> (lat: Double, lon: Double)? {
        guard let lat = number(a), let lon = number(b), GeoMath.isValid(lat, lon) else { return nil }
        return (lat, lon)
    }

    // MARK: Regularni vyrazy

    static func matches(of pattern: String, in s: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        let ns = s as NSString
        return regex.matches(in: s, range: NSRange(location: 0, length: ns.length)).compactMap {
            $0.numberOfRanges > 1 && $0.range(at: 1).location != NSNotFound ? ns.substring(with: $0.range(at: 1)) : nil
        }
    }

    static func firstGroups(_ pattern: String, in s: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = s as NSString
        guard let m = regex.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (1..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? "" : ns.substring(with: m.range(at: $0)) }
    }

    static func replace(_ pattern: String, in s: String, with template: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return s }
        return regex.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length), withTemplate: template)
    }

    /// Text souboru: UTF-8, jinak Windows-1250 (cesky Excel), jinak Latin 1.
    static func decode(_ data: Data) -> String? {
        var d = data
        if d.starts(with: [0xEF, 0xBB, 0xBF]) { d = d.dropFirst(3) }
        if d.starts(with: [0xFF, 0xFE]) || d.starts(with: [0xFE, 0xFF]) { return String(data: d, encoding: .utf16) }
        return String(data: d, encoding: .utf8)
            ?? String(data: d, encoding: .windowsCP1250)
            ?? String(data: d, encoding: .isoLatin1)
    }
}
