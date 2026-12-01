import Foundation
import CoreLocation

// Filtr fotek pro komunitu (od 2026-12-01): cista rozhodovaci logika bez Vision a bez databaze, kvuli testum.
// Plati jen pro to, co jde ven (zverejneni spotu, fotky k cizim spotum). Soukrome spoty a crew bez omezeni.
// Zasada: radsi nechat projit nez zablokovat spot. Blokuji se jen jasne ne-spoty s vysokou jistotou.

/// Proc fotka nejde do komunity.
enum PhotoBlockReason: String, Codable, CaseIterable {
    case screenshot, food, animal, portrait, document, screen, home, flower

    /// Kratke "proc" k hlasce "Tohle nevypada jako spot".
    var why: String {
        switch self {
        case .screenshot: String(localized: "It's a screenshot. Only photos from a camera go to the community.")
        case .food: String(localized: "It looks like food.")
        case .animal: String(localized: "It looks like an animal.")
        case .portrait: String(localized: "It looks like a selfie or a portrait.")
        case .document: String(localized: "It looks like a document or text.")
        case .screen: String(localized: "It looks like a screen.")
        case .home: String(localized: "It looks like a room at home.")
        case .flower: String(localized: "It looks like a flower close-up.")
        }
    }
}

enum PhotoVerdict: Equatable {
    case ok
    case blocked(PhotoBlockReason)

    var reason: PhotoBlockReason? {
        if case .blocked(let reason) = self { return reason }
        return nil
    }
}

/// Seznam stitku Apple Vision (`VNClassifyImageRequest`) a prahy na jednom miste.
///
/// Prahy jsou nastavene na 484 skutecnych fotkach spotu (Krystofova testovaci mapa, schody, zabradli,
/// bedny, rampy, ulice, skateparky, i v noci): zadna se nezablokovala. Nejvys tam slo: jidlo 0,00,
/// zvire 0,06, dokument 0,53 (graffiti), pokoj 0,04, kvetina 0,02, zadny oblicej.
enum PhotoCheckRules {
    struct Group {
        let reason: PhotoBlockReason
        let labels: Set<String>
        /// Od jake jistoty (0 az 1) stitek blokuje.
        let threshold: Float
    }

    static let groups: [Group] = [
        Group(reason: .food, labels: ["food", "drink", "dessert", "baked_goods", "fruit", "vegetable", "meat", "seafood", "cocktail", "coffee", "beer", "wine", "pizza", "salad", "soup", "sandwich", "hamburger", "sushi", "cake"], threshold: 0.6),
        Group(reason: .animal, labels: ["animal", "mammal", "bird", "canine", "feline", "dog", "cat", "insect", "reptile", "fish", "ungulates", "rodent"], threshold: 0.6),
        // Tistena stranka je jasna uz od 0,6. Obecny "dokument" a rukopis maji vys: graffiti na spotech dava az 0,53.
        Group(reason: .document, labels: ["printed_page", "receipt", "book", "magazine", "newspaper", "envelope", "calendar", "passport", "credit_card", "currency", "money", "ticket"], threshold: 0.6),
        Group(reason: .document, labels: ["document", "handwriting", "diagram", "chart"], threshold: 0.75),
        Group(reason: .screen, labels: ["screenshot", "computer_monitor", "television", "laptop", "computer_keyboard", "videogame"], threshold: 0.6),
        Group(reason: .home, labels: ["living_room", "bedroom", "kitchen_room", "bathroom_room", "dining_room", "bathroom", "kitchen"], threshold: 0.6),
        Group(reason: .flower, labels: ["flower", "flower_arrangement", "bouquet"], threshold: 0.8),
    ]

    /// Stitky, ktere ukazuji na spot. Kdyz nektery z nich ma aspon `rescueThreshold`, fotka projde,
    /// i kdyz je na ni treba pes nebo jidlo (pes pred schody je porad fotka spotu).
    static let spotLabels: Set<String> = [
        "stairs", "skatepark", "skateboarding", "skateboard", "skating", "rollerskating", "cycling", "bicycle", "scooter",
        "street", "sidewalk", "road", "alley", "crosswalk", "parking_lot", "driveway", "structure", "building",
        "bench", "fence", "bridge", "graffiti", "tunnel", "cityscape", "railroad", "plaza", "path", "playground",
    ]
    static let rescueThreshold: Float = 0.6

    /// Oblicej zabira aspon tolik obrazku (0 az 1): portret nebo selfie zblizka.
    /// Jezdec na zabradli je maly (na 484 fotkach spotu zadny oblicej nenasel).
    static let portraitFaceArea = 0.06
    /// Od tolika uz to je selfie i se spotem v pozadi.
    static let selfieFaceArea = 0.2

