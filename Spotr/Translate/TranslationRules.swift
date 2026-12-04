import Foundation
import NaturalLanguage

/// Cista logika prekladu spotu (od 2026-12-04): v jakem jazyce text je, jestli je to dost jiste
/// a jestli ho ctenari prekladat. Prekladani samo dela Apple Translation v telefonu (`SpotTranslator`),
/// uklada se jen original a nic se nikam neposila.

/// Jazyk textu podle `NLLanguageRecognizer` a jak moc si je jisty (0 az 1).
struct DetectedLanguage: Equatable {
    /// Zakladni kod jazyka, treba "cs", "en", "zh".
    let code: String
    let confidence: Double
}

enum LanguageGuess {
    /// Kolik pismen text ma (cisla, emoji a odkazy se nepocitaji).
    static func letterCount(_ text: String) -> Int {
        let withoutLinks = text
            .split(whereSeparator: \.isWhitespace)
            .filter { !$0.contains("://") && !$0.lowercased().hasPrefix("www.") }
            .joined(separator: " ")
        return withoutLinks.unicodeScalars.filter { CharacterSet.letters.contains($0) }.count
    }

    /// Nejpravdepodobnejsi jazyk textu. Blizke jazyky (cestina a slovencina) se pocitaji spolu,
    /// rozpoznavac je u kratkych textu plete a ctenar jednoho rozumi i druhemu.
    static func detect(_ text: String) -> DetectedLanguage? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        let hypotheses = recognizer.languageHypotheses(withMaximum: 5)
        guard let top = hypotheses.max(by: { $0.value < $1.value }) else { return nil }
        let code = TranslationRule.base(top.key.rawValue)
        let confidence = hypotheses
            .filter { TranslationRule.sameFamily(TranslationRule.base($0.key.rawValue), code) }
            .reduce(0) { $0 + $1.value }
        return DetectedLanguage(code: code, confidence: min(confidence, 1))
    }
}

enum TranslationRule {
    /// Kratsi text se vubec nehada (nazev "Kicker" nebo "Schody" je v kazdem jazyce neco jineho).
    static let minLetters = 12
    /// Text do tolika pismen je kratky a musi byt rozpoznany skoro jiste.
    static let shortText = 40
    static let shortConfidence = 0.9
    static let longConfidence = 0.7

    /// "en-GB" -> "en", "zh-Hant" -> "zh".
    static func base(_ identifier: String) -> String {
        let code = identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? identifier
        return code.lowercased()
    }

    /// Jazyky, ktere ctenar jednoho precte i bez prekladu (a rozpoznavac je plete).
    private static let families: [Set<String>] = [["cs", "sk"], ["nb", "nn", "no"], ["hr", "sr", "bs"]]

    static func sameFamily(_ a: String, _ b: String) -> Bool {
        let a = base(a), b = base(b)
        if a == b { return true }
        return families.contains { $0.contains(a) && $0.contains(b) }
    }

    /// Jazyk textu, kdyz je rozpoznani dost jiste. Nil = nejiste, neprekladat.
    static func language(of text: String) -> String? {
        let letters = LanguageGuess.letterCount(text)
        guard letters >= minLetters, let guess = LanguageGuess.detect(text) else { return nil }
        let needed = letters < shortText ? shortConfidence : longConfidence
        return guess.confidence >= needed ? guess.code : nil
    }

    /// Jazyk spotu: nazev, popis a nejlepsi doba dohromady. Samotny nazev byva moc kratky,
    /// s popisem se jazyk pozna mnohem lip.
    static func language(ofSpot texts: [String]) -> String? {
        language(of: texts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: ". "))
    }

    /// Jazyky, ktere ctenar cte: jazyky telefonu a jazyk appky (bez duplicit, v poradi).
    static func readerLanguages(preferred: [String], app: String?) -> [String] {
        var result: [String] = []
        for code in (preferred + [app].compactMap { $0 }).map(base) where !result.contains(code) {
            result.append(code)
        }
        return result
    }

    /// Prekladat? Jen cizi text v jistem jazyce, ktery ctenar necte. Moje vlastni texty nikdy.
    static func shouldTranslate(source: String?, readerLanguages: [String], isMine: Bool) -> Bool {
        guard !isMine, let source, !readerLanguages.isEmpty else { return false }
        return !readerLanguages.contains { sameFamily($0, source) }
    }

    /// Do jakych jazyku zkusit prekladat, v poradi: jazyky telefonu, pak jazyk appky.
    /// Ktery z nich Apple umi, se zjisti az v telefonu (`LanguageAvailability`).
    static func targets(preferred: [String], app: String?) -> [String] {
        var result: [String] = []
        for identifier in preferred + [app].compactMap({ $0 }) where !result.contains(where: { base($0) == base(identifier) }) {
            result.append(identifier)
        }
        return result
    }
}

/// Preklad v Google Prekladaci v prohlizeci (od 2026-12-04, Krystof: "Google na tuknuti"): jen pro jazyky,
/// ktere Apple neumi (cestina), jen po tuknuti ctenare a jen verejny text spotu. Appka nic neposila sama.
enum WebTranslation {
    /// Google bere v odkazu rozumne dlouhy text, delsi se zkrati.
    static let maxLength = 1500

    static func url(text: String, source: String, target: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var parts = URLComponents(string: "https://translate.google.com/")!
        parts.queryItems = [
            URLQueryItem(name: "sl", value: TranslationRule.base(source)),
            URLQueryItem(name: "tl", value: TranslationRule.base(target)),
            URLQueryItem(name: "text", value: String(trimmed.prefix(maxLength))),
            URLQueryItem(name: "op", value: "translate"),
        ]
        return parts.url
    }

    /// Jazyky, ktere Apple Translation umi (zakladni kody, zjisteno 2026-12-04 na OS 27). Jen pro iOS 17,
    /// kde se to neda zjistit za behu (`LanguageAvailability` je az od iOS 18): ostatni jazyky jdou do Googlu.
    static let appleLanguages: Set<String> = [
        "ar", "da", "de", "en", "es", "fi", "fr", "he", "hi", "id", "it", "ja", "ko", "ms",
        "nb", "nl", "pl", "pt", "ru", "sv", "th", "tr", "uk", "vi", "zh",
    ]
}

