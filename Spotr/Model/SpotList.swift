import Foundation
import SwiftData

/// Seznam spotu ("Praha street", "BCN vylet", "Crew"). Spot muze byt v nekolika seznamech.
///
/// Dva druhy:
/// - **soukromy seznam** (`zoneName` prazdne): lezi v moji soukrome zone, clenstvi spotu drzi `ListEntry`.
/// - **crew seznam** (`zoneName` = "crew-<id>"): ma vlastni zonu v iCloudu, kterou jde sdilet odkazem.
///   Spoty crew seznamu lezi primo v teto zone (`Spot.zoneName`), takze je vidi vsichni clenove.
@Model
final class SpotList {
    var id: UUID = UUID()
    var name: String = ""
    var createdAt: Date = Date()
    /// Zona v iCloudu: prazdne = soukromy seznam v moji zone, jinak vlastni zona crew seznamu.
    var zoneName: String = ""
    /// Kdo zonu vlastni: prazdne = ja, jinak iCloud id zakladatele (crew seznam od nekoho jineho).
    var zoneOwner: String = ""
    /// Odkaz na sdileni (iCloud). Prazdne = seznam neni sdileny.
    var shareURL: String = ""
    /// Kolik lidi v crew je (vcetne zakladatele), posledni znamy stav ze sdileni.
    var memberCount: Int = 0
    /// Prezdivka zakladatele (u ciziho crew seznamu).
    var ownerNickname: String = ""
    var recordData: Data? = nil

    init(name: String) {
        self.id = UUID()
        self.name = name
        self.createdAt = Date()
    }

    /// Seznam s vlastni zonou v iCloudu (sdileny, nebo pripraveny ke sdileni).
    var isCrew: Bool { !zoneName.isEmpty }
    /// Crew seznam, ktery zalozil nekdo jiny a ja jsem clen.
    var isJoined: Bool { !zoneOwner.isEmpty }
    var isShared: Bool { !shareURL.isEmpty || isJoined }

    /// Zona, kde lezi zaznam seznamu.
    var zone: SyncZone {
        isCrew ? SyncZone(name: zoneName, owner: zoneOwner) : .main
    }

    /// Zona pro spoty tohoto seznamu (jen u crew seznamu).
    var crewZone: SyncZone? {
        isCrew ? SyncZone(name: zoneName, owner: zoneOwner) : nil
    }

    static func crewZoneName(for id: UUID) -> String { "crew-\(id.uuidString)" }
}

/// Spot v soukromem seznamu. Lezi jen v moji soukrome zone, takze crew nevidi, v jakych dalsich
/// seznamech spot mam.
@Model
final class ListEntry {
    /// "<id seznamu>|<id spotu>", jedno clenstvi = jeden zaznam (zadne konflikty pri soubeznych upravach).
    var key: String = ""
    var listID: UUID = UUID()
    var spotID: UUID = UUID()
    var addedAt: Date = Date()

    init(listID: UUID, spotID: UUID) {
        self.key = Self.key(listID: listID, spotID: spotID)
        self.listID = listID
        self.spotID = spotID
        self.addedAt = Date()
    }

    static func key(listID: UUID, spotID: UUID) -> String { "\(listID.uuidString)|\(spotID.uuidString)" }
}

/// Hodnoceni spotu od jednoho cloveka (1 az 5 hvezd). Kazdy ma u spotu nejvys jedno hodnoceni,
/// lezi ve stejne zone jako spot (u crew spotu ho vidi cela crew).
@Model
final class SpotRating {
    /// "<id spotu>|<autor>", stejne jako jmeno zaznamu v iCloudu.
    var key: String = ""
    var spotID: UUID = UUID()
    /// iCloud id autora v ramci appky ("me" = jeste bez iCloudu).
    var authorID: String = ""
    var authorName: String = ""
    var stars: Int = 0
    var updatedAt: Date = Date()
    var zoneName: String = ""
    var zoneOwner: String = ""
    var recordData: Data? = nil

    init(spotID: UUID, authorID: String, authorName: String, stars: Int, zone: SyncZone) {
        self.key = Self.key(spotID: spotID, authorID: authorID)
        self.spotID = spotID
        self.authorID = authorID
        self.authorName = authorName
        self.stars = stars
        self.updatedAt = Date()
        self.zoneName = zone.name
        self.zoneOwner = zone.owner
    }

    var zone: SyncZone {
        get { SyncZone(name: zoneName, owner: zoneOwner) }
        set {
            zoneName = newValue.name
            zoneOwner = newValue.owner
        }
    }

    static func key(spotID: UUID, authorID: String) -> String { "\(spotID.uuidString)|\(authorID)" }
}

/// Prumer a pocet hodnoceni spotu.
struct RatingSummary: Equatable {
    let average: Double
    let count: Int

    /// Prumer z hvezd 1 az 5, ostatni hodnoty se nepocitaji. Nil = nikdo nehodnotil.
    static func make(_ stars: [Int]) -> RatingSummary? {
        let valid = stars.filter { (1...5).contains($0) }
        guard !valid.isEmpty else { return nil }
        return RatingSummary(average: Double(valid.reduce(0, +)) / Double(valid.count), count: valid.count)
    }

    /// "4,3" / "4.3" podle jazyka telefonu.
    var averageText: String {
        average.formatted(.number.precision(.fractionLength(1)))
    }
}
