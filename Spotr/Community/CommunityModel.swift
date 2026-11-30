import SwiftUI
import CloudKit
import MapKit

// Faze 3 Komunita: ciste vypocty bez databaze a site (kvuli testum).

// MARK: - Stav spotu

/// Stav spotu, jak ho nahlasi jezdci: stoji / zmetalovany (skatestoppery) / zbourany.
enum SpotStatus: String, CaseIterable, Identifiable {
    case standing
    case skatestopped
    case demolished

    var id: String { rawValue }

    var name: String {
        switch self {
        case .standing: String(localized: "Still there", comment: "Spot status")
        case .skatestopped: String(localized: "Skatestopped", comment: "Spot status: metal stoppers added")
        case .demolished: String(localized: "Demolished", comment: "Spot status")
        }
    }

    var systemImage: String {
        switch self {
        case .standing: "checkmark.seal.fill"
        case .skatestopped: "xmark.octagon.fill"
        case .demolished: "hammer.fill"
        }
    }

    var color: Color {
        switch self {
        case .standing: Color(uiColor: UIColor(hex: 0x2EA44F))
        case .skatestopped: Color(uiColor: UIColor(hex: 0xE08A00))
        case .demolished: Color(uiColor: UIColor(hex: 0xE8413A))
        }
    }

    /// Na spotu se uz jezdit neda: na mape je pin vybledly.
    var isGone: Bool { self != .standing }
}

/// Jeden update stavu (zaznam `SpotUpdate`).
struct StatusUpdate: Equatable {
    let spotID: String
    let status: SpotStatus
    let date: Date
    let authorName: String

    /// Posledni update pro kazdy spot (novejsi vyhrava).
    static func latest(_ updates: [StatusUpdate]) -> [String: StatusUpdate] {
        var result: [String: StatusUpdate] = [:]
        for update in updates where (result[update.spotID]?.date ?? .distantPast) < update.date {
            result[update.spotID] = update
        }
        return result
    }
}

// MARK: - Dlazdice mapy (geohash)

/// Geohash: svet rozdeleny na dlazdice, jmeno dlazdice je kratky text. Verejne spoty se stahuji
/// po dlazdicich se 4 znaky (v Praze asi 25 x 20 km), dotaz je "geohash je jeden z techto".
enum Geohash {
    static let precision = 4
    private static let alphabet = Array("0123456789bcdefghjkmnpqrstuvwxyz")

    /// Velikost dlazdice ve stupnich (sirka, delka) pro dany pocet znaku.
    static func cellSize(precision: Int = precision) -> (lat: Double, lon: Double) {
        let bits = precision * 5
        let lonBits = (bits + 1) / 2
        let latBits = bits / 2
        return (180 / pow(2, Double(latBits)), 360 / pow(2, Double(lonBits)))
    }

    static func encode(latitude: Double, longitude: Double, precision: Int = precision) -> String {
        var latRange = (-90.0, 90.0)
        var lonRange = (-180.0, 180.0)
        var result = ""
        var bit = 0
        var value = 0
        var evenBit = true
        while result.count < precision {
            if evenBit {
                let mid = (lonRange.0 + lonRange.1) / 2
                if longitude >= mid { value = value * 2 + 1; lonRange.0 = mid } else { value *= 2; lonRange.1 = mid }
            } else {
                let mid = (latRange.0 + latRange.1) / 2
                if latitude >= mid { value = value * 2 + 1; latRange.0 = mid } else { value *= 2; latRange.1 = mid }
            }
            evenBit.toggle()
            bit += 1
            if bit == 5 {
                result.append(alphabet[value])
                bit = 0
                value = 0
            }
        }
        return result
    }

    /// Nejvic dlazdic na jeden dotaz. Pri vetsim vyrezu mapy (cela zeme) se nestahuje, staci priblizit.
    static let maxTiles = 16

    /// Dlazdice, ktere pokryvaji vyrez mapy. Nil = vyrez je moc velky.
    static func tiles(minLat: Double, maxLat: Double, minLon: Double, maxLon: Double) -> [String]? {
        let size = cellSize()
        let rows = Int(((maxLat - minLat) / size.lat).rounded(.up)) + 1
        let cols = Int(((maxLon - minLon) / size.lon).rounded(.up)) + 1
        guard rows * cols <= maxTiles * 2 else { return nil }
        var result: [String] = []
        var lat = minLat
        while true {
            var lon = minLon
            while true {
                let hash = encode(latitude: min(max(lat, -89.999), 89.999), longitude: wrap(lon))
                if !result.contains(hash) { result.append(hash) }
                if lon >= maxLon { break }
                lon = min(lon + size.lon, maxLon)
            }
            if lat >= maxLat { break }
            lat = min(lat + size.lat, maxLat)
        }
        return result.count <= maxTiles ? result : nil
    }