    /// Rozhodnuti: ok, nebo blok s duvodem.
    /// - Parameters:
    ///   - labels: stitky z Vision a jejich jistota (0 az 1).
    ///   - largestFace: nejvetsi oblicej jako podil plochy obrazku (0 = zadny).
    ///   - isScreenshot: fotka je podle metadat screenshot (`ScreenshotHint`).
    static func decide(labels: [String: Float], largestFace: Double = 0, isScreenshot: Bool = false) -> PhotoVerdict {
        if isScreenshot { return .blocked(.screenshot) }
        if largestFace >= selfieFaceArea { return .blocked(.portrait) }
        let looksLikeSpot = spotLabels.contains { (labels[$0] ?? 0) >= rescueThreshold }
        if looksLikeSpot { return .ok }
        if largestFace >= portraitFaceArea { return .blocked(.portrait) }
        // Nejsilnejsi duvod vyhrava (fotka s jidlem na stole v kuchyni = jidlo).
        var best: (reason: PhotoBlockReason, margin: Float)?
        for group in groups {
            let top = group.labels.map { labels[$0] ?? 0 }.max() ?? 0
            guard top >= group.threshold else { continue }
            let margin = top - group.threshold
            if best == nil || margin > best!.margin { best = (group.reason, margin) }
        }
        return best.map { .blocked($0.reason) } ?? .ok
    }
}

/// Screenshot podle metadat fotky. PHAsset (`mediaSubtypes.photoScreenshot`) by potreboval pristup ke galerii,
/// o ktery si Spotr schvalne nerika (vyber fotek bezi mimo appku), proto metadata:
/// iPhone zapisuje do EXIF komentare "Screenshot". Jinak PNG bez fotoaparatu (Make) s presnymi rozmery displeje.
/// Rozmery jen u PNG: na Krystofove testovaci mape byla obycejna zmensena fotka 1334 x 750 (jako iPhone 8).
enum ScreenshotHint {
    /// Rozmery displeju iPhonu v pixelech (sirka x vyska na vysku).
    static let screenSizes: Set<[Int]> = [
        [640, 960], [640, 1136], [750, 1334], [1080, 1920], [1242, 2208], [1125, 2436], [828, 1792],
        [1242, 2688], [1080, 2340], [1170, 2532], [1284, 2778], [1179, 2556], [1290, 2796],
        [1206, 2622], [1320, 2868], [1260, 2736],
    ]

    static func isScreenshot(userComment: String?, cameraMake: String?, width: Int, height: Int, isPNG: Bool) -> Bool {
        if let userComment, userComment.localizedCaseInsensitiveContains("screenshot") { return true }
        if let cameraMake, !cameraMake.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        guard isPNG else { return false }
        return screenSizes.contains([min(width, height), max(width, height)])
    }
}

/// Poloha fotky proti pinu spotu. Poloha fotky se pouzije jen na tohle porovnani v telefonu,
/// nikam se neuklada (do verejne databaze jde jen ano / ne "Overeno na miste").
enum OnSiteCheck {
    /// Do tolika metru od pinu: fotka je ze spotu, spot dostane "Overeno na miste".
    /// GPS ve fotce byva mimo i 15 az 50 m, ve meste mezi domy i vic.
    static let verifiedRadius: CLLocationDistance = 250
    /// Od tolika metru se appka zepta "Fotka je odjinud, sedi pin?".
    static let farDistance: CLLocationDistance = 1000

    enum Result: Equatable { case noLocation, onSite, nearby, far }

    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> CLLocationDistance {
        CLLocation(latitude: a.latitude, longitude: a.longitude).distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    static func classify(photo: CLLocationCoordinate2D?, pin: CLLocationCoordinate2D) -> Result {
        guard let photo else { return .noLocation }
        let d = distance(photo, pin)
        if d <= verifiedRadius { return .onSite }
        if d > farDistance { return .far }
        return .nearby
    }

    /// Aspon jedna fotka je z mista spotu.
    static func isVerified(photos: [CLLocationCoordinate2D?], pin: CLLocationCoordinate2D) -> Bool {
        photos.contains { classify(photo: $0, pin: pin) == .onSite }
    }

    /// Fotka, ktera je nejbliz pinu, je pres `farDistance`: spis je spatne pin. Vraci polohu te nejblizsi fotky.
    static func farPhoto(photos: [CLLocationCoordinate2D?], pin: CLLocationCoordinate2D) -> CLLocationCoordinate2D? {
        let located = photos.compactMap { $0 }
        guard let nearest = located.min(by: { distance($0, pin) < distance($1, pin) }) else { return nil }
        return distance(nearest, pin) > farDistance ? nearest : nil
    }
}

/// Kdy ukazat tip "Zapni polohu u fotek" po pridani fotky bez polohy.
/// Jestli ma Fotoaparat povolenou polohu, zjistit nejde (iOS appce nerekne opravneni jine appky),
/// proto se appka ridi fotkami, ktere uz videla: fotka s polohou = poloha byla zapnuta.
enum LocationTipRule {
    static func shouldShow(photoHasLocation: Bool, isScreenshot: Bool, photoDate: Date?, lastLocatedPhotoDate: Date?, dismissed: Bool) -> Bool {
        if photoHasLocation || isScreenshot || dismissed { return false }
        guard let last = lastLocatedPhotoDate else { return true }
        // Poloha zapnuta byla. Tip jen u fotky novejsi nez posledni fotka s polohou (asi ji mezitim vypnul).
        guard let photoDate else { return false }
        return photoDate > last
    }
}

/// Kdy se muj spot sam zverejni (spoty verejne jako vychozi, od buildu 15).
enum AutoPublishRule {
    static func isCandidate(autoPublish: Bool, isPublished: Bool, isCommunity: Bool, inCrew: Bool, isReady: Bool) -> Bool {
        // Crew slouzi ke sdileni neverejnych spotu: spot v crew se sam nezverejni nikdy.
        autoPublish && !isPublished && !isCommunity && !inCrew && isReady
    }
}
