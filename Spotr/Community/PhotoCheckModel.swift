import Foundation
import CoreLocation

// Filtr fotek pro komunitu (od 2026-12-01): cista rozhodovaci logika bez Vision a bez databaze, kvuli testum.
// Plati jen pro to, co jde ven (zverejneni spotu, fotky k cizim spotum). Soukrome spoty a crew bez omezeni.
// Od 2026-12-02 se kontroluje uz pri pridani (hned po vyberu fotky), blok jen nabidne "Pridat jen pro me".
// Zasada: radsi nechat projit nez zablokovat spot. Blokuji se jen jasne ne-spoty s vysokou jistotou.

/// Proc fotka nejde do komunity.
enum PhotoBlockReason: String, Codable, CaseIterable {
    case screenshot, food, animal, portrait, document, screen, home, flower, people, drawing

    /// Kratke "proc" k hlasce "Tohle nevypada jako spot".
    var why: String {
        switch self {
        case .screenshot: String(localized: "It's a screenshot. Only photos from a camera go to the community.")
        case .food: String(localized: "It looks like food.")
        case .animal: String(localized: "It looks like an animal.")
        case .portrait: String(localized: "It looks like a selfie or a portrait.")
        case .document: String(localized: "It looks like a document or text.")
        case .screen: String(localized: "It looks like a screen.")
        case .home: String(localized: "It looks like the inside of a flat or an office.")
        case .flower: String(localized: "It looks like a flower close-up.")
        case .people: String(localized: "The photo is mostly people. Take a photo of the spot itself.")
        case .drawing: String(localized: "It looks like a drawing or a painting.")
        }
    }
}

enum PhotoVerdict: Equatable {
    case ok
    case blocked(PhotoBlockReason)
    /// Sporne (od 2026-12-02): fotka projde, ale moderator se na ni podiva (`ReviewQueue`).
    case unsure(PhotoBlockReason)

    /// Duvod bloku. Sporna fotka nema (projde).
    var reason: PhotoBlockReason? {
        if case .blocked(let reason) = self { return reason }
        return nil
    }

    /// Co si filtr mysli o sporne fotce.
    var unsureReason: PhotoBlockReason? {
        if case .unsure(let reason) = self { return reason }
        return nil
    }

    /// Zapis do mezipameti: "ok", "food", "?food".
    var code: String {
        switch self {
        case .ok: "ok"
        case .blocked(let reason): reason.rawValue
        case .unsure(let reason): "?" + reason.rawValue
        }
    }

    init?(code: String) {
        if code == "ok" { self = .ok; return }
        if code.hasPrefix("?") {
            guard let reason = PhotoBlockReason(rawValue: String(code.dropFirst())) else { return nil }
            self = .unsure(reason)
            return
        }
        guard let reason = PhotoBlockReason(rawValue: code) else { return nil }
        self = .blocked(reason)
    }
}

