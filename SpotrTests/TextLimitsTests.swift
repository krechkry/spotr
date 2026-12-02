import XCTest
@testable import Spotr

/// Limity textu, Enter bez noveho radku a orezani vlozeneho textu.
final class TextLimitsTests: XCTestCase {
    func testLimits() {
        XCTAssertEqual(TextKind.spotName.limit, 60)
        XCTAssertEqual(TextKind.spotNote.limit, 500)
        XCTAssertEqual(TextKind.nickname.limit, 24)
        XCTAssertEqual(TextKind.listName.limit, 40)
        XCTAssertEqual(TextKind.importLink.limit, 2000)
        for kind in TextKind.allCases { XCTAssertGreaterThan(kind.limit, 0) }
    }

    func testTypingWithinLimit() {
        let edit = TextLimits.edit(old: "Letn", new: "Letná", kind: .spotName)
        XCTAssertEqual(edit, TextEdit(text: "Letná", submitted: false))
    }

    func testEnterSubmitsWithoutNewLine() {
        XCTAssertEqual(TextLimits.edit(old: "Nice ledge", new: "Nice ledge\n", kind: .spotNote),
                       TextEdit(text: "Nice ledge", submitted: true))
        // Enter uprostred textu
        XCTAssertEqual(TextLimits.edit(old: "ab", new: "a\nb", kind: .knowledgeTitle),
                       TextEdit(text: "ab", submitted: true))
        // Enter, ktery zaroven potvrdi opravu slova
        XCTAssertEqual(TextLimits.edit(old: "teh", new: "the\n", kind: .spotNote),
                       TextEdit(text: "the", submitted: true))
    }

    func testPastedLinesBecomeOneLine() {
        let edit = TextLimits.edit(old: "Spot: ", new: "Spot: Stairs\n\n  watch out\nfor guards", kind: .spotNote)
        XCTAssertEqual(edit, TextEdit(text: "Spot: Stairs watch out for guards", submitted: false))
    }

    func testPasteIsCutToLimit() {
        let long = String(repeating: "x", count: 100_000)
        let edit = TextLimits.edit(old: "", new: long, kind: .spotNote)
        XCTAssertEqual(edit.text.count, 500)
        XCTAssertFalse(edit.submitted)
        // Vlozeni doprostred orizne vlozeny kus, text kolem zustane.
        let middle = TextLimits.edit(old: "abcdef", new: "abc" + String(repeating: "y", count: 100) + "def", kind: .listName)
        XCTAssertEqual(middle.text, "abc" + String(repeating: "y", count: 34) + "def")
    }

    func testTypingAtLimitIsBlocked() {
        let full = String(repeating: "a", count: 24)
        XCTAssertEqual(TextLimits.edit(old: full, new: full + "b", kind: .nickname).text, full)
        // Mazani jde vzdy.
        XCTAssertEqual(TextLimits.edit(old: full, new: String(full.dropLast()), kind: .nickname).text.count, 23)
    }

    func testOldTextOverLimitStaysButDoesNotGrow() {
        let old = String(repeating: "a", count: 70)
        XCTAssertEqual(TextLimits.edit(old: old, new: old + "b", kind: .spotName).text, old)
        XCTAssertEqual(TextLimits.edit(old: old, new: String(old.dropLast()), kind: .spotName).text.count, 69)
    }

    func testEmojiAreNotSplit() {
        let text = String(repeating: "🛹", count: 70)
        let clean = TextLimits.clean(text, .spotName)
        XCTAssertEqual(clean.count, 60)
        XCTAssertTrue(clean.allSatisfy { $0 == "🛹" })
    }

    func testCleanForeignText() {
        XCTAssertEqual(TextLimits.clean("Big\nrail\r\n", .spotName), "Big rail")
        XCTAssertEqual(TextLimits.clean(String(repeating: "n", count: 1000), .nickname).count, 24)
        // Popis spotu si radky nechava (import, starsi verze), jen se orizne.
        XCTAssertEqual(TextLimits.clean("One\nTwo", .spotNote), "One\nTwo")
        XCTAssertEqual(TextLimits.clean(String(repeating: "x", count: 9999), .spotNote).count, 500)
    }

    func testSingleLine() {
        XCTAssertEqual(TextLimits.singleLine("a\nb"), "a b")
        XCTAssertEqual(TextLimits.singleLine("\nstart"), "start")
        XCTAssertEqual(TextLimits.singleLine("end \n"), "end")
        XCTAssertEqual(TextLimits.singleLine("a \n\n b"), "a b")
        XCTAssertEqual(TextLimits.singleLine("no breaks  here"), "no breaks  here")
    }

    func testCounterOnlyNearLimit() {
        XCTAssertFalse(TextLimits.showsCounter(count: 100, kind: .spotNote))
        XCTAssertFalse(TextLimits.showsCounter(count: 399, kind: .spotNote))
        XCTAssertTrue(TextLimits.showsCounter(count: 400, kind: .spotNote))
        XCTAssertTrue(TextLimits.showsCounter(count: 80, kind: .knowledgeTitle))
        // Kratka pole pocitadlo nemaji.
        XCTAssertFalse(TextLimits.showsCounter(count: 24, kind: .nickname))
    }
}
