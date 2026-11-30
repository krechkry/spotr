import Foundation

/// EXPERIMENTALNI: seznam ulozenych mist z Google Map (Ulozene > seznam > Sdilet).
///
/// Google na to nema verejne rozhrani. Tenhle modul pouziva stejnou adresu, jakou si seznam nacita
/// web Google Map (`maps/preview/entitylist/getlist`), a v odpovedi hleda nazvy a souradnice.
/// Google to muze kdykoli zmenit. Proto je vsechno tady, oddelene od zbytku importu: kdyz se to rozbije,
/// appka ukaze hlasku a ostatni import funguje dal.
enum GoogleSavedList {
    /// id seznamu z adresy `.../maps/placelists/list/<ID>` nebo z parametru `!2s<ID>` v datech odkazu.
    static func listID(from url: URL) -> String? {
        let s = url.absoluteString
        if let m = ImportText.firstGroups(#"placelists/list/([A-Za-z0-9_\-]+)"#, in: s) { return m[0] }
        if s.contains("/maps/"), s.contains("!11m"), let m = ImportText.firstGroups(#"!2s([A-Za-z0-9_\-]{16,})"#, in: s) { return m[0] }
        return nil
    }

    static func requestURL(listID: String) -> URL {
        let pb = "!1m4!1s\(listID)!2e1!3m1!1e1!2e2!3e2!4i500!16b1"
        return URL(string: "https://www.google.com/maps/preview/entitylist/getlist?authuser=0&hl=cs&gl=cz&pb=\(pb)")!
    }

    static var failure: ImportError {
        .googleList(String(localized: "Couldn't load the Google Maps list. This route is experimental and Google can shut it down at any time. Google My Maps works reliably: create a map at mymaps.google.com, import your list into it and paste its link here."))
    }

    static func load(listID: String) async throws -> ImportBatch {
        let data: Data
        do {
            data = try await LinkImporter.download(requestURL(listID: listID))
        } catch {
            throw failure
        }
        guard let parsed = parse(data), !parsed.places.isEmpty else { throw failure }
        return ImportBatch(
            title: parsed.title.isEmpty ? "Seznam" : parsed.title,
            format: .googleList,
            places: parsed.places,
            sourceURL: "https://www.google.com/maps/placelists/list/\(listID)",
            isExperimental: true
        )
    }

    /// Odpoved zacina `)]}'` a pak je JSON z vnorenych poli bez nazvu klicu.
    /// Misto v seznamu vypada zhruba takhle: `[null, [..., [null, null, lat, lon], ...], "Nazev", "Poznamka", ...]`.
    /// Hledame to obecne (pole s nazvem a ctverici souradnic), aby to preckalo drobne zmeny.
    static func parse(_ data: Data) -> (title: String, places: [ImportedPlace])? {
        guard var text = String(data: data, encoding: .utf8) else { return nil }
        if let start = text.firstIndex(where: { $0 == "[" || $0 == "{" }) { text = String(text[start...]) }
        guard let json = try? JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]) else { return nil }

        var places: [ImportedPlace] = []
        var seen = Set<String>()
        func walk(_ node: Any, depth: Int) {
            guard depth < 12, let array = node as? [Any] else { return }
            if let place = placeEntry(array) {
                let key = "\(place.name)|\(place.latitude)|\(place.longitude)"
                if !seen.contains(key) {
                    seen.insert(key)
                    places.append(place)
                }
                return
            }
            for child in array { walk(child, depth: depth + 1) }
        }
        walk(json, depth: 0)

        var title = ""
        if let root = json as? [Any], let first = root.first as? [Any], first.count > 4, let t = first[4] as? String { title = t }
        return (title, places)
    }

    private static func placeEntry(_ a: [Any]) -> ImportedPlace? {
        guard a.count >= 3, let info = a[1] as? [Any], let name = a[2] as? String, !name.isEmpty else { return nil }
        guard let coords = info.lazy.compactMap({ quad($0) }).first else { return nil }
        let note = ((a.count > 3 ? a[3] as? String : nil) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var place = ImportedPlace(name: name.trimmingCharacters(in: .whitespacesAndNewlines), note: note, latitude: coords.0, longitude: coords.1)
        // Typ (a vyhazovani pri ukladani) se pozna z poznamky: Krystof si tam pise typ a popis spotu.
        place.typeHint = note
        if isPlaceholder(place.name) || (!note.isEmpty && isAddress(place.name)) {
            // "Umisteny spendlik", souradnice nebo jen adresa nic nerikaji: nazvem bude zacatek poznamky,
            // jinak nic (appka da jmeno podle typu). Cela poznamka zustava jako popis.
            place.name = note.isEmpty ? "" : shortName(from: note)
            if ImportText.words(place.name) == ImportText.words(note) { place.note = "" }
        }
        return place
    }

    /// Kratky nazev ze zacatku poznamky: prvni cast pred carkou, nejvic asi 40 znaku, s velkym pismenem.
    /// "nice stairsets, ledges, instant bust" = "Nice stairsets".
    static func shortName(from note: String) -> String {
        let first = note.split(whereSeparator: { ",;\n".contains($0) }).first.map(String.init) ?? note
        var short = first.trimmingCharacters(in: .whitespacesAndNewlines)
        if short.count > 40 {
            let cut = short.prefix(38)
            short = (cut.lastIndex(of: " ").map { String(cut[..<$0]) } ?? String(cut)) + "…"
        }
        return short.prefix(1).uppercased() + short.dropFirst()
    }

    /// Jen adresa nebo cast mesta, treba "Na Pastvinach 252/4" nebo "Praha 10". Rika min nez poznamka.
    static func isAddress(_ name: String) -> Bool {
        ImportText.firstGroups(#"^(\D+?)\s\d{1,4}[a-zA-Z]?(?:/\d{1,4}[a-zA-Z]?)?$"#, in: name) != nil
    }

    /// Nazvy, ktere Google dava mistum bez jmena: pripnuty spendlik nebo jen souradnice.
    static func isPlaceholder(_ name: String) -> Bool {
        let key = name.lowercased()
        if ["umístěný špendlík", "umiestnený špendlík", "dropped pin", "označené místo"].contains(key) { return true }
        if ImportText.firstGroups(#"^(\d{1,3})°\s*\d{1,2}'\s*[\d.]+\"\s*[NS]\s+\d{1,3}°\s*\d{1,2}'\s*[\d.]+\"\s*[EW]$"#, in: name) != nil { return true }
        if ImportText.firstGroups(#"^(-?\d{1,3}\.\d+)\s*,\s*-?\d{1,3}\.\d+$"#, in: name) != nil { return true }
        return false
    }

    /// `[null, null, lat, lon]`
    private static func quad(_ any: Any) -> (Double, Double)? {
        guard let q = any as? [Any], q.count == 4, q[0] is NSNull, q[1] is NSNull,
              let lat = (q[2] as? NSNumber)?.doubleValue, let lon = (q[3] as? NSNumber)?.doubleValue,
              GeoMath.isValid(lat, lon)
        else { return nil }
        return (lat, lon)
    }
}