    static func tiles(for region: MKCoordinateRegion) -> [String]? {
        let c = region.center, s = region.span
        return tiles(
            minLat: c.latitude - s.latitudeDelta / 2, maxLat: c.latitude + s.latitudeDelta / 2,
            minLon: c.longitude - s.longitudeDelta / 2, maxLon: c.longitude + s.longitudeDelta / 2
        )
    }

    private static func wrap(_ lon: Double) -> Double {
        var value = lon
        while value >= 180 { value -= 360 }
        while value < -180 { value += 360 }
        return value
    }
}

// MARK: - Verejny spot

/// Hodnoty verejneho spotu (zaznam `PublicSpot`). Bez zdroje importu a odkazu na cizi mapy.
struct PublicSpotFields: Equatable, Codable {
    var name = ""
    var typeRaw = ""
    var extraTypesRaw: [String] = []
    var note = ""
    var bustRaw = ""
    var bestTime = ""
    var photoIDs: [String] = []
    var rejectedPhotoIDs: [String] = []
    var latitude = 0.0
    var longitude = 0.0
    var createdAt = Date(timeIntervalSince1970: 0)
    var publishedAt = Date(timeIntervalSince1970: 0)
    /// iCloud id autora v ramci appky. Prazdne = anonymne (bez prezdivky a bez bodu).
    var authorID = ""
    var authorName = ""
    /// Nejlepsi doba jako bublinky (`BestTimeTag`). Nil = zadne, at se otisk drive zverejnenych spotu nezmeni.
    var bestTimeTags: [String]?

    var geohash: String { Geohash.encode(latitude: latitude, longitude: longitude) }
    var isAnonymous: Bool { authorID.isEmpty }

    var fingerprint: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.dateEncodingStrategy = .secondsSince1970
        var copy = self
        copy.latitude = (latitude * 1e7).rounded() / 1e7
        copy.longitude = (longitude * 1e7).rounded() / 1e7
        return SyncHash.of((try? encoder.encode(copy)) ?? Data())
    }

    enum Key {
        static let name = "name", type = "type", extraTypes = "extraTypes", note = "note", bust = "bust"
        static let bestTime = "bestTime", photoIDs = "photoIDs", rejectedPhotoIDs = "rejectedPhotoIDs"
        static let location = "location", geohash = "geohash", createdAt = "createdAt", publishedAt = "publishedAt"
        static let authorID = "authorID", authorName = "authorName", bestTimeTags = "bestTimeTags"
    }

    func write(to record: CKRecord) {
        record[Key.name] = name
        record[Key.type] = typeRaw
        record[Key.extraTypes] = extraTypesRaw
        record[Key.note] = note
        record[Key.bust] = bustRaw
        record[Key.bestTime] = bestTime
        record[Key.photoIDs] = photoIDs
        record[Key.rejectedPhotoIDs] = rejectedPhotoIDs
        record[Key.location] = CLLocation(latitude: latitude, longitude: longitude)
        record[Key.geohash] = geohash
        record[Key.createdAt] = createdAt
        record[Key.publishedAt] = publishedAt
        record[Key.authorID] = authorID
        record[Key.authorName] = authorName
        record[Key.bestTimeTags] = bestTimeTags
    }

    init() {}

    init(record: CKRecord) {
        name = record[Key.name] as? String ?? ""
        typeRaw = record[Key.type] as? String ?? ""
        extraTypesRaw = record[Key.extraTypes] as? [String] ?? []
        note = record[Key.note] as? String ?? ""
        bustRaw = record[Key.bust] as? String ?? ""
        bestTime = record[Key.bestTime] as? String ?? ""
        photoIDs = record[Key.photoIDs] as? [String] ?? []
        rejectedPhotoIDs = record[Key.rejectedPhotoIDs] as? [String] ?? []
        if let location = record[Key.location] as? CLLocation {
            latitude = location.coordinate.latitude
            longitude = location.coordinate.longitude
        }
        createdAt = record[Key.createdAt] as? Date ?? Date()
        publishedAt = record[Key.publishedAt] as? Date ?? record.creationDate ?? Date()
        authorID = record[Key.authorID] as? String ?? ""
        authorName = record[Key.authorName] as? String ?? ""
        bestTimeTags = record[Key.bestTimeTags] as? [String]
    }

    /// Verejna podoba mojeho spotu: jen zverejnene fotky (v poradi spotu), bez zdroje importu.
    static func make(from spot: Spot, authorID: String, authorName: String) -> PublicSpotFields {
        var fields = PublicSpotFields()
        fields.name = spot.name
        fields.typeRaw = spot.typeRaw
        fields.extraTypesRaw = spot.extraTypesRaw
        fields.note = spot.note
        fields.bustRaw = spot.bustRaw
        fields.bestTime = spot.bestTime
        fields.bestTimeTags = spot.bestTimeTagsRaw.isEmpty ? nil : spot.bestTimeTagsRaw
        let published = Set(spot.publishedPhotoIDs)
        fields.photoIDs = spot.photoIDs.filter(published.contains)
        fields.rejectedPhotoIDs = spot.rejectedPhotoIDs
        fields.latitude = spot.latitude
        fields.longitude = spot.longitude
        fields.createdAt = spot.createdAt
        fields.publishedAt = spot.publishedAt ?? Date()
        fields.authorID = spot.publishedAnonymously ? "" : authorID
        fields.authorName = spot.publishedAnonymously ? "" : authorName
        return fields
    }
}

