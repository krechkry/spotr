import XCTest
@testable import Spotr

/// Kdy prekladat texty spotu: rozpoznani jazyka, prahy jistoty a jazyky ctenare. Texty jsou vymyslene.
final class TranslationTests: XCTestCase {
    func testLongTextsAreRecognized() {
        XCTAssertEqual(TranslationRule.language(of: "Dlouhé zalomené zábradlí u schodů, hladký rozjezd. Večer chodí ochranka."), "cs")
        XCTAssertEqual(TranslationRule.language(of: "Long kinked rail by the stairs, smooth run up. Security comes at night."), "en")
        XCTAssertEqual(TranslationRule.language(of: "Bordillos de mármol bajo el monumento, casi siempre encerados por la tarde."), "es")
        XCTAssertEqual(TranslationRule.language(of: "Lange Treppe mit Geländer neben der Schule, am Wochenende ist es ruhig."), "de")
    }

    func testShortNamesAreNotGuessed() {
        // Kratke nazvy jsou v kazdem jazyce neco jineho: radsi neprekladat.
        XCTAssertNil(TranslationRule.language(of: "Kicker"))
        XCTAssertNil(TranslationRule.language(of: "Schody"))
        XCTAssertNil(TranslationRule.language(of: "Hubba ledge"))
        XCTAssertNil(TranslationRule.language(of: "12 stair"))
        XCTAssertNil(TranslationRule.language(of: ""))
    }

    func testSpotNameIsRecognizedWithDescription() {
        // Kratky nazev bez hacku a carek nestaci, s popisem ano.
        XCTAssertNil(TranslationRule.language(of: "Big handrail"))
        XCTAssertEqual(TranslationRule.language(ofSpot: ["Big handrail", "Zábradlí u schodů, večer tam chodí ochranka a vyhazuje."]), "cs")
        XCTAssertEqual(TranslationRule.language(ofSpot: ["Letná handrail", "Zábradlí u schodů, večer tam chodí ochranka a vyhazuje.", ""]), "cs")
    }

    func testLinksAndNumbersAreNotLetters() {
        XCTAssertEqual(LanguageGuess.letterCount("https://www.youtube.com/watch?v=abc 1:23"), 0)
        XCTAssertEqual(LanguageGuess.letterCount("Žižkov 2019"), 6)
    }

    func testCzechAndSlovakAreOneFamily() {
        XCTAssertTrue(TranslationRule.sameFamily("cs", "sk"))
        XCTAssertTrue(TranslationRule.sameFamily("en-GB", "en"))
        XCTAssertFalse(TranslationRule.sameFamily("cs", "pl"))
        // Slovensky text se ceskemu ctenari neprekladá.
        XCTAssertFalse(TranslationRule.shouldTranslate(source: "sk", readerLanguages: ["cs"], isMine: false))
    }

    func testWhenToTranslate() {
        XCTAssertTrue(TranslationRule.shouldTranslate(source: "cs", readerLanguages: ["en"], isMine: false))
        XCTAssertFalse(TranslationRule.shouldTranslate(source: "en", readerLanguages: ["en"], isMine: false))
        // Jazyk telefonu i jazyk appky ctenar cte.
        XCTAssertFalse(TranslationRule.shouldTranslate(source: "en", readerLanguages: ["cs", "en"], isMine: false))
        // Moje texty nikdy.
        XCTAssertFalse(TranslationRule.shouldTranslate(source: "de", readerLanguages: ["cs"], isMine: true))
        // Nejisty jazyk ne.
        XCTAssertFalse(TranslationRule.shouldTranslate(source: nil, readerLanguages: ["en"], isMine: false))
        XCTAssertFalse(TranslationRule.shouldTranslate(source: "de", readerLanguages: [], isMine: false))
    }

    func testReaderLanguagesAndTargets() {
        XCTAssertEqual(TranslationRule.readerLanguages(preferred: ["cs-CZ", "en-US", "en-GB"], app: "cs"), ["cs", "en"])
        XCTAssertEqual(TranslationRule.readerLanguages(preferred: ["de-AT"], app: "en"), ["de", "en"])
        XCTAssertEqual(TranslationRule.targets(preferred: ["de-AT", "de-DE"], app: "en"), ["de-AT", "en"])
        XCTAssertEqual(TranslationRule.base("zh-Hant"), "zh")
    }
}
