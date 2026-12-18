import CloudKit
import CoreLocation
import Foundation

// Navrhnout upravu ciziho spotu (verze 1.2, od 2026-12-18, Krystof). Jezdec u ciziho verejneho spotu navrhne
// zmenu (nazev, typ, dalsi typy, popis, nejlepsi doba, vyhazovani, udaje o parku, posun pinu). Rozhoduje autor
// spotu do 7 dni, pak moderace: role Moderator hned, jezdci s LVL 21+ hlasovanim (`VoteRule`).
// Navrh je zaznam `EditSuggestion` ve verejne databazi (jmeno `edit.<UUID>`), hlasy a rozhodnuti autora jsou
// `ReviewVote` se jmenem `editvote.<navrh>.<hlasujici>`, rozhodnuti role Moderator je `Moderation`
// s `targetKind` "edit".
//
// Tady je jen cista logika bez iCloudu a UI (testy `EditSuggestionTests`). Stahovani a zapis budou
// v `EditSuggestionSync.swift`, formular a nahled v `EditSuggestionViews.swift` (kroky 2 az 4).

// MARK: - Hodnoty spotu, ktere jde navrhnout

/// Pole spotu, ktera jde v navrhu zmenit. Fotky maji vlastni tok, stav je `SpotUpdate`.
enum EditField: String, CaseIterable, Codable {
    case name, type, extraTypes, note, bestTimeTags, bust, parkInfo, location
}

/// Dnesni hodnoty spotu, ktere jde navrhnout zmenit (z mého `Spot`, nebo z verejneho zaznamu `PublicSpotFields`).
/// Na nich se pocita rozdil (`EditDiff`) i pouziti navrhu (`EditApplyRule`).
struct EditSnapshot: Equatable {
    var name = ""
    var typeRaw = ""
    var extraTypesRaw: [String] = []
    var note = ""
    var bestTimeTags: [String] = []
    /// Stary volny text nejlepsi doby (starsi spoty). V navrhu jen jako "from", psat se do nej neda.
    var bestTime = ""
    var bustRaw = ""
    var parkInfoRaw = ""
    var latitude = 0.0
    var longitude = 0.0
    /// Overeno na miste. Neda se navrhnout, jen po velkem posunu pinu zmizi (`PinMoveRule.keepsVerified`).
    var verified = false

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

extension EditSnapshot {
    init(spot: Spot) {
        self.init(name: spot.name, typeRaw: spot.typeRaw, extraTypesRaw: spot.extraTypesRaw, note: spot.note,
                  bestTimeTags: spot.bestTimeTagsRaw, bestTime: spot.bestTime, bustRaw: spot.bustRaw,
                  parkInfoRaw: spot.parkInfoRaw, latitude: spot.latitude, longitude: spot.longitude,
                  verified: spot.verifiedOnSite)
    }

    init(fields: PublicSpotFields) {
        self.init(name: fields.name, typeRaw: fields.typeRaw, extraTypesRaw: fields.extraTypesRaw, note: fields.note,
                  bestTimeTags: fields.bestTimeTags ?? [], bestTime: fields.bestTime, bustRaw: fields.bustRaw,
                  parkInfoRaw: fields.parkInfo ?? "", latitude: fields.latitude, longitude: fields.longitude,
                  verified: fields.verified ?? false)
    }

    /// Zapise hodnoty do meho spotu (prijeti navrhu autorem, zapeceni schvaleneho navrhu). Jako rucni uprava:
    /// pak `Community.syncPublished` nahraje zmenu do `PublicSpot`. Mesto a zeme (`PlaceResolver`) po posunu
    /// pinu prepocita volajici.
    func write(to spot: Spot) {
        spot.name = name
        spot.typeRaw = typeRaw
        spot.extraTypesRaw = extraTypesRaw
        spot.note = note
        spot.bestTimeTagsRaw = bestTimeTags
        spot.bestTime = bestTime
        spot.bustRaw = bustRaw
        spot.parkInfoRaw = parkInfoRaw
        spot.latitude = latitude
        spot.longitude = longitude
        spot.verifiedOnSite = verified
    }

