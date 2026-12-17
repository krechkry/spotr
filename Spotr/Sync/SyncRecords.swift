import Foundation
import CloudKit
import CryptoKit

/// Zona v iCloudu. Prazdne jmeno = moje hlavni soukroma zona "Spots", prazdny vlastnik = ja.
/// Crew seznam ma vlastni zonu "crew-<id>", kterou jde sdilet odkazem (CKShare na celou zonu).
struct SyncZone: Hashable, Codable {
    var name: String
    var owner: String

    static let main = SyncZone(name: "", owner: "")
    /// Verejna databaze (faze 3): hodnoceni verejnych spotu. Do soukromeho iCloudu se nesynchronizuje.
    static let community = SyncZone(name: "_public", owner: "_public")
    static let mainZoneName = "Spots"

    /// Zona patri mne (lezi v moji soukrome databazi), jinak je to cizi crew ve sdilene databazi.
    var isMine: Bool { owner.isEmpty }

    var zoneID: CKRecordZone.ID {
        CKRecordZone.ID(
            zoneName: name.isEmpty ? Self.mainZoneName : name,
            ownerName: owner.isEmpty ? CKCurrentUserDefaultName : owner
        )
    }

    init(name: String, owner: String) {
        self.name = name
        self.owner = owner
    }

    init(_ zoneID: CKRecordZone.ID) {
        name = zoneID.zoneName == Self.mainZoneName ? "" : zoneID.zoneName
        owner = zoneID.ownerName == CKCurrentUserDefaultName ? "" : zoneID.ownerName
    }

    /// Klic do denicku synchronizace.
    var key: String { "\(owner)/\(name)" }
}

/// Druhy zaznamu v iCloudu. Jmeno zaznamu je "<druh>.<id>", takze z nej jde poznat, co to je.
enum SyncKind: String, CaseIterable {
    case spot, photo, list, entry, rating, profile, knowledge, crew

    var recordType: String {
        switch self {
        case .spot: "Spot"
        case .photo: "Photo"
        case .list: "List"
        case .entry: "ListEntry"
        case .rating: "Rating"
        case .profile: "Profile"
        case .knowledge: "Knowledge"
        case .crew: "Crew"
        }
    }

    func recordName(_ id: String) -> String { "\(rawValue).\(id)" }

    /// Rozlozi jmeno zaznamu na druh a id.
    static func parse(_ recordName: String) -> (SyncKind, String)? {
        guard let dot = recordName.firstIndex(of: ".") else { return nil }
        guard let kind = SyncKind(rawValue: String(recordName[..<dot])) else { return nil }
        return (kind, String(recordName[recordName.index(after: dot)...]))
    }
}

/// Polozka v denicku: co uz je v iCloudu. Klic je zona + jmeno zaznamu.
struct SyncRef: Hashable {
    let zone: SyncZone
    let recordName: String

    var key: String { zone.key + "|" + recordName }
    var recordID: CKRecord.ID { CKRecord.ID(recordName: recordName, zoneID: zone.zoneID) }

    init(zone: SyncZone, recordName: String) {
        self.zone = zone
        self.recordName = recordName
    }

    init(_ recordID: CKRecord.ID) {
        zone = SyncZone(recordID.zoneID)
        recordName = recordID.recordName
    }

    /// Zpet z klice v denicku.
    init?(key: String) {
        guard let bar = key.firstIndex(of: "|"), let slash = key.firstIndex(of: "/"), slash < bar else { return nil }
        zone = SyncZone(name: String(key[key.index(after: slash)..<bar]), owner: String(key[..<slash]))
        recordName = String(key[key.index(after: bar)...])
    }
}

// MARK: - Hodnoty spotu pro iCloud

/// Vsechno, co se u spotu synchronizuje. Bez databaze, kvuli testum.
struct SpotFields: Codable, Equatable {
    var name = ""
    var typeRaw = ""
    var extraTypesRaw: [String] = []
    var note = ""
    var bustRaw = ""
    var bestTime = ""
    var photoIDs: [String] = []
    var latitude = 0.0
    var longitude = 0.0
    var createdAt = Date(timeIntervalSince1970: 0)
    var importSource = ""
    /// Odkaz na puvodni mapu jde jen do moji soukrome zony, crew ho nevidi.
    var importSourceURL = ""
    var importedAt: Date?
    var downloadedPhotoURLs: [String] = []
    var addedByID = ""
    var addedByName = ""
    // Stav a komunita (faze 3). Volitelne hodnoty: u spotu bez nich se otisk nezmeni,
    // takze se po aktualizaci appky vsechny spoty znovu nenahravaji.
    var status: String?
    var statusAt: Date?
    var statusBy: String?
    var publishedAt: Date?
    var publishedAnonymously: Bool?
    var publishedPhotoIDs: [String]?
    var privatePhotoIDs: [String]?
    var rejectedPhotoIDs: [String]?
    /// Nejlepsi doba jako bublinky (`BestTimeTag`). Nil = zadne, at se otisk starych spotu nezmeni.
    var bestTimeTags: [String]?
    /// Udaje o skateparku a pumptracku (`ParkInfo.raw`, od 2026-12-05). Nil = zadne, at se otisk starych spotu nezmeni.
    var parkInfo: String?

