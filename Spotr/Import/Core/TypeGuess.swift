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
        (.railDown, [.word("downrail"), .phrase("down rail"), .prefix("handrail"), .phrase("hand rail"), .word("uprail"),
                     .phrase("up rail"), .word("kink"), .prefix("kinked"), .prefix("zabradl"), .prefix("banister"),
                     .prefix("bannister"), .phrase("stair rail")]),
        (.boxDown, [.prefix("hubba"), .prefix("habba"), .word("downledge"), .phrase("down ledge"), .word("upledge"),
                    .phrase("up ledge"), .phrase("ledge down"), .prefix("downbox"), .phrase("down box")]),
        (.railFlat, [.prefix("rail"), .word("flatbar"), .phrase("flat bar"), .word("bar"), .word("bars"), .word("tyc"),
                     .prefix("trubk")]),
        (.gap, [.prefix("gap"), .prefix("mezer")]),
        (.drop, [.word("drop"), .word("drops"), .prefix("dropp"), .phrase("drop off"), .word("dropoff"), .word("dropoffs"),
                 .phrase("drop in"), .prefix("dropin"), .word("sraz"), .prefix("seskok"), .prefix("dropik")]),
        (.manualPad, [.prefix("manual"), .word("manny"), .word("mannys"), .word("pad"), .word("pads")]),
        (.boxFlat, [.prefix("ledge"), .word("box"), .word("boxes"), .prefix("bedn"), .prefix("curb"), .prefix("bench"),
                    .prefix("lavic"), .prefix("lavick"), .prefix("obrubn"), .word("hrana"), .word("hrany"),
                    .prefix("zidk"), .word("block"), .word("blocks"), .prefix("planter"), .phrase("picnic table")]),
        (.stairs, [.prefix("stair"), .prefix("schod"), .word("steps"), .word("set"), .word("sety"), .word("stufen")]),
        (.curvedWallride, [.phrase("curved wall"), .phrase("curved wallride"), .phrase("curved wallrides"), .phrase("curve wall"),
                           .phrase("round wall"), .phrase("curved wall ride"), .phrase("kulata zed"), .phrase("zakrivena zed"),
                           .phrase("oblouk zed"), .phrase("zed oblouk")]),
        (.wallride, [.prefix("wallride"), .phrase("wall ride"), .word("wall"), .word("walls"), .prefix("zed"), .word("zdi")]),
        (.bank, [.prefix("bank"), .prefix("sikmin"), .prefix("nahrn"), .word("slope"), .word("slopes"), .prefix("wedge"),
                 .word("embankment")]),
        (.quarter, [.prefix("quarter"), .word("qp"), .word("qps"), .prefix("transition"), .word("tranny"), .prefix("bowl"),
                    .prefix("radius"), .prefix("ramp"), .word("pool"), .word("vert"), .prefix("pipe"), .prefix("halfpipe"),
                    .prefix("kicker"), .word("spine")]),
        (.other, [.prefix("jib"), .prefix("sculpt"), .prefix("soch"), .prefix("sousos"), .prefix("tire"),
                  .prefix("pneumat"), .prefix("bollard"), .prefix("boulder")]),
    ]

    static func types(for text: String) -> [SpotType] {
        // Skatepark, pumptrack, bikepark (od 2026-12-05): park je jen park, street typy se k nemu nepridavaji.
        if let park = SkateparkGuess.parkType(text: text) { return [park] }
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
        // "curved wallride" obsahuje i wallride.
        if found.contains(.curvedWallride) { found.removeAll { $0 == .wallride } }
        return found
    }
}

/// Typ vrstvy (skupiny) v importu podle jejiho jmena (od 1.0.1). Krystofa mate, ze kazda vrstva zacinala
/// na Random jib: vrstva "Rails" ted rovnou dostane rail, "Ledges" ledge. Vrstva bez odhadu je "Podle jmena"
/// (`nil`): typ dostane kazdy spot podle sveho jmena.
enum LayerType {
    /// Odhad typu vrstvy z jejiho jmena, `nil` = podle jmena kazdeho spotu.
    static func guess(layer: String) -> SpotType? {
        TypeGuess.types(for: layer).first
    }

    /// Typy spotu ve vrstve. `layer` je typ vrstvy (`nil` = podle jmena), `guessed` odhad ze jmena spotu.
    /// Kdyz jmeno spotu rika presneji to same (vrstva Rail, spot "handrail" = upraill / downrail), vyhraje jmeno.
    static func types(layer: SpotType?, guessed: [SpotType]) -> [SpotType] {
        guard let layer else { return guessed.isEmpty ? [.other] : guessed }
        if layer.isPark { return [layer] }
        if let first = guessed.first, layer != .other, first.category == layer.category {
            return guessed
        }
        return [layer] + guessed.filter { $0 != layer }
    }
}