    /// Zapise hodnoty do verejneho zaznamu (role Moderator prepisuje `PublicSpot` primo). Prazdne volitelne pole
    /// zustane nil, at se otisk spotu nemeni zbytecne.
    func write(to fields: inout PublicSpotFields) {
        fields.name = name
        fields.typeRaw = typeRaw
        fields.extraTypesRaw = extraTypesRaw
        fields.note = note
        fields.bestTimeTags = bestTimeTags.isEmpty ? nil : bestTimeTags
        fields.bestTime = bestTime
        fields.bustRaw = bustRaw
        fields.parkInfo = parkInfoRaw.isEmpty ? nil : parkInfoRaw
        fields.latitude = latitude
        fields.longitude = longitude
        fields.verified = verified ? true : nil
    }
}

// MARK: - Zmeny (JSON v poli `changes`)

/// Zmena jednoho pole: co tam bylo, kdyz jezdec navrh psal, a co navrhuje.
struct EditChange<Value: Codable & Equatable>: Codable, Equatable {
    var from: Value
    var to: Value
}

/// Nejlepsi doba: bublinky a stary volny text (jen jako "from", novy text se navrhnout neda).
struct BestTimeChange: Codable, Equatable {
    var from: [String]
    /// Stary volny text spotu v dobe navrhu. Prazdny = zadny.
    var fromText: String
    var to: [String]

    init(from: [String], fromText: String = "", to: [String]) {
        self.from = from
        self.fromText = fromText
        self.to = to
    }

    private enum CodingKeys: String, CodingKey { case from, fromText, to }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        from = try c.decode([String].self, forKey: .from)
        fromText = try c.decodeIfPresent(String.self, forKey: .fromText) ?? ""
        to = try c.decode([String].self, forKey: .to)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(from, forKey: .from)
        if !fromText.isEmpty { try c.encode(fromText, forKey: .fromText) }
        try c.encode(to, forKey: .to)
    }
}

/// Poloha v JSONu jako `[sirka, delka]`.
struct EditCoordinate: Codable, Equatable {
    var latitude: Double
    var longitude: Double

    init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    init(_ coordinate: CLLocationCoordinate2D) {
        self.init(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        latitude = try c.decode(Double.self)
        longitude = try c.decode(Double.self)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.unkeyedContainer()
        // Na 7 desetinnych mist (asi 1 cm), jako otisk verejneho spotu.
        try c.encode((latitude * 1e7).rounded() / 1e7)
        try c.encode((longitude * 1e7).rounded() / 1e7)
    }
}

/// Obsah pole `changes`: jen menena pole, u kazdeho "from" a "to". Verze `v` kvuli budoucim zmenam tvaru.
/// Napr. `{"v":1,"name":{"from":"Letna rail","to":"Letna handrail"},"location":{"from":[50.1,14.4],"to":[50.1001,14.4002]}}`.
struct EditChanges: Codable, Equatable {
    /// Tvar, ktery tahle verze appky umi. Navrh s vyssi verzi se nezobrazi (mohl by menit pole, ktera neznam).
    static let currentVersion = 1

    var v = EditChanges.currentVersion
    var name: EditChange<String>?
    var type: EditChange<String>?
    var extraTypes: EditChange<[String]>?
    var note: EditChange<String>?
    var bestTimeTags: BestTimeChange?
    var bust: EditChange<String>?
    var parkInfo: EditChange<String>?
    var location: EditChange<EditCoordinate>?

    /// Pole, ktera navrh meni, v poradi `EditField.allCases`.
    var fields: [EditField] {
        EditField.allCases.filter { has($0) }
    }

    var isEmpty: Bool { fields.isEmpty }

    func has(_ field: EditField) -> Bool {
        switch field {
        case .name: name != nil
        case .type: type != nil
        case .extraTypes: extraTypes != nil
        case .note: note != nil
        case .bestTimeTags: bestTimeTags != nil
        case .bust: bust != nil
        case .parkInfo: parkInfo != nil
        case .location: location != nil
        }
    }

    /// Text do pole `changes` (serazene klice, at je stejny navrh vzdy stejny text).
    var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Ze zaznamu. Nil = poskozeny text, novejsi tvar, nebo po vycisteni nic nezbylo.
    static func parse(_ json: String?) -> EditChanges? {
        guard let json, let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(EditChanges.self, from: data),
              decoded.v <= currentVersion
        else { return nil }
        let clean = decoded.sanitized
        return clean.isEmpty ? nil : clean
    }