// MARK: - Nove a Top

enum Highlight {
    /// Spot je "Novy" tolik dni od zverejneni.
    static let newDays = 14
    /// "Top": prumer aspon 4,5 hvezdy od aspon 3 lidi.
    static let topAverage = 4.5
    static let topMinCount = 3

    static func isNew(publishedAt: Date?, now: Date = Date()) -> Bool {
        guard let publishedAt else { return false }
        return now.timeIntervalSince(publishedAt) < Double(newDays) * 86_400
    }

    static func isTop(_ summary: RatingSummary?) -> Bool {
        guard let summary else { return false }
        return summary.count >= topMinCount && summary.average >= topAverage
    }
}

// MARK: - Nahlaseni a moderace

/// Proc nekdo spot nebo fotku nahlasil.
enum ReportReason: String, CaseIterable, Identifiable {
    case inappropriate
    case privateProperty
    case dangerous
    case spam

    var id: String { rawValue }

    var name: String {
        switch self {
        case .inappropriate: String(localized: "Inappropriate content", comment: "Report reason")
        case .privateProperty: String(localized: "Private property", comment: "Report reason")
        case .dangerous: String(localized: "Dangerous", comment: "Report reason")
        case .spam: String(localized: "Spam or fake", comment: "Report reason")
        }
    }
}

enum ModerationAction: String {
    /// Moderator obsah skryl (pro vsechny).
    case hide
    /// Moderator obsah vratil (nahlaseni se uz nepocitaji).
    case restore
}

enum Moderation {
    /// Po tolika nahlasenich od ruznych lidi se obsah sam skryje, dokud ho moderator nevrati.
    static let hideAfterReports = 3

    /// Je obsah skryty? Rozhodnuti moderatora ma prednost pred poctem nahlaseni.
    static func isHidden(reporters: Set<String>, action: ModerationAction?) -> Bool {
        switch action {
        case .hide: true
        case .restore: false
        case nil: reporters.count >= hideAfterReports
        }
    }
}

// MARK: - Body a odznaky

/// Co jezdec do komunity prispel (podle verejne databaze, anonymni spoty se nepocitaji).
struct Contributions: Equatable, Codable {
    var spots = 0
    var photos = 0
    var notes = 0
    var updates = 0

    /// Body: spot 10, fotka 3, popis 2, update stavu 2. Zadne odmeny, jen pro radost a zebricek.
    static let spotPoints = 10, photoPoints = 3, notePoints = 2, updatePoints = 2

    var points: Int {
        spots * Self.spotPoints + photos * Self.photoPoints + notes * Self.notePoints + updates * Self.updatePoints
    }

    /// Popis se pocita od 20 znaku (aby "rail" nebyl popis).
    static let minNoteLength = 20

    static func countsAsNote(_ note: String) -> Bool {
        note.trimmingCharacters(in: .whitespacesAndNewlines).count >= minNoteLength
    }
}

/// Odznaky za prispevky. Pocitaji se v appce z `Contributions`.
enum Badge: String, CaseIterable, Identifiable {
    case firstSpot, spotHunter, mapper, photographer, storyteller, watchdog, legend

