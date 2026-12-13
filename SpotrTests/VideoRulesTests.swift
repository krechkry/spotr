import XCTest
@testable import Spotr

/// Kratka videa ze spotu (verze 1.1): 8 s, 720p, bez zvuku, nejvys 2 na spot.
final class VideoRulesTests: XCTestCase {

    func testLimitsFromKrystof() {
        XCTAssertEqual(VideoRules.maxDuration, 8)
        XCTAssertEqual(VideoRules.maxShortSide, 720)
        XCTAssertEqual(VideoRules.maxPerSpot, 2)
    }

    func testVideoIDs() {
        let id = VideoRules.newID()
        XCTAssertTrue(VideoRules.isVideo(id))
        XCTAssertFalse(VideoRules.isVideo(UUID().uuidString))
        XCTAssertNotEqual(VideoRules.newID(), id)
        // Id videa nesmi mit tecku (jmena zaznamu v iCloudu "photo.<id>").
        XCTAssertFalse(id.contains("."))
        XCTAssertTrue(VideoRules.isVideoFile(URL(fileURLWithPath: "/tmp/a.MOV")))
        XCTAssertTrue(VideoRules.isVideoFile(URL(fileURLWithPath: "/tmp/a.mp4")))
        XCTAssertFalse(VideoRules.isVideoFile(URL(fileURLWithPath: "/tmp/a.jpg")))
    }

    func testTwoVideosPerSpot() {
        let v1 = VideoRules.newID(), v2 = VideoRules.newID(), v3 = VideoRules.newID()
        XCTAssertEqual(VideoRules.remaining(existing: ["a", "b"]), 2)
        XCTAssertEqual(VideoRules.remaining(existing: [v1]), 1)
        XCTAssertEqual(VideoRules.remaining(existing: [v1, v2, v3]), 0)

        // Fotky projdou vsechny, videa jen do limitu a v poradi.
        let result = VideoRules.limit(existing: ["a", v1], adding: ["b", v2, "c", v3])
        XCTAssertEqual(result.accepted, ["b", v2, "c"])
        XCTAssertEqual(result.dropped, [v3])

        let full = VideoRules.limit(existing: [v1, v2], adding: [v3, "x"])
        XCTAssertEqual(full.accepted, ["x"])
        XCTAssertEqual(full.dropped, [v3])

        let empty = VideoRules.limit(existing: [], adding: [v1, v2, v3])
        XCTAssertEqual(empty.accepted, [v1, v2])
    }

    func testTrimWindow() {
        XCTAssertFalse(VideoRules.needsTrim(duration: 8))
        XCTAssertFalse(VideoRules.needsTrim(duration: 8.03))
        XCTAssertTrue(VideoRules.needsTrim(duration: 8.5))
        // Okno 8 s cele uvnitr videa.
        XCTAssertEqual(VideoRules.clampStart(5, duration: 20), 5)
        XCTAssertEqual(VideoRules.clampStart(15, duration: 20), 12)
        XCTAssertEqual(VideoRules.clampStart(-3, duration: 20), 0)
        XCTAssertEqual(VideoRules.clampStart(.nan, duration: 20), 0)
        XCTAssertEqual(VideoRules.window(start: 15, duration: 20), 12...20)
        // Kratke video: cele.
        XCTAssertEqual(VideoRules.window(start: 2, duration: 5), 0...5)
    }

    func testOutputSize720p() {
        // Na sirku 4K -> 1280 x 720.
        XCTAssertEqual(VideoRules.outputSize(natural: CGSize(width: 3840, height: 2160)), CGSize(width: 1280, height: 720))
        // Na vysku 1080 x 1920 -> 720 x 1280 (orientace zustava).
        XCTAssertEqual(VideoRules.outputSize(natural: CGSize(width: 1080, height: 1920)), CGSize(width: 720, height: 1280))
        // Otocene rozmery z transformace muzou byt zaporne.
        XCTAssertEqual(VideoRules.outputSize(natural: CGSize(width: -1080, height: 1920)), CGSize(width: 720, height: 1280))
        // Mensi se nezvetsuje, rozmery sude.
        XCTAssertEqual(VideoRules.outputSize(natural: CGSize(width: 640, height: 480)), CGSize(width: 640, height: 480))
        XCTAssertEqual(VideoRules.outputSize(natural: CGSize(width: 1441, height: 1081)).height, 720)
        let odd = VideoRules.outputSize(natural: CGSize(width: 1000, height: 1001))
        XCTAssertEqual(Int(odd.width) % 2, 0)
        XCTAssertEqual(Int(odd.height) % 2, 0)
        XCTAssertEqual(VideoRules.outputSize(natural: .zero), .zero)
    }

