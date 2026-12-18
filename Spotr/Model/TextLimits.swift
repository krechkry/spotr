import Foundation

/// Druh textoveho pole a jeho limit znaku. Jedno misto pro vsechny limity v appce:
/// psani v polich, import z cizich map, zapis do iCloudu a cteni cizich zaznamu z verejne databaze.
enum TextKind: CaseIterable {
    case spotName
    case spotNote
    case nickname
    /// Seznam i crew.
    case listName
    /// Trik u ABD nebo nazev video partu.
    case knowledgeTitle
    case rider
    /// Kdy / rok u ABD a video partu.
    case when
    case videoURL
    /// Cas ve videu (1:23).
    case videoTime
    /// Vlastni text nejlepsi doby.
    case bestTime
    case reportNote
    /// "Proc" u navrhu upravy ciziho spotu (od verze 1.2).
    case editComment
    case placeSearch
    /// Odkaz na mapu v importu (odkazy z Google byvaji dlouhe).
    case importLink
    /// Jmeno importu (zdroj spotu), prejmenovani v Moje importy.
    case importName
    /// Skatepark a pumptrack (od 2026-12-05): oteviraci doba, web a adresa (`ParkInfo`).
    case openingHours
    case website
    case address

    var limit: Int {
        switch self {
        case .spotName: 60
        case .spotNote: 500
        case .nickname: 24
        case .listName: 40
        case .knowledgeTitle: 100
        case .rider: 40
        case .when: 20
        case .videoURL: 300
        case .videoTime: 10
        case .bestTime: 60
        case .reportNote: 300
        case .editComment: 300
        case .placeSearch: 100
        case .importLink: 2000
        case .importName: 100
        case .openingHours: 120
        case .website: 200
        case .address: 120
        }
    }

    /// Popis spotu muze mit radky z importu nebo starsich verzi, nechavaji se.
    /// Vsechno ostatni je na jeden radek.
    var keepsLineBreaks: Bool { self == .spotNote }

    /// Pocitadlo znaku jen u delsich textu, kde se k limitu da dojit psanim.
    var showsCounter: Bool { [.spotNote, .knowledgeTitle, .reportNote, .editComment].contains(self) }
}

/// Vysledek jedne zmeny v poli: upraveny text a jestli clovek zmackl Enter.
struct TextEdit: Equatable {
    var text: String
    /// Enter: novy radek se nevlozil, pole se ma potvrdit (schovat klavesnici).
    var submitted: Bool
}

/// Ciste vypocty k limitum, kvuli testum.
enum TextLimits {
    /// Pocitadlo se ukaze od 80 % limitu.
    static let counterFraction = 0.8

    static func showsCounter(count: Int, kind: TextKind) -> Bool {
        kind.showsCounter && Double(count) >= Double(kind.limit) * counterFraction
    }

    /// Text oriznuty na limit (po celych znacich, emoji se nerozdeli).
    static func clamp(_ text: String, to limit: Int) -> String {
        text.count > limit ? String(text.prefix(limit)) : text
    }

    /// Text na jeden radek: kazdy zlom radku (i s mezerami kolem) je jedna mezera.
    /// Zlom na zacatku nebo na konci zmizi.
    static func singleLine(_ text: String) -> String {
        guard text.contains(where: \.isNewline) else { return text }
        var result = ""
        var pendingSpace = false
        for character in text {
            if character.isNewline {
                while result.last == " " || result.last == "\t" { result.removeLast() }
                pendingSpace = !result.isEmpty
            } else if pendingSpace, character == " " || character == "\t" {
                continue
            } else {
                if pendingSpace { result.append(" ") }
                pendingSpace = false
                result.append(character)
            }
        }
        return result
    }

    /// Text odjinud (import, cizi zaznam z verejne databaze, ulozeni): na jeden radek
    /// (krome popisu spotu) a oriznuty na limit.
    static func clean(_ text: String, _ kind: TextKind) -> String {
        clamp(kind.keepsLineBreaks ? text : singleLine(text), to: kind.limit)
    }

    /// Jedna zmena v poli pri psani nebo vlozeni.
    /// - Enter (jeden novy radek na konci vlozeneho) se nevlozi a vrati `submitted`.
    /// - Vlozeny text s radky je na jeden radek.
    /// - Vlozeny text se orizne, aby se cele pole veslo do limitu. Text, ktery uz v poli byl, zustane.
    static func edit(old: String, new: String, kind: TextKind) -> TextEdit {
        guard new != old else { return TextEdit(text: new, submitted: false) }
        let before = Array(old)
        let after = Array(new)
        // Co zustalo stejne na zacatku a na konci: mezi tim je to, co clovek napsal nebo vlozil.
        var head = 0
        while head < before.count, head < after.count, before[head] == after[head] { head += 1 }
        var tail = 0
        while tail < before.count - head, tail < after.count - head,
              before[before.count - 1 - tail] == after[after.count - 1 - tail] { tail += 1 }
        var inserted = Array(after[head..<(after.count - tail)])
        var submitted = false
        let breaks = inserted.filter(\.isNewline).count
        if breaks == 1, inserted.last?.isNewline == true {
            inserted.removeLast()
            submitted = true
        } else if breaks > 0 {
            inserted = Array(singleLine(String(inserted)))
        }
        let room = kind.limit - head - tail
        if inserted.count > room { inserted = Array(inserted.prefix(max(0, room))) }
        let text = String(after[..<head]) + String(inserted) + String(after[(after.count - tail)...])
        return TextEdit(text: text, submitted: submitted)
    }
}
