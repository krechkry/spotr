import Foundation

/// Odhad typu spotu z nazvu (a z vrstvy nebo typu v souboru), cesky i anglicky.
/// Treba "manual pad with cool wallrides" = manual pad + wallride, "habba 8 stairs" = upledge/downledge + schody, "Gap over the ledge" = gap + bedna.
/// Vraci typy od hlavniho, prazdne pole = nepoznano.
enum TypeGuess {
    private enum Match {
        /// cele slovo
        case word(String)
        /// slovo zacina timhle (ceske pady: schod -> schody, schodech)
        case prefix(String)
        /// vic slov za sebou
        case phrase(String)
    }

    /// Poradi = priorita pro hlavni typ.
    private static let rules: [(SpotType, [Match])] = [
        (.railDown, [.word("downrail"), .phrase("down rail"), .word("handrail"), .phrase("hand rail"), .word("uprail"),
                     .phrase("up rail"), .word("kink"), .prefix("kinked"), .prefix("zabradl")]),
        (.boxDown, [.prefix("hubba"), .prefix("habba"), .word("downledge"), .phrase("down ledge"), .word("upledge"),
                    .phrase("up ledge"), .phrase("ledge down"), .prefix("downbox"), .phrase("down box")]),
        (.railFlat, [.prefix("rail"), .word("flatbar"), .phrase("flat bar"), .word("bar"), .word("tyc"), .prefix("trubk")]),
        (.gap, [.prefix("gap"), .prefix("mezer"), .word("drop"), .prefix("dropp"), .word("sraz")]),
        (.manualPad, [.prefix("manual"), .word("pad"), .word("pads")]),
        (.boxFlat, [.prefix("ledge"), .word("box"), .prefix("bedn"), .prefix("curb"), .prefix("bench"),
                    .prefix("lavic"), .prefix("lavick"), .prefix("obrubn"), .word("hrana"), .word("hrany"),
                    .prefix("zidk"), .word("block")]),
        (.stairs, [.prefix("stair"), .prefix("schod"), .word("steps"), .word("set"), .word("sety"), .word("stufen")]),
        (.wallride, [.prefix("wallride"), .phrase("wall ride"), .word("wall"), .prefix("zed"), .word("zdi")]),
        (.bank, [.prefix("bank"), .prefix("sikmin"), .prefix("nahrn"), .word("slope")]),
        (.quarter, [.word("quarter"), .word("qp"), .prefix("transition"), .word("tranny"), .prefix("bowl"), .prefix("radius"),
                    .prefix("ramp"), .word("pool"), .word("vert"), .prefix("pipe")]),
        (.other, [.prefix("jib"), .prefix("sculpt"), .prefix("soch"), .prefix("sousos"), .prefix("tire"),
                  .prefix("pneumat")]),
    ]

    static func types(for text: String) -> [SpotType] {
        let normalized = ImportText.words(text)
        let tokens = normalized.split(separator: " ").map(String.init)
        guard !tokens.isEmpty else { return [] }
        let joined = " " + tokens.joined(separator: " ") + " "
        var found: [SpotType] = []
        for (type, matches) in rules {
            let hit = matches.contains { m in
                switch m {
                case .word(let w): tokens.contains(w)
                case .prefix(let p): tokens.contains { $0.hasPrefix(p) }
                case .phrase(let p): joined.contains(" \(p) ")
                }
            }
            if hit { found.append(type) }
        }
        // Rail u schodu je skoro vzdycky zabradli dolu.
        if found.contains(.railFlat), found.contains(.stairs), !found.contains(.railDown) {
            found = found.map { $0 == .railFlat ? .railDown : $0 }
        }
        // "downrail" obsahuje i rail: nedavat oboji.
        if found.contains(.railDown) { found.removeAll { $0 == .railFlat } }
        if found.contains(.boxDown) { found.removeAll { $0 == .boxFlat } }
        return found
    }
}
