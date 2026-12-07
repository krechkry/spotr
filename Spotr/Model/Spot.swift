import Foundation
import SwiftData
import CoreLocation

/// Jeden spot ulozeny v telefonu (SwiftData). Od faze 2 se synchronizuje pres iCloud (`CloudSync`):
/// SwiftData je mistni databaze, CloudKit zaloha a sdileni s crew.
///
/// Nove vlastnosti maji vzdy vychozi hodnotu, aby SwiftData starsi ulozena data prevedla sama
/// (lightweight migrace) a pozdeji to zvladl i CloudKit.
@Model
final class Spot {
    var id: UUID = UUID()
    var name: String = ""
    /// Hlavni typ (ten je videt na mape), `SpotType.rawValue` ulozene jako text,
    /// aby pridani noveho typu nerozbilo stara data.
    var typeRaw: String = SpotType.other.rawValue
    /// Dalsi typy spotu (krok 1.2). Hlavni typ v nich neni.
    var extraTypesRaw: [String] = []
    var note: String = ""
    /// `BustLevel.rawValue`, prazdne = nevime.
    var bustRaw: String = ""
    /// Nejlepsi doba volnym textem, treba "nedele vecer po 19:00".
    var bestTime: String = ""
    /// Nejlepsi doba jako bublinky (`BestTimeTag.rawValue`), od 2026-12-01. `bestTime` je vlastni text navic.
    var bestTimeTagsRaw: [String] = []
    /// Jmena fotek v `PhotoStore` (soubory v telefonu, ne v databazi). Prvni je titulni.
    var photoIDs: [String] = []
    var latitude: Double = 0
    var longitude: Double = 0
    var createdAt: Date = Date()
    /// Ukazkovy spot z prvniho spusteni. Pujde hromadne smazat, az budou mit lidi vlastni spoty.
    var isSample: Bool = false

    // Import (krok 1.4)
    /// Odkud spot prisel, citelne pro lidi, treba "Google My Maps: Prague street spots". Prazdne = pridany v appce.
    var importSource: String = ""
    /// Odkaz na puvodni mapu nebo jmeno souboru. Jen v telefonu, kvuli autorskym pravum pri zverejnovani.
    var importSourceURL: String = ""
    /// Kdy byl spot naimportovany (nebo kdy se do nej naposled sloucil import).
    var importedAt: Date? = nil
    /// Odkazy na fotky z importu, ktere se jeste nestahly. Stahuji se na pozadi (`ImportPhotoDownloader`).
    var pendingPhotoURLs: [String] = []
    /// Odkazy na fotky, ktere uz se ke spotu stahly. Aby opakovany import nestahoval stejne fotky znovu.
    var downloadedPhotoURLs: [String] = []

    // iCloud a crew (faze 2)
    /// Zona v iCloudu, kde spot lezi. Prazdne = moje soukroma zona "Spots".
    /// "crew-<id seznamu>" = spot patri do crew seznamu a vidi ho vsichni clenove.
    var zoneName: String = ""
    /// Kdo zonu vlastni. Prazdne = ja, jinak iCloud id zakladatele crew (u spotu z ciziho crew seznamu).
    var zoneOwner: String = ""
    /// Systemova data posledni verze zaznamu z iCloudu (kvuli konfliktum). Nil = jeste nebyl v iCloudu.
    var recordData: Data? = nil
    /// Kdo spot pridal: iCloud id v ramci appky (prazdne = ja, starsi spoty) a prezdivka v dobe pridani.
    var addedByID: String = ""
    var addedByName: String = ""

