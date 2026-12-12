import Foundation

/// Pozna skateparky, haly, pumptracky a bikeparky podle nazvu, popisu, vrstvy nebo typu v souboru
/// (cesky i anglicky). Do 2026-12-04 se pri importu neimportovaly (Spotr byl jen street), od 2026-12-05
/// maji vlastni typy (`SpotGroup`). Bikepark je od verze 1.1 Skate/bikepark, dirt jumpy jsou dirt pumptrack (`parkType`).
enum SkateparkGuess {
    /// Slovo zacina timhle: skatepark, skateparky, skateparku, skejtpark...
    private static let prefixes = ["skatepark", "skejtpark", "skateplaz", "bikepark", "pumptrack", "pumptrac", "skatehal", "skatehall", "dirtjump"]
    /// Cela slova.
    private static let words: Set<String> = ["indoor", "hala", "haly", "hale", "halu"]
    /// Dve slova za sebou.
    private static let phrases: [(String, String)] = [
        ("skate", "park"), ("skejt", "park"), ("bike", "park"), ("pump", "track"), ("skate", "plaza"),
        ("skate", "hala"), ("skate", "hall"), ("skejt", "hala"), ("diy", "park"), ("indoor", "park"),
        ("dirt", "jump"), ("pump", "park"),
    ]
    /// "next to skatepark", "u skateparku", "vedle haly": street spot kousek od parku, ne park.
    private static let nearby: Set<String> = [
        "next", "near", "nearby", "by", "behind", "beside", "outside", "around", "opposite", "from",
        "u", "vedle", "za", "pred", "blizko", "nedaleko", "kolem", "od", "naproti", "pod", "nad",
    ]

    static func isSkatepark(_ place: ImportedPlace) -> Bool { parkType(place) != nil }

    static func isSkatepark(text: String) -> Bool { parkType(text: text) != nil }

    /// Druh parku z textu: pumptrack (asfalt, nebo dirt kdyz text rika hlina / dirt), dirt jumpy = dirt pumptrack,
    /// jinak Skate/bikepark.
    /// Nil = neni to park (nebo je to street spot u parku, treba "Ledge u skateparku").
    static func parkType(text: String) -> SpotType? {
        let tokens = ImportText.words(text).split(separator: " ").map(String.init)
        var found: [String] = []
        for (i, token) in tokens.enumerated() {
            var start: Int?
            var word = token
            if prefixes.contains(where: { token.hasPrefix($0) }) || words.contains(token) {
                start = i
            } else if i + 1 < tokens.count, phrases.contains(where: { $0.0 == token && tokens[i + 1].hasPrefix($0.1) }) {
                start = i
                word = token + tokens[i + 1]
            }
            guard let start else { continue }
            let before = tokens[max(0, start - 2)..<start]
            if before.contains(where: { nearby.contains($0) }) { continue }
            found.append(word)
        }
        guard !found.isEmpty else { return nil }
        if found.contains(where: { $0.hasPrefix("pump") }) {
            return tokens.contains(where: { dirtWords.contains($0) || $0.hasPrefix("hlin") }) ? .pumptrackDirt : .pumptrackAsphalt
        }
        // "Bikepark s dirt jumpy" je porad bikepark, samotne dirt jumpy patri k hlinenym pumptrackum.
        return found.allSatisfy { $0.hasPrefix("dirtjump") } ? .pumptrackDirt : .skatepark
    }

    /// Slova, podle kterych je pumptrack hlineny (dirt).
    private static let dirtWords: Set<String> = ["dirt", "dirtovy", "dirtova", "trail", "trails", "lesni", "hlina"]

    static func parkType(_ place: ImportedPlace) -> SpotType? {
        for text in [place.name, place.typeHint, place.layer, place.note] {
            if let type = parkType(text: text) { return type }
        }
        return nil
    }

    /// Skupiny (vrstva a barva), ktere jsou skoro cele ze skateparku: maji mit vychozi "Neimportovat".
    /// Plati jen kdyz je skupin vic. Jedna skupina = cely soubor, ten se nevypina, jen jednotlive parky.
    static func groupsToSkip(_ places: [ImportedPlace], skateparks: Set<UUID>) -> Set<String> {
        var total: [String: Int] = [:]
        var parks: [String: Int] = [:]
        for p in places {
            total[p.groupKey, default: 0] += 1
            if skateparks.contains(p.id) { parks[p.groupKey, default: 0] += 1 }
        }
        guard total.count > 1 else { return [] }
        return Set(parks.filter { key, n in n >= 2 && Double(n) >= 0.6 * Double(total[key] ?? 0) }.keys)
    }
}
