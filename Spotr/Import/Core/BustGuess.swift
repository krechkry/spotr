import Foundation

/// Odhad vyhazovani z popisu spotu, cesky i anglicky. Treba "nice stairsets, instant bust" = vyhazuji hned.
/// Vraci nil, kdyz popis o vyhazovani nic nerika.
enum BustGuess {
    static func level(for text: String) -> BustLevel? {
        let tokens = ImportText.words(text).split(separator: " ").map(String.init)
        guard !tokens.isEmpty else { return nil }
        let joined = " " + tokens.joined(separator: " ") + " "
        func has(_ phrase: String) -> Bool { joined.contains(" \(phrase) ") }
        func starts(_ prefix: String) -> Bool { tokens.contains { $0.hasPrefix(prefix) } }

        if has("instant bust") || has("instabust") || has("bust instantly") || has("kick you out instantly")
            || has("vyhazuji hned") || has("hned vyhazuji") || has("hned vyhodi") {
            return .instant
        }
        if has("no bust") || has("never bust") || has("no security") || has("nobody cares") || starts("nevyhazuj")
            || has("chill spot") {
            return .chill
        }
        if starts("bust") || has("security") || has("ochranka") || starts("vyhazuj") || starts("vyhodi") {
            return .sometimes
        }
        return nil
    }
}