    /// Navrh, jak ho smi cist kazdy telefon (cizi zaznam z verejne databaze, upravena appka by poslala cokoli):
    /// texty na limity, jen platne typy a vyhazovani, udaje o parku pres jejich parser, poloha jen do 150 m.
    /// Pole, kde se "to" po vycisteni nelisi od "from", vypadne.
    var sanitized: EditChanges {
        var out = EditChanges()
        out.v = v
        if let name {
            let to = EditText.clean(name.to, .spotName)
            if !to.isEmpty, to != EditText.clean(name.from, .spotName) {
                out.name = EditChange(from: TextLimits.clean(name.from, .spotName), to: to)
            }
        }
        if let type, let to = SpotType(rawValue: type.to), to.rawValue != EditTypes.normalized(type.from) {
            out.type = EditChange(from: type.from, to: to.rawValue)
        }
        if let extraTypes {
            let main = SpotType(rawValue: out.type?.to ?? type?.to ?? "")
            let to = EditTypes.clean(extraTypes.to, main: main)
            if !EditTypes.same(to, extraTypes.from) {
                out.extraTypes = EditChange(from: extraTypes.from, to: to)
            }
        }
        if let note {
            let to = EditText.clean(note.to, .spotNote)
            if to != EditText.clean(note.from, .spotNote) {
                out.note = EditChange(from: TextLimits.clean(note.from, .spotNote), to: to)
            }
        }
        if let bestTimeTags {
            let to = EditTags.clean(bestTimeTags.to)
            let fromText = TextLimits.clean(bestTimeTags.fromText, .bestTime)
            let shown = bestTimeTags.from.isEmpty ? BestTime.convert(fromText).tags.map(\.rawValue) : bestTimeTags.from
            if !EditTags.same(to, shown) {
                out.bestTimeTags = BestTimeChange(from: bestTimeTags.from, fromText: fromText, to: to)
            }
        }
        if let bust, let level = BustLevel(rawValue: bust.to), level != BustLevel(rawValue: bust.from) {
            out.bust = EditChange(from: bust.from, to: level.rawValue)
        }
        if let parkInfo {
            let to = ParkInfo(raw: parkInfo.to).cleaned.raw
            if to != ParkInfo(raw: parkInfo.from).raw {
                out.parkInfo = EditChange(from: parkInfo.from, to: to)
            }
        }
        if let location, EditApplyRule.isAllowedMove(from: location.from.coordinate, to: location.to.coordinate) {
            out.location = location
        }
        return out
    }
}

/// Texty v navrhu: bez mezer okolo a na limit.
enum EditText {
    static func clean(_ text: String, _ kind: TextKind) -> String {
        TextLimits.clean(text.trimmingCharacters(in: .whitespacesAndNewlines), kind)
    }
}

/// Dalsi typy v navrhu: jen platne, ne hlavni typ, jen ze stejne skupiny jako hlavni typ, bez opakovani.
enum EditTypes {
    static func clean(_ raw: [String], main: SpotType?) -> [String] {
        let allowed = Set(SpotGroup.extraChoices(for: main))
        var seen = Set<SpotType>()
        return raw.compactMap(SpotType.init(rawValue:)).filter { allowed.contains($0) && seen.insert($0).inserted }.map(\.rawValue)
    }

    /// Typ jako text, stary `bikepark` = skatepark. Neznamy typ (z novejsi verze) zustane, jak je.
    static func normalized(_ raw: String) -> String { SpotType(rawValue: raw)?.rawValue ?? raw }

    /// Stejne typy bez ohledu na poradi.
    static func same(_ a: [String], _ b: [String]) -> Bool {
        Set(a.map(normalized)) == Set(b.map(normalized))
    }
}

/// Bublinky nejlepsi doby v navrhu: jen zname, v poradi appky, bez opakovani.
enum EditTags {
    static func clean(_ raw: [String]) -> [String] {
        let set = Set(raw)
        return BestTimeTag.allCases.map(\.rawValue).filter { set.contains($0) }
    }

    static func same(_ a: [String], _ b: [String]) -> Bool { Set(a) == Set(b) }
}

// MARK: - Navrh

/// Jeden navrh upravy (zaznam `EditSuggestion` ve verejne databazi).
struct EditSuggestion: Equatable, Identifiable {
    let id: UUID
    var spotID: UUID
    /// Tvurce verejneho spotu (`Spot.addedByID`, i u anonymnich): jemu jde upozorneni a rozhoduje.
    var spotOwnerID: String
    /// Navrhovatel (iCloud id v ramci appky). Vzdy pod prezdivkou, anonymne ne.
    var authorID: String
    var authorName: String
    var changes: EditChanges
    /// Nepovinne "proc" (treba "byl jsem tam vcera").
    var comment = ""
    /// Kdy vznikl. Ze zaznamu cas serveru (`creationDate`), at limity nejdou obejit.
    var createdAt: Date
    /// Dlazdice spotu (pripadny prekryv v telefonech ostatnich, viz navrh 4.4).
    var geohash = ""

