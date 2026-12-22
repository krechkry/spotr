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
    /// Overeno na miste (fotka s polohou u pinu). Nil = ne, at se otisk drive zverejnenych spotu nezmeni.
    var verified: Bool?
    /// Schvalovani (`ReviewState.rawValue`, od 2026-12-02): "pending" = ceka na moderatora, ostatni ho nevidi.
    /// Nil = pole se nezapisuje (schvaleny nebo starsi spot), at moderatorovo "approved" zustane.
    var review: String?
    /// Udaje o skateparku a pumptracku (`ParkInfo.raw`, od 2026-12-05). Nil = zadne, at se otisk nezmeni.
    var parkInfo: String?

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
        static let verified = "verifiedOnSite", review = "review", parkInfo = "parkInfo"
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
        if verified == true { record[Key.verified] = Int64(1) }
        if let review { record[Key.review] = review }
        if let parkInfo { record[Key.parkInfo] = parkInfo } else if record[Key.parkInfo] != nil { record[Key.parkInfo] = nil }
    }

    /// Stejne hodnoty bez novejsich poli (overeno, schvalovani): pojistka, dokud nejsou v produkcnim schematu.
    var withoutVerified: PublicSpotFields {
        var copy = self
        copy.verified = nil
        copy.review = nil
        copy.parkInfo = nil
        return copy
    }

    var reviewState: ReviewState? { review.flatMap(ReviewState.init(rawValue:)) }

    init() {}

    init(record: CKRecord) {
        // Cizi texty se oriznou na limity (upravena appka by mohla poslat cokoli).
        name = record.text(Key.name, .spotName)
        typeRaw = record[Key.type] as? String ?? ""
        extraTypesRaw = record[Key.extraTypes] as? [String] ?? []
        note = record.text(Key.note, .spotNote)
        bustRaw = record[Key.bust] as? String ?? ""
        bestTime = record.text(Key.bestTime, .bestTime)
        photoIDs = record[Key.photoIDs] as? [String] ?? []
        rejectedPhotoIDs = record[Key.rejectedPhotoIDs] as? [String] ?? []
        if let location = record[Key.location] as? CLLocation {
            latitude = location.coordinate.latitude
            longitude = location.coordinate.longitude
        }
        createdAt = record[Key.createdAt] as? Date ?? Date()
        publishedAt = record[Key.publishedAt] as? Date ?? record.creationDate ?? Date()
        authorID = record[Key.authorID] as? String ?? ""
        authorName = record.text(Key.authorName, .nickname)
        bestTimeTags = record[Key.bestTimeTags] as? [String]
        verified = (record[Key.verified] as? Int64).map { $0 != 0 } == true ? true : nil
        review = record[Key.review] as? String
        // Cizi udaje projdou pres `ParkInfo` (limity textu, nezname hodnoty pryc).
        parkInfo = (record[Key.parkInfo] as? String).map { ParkInfo(raw: $0).raw }.flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Verejna podoba mojeho spotu: jen zverejnene fotky (v poradi spotu), bez zdroje importu.
    static func make(from spot: Spot, authorID: String, authorName: String) -> PublicSpotFields {
        var fields = PublicSpotFields()
        fields.name = TextLimits.clean(spot.name, .spotName)
        fields.typeRaw = spot.typeRaw
        fields.extraTypesRaw = spot.extraTypesRaw
        fields.note = TextLimits.clean(spot.note, .spotNote)
        fields.bustRaw = spot.bustRaw
        fields.bestTime = TextLimits.clean(spot.bestTime, .bestTime)
        fields.bestTimeTags = spot.bestTimeTagsRaw.isEmpty ? nil : spot.bestTimeTagsRaw
        // Poradi jako u mne (od 2026-12-06 jde menit), prvni zverejnena fotka je titulni i v komunite.
        fields.photoIDs = PhotoOrder.publicOrder(photoIDs: spot.photoIDs, published: spot.publishedPhotoIDs)
        fields.rejectedPhotoIDs = spot.rejectedPhotoIDs
        fields.latitude = spot.latitude
        fields.longitude = spot.longitude
        fields.createdAt = spot.createdAt
        fields.publishedAt = spot.publishedAt ?? Date()
        fields.authorID = spot.publishedAnonymously ? "" : authorID
        fields.authorName = spot.publishedAnonymously ? "" : TextLimits.clean(authorName, .nickname)
        fields.verified = spot.verifiedOnSite ? true : nil
        // Cekajici "pending". Schvaleny hlasy "approved" (autor prepise svuj zaznam, ostatni pak hlasy nestahuji).
        // Jinak nil = pole se nezapisuje (at moderatorovo "approved" zustane).
        switch ReviewState(rawValue: spot.reviewRaw) {
        case .pending: fields.review = ReviewState.pending.rawValue
        case .approved: fields.review = ReviewState.approved.rawValue
        default: fields.review = nil
        }
        fields.parkInfo = spot.parkInfoRaw.isEmpty ? nil : spot.parkInfoRaw
        return fields
    }
}

