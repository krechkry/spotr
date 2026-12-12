import XCTest
@testable import Spotr

/// Odkaz na spot (od verze 1.2): slozeni, cteni a nedoveryhodny vstup.
final class SpotLinkTests: XCTestCase {
    private let id = UUID(uuidString: "3F2504E0-4F89-41D3-9A0C-0305E82C3301")!
    private let info = SpotLink.Info(name: "Žižkov & rail #1 = 50 %", type: .railDown, latitude: 50.0875, longitude: 14.4213)

    private func appLink(_ query: String) -> URL { URL(string: "spotr://spot?\(query)")! }

    // MARK: Slozeni a cteni zpatky

    private let shortID = UUID(uuidString: "A929C4EB-356C-4CDC-858F-4A736C9C05ED")!
    private let code = "qSnE6zVsTNyFj0pzbJwF7Q"

    private func page(_ tail: String) -> URL { URL(string: "https://krechkry.github.io/spotr/spot\(tail)")! }

    func testPublicLinkIsShort() {
        let url = SpotLink.pageURL(.publicSpot(shortID))
        XCTAssertEqual(url.absoluteString, "https://krechkry.github.io/spotr/spot?\(code)")
        XCTAssertEqual(SpotLink.target(of: url), .publicSpot(shortID))
        XCTAssertEqual(SpotLink.target(of: appLink(code)), .publicSpot(shortID))
        // Cely odkaz zustane jeden klikaci odkaz i ve zprave.
        XCTAssertEqual(PlaceLink.urls(in: "Rail (Rail)\n\(url.absoluteString)").map(\.absoluteString), [url.absoluteString])
        for id in (0..<300).map({ _ in UUID() }) + [UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF")!, UUID(uuidString: "FBEFBEFB-EFBE-4FBE-BBEF-BEFBEFBEFBEF")!] {
            let code = SpotLink.shortCode(id)
            XCTAssertNotNil(code.wholeMatch(of: /[A-Za-z0-9_\-]{22}/), code)
            XCTAssertEqual(SpotLink.target(of: SpotLink.pageURL(.publicSpot(id))), .publicSpot(id))
        }
    }

    func testShortLinkWithSocialTails() {
        for tail in ["&fbclid=IwAR0x-y_z", "&utm_source=ig&utm_medium=share", "&igsh=MzRlODBiNWFlZA==", "?fbclid=abc", "=", "=&fbclid=abc", ".", ")", "%29", "&", "#", "#:~:text=x", "&fbclid=a%ZZ"] {
            XCTAssertEqual(SpotLink.target(of: page("?" + code + tail)), .publicSpot(shortID), tail)
            XCTAssertEqual(SpotLink.target(of: appLink(code + tail)), .publicSpot(shortID), tail)
        }
        XCTAssertEqual(SpotLink.target(of: page("?fbclid=abc&" + code)), .publicSpot(shortID))
        XCTAssertEqual(SpotLink.target(of: page(".html?" + code)), .publicSpot(shortID))
        XCTAssertEqual(SpotLink.target(of: page("/?" + code)), .publicSpot(shortID))
    }

    func testBrokenShortCode() {
        let start = String(code.dropLast())
        // Kratky, dlouhy, jiny zapis stejneho spotu (posledni znak), cizi znaky.
        for bad in [start, code + "a", code + "-", start + "R", start + "B", "abc", "qSnE6zVsTNyFj0pzbJw+7Q", "qSnE6zVsTNyFj0pzbJw%2F7Q", "%00" + code, "../" + code, start + "?fbclid=abc"] {
            XCTAssertEqual(SpotLink.read(page("?" + bad)), .broken, bad)
            XCTAssertEqual(SpotLink.read(appLink(bad)), .broken, bad)
            // Neplatny kod se nikdy nebere jako soukromy spot.
            XCTAssertEqual(SpotLink.read(page("?" + bad + "#n=Rail&t=rail-flat&ll=50.1,14.4")), .broken, bad)
            XCTAssertEqual(SpotLink.read(appLink(bad + "&n=Rail&t=rail-flat&ll=50.1,14.4")), .broken, bad)
        }
        // 22 znaku dlouhy cizi parametr neni kod.
        XCTAssertEqual(SpotLink.read(page("?" + code + "=1")), .empty)
    }

    /// Odkaz uplne bez udaju (nahled v Messengeru): appka poradi tuknout na samotny odkaz. Poskozene udaje ne.
    func testEmptyLink() {
        for tail in ["", "#", "?", "?fbclid=abc", "?fbclid=abc&utm_source=ig", ".html", "/", "#_=_"] {
            XCTAssertEqual(SpotLink.read(page(tail)), .empty, tail)
        }
        XCTAssertEqual(SpotLink.read(URL(string: "spotr://spot")!), .empty)
        for tail in ["#id=123", "#n=Rail", "#ll=", "#abc", "#n=Rail&t=rail-flat&ll=91,14"] {
            XCTAssertEqual(SpotLink.read(page(tail)), .broken, tail)
        }
        XCTAssertEqual(SpotLink.read(appLink("id=")), .broken)
    }

