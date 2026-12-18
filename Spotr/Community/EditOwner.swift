import CoreLocation
import Foundation

// Navrhnout upravu: autor spotu (krok 3 ze 4, od 2026-12-18). Cista logika bez iCloudu a UI (testy `EditOwnerTests`):
// ktere navrhy autorovi nabidnout, ktere schvalila moderace a je potreba je zapsat do jeho spotu (zapeceni),
// co si telefon pamatuje (rozhodnute a zapecene navrhy), upozorneni navrhovateli a radky nahledu `EditReviewView`.
// Stahovani, prijeti a odmitnuti je v `EditSuggestionCenter` (`EditSuggestionSync.swift`).

// MARK: - Co autorovi nabidnout a co zapect

enum EditOwnerRule {
    /// Navrhy, ktere se autorovi nabidnou (karta spotu, upozorneni): otevrene a viditelne (limity proti spamu,
    /// bez zablokovanych jezdcu a vlastnich spotu, `EditItem.visible`), k memu spotu v telefonu (`current`),
    /// v telefonu jeste nerozhodnute a ne zastarale (aspon jedno pole porad plati, `EditApplyRule`).
    static func offered(_ items: [EditItem], blocked: Set<String>, decided: Set<UUID>,
                        current: (UUID) -> EditSnapshot?) -> [EditItem] {
        EditItem.visible(items, blocked: blocked).filter { item in
            guard !decided.contains(item.id), let snapshot = current(item.suggestion.spotID) else { return false }
            return !EditApplyRule.isStale(item.suggestion.changes, current: snapshot)
        }
    }

    /// Navrhy, ktere schvalila moderace (role Moderator, nebo hlasy jezdcu s LVL 21+) a appka autora je jeste
    /// nezapsala do spotu. Od nejstarsiho (dalsi navrh se pouzije na spot uz po predchozim).
    /// Prijate autorem se nezapekaji: zapsal je uz telefon, kde je prijal.
    static func toBake(_ items: [EditItem], baked: Set<UUID>) -> [EditItem] {
        items.filter { item in
            guard !baked.contains(item.id), !item.suggestion.isOwnSpot else { return false }
            return bakedBy(item.outcome) != nil
        }
        .sorted { ($0.suggestion.createdAt, $0.id.uuidString) < ($1.suggestion.createdAt, $1.id.uuidString) }
    }

    /// Kdo navrh schvalil, kdyz ho ma zapect appka autora (nil = nezapekat).
    static func bakedBy(_ outcome: EditDecision.Outcome) -> EditDecider? {
        switch outcome {
        case .accepted(by: .moderator): .moderator
        case .accepted(by: .riders): .riders
        default: nil
        }
    }

    /// Upozorneni navrhovateli: jak dopadl muj navrh. Nil = navrh zmizel (smazany), nebo je porad otevreny.
    static func alert(for result: MyEditResult, date: Date = Date()) -> SpotrAlert? {
        let mine = result.mine
        switch result.outcome {
        case .accepted(let by)?:
            return .editDecided(editID: mine.id, spotID: mine.spotID, title: mine.spotName, accepted: true, byModerators: by != .owner, date: date)
        case .rejected(let by, _)?:
            return .editDecided(editID: mine.id, spotID: mine.spotID, title: mine.spotName, accepted: false, byModerators: by != .owner, date: date)
        default:
            return nil
        }
    }
}

// MARK: - Pamet v telefonu autora

/// Navrhy, ktere autor v tomhle telefonu uz rozhodl (Prijmout / Odmitnout) a ktere appka zapekla.
/// Rozhodnuty se nenabidne znovu, i kdyz hlas jeste neni ve vysledcich dotazu (iCloud ho indexuje se zpozdenim).
/// Zapeceny se nezapece podruhe, i kdyby autor pozdeji vratil starou hodnotu.
struct EditOwnerMemory: Codable, Equatable {
    static let key = "community.editsOwner"
    /// Kolik id si telefon pamatuje (starsi odpadnou, ty uz dotaz stejne vrati rozhodnute).
    static let limit = 500

    private(set) var decided: [UUID] = []
    private(set) var baked: [UUID] = []

    var decidedSet: Set<UUID> { Set(decided) }
    var bakedSet: Set<UUID> { Set(baked) }

    mutating func decide(_ id: UUID) { Self.append(id, to: &decided) }
    mutating func bake(_ id: UUID) { Self.append(id, to: &baked) }

    private static func append(_ id: UUID, to list: inout [UUID]) {
        list.removeAll { $0 == id }
        list.append(id)
        if list.count > limit { list.removeFirst(list.count - limit) }
    }