// MARK: - Texty z verejne databaze

extension CKRecord {
    /// Text z cizího zaznamu, oriznuty na limit (`TextLimits`). Chybejici pole je prazdny text.
    func text(_ key: String, _ kind: TextKind) -> String {
        TextLimits.clean(self[key] as? String ?? "", kind)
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

/// Proc nekdo spot, fotku nebo zapis street knowledge nahlasil. Duvod je povinny (Krystof 2026-12-01).
enum ReportReason: String, CaseIterable, Identifiable {
    case notASpot
    case wrongLocation
    case duplicate
    case privateProperty
    case dangerous
    case inappropriate
    case spam
    /// Jiny duvod, s kratkym textem (povinnym).
    case other
    /// Neni duvod pro lidi: autor spotu odstranil cizi zapis street knowledge u sveho spotu.
    case removedBySpotOwner

    var id: String { rawValue }

    /// Duvody, ze kterych jezdec vybira (bez interniho `removedBySpotOwner`).
    static var choices: [ReportReason] { allCases.filter { $0 != .removedBySpotOwner } }

    /// U tohoto duvodu je potreba napsat kratky text.
    var needsNote: Bool { self == .other }

    var name: String {
        switch self {
        case .notASpot: String(localized: "Not a spot", comment: "Report reason")
        case .wrongLocation: String(localized: "Wrong location", comment: "Report reason")
        case .duplicate: String(localized: "Duplicate spot", comment: "Report reason")
        case .privateProperty: String(localized: "Private property", comment: "Report reason")
        case .dangerous: String(localized: "Dangerous", comment: "Report reason")
        case .inappropriate: String(localized: "Inappropriate content", comment: "Report reason")
        case .spam: String(localized: "Spam or fake", comment: "Report reason")
        case .other: String(localized: "Other", comment: "Report reason")
        case .removedBySpotOwner: String(localized: "Removed by the spot's author", comment: "Report reason, internal")
        }
    }
}

enum ModerationAction: String {
    /// Starsi rozhodnuti (do buildu 13): moderator obsah skryl. Plati jako Odstranit.
    case hide
    /// Nechat: obsah se vrati vsem a dosavadni nahlaseni se vynuluji.
    case restore
    /// Odstranit: skryto natrvalo pro vsechny. Nic se nemaze, autorovi zustane jeho soukromy spot.
    case remove
    /// Novy spot schvalen (fronta ke schvaleni, od 2026-12-02): vidi ho vsichni.
    case approve
    /// Novy spot odmitnut: autorovi zustane soukromy, dostane upozorneni s duvodem a muze ho poslat znovu.
    case reject

    /// Natrvalo pryc (znovu zverejnit nejde).
    var removes: Bool { self == .hide || self == .remove }
    /// Ostatni obsah nevidi.
    var hides: Bool { removes || self == .reject }
    /// Obsah je v poradku (dosavadni nahlaseni se vynuluji).
    var clears: Bool { self == .restore || self == .approve }
}

/// Rozhodnuti moderatora (zaznam `Moderation`) a kdy padlo.
struct ModerationDecision: Equatable {
    let action: ModerationAction
    let date: Date
    /// Proc (Odstranit, Odmitnout). Nil = bez duvodu (starsi rozhodnuti).
    var reason: ReportReason? = nil
}

/// Pravidla nahlasovani. Nic se nikdy samo nesmaze: nahlaseny obsah se jen skryje.
enum Moderation {
    /// Po tolika nahlasenich od ruznych lidi se obsah sam skryje a prijde moderatorum, dokud nerozhodnou.
    static let hideAfterReports = 3

    /// Nahlaseni, ktera se pocitaji (nahlasovatel -> kdy). Po rozhodnuti Nechat jen novejsi nez rozhodnuti.
    static func openReporters(_ reports: [String: Date], decision: ModerationDecision?) -> Set<String> {
        guard let decision, decision.action.clears else { return Set(reports.keys) }
        return Set(reports.filter { $0.value > decision.date }.keys)
    }

    /// Je obsah skryty pro vsechny? Odstranit ma prednost, jinak 3 nahlaseni od posledniho Nechat.
    /// - Parameter removedByOwner: zapis street knowledge odstranil autor spotu, je skryty hned.
    static func isHidden(reports: [String: Date], decision: ModerationDecision?, removedByOwner: Bool = false) -> Bool {
        if decision?.action.hides == true || removedByOwner { return true }
        return openReporters(reports, decision: decision).count >= hideAfterReports
    }

    /// Ceka obsah na moderatora? (3+ nahlaseni od posledniho Nechat a jeste neni odstraneny.)
    static func needsDecision(reports: [String: Date], decision: ModerationDecision?) -> Bool {
        guard decision?.action.hides != true else { return false }
        return openReporters(reports, decision: decision).count >= hideAfterReports
    }

    /// Jmeno zaznamu "k moderaci". Jeden na kazde kolo nahlaseni: po Nechat zacne nove kolo s novym jmenem,
    /// takze dalsi 3 nahlaseni zase poslou push moderatorum. Vic lidi najednou zapise stejne jmeno = jeden push.
    static func queueName(targetID: String, decision: ModerationDecision?) -> String {
        let round = decision?.action.clears == true ? Int(decision?.date.timeIntervalSince1970 ?? 0) : 0
        return "queue.\(targetID).\(round)"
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

/// Odznaky jsou v `Badges.swift` (`Badge`, `BadgeStats`).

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
    /// Zapis street knowledge u verejneho spotu a zaznam "k moderaci" (3+ nahlaseni, push moderatorum).
    static let knowledge = "PublicKnowledge", queue = "ModQueue"
    /// Nastaveni moderace (jeden zaznam, meni jen moderator nebo Krystof v CloudKit Console).
    static let config = "ModConfig"
    /// Hlas jezdce s LVL 21+ o novem spotu (od 2026-12-06, `vote.<spot>.<hlasujici>`).
    static let vote = "ReviewVote"

    static func spotName(_ id: UUID) -> String { "spot.\(id.uuidString)" }
    static func photoName(_ id: String) -> String { "photo.\(id)" }
    static func ratingName(_ spotID: UUID, _ authorID: String) -> String { "rating.\(spotID.uuidString).\(authorID)" }
    static func reportName(kind: String, targetID: String, reporterID: String) -> String { "report.\(kind).\(targetID).\(reporterID)" }
    static func moderationName(_ targetID: String) -> String { "mod.\(targetID)" }
    static func profileName(_ userID: String) -> String { "profile.\(userID)" }
    static func knowledgeName(_ id: UUID) -> String { "knowledge.\(id.uuidString)" }

    /// Id zapisu ze jmena zaznamu "knowledge.<uuid>".
    static func knowledgeID(fromName name: String) -> UUID? {
        guard name.hasPrefix("knowledge.") else { return nil }
        return UUID(uuidString: String(name.dropFirst(10)))
    }

    /// Id spotu ze jmena zaznamu "spot.<uuid>".
    static func spotID(fromName name: String) -> UUID? {
        guard name.hasPrefix("spot.") else { return nil }
        return UUID(uuidString: String(name.dropFirst(5)))
    }
}

// MARK: - Misto v zebricku

/// Kolikaty jsem v zebricku: jezdci s vic body nez ja (beze me) plus jedna. Blokovani se nepocita:
/// vsichni vidi stejne poradi (Krystof 2026-12-01).
enum LeaderRank {
    static func rank(above ids: [String], me: String) -> Int {
        Set(ids).subtracting([me]).count + 1
    }
}

// MARK: - Kolo zverejnovani (od 2026-12-06)

/// Stav jednoho kola `Community.syncPublished`: co je ve verejne databazi (id spotu -> id fotek),
/// jestli se neco zmenilo nebo nepovedlo a proc filtr fotky nepustil.
struct PublishRound {
    var pushed: [String: [String]]
    var changed = false
    var failed = false
    var blockedReasons: [PhotoBlockReason] = []

    /// Spot behem kola zmizel (smazany nebo uz neverejny), ale neco z nej uz mohlo byt nahrane.
    /// Zapise se jako nahrany, at ho konec kola smaze z verejne databaze i s temi fotkami.
    mutating func forget(_ key: String, uploaded: [String]) {
        let old = pushed[key] ?? []
        pushed[key] = old + uploaded.filter { !old.contains($0) }
    }

    /// Zverejnene fotky, ktere maji z verejne databaze pryc: jezdec je smazal ze spotu (Upravit)
    /// nebo je zamitla moderace (ty zustavaji v telefonu, bez verejne kopie).
    static func photosToRemove(published: [String], photoIDs: [String], isRejected: (String) -> Bool) -> [String] {
        published.filter { !photoIDs.contains($0) || isRejected($0) }
    }
}

// MARK: - Kontrola mych verejnych spotu (od 2026-12-06, Viden)

/// Jak vypada muj zverejneny spot ve verejne databazi a co je potreba opravit. Kamos zverejnil pres
/// 150 spotu z importu najednou a ostatni jich videli jen par. Autor si proto pri spusteni sam
/// zkontroluje, ze kazdy jeho verejny spot ve verejne databazi je, lezi ve spravne dlazdici a ma fotky.
/// Co nesedi, nahraje znovu (bez akce jezdce, staci novy build).
enum PublishCheck {
    /// Zaznam `PublicSpot` ze serveru, jen pole pro kontrolu.
    struct Server: Equatable {
        var geohash: String?
        var latitude: Double?
        var longitude: Double?
        var photoIDs: [String] = []
    }

    struct Repair: Equatable {
        /// Zaznam spotu nahrat znovu (chybi, spatna dlazdice nebo poloha, bez fotek).
        var record = false
        /// Zverejnene fotky, ktere ve verejne databazi nejsou: nahrat znovu.
        var photos: [String] = []

        var isNeeded: Bool { record || !photos.isEmpty }
    }

    /// Poloha se bere jako stejna do zhruba 1 m (otisk zaokrouhluje na 7 desetinnych mist).
    static let locationTolerance = 0.00001

    /// Co opravit u jednoho spotu.
    /// - Parameters:
    ///   - published: fotky, ktere telefon povazuje za nahrane (`Spot.publishedPhotoIDs`).
    ///   - server: zaznam spotu ze serveru, nil = neni (nikdy se nenahral nebo zmizel).
    ///   - existingPhotos: ktere z `published` ve verejne databazi opravdu jsou.
    ///   - checksLocation: porovnat i polohu a dlazdici. False, kdyz appka nevi, jestli role Moderator neprepsala
    ///     polohu podle schvaleneho navrhu upravy, ktery jeste nezapekla (`EditBakeGuard`, od verze 1.2).
    static func repair(latitude: Double, longitude: Double, published: [String], server: Server?, existingPhotos: Set<String>,
                       checksLocation: Bool = true) -> Repair {
        var result = Repair()
        result.photos = published.filter { !existingPhotos.contains($0) }
        guard let server else {
            result.record = true
            return result
        }
        let tile = Geohash.encode(latitude: latitude, longitude: longitude)
        if checksLocation, server.geohash != tile { result.record = true }
        if let lat = server.latitude, let lon = server.longitude {
            if checksLocation, abs(lat - latitude) > locationTolerance || abs(lon - longitude) > locationTolerance { result.record = true }
        } else {
            result.record = true
        }
        // Telefon ma fotky nahrane, ale zaznam spotu je nezna (zaznam bez fotek ostatni vidi bez obrazku).
        if !published.isEmpty && server.photoIDs.isEmpty { result.record = true }
        if !result.photos.isEmpty { result.record = true }
        return result
    }

    /// Kontrola jednou za spusteni, nejvic tolik spotu na jeden dotaz.
    static let chunk = 100

    /// Rozdeli id na davky pro dotaz `records(for:)`.
    static func chunks<T>(_ items: [T], size: Int = chunk) -> [[T]] {
        stride(from: 0, to: items.count, by: size).map { Array(items[$0..<min($0 + size, items.count)]) }
    }
}

/// Planovani kola zverejnovani (od 2026-12-06, Viden). Kazde ulozeni v telefonu planuje nove kolo.
/// Bezici kolo se nesmi prerusit: driv se zrusilo a vsechno nahravani v nem selhalo. U 150 spotu
/// z importu (fotky se stahuji na pozadi a kazda se uklada) se kolo nikdy nedokoncilo.
enum PublishSchedule {
    enum Action: Equatable {
        /// Kolo bezi: po nem probehne jeste jedno.
        case runAgainAfter
        /// Zadne kolo nebezi: naplanovat (driv naplanovane, jeste nespustene, se nahradi).
        case schedule
    }

    static func action(isRunning: Bool) -> Action {
        isRunning ? .runAgainAfter : .schedule
    }
}

// MARK: - Stahovani dlazdic (od 2026-12-06, Viden)

/// Ktere dlazdice mapy jsou stazene a ktere se prave stahuji. Driv se dlazdice oznacila jako stazena
/// uz pred stazenim a posun mapy stahovani zrusil. Zrusene stahovani ji pak sice odznacilo, ale novy
/// vyrez ji mezitim preskocil (byla "stazena"), takze se nestahla, dokud se mapa znovu nepohnula.
/// Ted: stazena az po uspechu, behem stahovani se jen preskakuje a stahovani se posunem nerusi.
struct TileTracker {
    private(set) var fetched: [String: Date] = [:]
    private(set) var inFlight: Set<String> = []

    /// Dlazdice z vyrezu, ktere je potreba stahnout (nejsou cerstve a nestahuji se).
    func stale(_ tiles: [String], now: Date, maxAge: TimeInterval, force: Bool) -> [String] {
        tiles.filter { needs($0, now: now, maxAge: maxAge, force: force) }
    }

    /// Je potreba oblast stahnout? Ne, kdyz se stahuje, nebo je cerstva ona nebo hrubsi oblast, ve ktere lezi
    /// (od 1.2.1: z dalky se stahuji hrubsi oblasti, kratsi geohash).
    func needs(_ key: String, now: Date, maxAge: TimeInterval, force: Bool) -> Bool {
        var prefix = ""
        for char in key {
            prefix.append(char)
            if inFlight.contains(prefix) { return false }
            if !force, let date = fetched[prefix], now.timeIntervalSince(date) <= maxAge { return false }
        }
        return true
    }

    mutating func begin(_ tiles: [String]) {
        inFlight.formUnion(tiles)
    }

    /// Konec stahovani: po uspechu jsou dlazdice cerstve, po chybe se pri dalsim vyrezu zkusi znovu.
    mutating func finish(_ tiles: [String], success: Bool, now: Date) {
        inFlight.subtract(tiles)
        for tile in tiles { fetched[tile] = success ? now : nil }
    }

    /// Vse znovu (odblokovani jezdce).
    mutating func reset() {
        fetched = [:]
    }
}

/// Kdy zkusit dlazdice znovu po chybe stahovani (2026-12-07). Driv se zkousely az pri dalsim posunu mapy,
/// takze kdyz prvni stazeni po startu selhalo (sit jeste neni, iCloud se probouzi), cizi spoty se
/// neukazaly, dokud jezdec mapou nepohnul.
enum TileRetry {
    /// Pauzy pred dalsim pokusem v sekundach. Pak uz az pri dalsim posunu mapy nebo navratu do appky.
    static let delays: [TimeInterval] = [2, 5, 10, 20, 40]

    /// Pauza pred pokusem po `failures` chybach za sebou. Server muze chtit pockat dele (`retryAfter`).
    static func delay(afterFailures failures: Int, retryAfter: TimeInterval? = nil) -> TimeInterval? {
        guard failures >= 1, failures <= delays.count else { return nil }
        return max(delays[failures - 1], retryAfter ?? 0)
    }

    /// Vyrez, se kterym jde stahovat: konecna kladna velikost (mapa bez rozmeru hlasi nuly).
    static func isUsable(_ region: MKCoordinateRegion) -> Bool {
        let s = region.span, c = region.center
        return s.latitudeDelta.isFinite && s.longitudeDelta.isFinite && s.latitudeDelta > 0 && s.longitudeDelta > 0
            && c.latitude.isFinite && c.longitude.isFinite
    }
}

/// Co prineslo posledni stazeni komunitnich spotu (od 2026-12-06, Viden): kolik prislo a proc se
/// nektere neukazaly. Ukazuje se v menu > Ucet, at jde chybu najit z telefonu jezdce (screenshot).
struct FetchStats: Equatable {
    var date = Date()
    var tiles = 0
    var received = 0
    var shown = 0
    var waiting = 0
    var blocked = 0
    /// Muj nebo crew spot se stejnym id (mam ho v telefonu jako svuj).
    var mine = 0
    /// Kolik cizich verejnych spotu je po stazeni v telefonu celkem (vsechna mista).
    var cached = 0
    /// Chyba stahovani (prazdne = bez chyby).
    var error = ""
}

/// Moje zverejnene spoty, ktere jeste nejsou ve verejne databazi (od 2026-12-06, Viden: autor mel
/// 490 spotu oznacenych jako verejne jen v telefonu, ve verejne databazi jich bylo 12). Nenahrane jdou
/// v kole zverejnovani napred a jejich pocet je videt v menu > Ucet.
enum PublishBacklog {
    struct Item: Equatable {
        let id: UUID
        /// Zaznam uz se nahral (ma otisk posledni verze).
        let uploaded: Bool
    }

    /// Poradi pro kolo zverejnovani: nenahrane napred, jinak beze zmeny.
    static func order(_ items: [Item]) -> [UUID] {
        items.filter { !$0.uploaded }.map(\.id) + items.filter(\.uploaded).map(\.id)
    }

    static func count(_ items: [Item]) -> Int {
        items.filter { !$0.uploaded }.count
    }
}