    /// Odkazy z buildu 41 a 42 a z tlacitka na strance, i s tim, co pred # prilepi socialni site.
    func testOldPublicLinks() {
        let data = "id=3F2504E0-4F89-41D3-9A0C-0305E82C3301&n=Rail&t=rail-flat&ll=50.087500,14.421300"
        for link in ["#" + data, ".html#" + data, "/#" + data, "?fbclid=abc#" + data] {
            XCTAssertEqual(SpotLink.target(of: page(link)), .publicSpot(id), link)
        }
        XCTAssertEqual(SpotLink.target(of: appLink(data)), .publicSpot(id))
        XCTAssertEqual(SpotLink.target(of: appLink("id=\(id.uuidString.lowercased())")), .publicSpot(id))
    }

    func testPrivateLinkHasOnlyNameTypeAndLocation() {
        let url = SpotLink.pageURL(.privateSpot(info))
        let keys = url.fragment(percentEncoded: true)!.split(separator: "&").map { $0.split(separator: "=")[0] }
        XCTAssertEqual(keys, ["n", "t", "ll"])
        // Udaje jsou jen za #, na server nejdou.
        XCTAssertEqual(url.path, "/spotr/spot")
        XCTAssertNil(url.query)
        XCTAssertEqual(SpotLink.target(of: url), .privateSpot(info))
        XCTAssertEqual(SpotLink.target(of: page("?fbclid=abc#\(url.fragment(percentEncoded: true)!)")), .privateSpot(info))
        XCTAssertEqual(SpotLink.target(of: appLink(url.fragment(percentEncoded: true)!)), .privateSpot(info))
    }

