import Foundation

/// Park nalezeny v mapovych datech u pinu (Apple Mapy nebo OpenStreetMap), nabidka "Je to <nazev>?".
struct ParkCandidate: Equatable, Identifiable {
    /// "osm:way/123" nebo "apple:<nazev>@<poloha>".
    let id: String
    var name: String
    var type: SpotType
    var latitude: Double
    var longitude: Double
    /// Udaje k doplneni (adresa, web, kryty, zdarma, oteviraci doba) se zdrojem.
    var info: ParkInfo
}

/// Cista logika hledani Skate/bikeparku a pumptracku u pinu (od 2026-12-05, testy v `ParkTests`).
///
/// Zdroje bez klicu a bez placeni: Apple MapKit (kategorie Skatepark od iOS 18 a hledani textem)
/// a OpenStreetMap pres Overpass API (tagy leisure, sport, surface, covered, fee, opening_hours,
/// website, addr). Google Places ne: placeny, potrebuje klic a zakazuje ukladani udaju.
/// Posila se jen poloha pinu, nikdy poloha jezdce.
enum ParkLookupRules {
    /// Jak daleko od pinu se park hleda. Park je velky, pin muze byt kdekoli v nem.
    static let radius: Double = 150
    /// Nejvic tolik nabidek.
    static let maxCandidates = 3
    /// Dva vysledky (Apple a OSM) do takove vzdalenosti a stejne skupiny jsou jeden park.
    static let sameParkMeters: Double = 120

    static let overpassURL = URL(string: "https://overpass-api.de/api/interpreter")!

    /// Dotaz pro Overpass: parky v okruhu kolem pinu, se stredem u ploch (ways) a vsemi tagy.
    static func overpassQuery(latitude: Double, longitude: Double, radius: Double = radius) -> String {
        let around = "around:\(Int(radius)),\(String(format: "%.6f", latitude)),\(String(format: "%.6f", longitude))"
        return """
        [out:json][timeout:10];
        (
          nwr(\(around))["leisure"="skatepark"];
          nwr(\(around))["sport"~"skateboard|bmx|pumptrack|pump_track|mtb|roller_skating"];
          nwr(\(around))["name"~"pump ?track|skate ?park|bike ?park|dirt ?jump",i];
        );
        out center tags 30;
        """
    }

    // MARK: OpenStreetMap