    static func decode(_ data: Data?) -> EditOwnerMemory {
        guard let data, let memory = try? JSONDecoder().decode(EditOwnerMemory.self, from: data) else { return EditOwnerMemory() }
        return memory
    }

    var encoded: Data? { try? JSONEncoder().encode(self) }
}

// MARK: - Radky nahledu

/// Jeden radek nahledu navrhu: pole, stara a nova hodnota jako text (typ i s ikonkou, poloha jako posun).
struct EditReviewRow: Equatable, Identifiable {
    var field: EditField
    var old: String
    var new: String
    /// Typ spotu (ikonka pinu u stare a nove hodnoty).
    var oldType: SpotType?
    var newType: SpotType?
    /// Poloha: stare a nove misto a posun v metrech.
    var from: EditCoordinate?
    var to: EditCoordinate?
    var meters: Int?
    /// Autor mezitim pole sam zmenil: pri prijeti se preskoci (jeho hodnota vyhrava).
    var isSkipped = false

    var id: EditField { field }
}

enum EditReviewRows {
    /// Radky pro vsechna navrzena pole, v poradi formulare. `current` = dnesni spot (nil = neoznacovat preskocena).
    static func make(_ c: EditChanges, current: EditSnapshot? = nil) -> [EditReviewRow] {
        c.fields.compactMap { field in
            var row = row(field, c)
            if let current, row != nil { row?.isSkipped = !EditApplyRule.isCurrent(field, c, in: current) }
            return row
        }
    }

    private static func row(_ field: EditField, _ c: EditChanges) -> EditReviewRow? {
        switch field {
        case .name:
            guard let ch = c.name else { return nil }
            return EditReviewRow(field: field, old: text(ch.from, empty: String(localized: "No name")), new: text(ch.to, empty: String(localized: "No name")))
        case .type:
            guard let ch = c.type else { return nil }
            let old = SpotType(rawValue: ch.from), new = SpotType(rawValue: ch.to)
            return EditReviewRow(field: field, old: old?.name ?? String(localized: "Unknown"), new: new?.name ?? String(localized: "Unknown"),
                                 oldType: old, newType: new)
        case .extraTypes:
            guard let ch = c.extraTypes else { return nil }
            return EditReviewRow(field: field, old: types(ch.from), new: types(ch.to))
        case .note:
            guard let ch = c.note else { return nil }
            return EditReviewRow(field: field, old: text(ch.from, empty: String(localized: "No description")),
                                 new: text(ch.to, empty: String(localized: "No description")))
        case .bestTimeTags:
            guard let ch = c.bestTimeTags else { return nil }
            var old = tags(ch.from)
            let rest = ch.fromText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !rest.isEmpty { old = ch.from.isEmpty ? rest : old + ", " + rest }
            return EditReviewRow(field: field, old: old.isEmpty ? String(localized: "Unknown") : old,
                                 new: tags(ch.to).isEmpty ? String(localized: "Unknown") : tags(ch.to))
        case .bust:
            guard let ch = c.bust else { return nil }
            return EditReviewRow(field: field, old: (BustLevel(rawValue: ch.from) ?? .unknown).name, new: (BustLevel(rawValue: ch.to) ?? .unknown).name)
        case .parkInfo:
            guard let ch = c.parkInfo else { return nil }
            return EditReviewRow(field: field, old: park(ch.from), new: park(ch.to))
        case .location:
            guard let ch = c.location else { return nil }
            let meters = Int(OnSiteCheck.distance(ch.from.coordinate, ch.to.coordinate).rounded())
            let moved = String(localized: "Moved by \(meters) m")
            return EditReviewRow(field: field, old: "", new: moved, from: ch.from, to: ch.to, meters: meters)
        }
    }

    private static func text(_ value: String, empty: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? empty : trimmed
    }

    private static func types(_ raw: [String]) -> String {
        let names = raw.compactMap(SpotType.init(rawValue:)).map(\.name)
        return names.isEmpty ? String(localized: "None") : names.joined(separator: ", ")
    }

    private static func tags(_ raw: [String]) -> String {
        raw.compactMap(BestTimeTag.init(rawValue:)).map(\.name).joined(separator: ", ")
    }

    /// Udaje o parku jednim radkem: kryty / venku, zdarma / placene, oteviraci doba, web, adresa.
    static func park(_ raw: String) -> String {
        let p = ParkInfo(raw: raw)
        let parts = [p.cover?.name, p.fee?.name, p.hours, p.website, p.address].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? String(localized: "Nothing filled in") : parts.joined(separator: ", ")
    }
}
