import Foundation

/// Jazyk appky. Vyvojovy jazyk je anglictina, cestina je preklad v `Shared/Localizable.xcstrings`.
/// Telefon v cestine = cesky, v jakemkoli jinem jazyce = anglicky.
///
/// Texty ve SwiftUI (`Text("...")`, `Button("...")`) se prekladaji samy. Texty skladane v kodu
/// jdou pres `String(localized:)`, pocty pres `CountText` (kvuli tvarum 1 / 2 az 4 / 5+).
enum Loc {
    /// Jen pro testy: "cs" nebo "en" prepne texty z `CountText` a `Loc.string` do daneho jazyka.
    /// nil = jazyk telefonu.
    static var testLanguage: String?

    static var bundle: Bundle {
        guard let language = testLanguage,
              let path = Bundle.main.path(forResource: language, ofType: "lproj"),
              let bundle = Bundle(path: path)
        else { return .main }
        return bundle
    }

    static var locale: Locale {
        testLanguage.map { Locale(identifier: $0) } ?? .current
    }

    /// Prelozeny text, ktery jde v testech prepnout do jineho jazyka.
    static func string(_ value: String.LocalizationValue) -> String {
        String(localized: value, bundle: bundle, locale: locale)
    }
}

/// Pocet se spravnym tvarem v kazdem jazyce: "1 photo, 2 photos" a "1 fotka, 2 fotky, 5 fotek".
/// Tvary jsou v String Catalogu jako plural varianty.
enum CountText {
    static func photos(_ n: Int) -> String { Loc.string("\(n) photos") }
    static func spots(_ n: Int) -> String { Loc.string("\(n) spots") }
    /// "12 hotovych spotu" (nabidka zverejneni importu).
    static func readySpots(_ n: Int) -> String { Loc.string("\(n) ready spots") }
    static func lists(_ n: Int) -> String { Loc.string("\(n) lists") }
    static func people(_ n: Int) -> String { Loc.string("\(n) people") }
    static func ratings(_ n: Int) -> String { Loc.string("\(n) ratings") }
    static func changes(_ n: Int) -> String { Loc.string("\(n) changes") }
    static func reports(_ n: Int) -> String { Loc.string("\(n) reports") }
    static func points(_ n: Int) -> String { Loc.string("\(n) points") }
}
