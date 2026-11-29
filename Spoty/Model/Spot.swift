import Foundation
import SwiftData
import CoreLocation

/// Jeden spot ulozeny v telefonu (SwiftData). Ve fazi 2 se k tomu prida synchronizace pres iCloud.
@Model
final class Spot {
    var id: UUID = UUID()
    var name: String = ""
    /// `SpotType.rawValue`, ulozene jako text, aby pridani noveho typu nerozbilo stara data.
    var typeRaw: String = SpotType.other.rawValue
    var note: String = ""
    var latitude: Double = 0
    var longitude: Double = 0
    var createdAt: Date = Date()
    /// Ukazkovy spot z prvniho spusteni. Pujde hromadne smazat, az budou mit lidi vlastni spoty.
    var isSample: Bool = false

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

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