/// Seznam stitku Apple Vision (`VNClassifyImageRequest`) a prahy na jednom miste.
///
/// Prahy jsou nastavene na 484 skutecnych fotkach spotu (Krystofova testovaci mapa, schody, zabradli,
/// bedny, rampy, ulice, skateparky, i v noci): zadna se nezablokovala. Nejvys tam slo: jidlo 0,00,
/// zvire 0,06, dokument 0,53 (graffiti), pokoj 0,04, kvetina 0,02, zadny oblicej.
/// Interier (od 2026-12-02) viz `looksLikeHomeInterior`, na stejnych 484 fotkach zadny blok.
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
        // Kresba a malba (od 2026-12-06). Krystof pridal v Upravit kresbu rukou tuzkou: "illustrations" 0,60.
        // Na 485 fotkach spotu "illustrations" nejvys 0,11 a "painting" 0,22 (oboje u spotu se znakem spotu),
        // bez znaku spotu nejvys 0,09. Obecne "art" ne: graffiti a malby na zdech spotu daji az 0,93.
        Group(reason: .drawing, labels: ["illustrations", "painting"], threshold: 0.45),
    ]

    /// Stitky, ktere ukazuji na spot. Kdyz nektery z nich ma aspon `rescueThreshold`, fotka projde,
    /// i kdyz je na ni treba pes nebo jidlo (pes pred schody je porad fotka spotu).
    static let spotLabels: Set<String> = [
        "stairs", "skatepark", "skateboarding", "skateboard", "skating", "rollerskating", "cycling", "bicycle", "scooter",
        "street", "sidewalk", "road", "alley", "crosswalk", "parking_lot", "driveway", "structure", "building",
        "bench", "fence", "bridge", "graffiti", "tunnel", "cityscape", "railroad", "plaza", "path", "playground",
    ]
    static let rescueThreshold: Float = 0.6

    // MARK: Interier (od 2026-12-02)
    // Krystof: "Pridal jsem fotku steny uvnitr baraku a nechali me to pridat. To neni spot ale vubec."
    // a "Ani tohle asi neni spot co" (kancelar se dvema lidmi, pocitacem a kytkou, zverejnila se).
    // Vision nema stitek zed ani podlaha: stena s drevenym obkladem a parketami dava "structure" 0,65
    // (zachranilo by ji to jako spot) a "wood_processed" 0,51 az 0,65, "outdoor" 0 az 0,05.
    // Kancelar: lide 0,89, monitor 0,71, stul 0,54, pokoj 0,47, ale za oknem je venek ("outdoor" az 0,18).
    // Proto vlastni pravidlo pred zachranou: fotka neni (moc) venku, nema zadny konkretni znak spotu
    // a ma znak bytu nebo kancelare.
    // Na 484 fotkach spotu: zadna se nezablokuje. Spoty bez znaku spotu a skoro bez venku (14) maji drevo
    // nejvys 0,16, pokoj 0 a domaci nabytek nejvys 0,03. Kancelarske veci (stul, pocitac...) maji vsechny 0.
    // Nejtesneji: rimsa u kavarny venku (pokoj 0,25, zidle 0,43, venku jen 0,17), proto pokoj v druhem stupni od 0,4.

    /// Konkretni znaky spotu i uvnitr (kryty skatepark, garaze, podchod, obchodak, schody v budove).
    /// Obecne "structure" a "building" tu nejsou: ty dava i zed v byte.
    static let indoorSpotLabels: Set<String> = spotLabels.subtracting(["structure", "building"]).union([
        "recreation", "sport", "sports_equipment", "arena", "stadium", "garage", "hangar", "escalator", "elevator",
        "train_station", "track_rail", "rollerskates", "storefront", "trampoline", "gymnastics",
    ])
    /// Od tolika se znak spotu pocita a fotka projde (nizsi nez `rescueThreshold`, radsi nechat projit).
    static let indoorRescueThreshold: Float = 0.3

    struct IndoorHint {
        /// Plati jen pro fotku, kde je `outdoor` mene nez tolik.
        let outdoorBelow: Float
        let labels: Set<String>
        let threshold: Float
    }

    static let homeRooms: Set<String> = ["interior_room", "living_room", "bedroom", "kitchen_room", "bathroom_room", "dining_room", "bathroom"]
    /// Domaci nabytek (ne lavicka a zidle, ty jsou i na spotech).
    static let homeFurniture: Set<String> = ["sofa", "armchair", "bed", "bedding", "curtain", "desk", "cabinet", "bookshelf", "lamp", "housewares"]
    static let officeThings: Set<String> = ["desk", "computer", "computer_monitor", "computer_keyboard", "laptop", "printer", "office_supplies"]

    static let indoorHints: [IndoorHint] = [
        // Vubec ne venku (stena, podlaha, pokoj bez okna).
        // Dreveny obklad, parkety. Na spotech uvnitr bez znaku spotu nejvys 0,16, stena 0,51 az 0,65.
        // Nejtesneji spot s graffiti pod strechou: drevo 0,40 (projde i diky graffiti 0,43).
        IndoorHint(outdoorBelow: 0.1, labels: ["wood_processed"], threshold: 0.45),
        // Pokoj i slaby: na spotech uvnitr bez znaku spotu vzdy 0. Koupelna s clovekem dava 0,10.
        IndoorHint(outdoorBelow: 0.1, labels: homeRooms, threshold: 0.1),
        IndoorHint(outdoorBelow: 0.1, labels: homeFurniture, threshold: 0.2),
        // Uvnitr s oknem ven (kancelar, obyvak).
        IndoorHint(outdoorBelow: 0.35, labels: homeRooms, threshold: 0.4),
        IndoorHint(outdoorBelow: 0.35, labels: officeThings.union(homeFurniture), threshold: 0.3),
    ]

    /// Fotka uvnitr bytu nebo kancelare bez znaku spotu (stena, podlaha, pokoj, stul s pocitacem).
    static func looksLikeHomeInterior(_ labels: [String: Float], factor: Float = 1) -> Bool {
        guard !indoorSpotLabels.contains(where: { (labels[$0] ?? 0) >= indoorRescueThreshold }) else { return false }
        let outdoor = labels["outdoor"] ?? 0
        return indoorHints.contains { hint in
            outdoor < hint.outdoorBelow && hint.labels.contains { (labels[$0] ?? 0) >= hint.threshold * factor }
        }
    }

    // MARK: Lidi (od 2026-12-02)
    // Krystof: "A chci aby byl prostě zákaz tam dávat lidi." Postavy (`VNDetectHumanRectanglesRequest`)
    // jako podil plochy obrazku. Na 484 fotkach spotu: postava nejvys 0,08, vsechny dohromady nejvys 0,08
    // (jezdci z dalky), zadny oblicej. Kancelar se dvema zenami: 0,33 a 0,27, dohromady 0,60.

    /// Jedna postava zabira aspon tolik: lidi jsou hlavni obsah fotky.
    static let mainPersonArea = 0.25
    /// Vsechny postavy dohromady aspon tolik (skupinka).
    static let mainPeopleArea = 0.35
    /// Od tolika je to sporne (jezdec zblizka), moderator se podiva.
    static let unsurePersonArea = 0.12

    // MARK: Sporne (od 2026-12-02, pro moderaci)
    /// Skupina stitku tesne pod prahem bloku (o tolik nize) = sporne.
    static let unsureMargin: Float = 0.15
    /// Interier: znak bytu aspon na tolik procent prahu = sporne.
    static let unsureIndoorFactor: Float = 0.6

    /// Oblicej zabira aspon tolik obrazku (0 az 1): portret nebo selfie zblizka.
    /// Jezdec na zabradli je maly (na 484 fotkach spotu zadny oblicej nenasel).
    static let portraitFaceArea = 0.06
    /// Od tolika uz to je selfie i se spotem v pozadi.
    static let selfieFaceArea = 0.2

    // MARK: Text pres velkou cast obrazku (od 2026-12-02)
    // Krystof: filtr pustil ulozeny obrazek ze Spotify Wrapped (velky fialovy text "75" na tmavem pozadi).
    // Vision rozpoznani textu (`VNRecognizeTextRequest`, presny rezim): radky textu jako podil plochy obrazku.
    // Spotify: 0,20 (stitky jen document a screenshot 0,44, pod prahy). Na 484 fotkach spotu: nejvys 0,11
    // (nadrazi s cedulemi, schody se znakem spotu), bez znaku spotu nejvys 0,10 (velka cedule knihkupectvi).
    // Graffiti na spotech 0,04. Fotka se znakem spotu (graffiti, schody, zabradli...) text vubec neresi.

    /// Text zabira aspon tolik obrazku a fotka nema znak spotu: grafika, ne fotka spotu.
    static let graphicTextArea = 0.18
    /// Od tolika je to sporne (moderator se podiva).
    static let unsureTextArea = 0.12

    /// Rozhodnuti: ok, blok s duvodem, nebo sporne (projde, podiva se moderator).
    /// - Parameters:
    ///   - labels: stitky z Vision a jejich jistota (0 az 1).
    ///   - largestFace: nejvetsi oblicej jako podil plochy obrazku (0 = zadny).
    ///   - isScreenshot: fotka je podle metadat screenshot (`ScreenshotHint`).
    ///   - largestPerson: nejvetsi postava jako podil plochy obrazku.
    ///   - peopleArea: vsechny postavy dohromady.
    ///   - textArea: radky rozpoznaneho textu jako podil plochy obrazku.
    ///   - noCameraInfo: original nema zadne EXIF udaje fotoaparatu (`PhotoOrigin.noCamera`).
    static func decide(labels: [String: Float], largestFace: Double = 0, isScreenshot: Bool = false,
                       largestPerson: Double = 0, peopleArea: Double = 0,
                       textArea: Double = 0, noCameraInfo: Bool = false) -> PhotoVerdict {
        if isScreenshot { return .blocked(.screenshot) }
        let verdict = decideContent(labels: labels, largestFace: largestFace, largestPerson: largestPerson,
                                    peopleArea: peopleArea, textArea: textArea)
        // Bez udaju fotoaparatu (ulozeny obrazek z jine appky, stazena fotka): aspon sporne.
        if verdict == .ok && noCameraInfo { return .unsure(.screenshot) }
        return verdict
    }

    /// Plati u fotky "bez udaju fotoaparatu"? U fotek z importovane mapy ne (od 2026-12-06, Viden):
    /// Google My Maps i jine mapy udaje fotoaparatu vzdy smazou, takze by kazda fotka z importu byla
    /// sporna a kazdy zverejneny spot z importu by cekal na moderatora (ostatni ho nevidi). Obsah fotky
    /// (screenshot, jidlo, interier...) Vision kontroluje dal stejne.
    static func countsNoCamera(_ noCamera: Bool, imported: Bool) -> Bool {
        noCamera && !imported
    }

    /// Rozhodnuti podle obsahu obrazku (stitky, obliceje, postavy, text).
    private static func decideContent(labels: [String: Float], largestFace: Double, largestPerson: Double,
                                      peopleArea: Double, textArea: Double) -> PhotoVerdict {
        if largestFace >= selfieFaceArea { return .blocked(.portrait) }
        let looksLikeSpot = spotLabels.contains { (labels[$0] ?? 0) >= rescueThreshold }
        let mostlyPeople = largestPerson >= mainPersonArea || peopleArea >= mainPeopleArea
        // Lidi jako hlavni obsah: blok. Kdyz je na fotce jasne i spot (crew na schodech zblizka), jen sporne.
        if mostlyPeople { return looksLikeSpot ? .unsure(.people) : .blocked(.people) }
        // Pred zachranou: stena v byte ma "structure" 0,65, coz by ji jinak pustilo.
        if looksLikeHomeInterior(labels) {
            // Konkretnejsi duvod vyhraje (jidlo v kuchyni je jidlo). Monitor v kancelari ale zustane kancelar.
            if let reason = strongestGroup(labels, margin: 0), reason != .screen { return .blocked(reason) }
            return .blocked(.home)
        }
        if looksLikeSpot { return largestPerson >= unsurePersonArea ? .unsure(.people) : .ok }
        if largestFace >= portraitFaceArea { return .blocked(.portrait) }
        // Nejsilnejsi duvod vyhrava (fotka s jidlem na stole v kuchyni = jidlo).
        if let reason = strongestGroup(labels, margin: 0) { return .blocked(reason) }
        // Hodne textu bez znaku spotu: grafika (ulozeny obrazek z appky, plakat, citat).
        if textArea >= graphicTextArea { return .blocked(.document) }
        // Sporne: tesne pod prahy.
        if largestPerson >= unsurePersonArea { return .unsure(.people) }
        if textArea >= unsureTextArea { return .unsure(.document) }
        if looksLikeHomeInterior(labels, factor: unsureIndoorFactor) { return .unsure(.home) }
        if let reason = strongestGroup(labels, margin: unsureMargin) { return .unsure(reason) }
        return .ok
    }

    /// Skupina s nejvetsi rezervou nad prahem (snizenym o `margin`).
    private static func strongestGroup(_ labels: [String: Float], margin: Float) -> PhotoBlockReason? {
        var best: (reason: PhotoBlockReason, margin: Float)?
        for group in groups {
            let top = group.labels.map { labels[$0] ?? 0 }.max() ?? 0
            let threshold = group.threshold - margin
            guard top >= threshold else { continue }
            let over = top - threshold
            if best == nil || over > best!.margin { best = (group.reason, over) }
        }
        return best?.reason
    }
}