    func testFrameRateCap() {
        XCTAssertTrue(VideoRules.keepsFrame(time: 0, lastKept: nil))
        // 30 fps projde cele.
        XCTAssertTrue(VideoRules.keepsFrame(time: 1.0 / 30, lastKept: 0))
        // 120 fps: kazdy ctvrty.
        var kept = 0
        var last: Double?
        for frame in 0..<120 {
            let time = Double(frame) / 120
            if VideoRules.keepsFrame(time: time, lastKept: last) { kept += 1; last = time }
        }
        XCTAssertEqual(kept, 30)
    }

    func testSampleTimes() {
        XCTAssertEqual(VideoRules.sampleTimes(duration: 8, count: 4), [1, 3, 5, 7])
        XCTAssertEqual(VideoRules.sampleTimes(duration: 0), [])
        XCTAssertEqual(VideoRules.sampleTimes(duration: 8).count, VideoRules.checkFrames)
    }

    func testDurationText() {
        XCTAssertEqual(VideoRules.durationText(8), "0:08")
        XCTAssertEqual(VideoRules.durationText(75.4), "1:15")
        XCTAssertEqual(VideoRules.durationText(-1), "0:00")
    }

    func testVerdictFromFrames() {
        // Vsechny snimky ok.
        XCTAssertEqual(VideoRules.combine([.ok, .ok, .ok, .ok]), .ok)
        XCTAssertEqual(VideoRules.combine([]), .ok)
        // Vsechny jidlo: blok.
        XCTAssertEqual(VideoRules.combine([.blocked(.food), .blocked(.food), .blocked(.food), .blocked(.food)]), .blocked(.food))
        // Jeden podezrely snimek: sporne, ne blok (radsi nechat projit).
        XCTAssertEqual(VideoRules.combine([.ok, .blocked(.screen), .ok, .ok]), .unsure(.screen))
        XCTAssertEqual(VideoRules.combine([.ok, .unsure(.home), .ok, .ok]), .unsure(.home))
        // Nejcastejsi duvod.
        XCTAssertEqual(VideoRules.combine([.blocked(.food), .blocked(.animal), .blocked(.animal), .blocked(.food), .blocked(.animal)]), .blocked(.animal))
        // Lidi ve videu jsou normalni (jezdec), video nezastavi.
        XCTAssertEqual(VideoRules.combine([.blocked(.people), .blocked(.people), .ok, .ok]), .ok)
        XCTAssertEqual(VideoRules.combine([.blocked(.people), .blocked(.people), .blocked(.people), .blocked(.people)]), .ok)
        XCTAssertEqual(VideoRules.combine([.blocked(.people), .blocked(.portrait), .blocked(.people), .blocked(.people)]), .unsure(.portrait))
    }

    func testLocationFromVideoMetadata() {
        let prague = VideoRules.parseISO6709("+50.0875+014.4213+000.000/")
        XCTAssertEqual(prague?.latitude ?? 0, 50.0875, accuracy: 0.0001)
        XCTAssertEqual(prague?.longitude ?? 0, 14.4213, accuracy: 0.0001)
        let west = VideoRules.parseISO6709("+40.7128-074.0060/")
        XCTAssertEqual(west?.longitude ?? 0, -74.006, accuracy: 0.0001)
        XCTAssertNil(VideoRules.parseISO6709(""))
        XCTAssertNil(VideoRules.parseISO6709("+95.0+014.0/"))
    }
}