    var id: String { rawValue }

    var name: String {
        switch self {
        case .firstSpot: String(localized: "First spot", comment: "Badge")
        case .spotHunter: String(localized: "Spot hunter", comment: "Badge")
        case .mapper: String(localized: "Mapper", comment: "Badge")
        case .photographer: String(localized: "Photographer", comment: "Badge")
        case .storyteller: String(localized: "Storyteller", comment: "Badge")
        case .watchdog: String(localized: "Watchdog", comment: "Badge")
        case .legend: String(localized: "Local legend", comment: "Badge")
        }
    }

    /// Za co odznak je.
    var requirement: String {
        switch self {
        case .firstSpot: String(localized: "Share your first spot", comment: "Badge requirement")
        case .spotHunter: String(localized: "Share 10 spots", comment: "Badge requirement")
        case .mapper: String(localized: "Share 50 spots", comment: "Badge requirement")
        case .photographer: String(localized: "Add 20 photos", comment: "Badge requirement")
        case .storyteller: String(localized: "Describe 10 spots", comment: "Badge requirement")
        case .watchdog: String(localized: "Post 10 status updates", comment: "Badge requirement")
        case .legend: String(localized: "Reach 500 points", comment: "Badge requirement")
        }
    }

    var systemImage: String {
        switch self {
        case .firstSpot: "mappin.circle.fill"
        case .spotHunter: "scope"
        case .mapper: "map.fill"
        case .photographer: "camera.fill"
        case .storyteller: "text.quote"
        case .watchdog: "eye.fill"
        case .legend: "crown.fill"
        }
    }

    var color: Color {
        switch self {
        case .firstSpot: .blue
        case .spotHunter: .orange
        case .mapper: .green
        case .photographer: .pink
        case .storyteller: .purple
        case .watchdog: .teal
        case .legend: .yellow
        }
    }

    func isEarned(by c: Contributions) -> Bool {
        switch self {
        case .firstSpot: c.spots >= 1
        case .spotHunter: c.spots >= 10
        case .mapper: c.spots >= 50
        case .photographer: c.photos >= 20
        case .storyteller: c.notes >= 10
        case .watchdog: c.updates >= 10
        case .legend: c.points >= 500
        }
    }

    static func earned(by c: Contributions) -> [Badge] { allCases.filter { $0.isEarned(by: c) } }
}

// MARK: - Fotky ke schvaleni

/// Fotka od nekoho jineho k mojemu verejnemu spotu, ceka na schvaleni.
struct PendingPhoto: Identifiable, Equatable {
    let id: String
    let spotID: UUID
    let authorID: String
    let authorName: String
    let date: Date

    /// Ktere fotky z verejne databaze jeste cekaji: nejsou u spotu, nejsou odmitnute a autor neni blokovany.
    static func filter(_ photos: [PendingPhoto], spots: [UUID: (photos: Set<String>, rejected: Set<String>)], blocked: Set<String>) -> [PendingPhoto] {
        photos.filter { photo in
            guard let spot = spots[photo.spotID] else { return false }
            return !spot.photos.contains(photo.id) && !spot.rejected.contains(photo.id) && !blocked.contains(photo.authorID)
        }
        .sorted { $0.date > $1.date }
    }
}

// MARK: - Jmena zaznamu ve verejne databazi

enum PublicRecord {
    static let spot = "PublicSpot", photo = "PublicPhoto", rating = "PublicRating", update = "SpotUpdate"
    static let report = "Report", moderation = "Moderation", profile = "PublicProfile"

    static func spotName(_ id: UUID) -> String { "spot.\(id.uuidString)" }
    static func photoName(_ id: String) -> String { "photo.\(id)" }
    static func ratingName(_ spotID: UUID, _ authorID: String) -> String { "rating.\(spotID.uuidString).\(authorID)" }
    static func reportName(kind: String, targetID: String, reporterID: String) -> String { "report.\(kind).\(targetID).\(reporterID)" }
    static func moderationName(_ targetID: String) -> String { "mod.\(targetID)" }
    static func profileName(_ userID: String) -> String { "profile.\(userID)" }

    /// Id spotu ze jmena zaznamu "spot.<uuid>".
    static func spotID(fromName name: String) -> UUID? {
        guard name.hasPrefix("spot.") else { return nil }
        return UUID(uuidString: String(name.dropFirst(5)))
    }
}