    func testLinkSurvivesMessengers() {
        // Cely odkaz musi zustat jeden klikaci odkaz: bez mezer, hacku, zavorek a uvozovek.
        let odd = SpotLink.Info(name: "Schody (u \"školy\") 🛹 + <b>", type: .stairs, latitude: -33.5, longitude: -70.25)
        let url = SpotLink.pageURL(.privateSpot(odd))
        XCTAssertNil(url.absoluteString.range(of: #"[^A-Za-z0-9:/.#=&%,~_-]"#, options: .regularExpression))
        XCTAssertEqual(SpotLink.target(of: url), .privateSpot(odd))
        let text = "Schody\n\(url.absoluteString)"
        XCTAssertEqual(PlaceLink.urls(in: text).map(\.absoluteString), [url.absoluteString])
    }

    // MARK: Cizi vstup

    func testOtherLinksAreNotSpots() {
        for link in ["spotr://shared", "spotr://crew?share=0abcdefgh", "https://krechkry.github.io/spotr/", "https://krechkry.github.io/spotr/crew#0abcdefgh",
                     "https://krechkry.github.io/spot#ll=50,14", "https://evil.example/spotr/spot#ll=50,14", "http://krechkry.github.io/spotr/spot#ll=50,14", "https://evil.example/spotr/spot?qSnE6zVsTNyFj0pzbJwF7Q",
                     "https://krechkry.github.io.evil.example/spotr/spot#ll=50,14", "https://krechkry.github.io@evil.example/spotr/spot#ll=50,14"] {
            let url = URL(string: link)!
            XCTAssertFalse(SpotLink.isLink(url), link)
            XCTAssertNil(SpotLink.target(of: url), link)
        }
    }

    func testBrokenIDIsNotAPrivateSpot() {
        for bad in ["", "123", "../../x", "3F2504E0-4F89-41D3-9A0C-0305E82C330Z", "spot.3F2504E0-4F89-41D3-9A0C-0305E82C3301"] {
            XCTAssertNil(SpotLink.target(of: appLink("id=\(bad)&n=Rail&t=rail-flat&ll=50.1,14.4")), bad)
        }
    }

    func testCoordinatesMustBeInRange() {
        for bad in ["", "50.1", "91,14", "-90.1,14", "50,180.5", "0,0", "0.000000,0.000000", "nan,nan", "inf,14", "1e1,14", "0x10,14", "50.1,14.12345678901", "50.1.2,14.4", " 50.1,14.4", "50.1%2014.4"] {
            XCTAssertNil(SpotLink.target(of: appLink("n=Rail&t=rail-flat&ll=\(bad.replacingOccurrences(of: " ", with: "%20"))")), bad)
        }
        XCTAssertNil(SpotLink.target(of: appLink("n=Rail&t=rail-flat")))
        XCTAssertNotNil(SpotLink.target(of: appLink("ll=-90,180")))
        XCTAssertNotNil(SpotLink.target(of: appLink("ll=50.1%2C14.4"))) // carka zakodovana po ceste
        // Co za odkaz prilepi jina appka, se zahodi.
        let clean = SpotLink.target(of: appLink("ll=50.1,14.4"))
        for tail in [".", ")", "?utm_source=ig", ",3"] { XCTAssertEqual(SpotLink.target(of: appLink("ll=50.1,14.4" + tail)), clean, tail) }
    }

    func testNameIsCleanedAndCut() {
        func name(_ raw: String) -> String? {
            let encoded = raw.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
            guard case .privateSpot(let info)? = SpotLink.target(of: appLink("ll=50.1,14.4&n=\(encoded)")) else { return nil }
            return info.name
        }
        XCTAssertEqual(name(String(repeating: "a", count: 300))?.count, TextKind.spotName.limit)
        XCTAssertEqual(name("Rail\nu školy"), "Rail u školy")
        XCTAssertEqual(name("  Rail\u{0}\u{7} \u{202E}lia"), "Rail lia")
        XCTAssertEqual(name("👨‍👩‍👧 gap"), "👨‍👩‍👧 gap")
    }

    func testUnknownTypeAndRepeatedKeys() {
        guard case .privateSpot(let info)? = SpotLink.target(of: appLink("ll=50.1,14.4&t=hover-rail&n=A&n=B&ll=1,1&x=%ZZ&y")) else { return XCTFail() }
        XCTAssertNil(info.type)
        XCTAssertEqual(info.name, "A")
        XCTAssertEqual(info.latitude, 50.1)
        // Prilis dlouhy odkaz se necte.
        XCTAssertNil(SpotLink.target(of: appLink("ll=50.1,14.4&n=" + String(repeating: "a", count: 3000))))
    }

    // MARK: Pravidla

    func testOnlyVisiblePublicSpotSharesID() {
        func shares(community: Bool = false, published: Bool = true, uploaded: Bool = true, review: ReviewState? = nil, hidden: Bool = false) -> Bool {
            SpotLinkRule.sharesID(isCommunity: community, isPublished: published, isUploaded: uploaded, review: review, isHidden: hidden)
        }
        XCTAssertTrue(shares(community: true, published: false, uploaded: false))
        XCTAssertTrue(shares())
        XCTAssertTrue(shares(review: .approved))
        XCTAssertFalse(shares(published: false))
        XCTAssertFalse(shares(uploaded: false))
        XCTAssertFalse(shares(review: .check))
        XCTAssertFalse(shares(review: .pending))
        XCTAssertFalse(shares(review: .rejected))
        XCTAssertFalse(shares(hidden: true))
    }

    func testHiddenWaitingAndBlockedSpotsStayHidden() {
        XCTAssertEqual(SpotLinkRule.access(isBlocked: false, isHidden: false, isWaiting: false), .show)
        XCTAssertEqual(SpotLinkRule.access(isBlocked: false, isHidden: true, isWaiting: false), .unavailable)
        XCTAssertEqual(SpotLinkRule.access(isBlocked: false, isHidden: false, isWaiting: true), .unavailable)
        XCTAssertEqual(SpotLinkRule.access(isBlocked: true, isHidden: true, isWaiting: true), .blocked)
    }

    /// Co posle Sdilet u skutecneho spotu: crew a soukromy spot nikdy nenese id, jmeno jezdce ani crew.
    @MainActor
    func testSpotShares() {
        let spot = Spot(name: "Mramor", type: .boxFlat, note: "Tajny popis", latitude: 50.1, longitude: 14.4)
        spot.zoneName = "crew-tajna"
        spot.addedByID = "_autor"
        spot.addedByName = "Kuba"
        spot.photoIDs = ["fotka"]
        let text = Navigation.shareText(spot)
        XCTAssertEqual(text, "Mramor (\(SpotType.boxFlat.name))\nhttps://krechkry.github.io/spotr/spot#n=Mramor&t=box-flat&ll=50.100000,14.400000")

        // Zverejneny, ale jeste nenahrany nebo cekajici spot ostatni nevidi: sdili se jako soukromy.
        spot.zoneName = ""
        spot.publishedAt = Date()
        XCTAssertEqual(Navigation.shareText(spot), text)
        spot.publicFingerprint = "x"
        spot.reviewRaw = ReviewState.pending.rawValue
        XCTAssertEqual(Navigation.shareText(spot), text)
        // Verejny spot: jen kratky kod, v odkazu zadny nazev, typ ani poloha.
        spot.reviewRaw = ""
        XCTAssertEqual(Navigation.shareText(spot), "Mramor (\(SpotType.boxFlat.name))\nhttps://krechkry.github.io/spotr/spot?\(SpotLink.shortCode(spot.id))")
    }

    /// Soukromy spot z odkazu jde ulozit bez fotky, nazev a typ jsou dal povinne.
    func testSharedSpotSavesWithoutPhoto() {
        let noPhoto = SpotCompleteness(hasType: true, name: "Mramor", hasPhoto: false, note: "", hasBestTime: false)
        XCTAssertFalse(noPhoto.canSave(withoutPhoto: false))
        XCTAssertTrue(noPhoto.canSave(withoutPhoto: true))
        XCTAssertFalse(noPhoto.isReady)
        let noType = SpotCompleteness(hasType: false, name: "Mramor", hasPhoto: false, note: "", hasBestTime: false)
        XCTAssertFalse(noType.canSave(withoutPhoto: true))
    }
}