    /// Otisk hodnot: kdyz se zmeni, spot se znovu nahraje.
    var fingerprint: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.dateEncodingStrategy = .secondsSince1970
        var copy = self
        // Polohu zaokrouhlit, at se spot nenahrava kvuli nepatrnym rozdilum v desetinach.
        copy.latitude = (latitude * 1e7).rounded() / 1e7
        copy.longitude = (longitude * 1e7).rounded() / 1e7
        let data = (try? encoder.encode(copy)) ?? Data()
        return SyncHash.of(data)
    }

    enum Key {
        static let name = "name", type = "type", extraTypes = "extraTypes", note = "note", bust = "bust"
        static let bestTime = "bestTime", photoIDs = "photoIDs", location = "location", createdAt = "createdAt"
        static let importSource = "importSource", importSourceURL = "importSourceURL", importedAt = "importedAt"
        static let downloadedPhotoURLs = "downloadedPhotoURLs", addedByID = "addedByID", addedByName = "addedByName"
        static let status = "status", statusAt = "statusAt", statusBy = "statusBy", publishedAt = "publishedAt"
        static let publishedAnonymously = "publishedAnonymously", publishedPhotoIDs = "publishedPhotoIDs"
        static let privatePhotoIDs = "privatePhotoIDs", rejectedPhotoIDs = "rejectedPhotoIDs"
        static let bestTimeTags = "bestTimeTags"
        static let parkInfo = "parkInfo"
    }

    /// Zapise hodnoty do zaznamu. `isPrivate` = moje soukroma zona (jen tam jde odkaz na zdroj importu).
    func write(to record: CKRecord, isPrivate: Bool) {
        record[Key.name] = name
        record[Key.type] = typeRaw
        record[Key.extraTypes] = extraTypesRaw
        record[Key.note] = note
        record[Key.bust] = bustRaw
        record[Key.bestTime] = bestTime
        record[Key.photoIDs] = photoIDs
        record[Key.location] = CLLocation(latitude: latitude, longitude: longitude)
        record[Key.createdAt] = createdAt
        record[Key.importSource] = importSource
        record[Key.importSourceURL] = isPrivate ? importSourceURL : ""
        record[Key.importedAt] = importedAt
        record[Key.downloadedPhotoURLs] = downloadedPhotoURLs
        record[Key.addedByID] = addedByID
        record[Key.addedByName] = addedByName
        record[Key.status] = status
        record[Key.statusAt] = statusAt
        record[Key.statusBy] = statusBy
        record[Key.publishedAt] = publishedAt
        record[Key.publishedAnonymously] = publishedAnonymously.map { $0 ? 1 : 0 }
        record[Key.publishedPhotoIDs] = publishedPhotoIDs
        record[Key.privatePhotoIDs] = privatePhotoIDs
        record[Key.rejectedPhotoIDs] = rejectedPhotoIDs
        record[Key.bestTimeTags] = bestTimeTags
        // Jen kdyz neco obsahuje: spoty bez udaju o parku jdou ulozit i bez pole ve schematu.
        if let parkInfo { record[Key.parkInfo] = parkInfo } else if record[Key.parkInfo] != nil { record[Key.parkInfo] = nil }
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
        if let location = record[Key.location] as? CLLocation {
            latitude = location.coordinate.latitude
            longitude = location.coordinate.longitude
        }
        createdAt = record[Key.createdAt] as? Date ?? Date()
        importSource = record[Key.importSource] as? String ?? ""
        importSourceURL = record[Key.importSourceURL] as? String ?? ""
        importedAt = record[Key.importedAt] as? Date
        downloadedPhotoURLs = record[Key.downloadedPhotoURLs] as? [String] ?? []
        addedByID = record[Key.addedByID] as? String ?? ""
        addedByName = record[Key.addedByName] as? String ?? ""
        status = record[Key.status] as? String
        statusAt = record[Key.statusAt] as? Date
        statusBy = record[Key.statusBy] as? String
        publishedAt = record[Key.publishedAt] as? Date
        publishedAnonymously = (record[Key.publishedAnonymously] as? Int64).map { $0 != 0 }
        publishedPhotoIDs = record[Key.publishedPhotoIDs] as? [String]
        privatePhotoIDs = record[Key.privatePhotoIDs] as? [String]
        rejectedPhotoIDs = record[Key.rejectedPhotoIDs] as? [String]
        bestTimeTags = record[Key.bestTimeTags] as? [String]
        parkInfo = (record[Key.parkInfo] as? String).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Fotky po konfliktu: moje poradi (od 2026-12-06 jde fotky preradit, prvni je titulni a moje zmena
    /// ceka na odeslani), za nim fotky, ktere ma jen server (pridal je nekdo z crew soucasne se mnou).
    /// Fotky smazane v tomhle telefonu (`deleted`, `DeletedPhotos`) se nevraci (od 2026-12-17): driv je
    /// vratila kazda starsi verze spotu ze serveru, ktera prisla, nez moje smazani odeslo.
    static func mergedPhotos(server: [String], local: [String], deleted: Set<String> = []) -> [String] {
        var result = local
        for id in server where !result.contains(id) && !deleted.contains(id) { result.append(id) }
        return result
    }
}

/// Fotky, ktere jezdec v tomhle telefonu smazal ze sveho spotu (od 2026-12-17, tester z TestFlightu:
/// smazana fotka v Upravit se vracela). Id fotky je nahodne a znovu se nepouzije, takze smazana fotka
/// se uz nikdy nema vratit, ani ze starsi verze spotu z iCloudu. Jen v telefonu, nic do schematu.
enum DeletedPhotos {
    static let key = "sync.deletedPhotoIDs"
    /// Nejvys tolik poslednich id (jedno id je 36 znaku, 2000 je asi 75 kB).
    static let limit = 2000

    static func all(in defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: key) ?? [])
    }

    static func remember(_ ids: [String], in defaults: UserDefaults = .standard) {
        guard !ids.isEmpty else { return }
        defaults.set(appending(ids, to: defaults.stringArray(forKey: key) ?? []), forKey: key)
    }

    /// Nove id na konec bez dvojic, nejstarsi pryc nad `limit`.
    static func appending(_ ids: [String], to list: [String], limit: Int = limit) -> [String] {
        var result = list.filter { !ids.contains($0) } + ids
        if result.count > limit { result.removeFirst(result.count - limit) }
        return result
    }

    /// Fotky spotu bez smazanych v tomhle telefonu (spot prisly z iCloudu).
    static func without(_ deleted: Set<String>, in photoIDs: [String]) -> [String] {
        deleted.isEmpty ? photoIDs : photoIDs.filter { !deleted.contains($0) }
    }
}