/// Odkud fotka je podle metadat originalu (ulozena kopie v `PhotoStore` metadata nema).
enum PhotoOrigin: Equatable {
    /// Ma EXIF udaje fotoaparatu (znacka, model nebo expozice): fotka z fotaku.
    case camera
    /// Screenshot (blok, `ScreenshotHint`).
    case screenshot
    /// Zadne udaje fotoaparatu: ulozeny obrazek z jine appky, stazena nebo preposlana fotka. Sporne.
    case noCamera

    static func classify(userComment: String?, cameraMake: String?, cameraModel: String?, hasExposure: Bool,
                         width: Int, height: Int) -> PhotoOrigin {
        if ScreenshotHint.isScreenshot(userComment: userComment, cameraMake: cameraMake, width: width, height: height) {
            return .screenshot
        }
        let hasCamera = [cameraMake, cameraModel].contains { !($0 ?? "").trimmingCharacters(in: .whitespaces).isEmpty }
        return hasCamera || hasExposure ? .camera : .noCamera
    }
}

/// Screenshot podle metadat fotky. PHAsset (`mediaSubtypes.photoScreenshot`) by potreboval pristup ke galerii,
/// o ktery si Spotr schvalne nerika (vyber fotek bezi mimo appku), proto metadata:
/// iPhone zapisuje do EXIF komentare "Screenshot". Jinak obrazek bez fotoaparatu (Make) s presnymi rozmery displeje.
/// Od 2026-12-02 i JPEG a HEIC (drive jen PNG): Krystofovi prosel obrazek ze Spotify Wrapped, JPEG 1080 x 1920
/// bez EXIF. Zmensena fotka z importovane mapy (1334 x 750) se tim taky oznaci, do komunity ale nejde nikdy.
enum ScreenshotHint {
    /// Rozmery displeju iPhonu v pixelech (sirka x vyska na vysku).
    static let screenSizes: Set<[Int]> = [
        [640, 960], [640, 1136], [750, 1334], [1080, 1920], [1242, 2208], [1125, 2436], [828, 1792],
        [1242, 2688], [1080, 2340], [1170, 2532], [1284, 2778], [1179, 2556], [1290, 2796],
        [1206, 2622], [1320, 2868], [1260, 2736],
    ]