    // Komunita (faze 3)
    /// Cizi spot z verejne databaze, v telefonu jen jako mezipamet (`Community`). Nesynchronizuje se do
    /// mojeho iCloudu, nejde upravit, jen doplnit fotky (ke schvaleni autorem), stav a hodnoceni.
    var isCommunity: Bool = false
    /// Dlazdice mapy (geohash, 4 znaky), podle ktere se verejne spoty stahuji po oblastech.
    var geohash: String = ""
    /// Kdy byl spot zverejneny. U mych spotu nil = soukromy (zverejneni je vzdy vyslovna akce).
    var publishedAt: Date? = nil
    /// Zverejneny bez prezdivky.
    var publishedAnonymously: Bool = false
    /// Fotky, ktere uz jsou ve verejne databazi (moje nahrane a schvalene od ostatnich).
    var publishedPhotoIDs: [String] = []
    /// Moje fotky, ktere se nezverejnuji (napr. fotky z importu ciziho mapy).
    var privatePhotoIDs: [String] = []
    /// Fotky od ostatnich, ktere autor spotu odmitl.
    var rejectedPhotoIDs: [String] = []
    /// Otisk posledni verze nahrane do verejne databaze (zmena = nahrat znovu).
    var publicFingerprint: String = ""
    /// Stav spotu (`SpotStatus.rawValue`), prazdne = nikdo nehlasil. Kdy a kdo (prezdivka).
    var statusRaw: String = ""
    var statusAt: Date? = nil
    var statusBy: String = ""
    /// Mesto a zeme (ISO kod) z polohy spotu pro Cestovatele (`PlaceResolver`, jen v telefonu,
    /// nesynchronizuje se). `placeKey` = geohash polohy, pro kterou plati (posunuty spot = znovu).
    var placeCity: String = ""
    var placeCountry: String = ""
    var placeKey: String = ""
    /// "Overeno na miste": aspon jedna fotka s polohou byla do 250 m od pinu (`OnSiteCheck`).
    /// Poloha fotky se nikde neuklada, jen tohle ano / ne. U zverejneneho spotu jde do verejne databaze,
    /// do mého soukromeho iCloudu ne (plati v telefonu, kde vznikl). Velky posun pinu v uprave ho zrusi (`PinMoveRule`).
    var verifiedOnSite: Bool = false
    /// Sam se zverejni, az bude hotovy (typ, nazev, fotka). Novy spot bez "Nesdilet verejne".
    /// Import od 2026-12-05 ne (`AutoPublishRule`, `sharesWhenReady`). Jen v telefonu, kde spot vznikl (nesynchronizuje se, at ho druhe zarizeni nezverejni).
    /// Po zverejneni se vypne, takze zrusene zverejneni se samo nevrati.
    var autoPublish: Bool = false
    /// Spot z importu: jezdec odsouhlasil zverejneni hotovych spotu importu (nabidka po importu nebo
    /// v Moje importy, od 2026-12-06, `ImportPublishRule`). Zverejni se, jakmile je hotovy a ma stazenou fotku.
    /// Jen v telefonu (nesynchronizuje se), po zverejneni se vypne jako `autoPublish`.
    var importPublishApproved: Bool = false
    /// Schvalovani mojeho zverejneneho spotu (`ReviewState`, od 2026-12-02): "check" = rozhodne se pri nahrani
    /// (sporna fotka nebo rezim Vsechny), "pending" = ceka na moderatora, prazdne = nic neceka.
    /// Jen v telefonu, kde se spot zverejnil (nesynchronizuje se).
    var reviewRaw: String = ""
    /// Udaje o skateparku a pumptracku (`ParkInfo` jako kratky JSON, od 2026-12-05): kryty, zdarma,
    /// oteviraci doba, web, adresa. Prazdne = nic. V iCloudu pole `parkInfo` (soukrome i verejne).
    var parkInfoRaw: String = ""

    init(name: String, type: SpotType, note: String = "", latitude: Double, longitude: Double, isSample: Bool = false) {
        self.id = UUID()
        self.name = name
        self.typeRaw = type.rawValue
        self.note = note
        self.latitude = latitude
        self.longitude = longitude
        self.createdAt = Date()
        self.isSample = isSample
    }

    /// Neznamy typ (z novejsi verze appky) se ukaze jako Random jib. Zapisuje se jen pri skutecne zmene,
    /// at uprava jineho pole neprepise neznamy typ.
    var type: SpotType {
        get { SpotType(rawValue: typeRaw) ?? .other }
        set { if newValue != type || SpotType(rawValue: typeRaw) != nil { typeRaw = newValue.rawValue } }
    }

    /// Dalsi typy bez hlavniho a bez neznamych id.
    var extraTypes: [SpotType] {
        get { extraTypesRaw.compactMap(SpotType.init(rawValue:)).filter { $0 != type } }
        // Nezname typy z novejsi verze appky zustanou (tahle verze je jen neukazuje).
        set { extraTypesRaw = newValue.filter { $0 != type }.map(\.rawValue) + extraTypesRaw.filter { SpotType(rawValue: $0) == nil } }
    }

    /// Hlavni typ a za nim dalsi.
    var allTypes: [SpotType] { [type] + extraTypes }

    var bust: BustLevel {
        get { BustLevel(rawValue: bustRaw) ?? .unknown }
        set { bustRaw = newValue.rawValue }
    }