    var recordName: String { PublicRecord.editName(id) }

    /// Navrh ke svemu spotu nema smysl (a telefony ho ignoruji).
    var isOwnSpot: Bool { authorID == spotOwnerID }

    enum Key {
        static let authorID = "authorID", authorName = "authorName", changes = "changes", comment = "comment"
        static let createdAt = "createdAt", geohash = "geohash", spotID = "spotID", spotOwnerID = "spotOwnerID"
    }

    func write(to record: CKRecord) {
        record[Key.authorID] = authorID
        record[Key.authorName] = authorName
        record[Key.changes] = changes.json
        record[Key.comment] = comment
        record[Key.createdAt] = createdAt
        record[Key.geohash] = geohash
        record[Key.spotID] = spotID.uuidString
        record[Key.spotOwnerID] = spotOwnerID
    }

    /// Ze zaznamu verejne databaze. Nil = cizi tvar, poskozene zmeny, nebo navrhovatel v zaznamu neni ten,
    /// kdo zaznam vytvoril (`creatorID` = `Community.creatorID(record, me:)`, pri kontrole nil = neoverovat).
    init?(record: CKRecord, creatorID: String?) {
        guard let id = PublicRecord.editID(fromName: record.recordID.recordName),
              let spotID = (record[Key.spotID] as? String).flatMap(UUID.init(uuidString:)),
              let changes = EditChanges.parse(record[Key.changes] as? String),
              let authorID = record[Key.authorID] as? String, !authorID.isEmpty
        else { return nil }
        if let creatorID, creatorID != authorID { return nil }
        self.id = id
        self.spotID = spotID
        self.spotOwnerID = record[Key.spotOwnerID] as? String ?? ""
        self.authorID = authorID
        self.authorName = TextLimits.clean(record[Key.authorName] as? String ?? "", .nickname)
        self.changes = changes
        self.comment = EditText.clean(record[Key.comment] as? String ?? "", .editComment)
        self.createdAt = record.creationDate ?? record[Key.createdAt] as? Date ?? Date()
        self.geohash = record[Key.geohash] as? String ?? ""
    }

    init(id: UUID = UUID(), spotID: UUID, spotOwnerID: String, authorID: String, authorName: String,
         changes: EditChanges, comment: String = "", createdAt: Date = Date(), geohash: String = "") {
        self.id = id
        self.spotID = spotID
        self.spotOwnerID = spotOwnerID
        self.authorID = authorID
        self.authorName = authorName
        self.changes = changes
        self.comment = comment
        self.createdAt = createdAt
        self.geohash = geohash
    }
}

extension PublicRecord {
    /// Navrh upravy ciziho spotu (od verze 1.2, `edit.<UUID>`).
    static let edit = "EditSuggestion"
    /// `targetKind` u `Moderation`, kdyz role Moderator rozhodne o navrhu (`targetID` = UUID navrhu).
    static let editTargetKind = "edit"

    static func editName(_ id: UUID) -> String { "edit.\(id.uuidString)" }