    static func isScreenshot(userComment: String?, cameraMake: String?, width: Int, height: Int) -> Bool {
        if let userComment, userComment.localizedCaseInsensitiveContains("screenshot") { return true }
        if let cameraMake, !cameraMake.trimmingCharacters(in: .whitespaces).isEmpty { return false }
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

/// Kdy ukazat tip "Zapni polohu u fotek" pri pridavani spotu.
/// Jestli ma Fotoaparat povolenou polohu, zjistit nejde (iOS appce nerekne opravneni jine appky),
/// proto se appka ridi fotkami, ktere uz videla: aspon jedna moje fotka s polohou = poloha je zapnuta
/// a tip uz se nikdy neukaze (ani u pozdejsi fotky bez polohy). Pridani bez fotky: `photoHasLocation`
/// i `isScreenshot` jsou false, tip pripomene polohu na priste.
enum LocationTipRule {
    static func shouldShow(photoHasLocation: Bool, isScreenshot: Bool, hasSeenLocatedPhoto: Bool, dismissed: Bool) -> Bool {
        !(photoHasLocation || isScreenshot || hasSeenLocatedPhoto || dismissed)
    }
}

/// Kdy se muj spot sam zverejni (spoty verejne jako vychozi, od buildu 15).
/// Spot z importu nikdy sam jen tak (od 2026-12-05): fotky z mapy se pocitaji jako fotka spotu, takze by
/// stovky naimportovanych spotu byly naraz "hotove". Od 2026-12-06 jde ven, kdyz jezdec v nabidce
/// "Zverejnit N hotovych spotu?" rekl Ano (`importApproved`, `ImportPublishRule`), nebo tlacitkem Zverejnit v Upravit.
/// Stary `autoPublish` u importu z buildu pred 27 se nepocita.
enum AutoPublishRule {
    static func isCandidate(autoPublish: Bool, importApproved: Bool = false, isPublished: Bool, isCommunity: Bool,
                            inCrew: Bool, isImport: Bool, isReady: Bool) -> Bool {
        let wanted = isImport ? importApproved : autoPublish
        // Crew slouzi ke sdileni neverejnych spotu: spot v crew se sam nezverejni nikdy.
        return wanted && !isPublished && !isCommunity && !inCrew && isReady
    }
}
