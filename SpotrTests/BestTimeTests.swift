import XCTest
@testable import Spotr

/// Nejlepsi doba jako bublinky a prevod stareho volneho textu (nic se nesmi ztratit).
final class BestTimeTests: XCTestCase {
    func testPlainTagsConvert() {
        let result = BestTime.convert("večer, víkend")
        XCTAssertEqual(result.tags, [.evening, .weekend])
        XCTAssertEqual(result.rest, "")
    }

    func testEnglishAndOrderAndJoiners() {
        let result = BestTime.convert("Weekends and early mornings / at night")
        XCTAssertEqual(result.tags, [.night, .weekend])
        XCTAssertEqual(result.rest, "early mornings")
    }

    func testMixedKeepsTheRestAsText() {
        let result = BestTime.convert("Ráno a po zavíračce; pozor na hlídače po 19:00")
        XCTAssertEqual(result.tags, [.morning, .afterHours])
        XCTAssertEqual(result.rest, "pozor na hlídače po 19:00")
    }

    func testSentenceWithoutExactMatchStaysUntouched() {
        // "nedele vecer po 19:00" neni presne bublinka, zustane cely puvodni text.
        let text = "neděle večer po 19:00"
        let result = BestTime.convert(text)
        XCTAssertEqual(result.tags, [])
        XCTAssertEqual(result.rest, text)
    }

    func testEmpty() {
        XCTAssertEqual(BestTime.convert("  ").tags, [])
        XCTAssertEqual(BestTime.convert("  ").rest, "")
    }

    func testUnknownStoredTagsAreIgnored() {
        XCTAssertEqual(BestTimeTag.list(["dry", "rainy", "morning"]), [.morning, .dry])
    }

    func testDisplayInBothLanguages() {
        defer { Loc.testLanguage = nil }
        Loc.testLanguage = "cs"
        XCTAssertEqual(BestTime.display(tags: [.evening, .weekend], text: "po 19:00"), "Večer, Víkend, po 19:00")
        Loc.testLanguage = "en"
        XCTAssertEqual(BestTime.display(tags: [.dry], text: ""), "When dry")
    }

    func testTagsSyncAndKeepOldFingerprint() {
        let spot = Spot(name: "Rail", type: .railFlat, latitude: 50, longitude: 14)
        spot.bestTime = "po 19:00"
        let before = spot.syncFields(isPrivate: true).fingerprint
        // Spot bez bublinek ma stejny otisk jako pred aktualizaci (nenahrava se znovu).
        XCTAssertNil(spot.syncFields(isPrivate: true).bestTimeTags)
        spot.bestTimeTags = [.weekend, .evening]
        let fields = spot.syncFields(isPrivate: true)
        XCTAssertEqual(fields.bestTimeTags, ["evening", "weekend"])
        XCTAssertNotEqual(fields.fingerprint, before)

        let copy = Spot(name: "", type: .other, latitude: 0, longitude: 0)
        copy.apply(fields, keepImportURL: false)
        XCTAssertEqual(copy.bestTimeTags, [.evening, .weekend])
        XCTAssertEqual(copy.bestTime, "po 19:00")
    }
}
