import XCTest
@testable import Spotr

/// Poradi fotek podrzenim prstu (2026-12-06).
final class PhotoOrderTests: XCTestCase {

    func testMove() {
        XCTAssertEqual(PhotoOrder.move(["A", "B", "C", "D"], from: 0, to: 2), ["B", "C", "A", "D"])
        XCTAssertEqual(PhotoOrder.move(["A", "B", "C", "D"], from: 3, to: 0), ["D", "A", "B", "C"])
        XCTAssertEqual(PhotoOrder.move(["A", "B", "C"], from: 1, to: 1), ["A", "B", "C"])
        // Mimo rozsah: na konec, nebo nic.
        XCTAssertEqual(PhotoOrder.move(["A", "B", "C"], from: 0, to: 9), ["B", "C", "A"])
        XCTAssertEqual(PhotoOrder.move(["A", "B", "C"], from: 5, to: 0), ["A", "B", "C"])
        XCTAssertEqual(PhotoOrder.move([String](), from: 0, to: 0), [])
    }

    func testTargetFromDrag() {
        // Dlazdice 84 + mezera 10 = krok 94. Pul kroku uz posune.
        XCTAssertEqual(PhotoOrder.target(from: 0, translation: 40, step: 94, count: 4), 0)
        XCTAssertEqual(PhotoOrder.target(from: 0, translation: 50, step: 94, count: 4), 1)
        XCTAssertEqual(PhotoOrder.target(from: 0, translation: 190, step: 94, count: 4), 2)
        XCTAssertEqual(PhotoOrder.target(from: 2, translation: -100, step: 94, count: 4), 1)
        // Za kraj radku ne (Pridat na konci se nepreskoci).
        XCTAssertEqual(PhotoOrder.target(from: 1, translation: 900, step: 94, count: 4), 3)
        XCTAssertEqual(PhotoOrder.target(from: 1, translation: -900, step: 94, count: 4), 0)
        XCTAssertEqual(PhotoOrder.target(from: 0, translation: 50, step: 0, count: 4), 0)
    }

    func testOthersMakeRoom() {
        // Prvni fotka tazena na treti misto: druha a treti uhnou doleva, ctvrta zustane.
        XCTAssertEqual(PhotoOrder.shift(of: 1, from: 0, to: 2, step: 94), -94)
        XCTAssertEqual(PhotoOrder.shift(of: 2, from: 0, to: 2, step: 94), -94)
        XCTAssertEqual(PhotoOrder.shift(of: 3, from: 0, to: 2, step: 94), 0)
        // Posledni tazena na prvni misto: vsechny pred ni uhnou doprava.
        XCTAssertEqual(PhotoOrder.shift(of: 0, from: 3, to: 0, step: 94), 94)
        XCTAssertEqual(PhotoOrder.shift(of: 2, from: 3, to: 0, step: 94), 94)
        XCTAssertEqual(PhotoOrder.shift(of: 1, from: 1, to: 1, step: 94), 0)
    }

    func testShiftsMatchMove() {
        // Kam uhnou ostatni pri tazeni = kde budou po pusteni.
        let items = ["A", "B", "C", "D", "E"]
        for from in items.indices {
            for to in items.indices {
                let after = PhotoOrder.move(items, from: from, to: to)
                for index in items.indices where index != from {
                    let slot = index + Int(PhotoOrder.shift(of: index, from: from, to: to, step: 1))
                    XCTAssertEqual(after[slot], items[index], "from \(from) to \(to)")
                }
                XCTAssertEqual(after[to], items[from])
            }
        }
    }

    func testCoverInCommunityFollowsOrder() {
        // Titulni fotka v komunite: prvni zverejnena v mem poradi (soukroma fotka se preskoci).
        XCTAssertEqual(PhotoOrder.publicOrder(photoIDs: ["P", "B", "A"], published: ["A", "B"]), ["B", "A"])
        var spot = PublicSpotFields()
        spot.photoIDs = PhotoOrder.publicOrder(photoIDs: ["C", "A"], published: ["A", "C"])
        XCTAssertEqual(spot.photoIDs.first, "C")
    }
}
