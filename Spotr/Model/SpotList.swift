import Foundation
import SwiftData

/// Seznam spotu ("Praha street", "BCN vylet", "Crew"). Spot muze byt v nekolika seznamech.
///
/// Dva druhy:
/// - **soukromy seznam** (`zoneName` prazdne): lezi v moji soukrome zone, clenstvi spotu drzi `ListEntry`.
/// - **crew seznam** (`zoneName` = zona crew "crew-<id crew>"): patri do crew (`SpotCrew`), vidi ho a upravuji
///   vsichni clenove. Spoty crew seznamu lezi v zone crew, clenstvi drzi `ListEntry` v zone crew.
@Model
final class SpotList {
    var id: UUID = UUID()
    var name: String = ""
    var createdAt: Date = Date()
    /// Zona v iCloudu: prazdne = soukromy seznam v moji zone, jinak vlastni zona crew seznamu.
    var zoneName: String = ""
    /// Kdo zonu vlastni: prazdne = ja, jinak iCloud id zakladatele (crew seznam od nekoho jineho).
    var zoneOwner: String = ""
    /// Stary odkaz na sdileni (crew seznamy do buildu 6). Od crew skupin ho drzi `SpotCrew`, tady jen pro prevod.
    var shareURL: String = ""
    /// Stary pocet clenu (do buildu 6), jen pro prevod na `SpotCrew`.
    var memberCount: Int = 0
    /// Prezdivka zakladatele (u ciziho crew seznamu).
    var ownerNickname: String = ""
    var recordData: Data? = nil

    init(name: String) {
        self.id = UUID()
        self.name = name
        self.createdAt = Date()
    }

    /// Seznam v crew (lezi v zone crew).
    var isCrew: Bool { !zoneName.isEmpty }
    /// Crew seznam v crew, kterou zalozil nekdo jiny.
    var isJoined: Bool { !zoneOwner.isEmpty }

    /// Zona, kde lezi zaznam seznamu.
    var zone: SyncZone {
        isCrew ? SyncZone(name: zoneName, owner: zoneOwner) : .main
    }

    /// Zona pro spoty tohoto seznamu (jen u crew seznamu).
    var crewZone: SyncZone? {
        isCrew ? SyncZone(name: zoneName, owner: zoneOwner) : nil
    }

    static func crewZoneName(for id: UUID) -> String { "crew-\(id.uuidString)" }

    /// Id crew ze jmena zony ("crew-<uuid>"). Stejne na vsech telefonech, i u crew prevedenych ze starych crew seznamu.
    static func crewID(fromZoneName name: String) -> UUID? {
        guard name.hasPrefix("crew-") else { return nil }
        return UUID(uuidString: String(name.dropFirst(5)))
    }
}

/// Crew: parta lidi s vlastni zonou v iCloudu, sdilenou jednim odkazem (pozvankou). V crew je
/// libovolne mnoho seznamu (`SpotList` se stejnou zonou) a spotu (`Spot` v zone crew), vidi a upravuji je
/// vsichni clenove. Id crew = uuid ze jmena zony, takze stejna crew ma vsude stejne id.
@Model
final class SpotCrew {
    var id: UUID = UUID()
    var name: String = ""
    var createdAt: Date = Date()
    var zoneName: String = ""
    /// Prazdne = crew jsem zalozil ja, jinak iCloud id zakladatele.
    var zoneOwner: String = ""
    /// Odkaz na pozvanku (iCloud). Prazdne = jeste nikdo pozvany nebyl.
    var shareURL: String = ""
    /// Kolik lidi v crew je (vcetne zakladatele), posledni znamy stav.
    var memberCount: Int = 0
    var ownerNickname: String = ""
    var recordData: Data? = nil
    /// Otisk obrazku crew (prazdne = bez obrazku, oranzova ikonka). Soubor je v `CrewImage`.
    var imageHash: String = ""
    /// Kdy se obrazek naposled zmenil (nil = nikdy, pole se pak do iCloudu neposilaji).
    var imageDate: Date? = nil

    init(name: String) {
        let id = UUID()
        self.id = id
        self.name = name
        self.createdAt = Date()
        self.zoneName = SpotList.crewZoneName(for: id)
    }

    /// Crew pro existujici zonu (prevod stareho crew seznamu, nebo crew, ktera dorazila z iCloudu).
    init(id: UUID, zone: SyncZone, name: String) {
        self.id = id
        self.name = name
        self.createdAt = Date()
        self.zoneName = zone.name
        self.zoneOwner = zone.owner
    }

    /// Crew, kterou zalozil nekdo jiny a ja jsem clen.
    var isJoined: Bool { !zoneOwner.isEmpty }
    var isShared: Bool { !shareURL.isEmpty || isJoined }
    var zone: SyncZone { SyncZone(name: zoneName, owner: zoneOwner) }
}

/// Spot v seznamu. U soukromeho seznamu lezi v moji soukrome zone, takze crew nevidi, v jakych dalsich
/// seznamech spot mam. U crew seznamu lezi v zone crew a vidi ho vsichni clenove.
@Model
final class ListEntry {
    /// "<id seznamu>|<id spotu>", jedno clenstvi = jeden zaznam (zadne konflikty pri soubeznych upravach).
    var key: String = ""
    var listID: UUID = UUID()
    var spotID: UUID = UUID()
    var addedAt: Date = Date()
    /// Zona seznamu (prazdne = moje soukroma zona).
    var zoneName: String = ""
    var zoneOwner: String = ""

    init(listID: UUID, spotID: UUID, zone: SyncZone = .main) {
        self.key = Self.key(listID: listID, spotID: spotID)
        self.listID = listID
        self.spotID = spotID
        self.addedAt = Date()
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