    /// Kde spot v iCloudu lezi.
    var zone: SyncZone {
        get { SyncZone(name: zoneName, owner: zoneOwner) }
        set {
            zoneName = newValue.name
            zoneOwner = newValue.owner
        }
    }

    /// Spot pridal nekdo jiny (z crew). Spoty bez autora jsou moje (pridane pred iCloudem nebo bez nej).
    func isAddedByOther(myID: String) -> Bool {
        !addedByID.isEmpty && addedByID != myID
    }

    /// Muj spot je ve verejne databazi.
    var isPublished: Bool { !isCommunity && publishedAt != nil }

    /// Spot je videt v komunite (muj zverejneny nebo cizi verejny).
    var isPublic: Bool { isCommunity || publishedAt != nil }

    var status: SpotStatus? {
        get { SpotStatus(rawValue: statusRaw) }
        set { statusRaw = newValue?.rawValue ?? "" }
    }

    /// Kdo spot vlastni: jen vlastnik muze upravovat. Cizi verejny spot nikdy, crew spoty ano (crew si veri).
    var canEdit: Bool { !isCommunity }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

// MARK: - Fotky spotu, vlastni fotky a rozpracovany spot (od buildu 15, fotky z importu od 2026-12-05)

extension Spot {
    /// Fotky, ktere jezdec opravdu pridal sam (ne stazene z importovane mapy). Od 2026-12-05 uz jen
    /// pro parovani s galerii (`GalleryPairing.needsPhoto`): ke spotu jen s fotkou z mapy se dal nabizi
    /// skutecna fotka z galerie. Pro hotovy spot a zverejneni se pocitaji vsechny fotky (`hasSpotPhoto`).
    var ownPhotoIDs: [String] {
        let isImport = !importSource.isEmpty
        return photoIDs.filter {
            let fact = PhotoFacts.fact($0)
            return PhotoOwnership.isOwn(imported: fact?.imported == true, markedOwn: fact?.own == true, spotIsImport: isImport)
        }
    }

    var hasOwnPhoto: Bool { !ownPhotoIDs.isEmpty }

    /// Spot ma fotku. Krystof 2026-12-05: fotky z importovane mapy se pocitaji jako legit fotka spotu
    /// (do vyplneni i do zverejneni, pres filtr fotek a rozmazani obliceju).
    var hasSpotPhoto: Bool { !photoIDs.isEmpty }

    /// Sam se zverejni, az bude hotovy (`AutoPublishRule`): ne v crew, z importu jen po souhlasu v nabidce.
    var sharesWhenReady: Bool {
        AutoPublishRule.isCandidate(autoPublish: autoPublish, importApproved: importPublishApproved, isPublished: false,
                                    isCommunity: isCommunity, inCrew: !zoneName.isEmpty, isImport: !importSource.isEmpty, isReady: true)
    }

    /// Rozpracovany: muj spot, kteremu chybi neco povinneho (fotka, nazev, typ).
    var isDraft: Bool {
        !isCommunity && !isSample && !SpotCompleteness.isReady(name: name, hasPhoto: hasSpotPhoto)
    }
}

/// Ktera fotka je vlastni (pridana jezdcem). Stazena z importu nikdy. U spotu z importu jen fotka pridana
/// v appce (oznacena v `PhotoFacts`), u ostatnich spotu vsechny (pridane v appce nebo od crew).
/// Od 2026-12-05 rozhoduje jen o parovani s galerii, ne o vyplneni a zverejneni.
enum PhotoOwnership {
    static func isOwn(imported: Bool, markedOwn: Bool, spotIsImport: Bool) -> Bool {
        if imported { return false }
        return !spotIsImport || markedOwn
    }
}


// MARK: - Spot po await (od 2026-12-06, pad buildu 28 na zebricku)

extension ModelContext {
    /// Spot podle id, jen kdyz v databazi porad je. Kdo ceka (`await`: nahravani, sit, filtr fotek),
    /// nesmi pak sahat na spot nacteny predtim: mezitim ho mohl smazat jezdec (karta, Moje importy),
    /// iCloud nebo uklid komunity a cteni smazaneho spotu appku shodi (SwiftData "detached from a context").
    /// Po kazdem `await` se proto spot nacte znovu touhle funkci, nil = uz neni, preskocit.
    func liveSpot(_ id: UUID) -> Spot? {
        let found = (try? fetch(FetchDescriptor<Spot>(predicate: #Predicate { $0.id == id }))) ?? []
        return found.first { !$0.isDeleted && $0.modelContext != nil }
    }
}
