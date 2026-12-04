import XCTest
@testable import Spotr

/// Vyber jazyka primo ve Spotru (menu > Jazyk).
final class AppLanguageTests: XCTestCase {
    func testChoiceFromOverride() {
        XCTAssertEqual(AppLanguage.choice(fromOverride: nil), .system)
        XCTAssertEqual(AppLanguage.choice(fromOverride: []), .system)
        XCTAssertEqual(AppLanguage.choice(fromOverride: ["cs"]), .czech)
        // Nastaveni iPhonu muze zapsat jazyk i s oblasti.
        XCTAssertEqual(AppLanguage.choice(fromOverride: ["cs-CZ"]), .czech)
        XCTAssertEqual(AppLanguage.choice(fromOverride: ["en-GB", "cs"]), .english)
        // Jazyk, ktery Spotr neumi, se bere jako podle telefonu.
        XCTAssertEqual(AppLanguage.choice(fromOverride: ["de"]), .system)
    }

    func testResolvedOwnChoiceWins() {
        XCTAssertEqual(AppLanguage.resolved(.czech, phoneLanguages: ["en-US"]), "cs")
        XCTAssertEqual(AppLanguage.resolved(.english, phoneLanguages: ["cs-CZ"]), "en")
    }

    func testResolvedFollowsPhone() {
        XCTAssertEqual(AppLanguage.resolved(.system, phoneLanguages: ["cs-CZ", "en"]), "cs")
        XCTAssertEqual(AppLanguage.resolved(.system, phoneLanguages: ["en-US", "cs-US"]), "en")
        // Prvni jazyk telefonu Spotr neumi, druhy ano.
        XCTAssertEqual(AppLanguage.resolved(.system, phoneLanguages: ["de-DE", "cs"]), "cs")
        // Nic, co Spotr umi: anglictina.
        XCTAssertEqual(AppLanguage.resolved(.system, phoneLanguages: ["de-DE", "fr"]), "en")
        XCTAssertEqual(AppLanguage.resolved(.system, phoneLanguages: []), "en")
    }

    func testBaseCode() {
        XCTAssertEqual(AppLanguage.baseCode("cs-CZ"), "cs")
        XCTAssertEqual(AppLanguage.baseCode("zh-Hans-CN"), "zh")
        XCTAssertEqual(AppLanguage.baseCode("en_US"), "en")
        XCTAssertEqual(AppLanguage.baseCode("EN"), "en")
    }
}