/// Profil v iCloudu (zaznam "profile.me" v moji zone): prezdivka, na cem jezdim a profilovka.
/// Profilovka (`avatar`, od buildu 11) je jen v mem soukromem iCloudu, nikdy ve verejne databazi.
struct ProfileFields: Equatable {
    var nickname = ""
    /// `Sport.rawValue` v poradi, prvni = hlavni.
    var sports: [String] = []
    /// Otisk profilovky (prazdny = bez fotky), jen kvuli otisku zaznamu.
    var photoHash = ""
    /// Soubor profilovky: pri nahravani muj soubor, pri stahovani soubor z iCloudu.
    var photoURL: URL?
    /// Fotka byla v iCloudu a v telefonu uz neni: smazat ji i v iCloudu.
    var clearPhoto = false

    var isEmpty: Bool { nickname.isEmpty && sports.isEmpty && photoHash.isEmpty }

    /// Bez sportu stejny otisk jako driv (jen prezdivka), bez fotky stejny jako pred buildem 11,
    /// at se profil po aktualizaci nenahrava zbytecne.
    var fingerprint: String {
        var text = sports.isEmpty ? nickname : nickname + "|" + sports.joined(separator: ",")
        if !photoHash.isEmpty { text += "|p:" + photoHash }
        return sports.isEmpty && photoHash.isEmpty ? SyncHash.of(nickname) : SyncHash.of(text)
    }

    func write(to record: CKRecord) {
        record["nickname"] = nickname
        record["sports"] = sports.isEmpty ? nil : sports
        // Pole avatar se posila jen kdyz fotka je (nebo se maze), at profil bez fotky funguje i se
        // schematem bez tohoto pole.
        if let photoURL {
            record["avatar"] = CKAsset(fileURL: photoURL)
        } else if clearPhoto {
            record["avatar"] = nil
        }
    }

    init(nickname: String, sports: [String], photoHash: String = "", photoURL: URL? = nil, clearPhoto: Bool = false) {
        self.nickname = nickname
        self.sports = sports
        self.photoHash = photoHash
        self.photoURL = photoURL
        self.clearPhoto = clearPhoto
    }

    init(record: CKRecord) {
        nickname = record["nickname"] as? String ?? ""
        sports = record["sports"] as? [String] ?? []
        photoURL = (record["avatar"] as? CKAsset)?.fileURL
    }
}

enum SyncHash {
    static func of(_ data: Data) -> String {
        SHA256.hash(data: data).prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    static func of(_ text: String) -> String { of(Data(text.utf8)) }
}

/// Systemova data zaznamu (zmenovy tag apod.), ulozena u spotu, aby se dalsi zmena dala poslat bez konfliktu.
enum RecordArchive {
    static func encode(_ record: CKRecord) -> Data {
        let coder = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: coder)
        coder.finishEncoding()
        return coder.encodedData
    }

    static func decode(_ data: Data?) -> CKRecord? {
        guard let data, let coder = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        coder.requiresSecureCoding = true
        defer { coder.finishDecoding() }
        return CKRecord(coder: coder)
    }

    /// Zaznam pro odeslani: z ulozenych systemovych dat, nebo novy.
    static func record(type: String, id: CKRecord.ID, data: Data?) -> CKRecord {
        if let old = decode(data), old.recordID == id, old.recordType == type { return old }
        return CKRecord(recordType: type, recordID: id)
    }
}