    /// Id navrhu ze jmena zaznamu "edit.<uuid>".
    static func editID(fromName name: String) -> UUID? {
        guard name.hasPrefix("edit.") else { return nil }
        return UUID(uuidString: String(name.dropFirst(5)))
    }
}

// MARK: - Co se zmenilo (formular navrhu)

enum EditDiff {
    /// Jen zmenena pole mezi dnesnim spotem a tim, co jezdec ve formulari vyplnil. Prazdny vysledek = Poslat sede.
    /// Poloha se pocita od 0,5 m (`PinMoveRule.minimumMove`), vetsi posun nez 150 m se do navrhu nedostane.
    static func changes(from old: EditSnapshot, to new: EditSnapshot) -> EditChanges {
        var c = EditChanges()
        let newName = EditText.clean(new.name, .spotName)
        if !newName.isEmpty, newName != EditText.clean(old.name, .spotName) {
            c.name = EditChange(from: old.name, to: newName)
        }
        if let type = SpotType(rawValue: new.typeRaw), type != SpotType(rawValue: old.typeRaw) {
            c.type = EditChange(from: old.typeRaw, to: type.rawValue)
        }
        let extras = EditTypes.clean(new.extraTypesRaw, main: SpotType(rawValue: new.typeRaw))
        if !EditTypes.same(extras, EditTypes.clean(old.extraTypesRaw, main: SpotType(rawValue: old.typeRaw))) {
            c.extraTypes = EditChange(from: old.extraTypesRaw, to: extras)
        }
        let note = EditText.clean(new.note, .spotNote)
        if note != EditText.clean(old.note, .spotNote) {
            c.note = EditChange(from: old.note, to: note)
        }
        // Stary volny text se ve formulari prevede na bublinky (jako v Upravit), proto se porovnava s prevedenym.
        let tags = EditTags.clean(new.bestTimeTags)
        if !EditTags.same(tags, EditApplyRule.shownTags(old)) {
            c.bestTimeTags = BestTimeChange(from: old.bestTimeTags, fromText: old.bestTime, to: tags)
        }
        if let bust = BustLevel(rawValue: new.bustRaw), bust != (BustLevel(rawValue: old.bustRaw) ?? .unknown) {
            c.bust = EditChange(from: old.bustRaw, to: bust.rawValue)
        }
        let park = ParkInfo(raw: new.parkInfoRaw).cleaned.raw
        if park != ParkInfo(raw: old.parkInfoRaw).raw {
            c.parkInfo = EditChange(from: old.parkInfoRaw, to: park)
        }
        if PinMoveRule.moved(from: old.coordinate, to: new.coordinate) != nil,
           EditApplyRule.isAllowedMove(from: old.coordinate, to: new.coordinate) {
            c.location = EditChange(from: EditCoordinate(old.coordinate), to: EditCoordinate(new.coordinate))
        }
        return c
    }
}

// MARK: - Pouziti navrhu

enum EditApplyRule {
    /// Nejvetsi posun pinu v navrhu. Vetsi = jine misto (na to je Nahlasit nebo novy spot).
    static let maxMove: CLLocationDistance = 150
    /// Poloha je "porad stejna", kdyz se lisi min nez tohle (zaokrouhleni v iCloudu).
    static let sameLocation: CLLocationDistance = 1

    static func isAllowedMove(from old: CLLocationCoordinate2D, to new: CLLocationCoordinate2D) -> Bool {
        guard CLLocationCoordinate2DIsValid(new) else { return false }
        let d = OnSiteCheck.distance(old, new)
        return d >= PinMoveRule.minimumMove && d <= maxMove
    }

    /// Bublinky, jak je ukazuje formular: stary volny text bez bublinek se prevede (jako `SpotEditor.Draft`).
    static func shownTags(_ s: EditSnapshot) -> [String] {
        guard s.bestTimeTags.isEmpty else { return EditTags.clean(s.bestTimeTags) }
        return BestTime.convert(s.bestTime).tags.map(\.rawValue)
    }

    /// Plati pole jeste? Soucasna hodnota je porad ta, kterou navrhovatel videl ("from").
    static func isCurrent(_ field: EditField, _ c: EditChanges, in s: EditSnapshot) -> Bool {
        switch field {
        case .name: c.name.map { EditText.clean($0.from, .spotName) == EditText.clean(s.name, .spotName) } ?? false
        case .type: c.type.map { EditTypes.normalized($0.from) == EditTypes.normalized(s.typeRaw) } ?? false
        case .extraTypes: c.extraTypes.map { EditTypes.same($0.from, s.extraTypesRaw) } ?? false
        case .note: c.note.map { EditText.clean($0.from, .spotNote) == EditText.clean(s.note, .spotNote) } ?? false
        case .bestTimeTags: c.bestTimeTags.map {
            EditTags.same($0.from, s.bestTimeTags)
                && $0.fromText.trimmingCharacters(in: .whitespacesAndNewlines) == s.bestTime.trimmingCharacters(in: .whitespacesAndNewlines)
        } ?? false
        case .bust: c.bust.map { (BustLevel(rawValue: $0.from) ?? .unknown) == (BustLevel(rawValue: s.bustRaw) ?? .unknown) } ?? false
        case .parkInfo: c.parkInfo.map { ParkInfo(raw: $0.from).raw == ParkInfo(raw: s.parkInfoRaw).raw } ?? false
        case .location: c.location.map { OnSiteCheck.distance($0.from.coordinate, s.coordinate) < sameLocation } ?? false
        }
    }

    struct Result: Equatable {
        /// Spot po pouziti navrhu.
        var values: EditSnapshot
        /// Pouzita pole.
        var applied: [EditField]
        /// Pole, ktera autor mezitim sam zmenil (jeho hodnota vyhrava).
        var skipped: [EditField]

        /// Neplati zadne pole: autorovi se nenabidne, v moderaci se neukaze, navrhovatel uvidi "Spot se mezitim zmenil".
        var isStale: Bool { applied.isEmpty }
    }