    /// Vysledky z Overpass JSON. Prvky, ktere nejsou park (obchod, nepoznany sport), vypadnou.
    static func parseOverpass(_ data: Data) -> [ParkCandidate] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let elements = root["elements"] as? [[String: Any]] else { return [] }
        return elements.compactMap { element in
            guard let tags = element["tags"] as? [String: String],
                  let type = osmType(tags: tags),
                  let kind = element["type"] as? String,
                  let osmID = (element["id"] as? NSNumber)?.int64Value else { return nil }
            let center = element["center"] as? [String: Any]
            guard let lat = (element["lat"] ?? center?["lat"]) as? Double,
                  let lon = (element["lon"] ?? center?["lon"]) as? Double else { return nil }
            let name = TextLimits.clean(tags["name"] ?? "", .spotName)
            return ParkCandidate(id: "osm:\(kind)/\(osmID)", name: name, type: type, latitude: lat, longitude: lon,
                                 info: osmInfo(tags: tags))
        }
    }

    /// Druh parku z tagu OSM. Nil = neni to park.
    static func osmType(tags: [String: String]) -> SpotType? {
        if tags["shop"] != nil || tags["amenity"] == "bicycle_rental" { return nil }
        let sport = (tags["sport"] ?? "").lowercased()
        let text = [tags["name"], tags["description"], tags["track"], tags["leisure"]].compactMap { $0 }.joined(separator: " ")
        let named = SkateparkGuess.parkType(text: text)
        let isPump = named == .pumptrackAsphalt || named == .pumptrackDirt || sport.contains("pump")
            || (tags["track"] ?? "").lowercased().contains("pump")
        if isPump { return pumptrack(surface: tags["surface"]) ?? named ?? .pumptrackAsphalt }
        if tags["leisure"] == "skatepark" || sport.contains("skateboard") || named == .skatepark { return .skatepark }
        // Bez nazvu jen sport BMX nebo MTB: dirt jumpy a trate = dirt pumptrack. S tvrdym povrchem je to
        // asfaltova trat (v OSM casto pumptrack), nebo Skate/bikepark.
        if sport.contains("bmx") || sport.contains("mtb") {
            guard pumptrack(surface: tags["surface"]) == .pumptrackAsphalt else { return .pumptrackDirt }
            return tags["leisure"] == "track" ? .pumptrackAsphalt : .skatepark
        }
        if sport.contains("roller_skating"), tags["leisure"] == "pitch" || tags["leisure"] == "sports_centre" { return .skatepark }
        return nil
    }

    /// Asfalt nebo dirt podle povrchu. Nil = povrch nevime.
    static func pumptrack(surface: String?) -> SpotType? {
        guard let surface = surface?.lowercased() else { return nil }
        let hard = ["asphalt", "paved", "concrete", "paving_stones", "metal", "wood", "concrete:plates", "tartan", "rubber"]
        let soft = ["dirt", "ground", "earth", "compacted", "clay", "gravel", "fine_gravel", "sand", "grass", "unpaved", "mud"]
        if hard.contains(surface) { return .pumptrackAsphalt }
        if soft.contains(surface) { return .pumptrackDirt }
        return nil
    }

    /// Udaje k doplneni z tagu OSM.
    static func osmInfo(tags: [String: String]) -> ParkInfo {
        var info = ParkInfo(source: .osm)
        let yes: Set<String> = ["yes", "true", "1"], no: Set<String> = ["no", "false", "0"]
        let covered = (tags["covered"] ?? tags["indoor"] ?? "").lowercased()
        if yes.contains(covered) || tags["building"] != nil && tags["building"] != "no" {
            info.cover = .indoor
        } else if no.contains(covered) {
            info.cover = .outdoor
        }
        let fee = (tags["fee"] ?? "").lowercased()
        if yes.contains(fee) || fee.hasPrefix("yes") { info.fee = .paid } else if no.contains(fee) { info.fee = .free }
        info.hours = tags["opening_hours"] ?? ""
        info.website = tags["website"] ?? tags["contact:website"] ?? tags["url"] ?? ""
        let street = [tags["addr:street"] ?? tags["addr:place"], tags["addr:housenumber"]].compactMap { $0 }.joined(separator: " ")
        info.address = [street.isEmpty ? nil : street, tags["addr:city"]].compactMap { $0 }.joined(separator: ", ")
        return info.cleaned
    }

    // MARK: Apple

    /// Druh parku z vysledku Apple Map. Kategorie Skatepark (iOS 18) = Skate/bikepark, jinak podle nazvu.
    static func appleType(name: String, isSkateParkCategory: Bool) -> SpotType? {
        if let named = SkateparkGuess.parkType(text: name) { return named }
        return isSkateParkCategory ? .skatepark : nil
    }

    // MARK: Spojeni a vyber

    /// Nabidky do okruhu kolem pinu, napred nejblizsi. Apple a OSM pro stejny park (stejna skupina,
    /// do 120 m nebo stejny nazev) jsou jedna nabidka: nazev z Apple Map, udaje z OSM doplnene o web
    /// a adresu z Applu.
    static func candidates(apple: [ParkCandidate], osm: [ParkCandidate], latitude: Double, longitude: Double,
                           radius: Double = radius, limit: Int = maxCandidates) -> [ParkCandidate] {
        func distance(_ c: ParkCandidate) -> Double { GeoMath.meters(latitude, longitude, c.latitude, c.longitude) }
        var result: [ParkCandidate] = []
        for o in osm where distance(o) <= radius {
            result.append(o)
        }
        for a in apple where distance(a) <= radius {
            if let i = result.firstIndex(where: { isSamePark($0, a) }) {
                var merged = result[i]
                if !a.name.isEmpty { merged.name = a.name }
                // Udaje z OSM maji prednost (zdroj zustava OSM kvuli uvedeni licence), Apple doplni zbytek.
                var appleInfo = a.info
                appleInfo.source = nil
                merged.info = merged.info.filling(from: appleInfo)
                result[i] = merged
            } else if !result.contains(where: { $0.id == a.id }) {
                result.append(a)
            }
        }
        // Bez nazvu neni co nabidnout ("Je to ?").
        result.removeAll { $0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        result.sort { distance($0) < distance($1) }
        return Array(result.prefix(limit))
    }

    static func isSamePark(_ a: ParkCandidate, _ b: ParkCandidate) -> Bool {
        guard a.type.group == b.type.group else { return false }
        let near = GeoMath.meters(a.latitude, a.longitude, b.latitude, b.longitude) <= sameParkMeters
        let sameName = !a.name.isEmpty && ImportText.words(a.name) == ImportText.words(b.name)
        return near || sameName
    }

    /// Co se doplni do formulare po "Ano, je to on": nazev jen kdyz je prazdny, typ parku (kdyz uz jezdec
    /// vybral typ ze stejne skupiny, treba dirt pumptrack, zustane jeho), udaje jen do prazdnych poli.
    static func apply(_ candidate: ParkCandidate, name: String, type: SpotType?, park: ParkInfo)
        -> (name: String, type: SpotType, park: ParkInfo) {
        let newName = name.trimmingCharacters(in: .whitespaces).isEmpty ? candidate.name : name
        let newType = type.map { $0.group == candidate.type.group ? $0 : candidate.type } ?? candidate.type
        return (TextLimits.clean(newName, .spotName), newType, park.filling(from: candidate.info))
    }
}
