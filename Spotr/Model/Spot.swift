import Foundation
import SwiftData
import CoreLocation

/// Jeden spot ulozeny v telefonu (SwiftData). Ve fazi 2 se k tomu prida synchronizace pres iCloud.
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

    var type: SpotType {
        get { SpotType(rawValue: typeRaw) ?? .other }
        set { typeRaw = newValue.rawValue }
    }

    /// Dalsi typy bez hlavniho a bez neznamych id.
    var extraTypes: [SpotType] {
        get { extraTypesRaw.compactMap(SpotType.init(rawValue:)).filter { $0 != type } }
        set { extraTypesRaw = newValue.filter { $0 != type }.map(\.rawValue) }
    }

    /// Hlavni typ a za nim dalsi.
    var allTypes: [SpotType] { [type] + extraTypes }

    var bust: BustLevel {
        get { BustLevel(rawValue: bustRaw) ?? .unknown }
        set { bustRaw = newValue.rawValue }
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