    /// Pouzije navrh na dnesni spot: kazde pole jen tam, kde je porad hodnota "from".
    /// Po posunu pinu nad 100 m zmizi "Overeno na miste".
    static func apply(_ c: EditChanges, to s: EditSnapshot) -> Result {
        var out = s
        var applied: [EditField] = []
        var skipped: [EditField] = []
        for field in c.fields {
            guard isCurrent(field, c, in: s) else { skipped.append(field); continue }
            applied.append(field)
            switch field {
            case .name: out.name = c.name!.to
            case .type: out.typeRaw = c.type!.to
            case .extraTypes: out.extraTypesRaw = c.extraTypes!.to
            case .note: out.note = c.note!.to
            case .bestTimeTags:
                out.bestTimeTags = c.bestTimeTags!.to
                // Stary text: co odpovida bublinkam, prevedl uz formular, zustane jen zbytek (jako Upravit).
                if s.bestTimeTags.isEmpty { out.bestTime = BestTime.convert(s.bestTime).rest }
            case .bust: out.bustRaw = c.bust!.to
            case .parkInfo: out.parkInfoRaw = c.parkInfo!.to
            case .location:
                let to = c.location!.to
                out.latitude = to.latitude
                out.longitude = to.longitude
                out.verified = PinMoveRule.keepsVerified(wasVerified: s.verified, from: s.coordinate, to: to.coordinate)
            }
        }
        // Zmena hlavniho typu bez zmeny dalsich: dalsi typy z jine skupiny nebo stejne jako novy hlavni vypadnou.
        if applied.contains(.type) {
            let main = SpotType(rawValue: out.typeRaw)
            let unknown = out.extraTypesRaw.filter { SpotType(rawValue: $0) == nil }
            out.extraTypesRaw = EditTypes.clean(out.extraTypesRaw, main: main) + unknown
        }
        return Result(values: out, applied: applied, skipped: skipped)
    }

    static func isStale(_ c: EditChanges, current s: EditSnapshot) -> Bool {
        apply(c, to: s).isStale
    }
}

// MARK: - Limity proti spamu (hlida je ctenar)

/// Limity se hlidaji v telefonu, ktery navrhy cte (autor, moderace), ne jen u posilajiciho:
/// upravena appka by v telefonu navrhovatele obesla cokoli.
enum EditLimits {
    /// Od jednoho jezdce nejvys tolik navrhu za 24 h (dalsi se nezobrazi).
    static let perDay = 10
    static let dayWindow: TimeInterval = 24 * 3600
    /// Po tolika navrzich, ktere autor spotu odmitl, se dalsi navrhy od toho jezdce k jeho spotum nezobrazi.
    static let rejectionsToMute = 3

    /// Dvojice navrhovatel a autor spotu.
    struct Pair: Hashable {
        var authorID: String
        var spotOwnerID: String
    }

    /// Dvojice, kde autor spotu odmitl uz aspon 3 navrhy od jednoho jezdce (`rejectedByOwner`).
    static func mutedPairs(_ suggestions: [EditSuggestion], rejectedByOwner: (EditSuggestion) -> Bool) -> Set<Pair> {
        var counts: [Pair: Int] = [:]
        for s in suggestions where rejectedByOwner(s) {
            counts[Pair(authorID: s.authorID, spotOwnerID: s.spotOwnerID), default: 0] += 1
        }
        return Set(counts.filter { $0.value >= rejectionsToMute }.keys)
    }

    /// Navrhy nad limit 10 za 24 h (klouzave okno, pocitaji se vsechny navrhy jezdce, i rozhodnute).
    static func overDailyLimit(_ suggestions: [EditSuggestion]) -> Set<UUID> {
        var over = Set<UUID>()
        for (_, list) in Dictionary(grouping: suggestions, by: \.authorID) {
            let sorted = list.sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
            for (i, s) in sorted.enumerated() {
                let earlier = sorted[..<i].filter { s.createdAt.timeIntervalSince($0.createdAt) < dayWindow }.count
                if earlier >= perDay { over.insert(s.id) }
            }
        }
        return over
    }

