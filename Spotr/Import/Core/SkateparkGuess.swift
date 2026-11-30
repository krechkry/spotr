import Foundation

/// Spotr je jen street: skateparky a haly se pri importu ve vychozim stavu neimportuji.
/// Pozna je podle nazvu, popisu, vrstvy nebo typu v souboru (cesky i anglicky).
enum SkateparkGuess {
    /// Slovo zacina timhle: skatepark, skateparky, skateparku, skejtpark...
    private static let prefixes = ["skatepark", "skejtpark", "skateplaz", "bikepark", "pumptrack", "skatehal", "skatehall"]
    /// Cela slova.
    private static let words: Set<String> = ["indoor", "hala", "haly", "hale", "halu"]
    /// Dve slova za sebou.
    private static let phrases: [(String, String)] = [
        ("skate", "park"), ("skejt", "park"), ("bike", "park"), ("pump", "track"), ("skate", "plaza"),
        ("skate", "hala"), ("skate", "hall"), ("skejt", "hala"), ("diy", "park"), ("indoor", "park"),
    ]
    /// "next to skatepark", "u skateparku", "vedle haly": street spot kousek od parku, ne park.
    private static let nearby: Set<String> = [
        "next", "near", "nearby", "by", "behind", "beside", "outside", "around", "opposite", "from",
        "u", "vedle", "za", "pred", "blizko", "nedaleko", "kolem", "od", "naproti", "pod", "nad",
    ]

    static func isSkatepark(_ place: ImportedPlace) -> Bool {
        [place.name, place.note, place.layer, place.typeHint].contains { isSkatepark(text: $0) }
    }

    static func isSkatepark(text: String) -> Bool {
        let tokens = ImportText.words(text).split(separator: " ").map(String.init)
        for (i, token) in tokens.enumerated() {
            var start: Int?
            if prefixes.contains(where: { token.hasPrefix($0) }) || words.contains(token) {
                start = i
            } else if i + 1 < tokens.count, phrases.contains(where: { $0.0 == token && tokens[i + 1].hasPrefix($0.1) }) {
                start = i
            }
            guard let start else { continue }
            let before = tokens[max(0, start - 2)..<start]
            if before.contains(where: { nearby.contains($0) }) { continue }
            return true
        }
        return false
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
