import XCTest
@testable import Spotr

/// Pozvanka do crew pres stranku Spotru: iCloud odkaz -> stranka s kodem za # -> spotr://crew -> iCloud odkaz.
final class CrewInviteTests: XCTestCase {
    private let share = URL(string: "https://www.icloud.com/share/0aBcD_e-FgH123xyz#Test_crew")!

    func testCodeFromICloudLink() {
        XCTAssertEqual(CrewInvite.code(fromShareURL: share), "0aBcD_e-FgH123xyz")
        XCTAssertEqual(CrewInvite.code(fromShareURL: URL(string: "https://icloud.com/share/0abcdefgh")!), "0abcdefgh")
        XCTAssertNil(CrewInvite.code(fromShareURL: URL(string: "https://www.icloud.com/notes/0abcdefgh")!))
        XCTAssertNil(CrewInvite.code(fromShareURL: URL(string: "https://evil.example/share/0abcdefgh")!))
        XCTAssertNil(CrewInvite.code(fromShareURL: URL(string: "https://www.icloud.com/share/")!))
    }

    func testPageLinkKeepsCodeAfterHash() {
        let page = CrewInvite.pageURL(forShareURL: share)
        XCTAssertEqual(page.absoluteString, "https://krechkry.github.io/spotr/crew#0aBcD_e-FgH123xyz")
        // Kod je jen ve fragmentu, na server nejde.
        XCTAssertEqual(page.path, "/spotr/crew")
        XCTAssertNil(page.query)
        // Nezname odkazy zustanou, jak jsou.
        let other = URL(string: "https://example.com/x")!
        XCTAssertEqual(CrewInvite.pageURL(forShareURL: other), other)
    }

    func testAppLinkBackToICloud() {
        let app = URL(string: "spotr://crew?share=0aBcD_e-FgH123xyz")!
        XCTAssertTrue(CrewInvite.isAppLink(app))
        let code = CrewInvite.code(fromAppLink: app)
        XCTAssertEqual(code, "0aBcD_e-FgH123xyz")
        XCTAssertEqual(CrewInvite.iCloudURL(code: code!)?.absoluteString, "https://www.icloud.com/share/0aBcD_e-FgH123xyz")
        // Cely iCloud odkaz v share taky projde.
        let full = URL(string: "spotr://crew?share=https%3A%2F%2Fwww.icloud.com%2Fshare%2F0aBcD_e-FgH123xyz")!
        XCTAssertEqual(CrewInvite.code(fromAppLink: full), "0aBcD_e-FgH123xyz")
    }

    /// Universal Links (od verze 1.2): iPhone otevre primo stranku pozvanky, kod je za #.
    func testPageLinkOpenedInApp() {
        let page = CrewInvite.pageURL(forShareURL: share)
        XCTAssertTrue(CrewInvite.isLink(page))
        XCTAssertEqual(CrewInvite.code(fromLink: page), "0aBcD_e-FgH123xyz")
        XCTAssertEqual(CrewInvite.code(fromLink: URL(string: "https://krechkry.github.io/spotr/crew.html#0aBcD_e-FgH123xyz")!), "0aBcD_e-FgH123xyz")
        XCTAssertEqual(CrewInvite.code(fromLink: URL(string: "spotr://crew?share=0aBcD_e-FgH123xyz")!), "0aBcD_e-FgH123xyz")
        // Stranka bez kodu nebo s rozbitym kodem: appka rekne, ze je odkaz rozbity.
        XCTAssertNil(CrewInvite.code(fromLink: URL(string: "https://krechkry.github.io/spotr/crew")!))
        XCTAssertNil(CrewInvite.code(fromLink: URL(string: "https://krechkry.github.io/spotr/crew#../x")!))
        // Uplne bez kodu (nahled v Messengeru): jina rada nez u poskozeneho kodu.
        for link in ["https://krechkry.github.io/spotr/crew", "https://krechkry.github.io/spotr/crew#", "https://krechkry.github.io/spotr/crew?fbclid=abc", "spotr://crew", "spotr://crew?share="] {
            XCTAssertTrue(CrewInvite.isMissingCode(URL(string: link)!), link)
            XCTAssertNil(CrewInvite.code(fromLink: URL(string: link)!), link)
        }
        for link in ["https://krechkry.github.io/spotr/crew#../x", "spotr://crew?share=abc", "https://krechkry.github.io/spotr/crew#0aBcD_e-FgH123xyz", "https://krechkry.github.io/spotr/spot"] {
            XCTAssertFalse(CrewInvite.isMissingCode(URL(string: link)!), link)
        }
        // Co socialni site prilepi pred #, nevadi.
        XCTAssertEqual(CrewInvite.code(fromLink: URL(string: "https://krechkry.github.io/spotr/crew?fbclid=abc#0aBcD_e-FgH123xyz")!), "0aBcD_e-FgH123xyz")
        XCTAssertFalse(CrewInvite.isLink(URL(string: "https://krechkry.github.io/spotr/spot#0aBcD_e-FgH123xyz")!))
        XCTAssertFalse(CrewInvite.isLink(URL(string: "https://evil.example/spotr/crew#0aBcD_e-FgH123xyz")!))
    }

    func testBrokenCodes() {
        XCTAssertFalse(CrewInvite.isAppLink(URL(string: "spotr://shared")!))
        XCTAssertNil(CrewInvite.code(fromAppLink: URL(string: "spotr://crew")!))
        XCTAssertNil(CrewInvite.code(fromAppLink: URL(string: "spotr://crew?share=")!))
        XCTAssertNil(CrewInvite.code(fromAppLink: URL(string: "spotr://crew?share=abc")!))
        XCTAssertNil(CrewInvite.code(fromAppLink: URL(string: "spotr://crew?share=0abc%20def%3Cx%3E")!))
        XCTAssertNil(CrewInvite.code(fromAppLink: URL(string: "spotr://crew?share=0ab%C4%8Ddefgh")!))
        XCTAssertNil(CrewInvite.iCloudURL(code: "../../etc"))
        XCTAssertTrue(CrewInvite.isValid(code: "0demo_spotr_crew"))
    }
}