    /// Otevrene navrhy, ktere se smi ukazat (autorovi nebo moderaci).
    /// - Parameters:
    ///   - all: vsechny stazene navrhy (i rozhodnute, kvuli limitu za den a odmitnutim).
    ///   - isOpen: navrh jeste nikdo nerozhodl.
    ///   - rejectedByOwner: navrh odmitl autor spotu (pro 3 odmitnuti).
    ///   - blocked: jezdci, ktere mam zablokovane.
    /// Vysledek: bez vlastnich spotu, bez zablokovanych, bez navrhu nad limit, bez umlcenych dvojic a od jednoho
    /// jezdce k jednomu spotu jen posledni otevreny (novy nahradi stary).
    static func visible(_ all: [EditSuggestion], isOpen: (EditSuggestion) -> Bool,
                        rejectedByOwner: (EditSuggestion) -> Bool, blocked: Set<String>) -> [EditSuggestion] {
        let over = overDailyLimit(all)
        let muted = mutedPairs(all, rejectedByOwner: rejectedByOwner)
        var latest: [String: EditSuggestion] = [:]
        for s in all where isOpen(s) && !s.isOwnSpot && !blocked.contains(s.authorID) && !over.contains(s.id)
            && !muted.contains(Pair(authorID: s.authorID, spotOwnerID: s.spotOwnerID)) {
            let key = s.authorID + "|" + s.spotID.uuidString
            if let current = latest[key], current.createdAt > s.createdAt { continue }
            latest[key] = s
        }
        return latest.values.sorted { $0.createdAt < $1.createdAt }
    }

    /// Navrhy, ktere nahradil novejsi od stejneho jezdce ke stejnemu spotu (navrhovatelova appka je muze smazat).
    static func replaced(_ all: [EditSuggestion], isOpen: (EditSuggestion) -> Bool) -> Set<UUID> {
        var newest: [String: EditSuggestion] = [:]
        for s in all where isOpen(s) {
            let key = s.authorID + "|" + s.spotID.uuidString
            if let current = newest[key], current.createdAt > s.createdAt { continue }
            newest[key] = s
        }
        let keep = Set(newest.values.map(\.id))
        return Set(all.filter { isOpen($0) && !keep.contains($0.id) }.map(\.id))
    }
}

// MARK: - Rozhodnuti

/// Hlas o navrhu: autor spotu (prijmout / odmitnout) i jezdci s LVL 21+ v moderaci. Zaznam `ReviewVote`,
/// jmeno `editvote.<navrh>.<hlasujici>`, pole `spotID` = spot (autor si hlasy stahne dotazem `spotID IN`).
/// Starsi verze appky jmeno ignoruji (`ReviewVote.parse` i `PhotoVote.parse` chteji prvni cast presne `vote`).
enum EditVote {
    static let prefix = "editvote"

    static func recordName(suggestionID: UUID, voterID: String) -> String { "\(prefix).\(suggestionID.uuidString).\(voterID)" }

    /// Id navrhu a hlasujiciho ze jmena zaznamu. Hlasujici musi byt i tvurce zaznamu (overi volajici).
    static func parse(recordName: String) -> (suggestionID: UUID, voterID: String)? {
        let parts = recordName.split(separator: ".", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == prefix, let id = UUID(uuidString: String(parts[1])), !parts[2].isEmpty else { return nil }
        return (id, String(parts[2]))
    }
}

/// Kdo navrh rozhodl.
enum EditDecider: Equatable {
    /// Autor spotu (hlas `editvote` od tvurce `PublicSpot`).
    case owner
    /// Role Moderator (zaznam `Moderation`, `targetKind` "edit").
    case moderator
    /// Jezdci s LVL 21+ hlasovanim po 7 dnech.
    case riders
}

enum EditDecision {
    /// Kolik casu ma autor spotu. Pak navrh jde do moderace.
    static let ownerWindow: TimeInterval = 7 * 24 * 3600

    /// Po 7 dnech bez autora hlasuji i jezdci s LVL 21+ (Krystof potvrdil 2026-12-18: "Lvl 21+ decides").
    /// False = rozhoduje jen role Moderator (hlasy jezdcu se nepocitaji a navrhy jim nevyjedou).
    static let ridersVote = true

    enum Outcome: Equatable {
        /// Ceka na autora spotu (do `until`).
        case waitingForOwner(until: Date)
        /// Je v moderaci. `votes` = stav hlasovani jezdcu (nil, kdyz rozhoduje jen role Moderator).
        case inModeration(votes: VoteRule.Result?)
        case accepted(by: EditDecider)
        case rejected(by: EditDecider, reason: ReportReason?)

        var isOpen: Bool {
            switch self {
            case .waitingForOwner, .inModeration: true
            case .accepted, .rejected: false
            }
        }

        var isAccepted: Bool {
            if case .accepted = self { return true }
            return false
        }

