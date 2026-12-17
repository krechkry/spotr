import XCTest
import UIKit

/// Fotky v Upravit skutecnym tuknutim (od 2026-12-17). Tester z TestFlightu: vlastni fotky v Upravit
/// nesly smazat. Krizek, Ulozit a znovu otevrena uprava i po novem spusteni, pak poradi podrzenim.
/// Pousti se s ostatnimi testy (Cmd+U, CI), bez iCloudu (`-noSync`) na ukazkovem spotu.
final class EditPhotosUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Tri vymyslene fotky do slozky, kterou appka nacte jako vybrane (`-editAddPhotos`).
    private func makePhotos() throws -> String {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("spotr-uitest-photos")
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (i, hue) in [0.0, 0.33, 0.66].enumerated() {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 800, height: 600)).image { ctx in
                UIColor(hue: hue, saturation: 0.5, brightness: 0.8, alpha: 1).setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: 800, height: 600))
            }
            try XCTUnwrap(image.jpegData(compressionQuality: 0.8)).write(to: folder.appendingPathComponent("photo\(i + 1).jpg"))
        }
        return folder.path
    }

    private func openEditor(_ extra: [String] = []) {
        app.launchArguments = ["-AppleLanguages", "(en)", "-noSync", "-sampleSpots", "-demoTravel",
                               "-openSpotNamed", "Demo trip Prague", "-cardLarge", "-editSpot"] + extra
        app.launch()
    }

    /// Krizky v poradi zleva (identifikator `removePhoto.<id fotky>`).
    private var removeButtons: [XCUIElement] {
        app.buttons.matching(identifier: "Remove photo").allElementsBoundByIndex.sorted { $0.frame.minX < $1.frame.minX }
    }

    private var photoOrder: [String] { removeButtons.map(\.identifier) }

    private func waitForPhotos(_ count: Int, timeout: TimeInterval = 30) {
        let deadline = Date().addingTimeInterval(timeout)
        while app.buttons.matching(identifier: "Remove photo").count != count && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        XCTAssertEqual(app.buttons.matching(identifier: "Remove photo").count, count)
    }

    private func save() {
        app.navigationBars.buttons["Save"].tap()
        XCTAssertTrue(app.navigationBars.buttons["Save"].waitForNonExistence(timeout: 5))
    }

    func testRemoveAndReorderPhotosInEditor() throws {
        // Spot s jednou fotkou dostane tri dalsi a ulozi se.
        openEditor(["-editAddPhotos", try makePhotos()])
        waitForPhotos(4)
        save()
        app.terminate()

        // Smazat druhou fotku krizkem, Ulozit, znovu otevrit (i po novem spusteni).
        openEditor()
        waitForPhotos(4, timeout: 10)
        let before = photoOrder
        removeButtons[1].tap()
        waitForPhotos(3, timeout: 3)
        XCTAssertFalse(photoOrder.contains(before[1]))
        save()
        app.buttons["Edit"].firstMatch.tap()
        waitForPhotos(3, timeout: 10)
        XCTAssertEqual(photoOrder, before.enumerated().filter { $0.offset != 1 }.map(\.element))

        // Poradi podrzenim: prvni fotku podrzet uprostred (dlazdice 84 bodu, krizek v pravem hornim rohu)
        // a posunout o jedno misto doprava.
        let kept = photoOrder
        let first = removeButtons[0].frame
        let tile = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: first.maxX - 42, dy: first.minY + 42))
        tile.press(forDuration: 0.8, thenDragTo: tile.withOffset(CGVector(dx: 100, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.4)
        let deadline = Date().addingTimeInterval(3)
        while photoOrder == kept && Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.3)) }
        XCTAssertEqual(photoOrder, [kept[1], kept[0], kept[2]])
        save()
        app.terminate()

        openEditor()
        waitForPhotos(3, timeout: 10)
        XCTAssertEqual(photoOrder, [kept[1], kept[0], kept[2]])
    }
}