        /// Odmitl autor spotu (pocita se do 3 odmitnuti, `EditLimits.mutedPairs`).
        var isRejectedByOwner: Bool {
            if case .rejected(by: .owner, _) = self { return true }
            return false
        }
    }

    /// Kdy navrh jde do moderace (a odkdy bezi 48 h hlasovani jezdcu).
    static func handoff(_ s: EditSuggestion) -> Date { s.createdAt.addingTimeInterval(ownerWindow) }

    /// Hlas autora spotu: posledni hlas, kde hlasujici = tvurce spotu. Hlas pred vznikem navrhu neplati.
    static func ownerVote(_ s: EditSuggestion, votes: [ReviewVote]) -> ReviewVote? {
        votes.filter { $0.voterID == s.spotOwnerID && !s.spotOwnerID.isEmpty && $0.date >= s.createdAt }
            .max { $0.date < $1.date }
    }

    /// Platne hlasy jezdcu v moderaci: od predani moderaci, ne od navrhovatele ani autora spotu,
    /// jen od overenych LVL 21+ (`allowed`), kazdy jednou (`VoteRule.valid`).
    static func riderVotes(_ s: EditSuggestion, votes: [ReviewVote], allowed: Set<String>) -> [ReviewVote] {
        guard ridersVote else { return [] }
        let others = votes.filter { $0.voterID != s.spotOwnerID }
        return VoteRule.valid(others, submittedAt: handoff(s), authorID: s.authorID, allowed: allowed)
    }

    /// Co se s navrhem stalo.
    /// - Role Moderator ma prednost (rozhodne hned, i behem 7 dni).
    /// - Autor spotu rozhoduje kdykoli, dokud hlasovani jezdcu neskoncilo.
    /// - Po 7 dnech hlasuji jezdci s LVL 21+ podle `VoteRule` (48 h, prevaha, remiza ceka na roli).
    /// - Parameters:
    ///   - decision: zaznam `Moderation` k navrhu (`mod.<navrh>`).
    ///   - votes: vsechny hlasy `editvote` k navrhu (uz rozparsovane, hlasujici = tvurce zaznamu).
    ///   - allowed: jezdci s overenym LVL 21+.
    static func outcome(_ s: EditSuggestion, decision: ModerationDecision?, votes: [ReviewVote],
                        allowed: Set<String>, now: Date = Date()) -> Outcome {
        if let decision {
            if decision.action.clears { return .accepted(by: .moderator) }
            if decision.action == .reject || decision.action.removes { return .rejected(by: .moderator, reason: decision.reason) }
        }
        let start = handoff(s)
        let riders = riderVotes(s, votes: votes, allowed: allowed)
        let result: VoteRule.Result? = ridersVote ? VoteRule.result(riders, submittedAt: start, now: now) : nil
        let ridersEnd = start.addingTimeInterval(VoteRule.window)
        if let owner = ownerVote(s, votes: votes) {
            let ridersFinal: Bool = {
                switch result {
                case .approved, .rejected: true
                default: false
                }
            }()
            if owner.date < ridersEnd || !ridersFinal {
                return owner.choice == .yes ? .accepted(by: .owner) : .rejected(by: .owner, reason: owner.reason)
            }
        }
        guard now >= start else { return .waitingForOwner(until: start) }
        switch result {
        case .approved: return .accepted(by: .riders)
        case .rejected(let reason): return .rejected(by: .riders, reason: reason)
        case .open, .tie, .nobody, nil: return .inModeration(votes: result)
        }
    }

    /// Patri navrh do balicku jezdce s LVL 21+? Je v moderaci, neni jeho ani k jeho spotu a jeste nehlasoval.
    static func needsVote(from voterID: String, suggestion s: EditSuggestion, votes: [ReviewVote], outcome: Outcome) -> Bool {
        guard ridersVote, voterID != s.authorID, voterID != s.spotOwnerID,
              !votes.contains(where: { $0.voterID == voterID && $0.date >= handoff(s) }) else { return false }
        if case .inModeration = outcome { return true }
        return false
    }

    /// Patri navrh na kartu role Moderator? Je v moderaci (role rozhodne a zapise `PublicSpot`), nebo ho
    /// rozhodly hlasy jezdcu a schvaleny je potreba zapsat (tlacitko Zapsat, kdyz ho autorova appka jeste nezapekla).
    static func needsModerator(_ outcome: Outcome) -> Bool {
        switch outcome {
        case .inModeration, .accepted(by: .riders): true
        default: false
        }
    }
}
