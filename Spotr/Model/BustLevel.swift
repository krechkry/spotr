import SwiftUI

/// Jak moc na spotu vyhazuji (security, majitel, policie).
/// Uklada se jako text, prazdny text = nevime.
enum BustLevel: String, CaseIterable, Identifiable {
    case unknown = ""
    case chill
    case sometimes
    case instant

    var id: String { rawValue }

    /// Kratky popisek do prepinace v uprave.
    var shortName: String {
        switch self {
        case .unknown: "Nevím"
        case .chill: "V pohodě"
        case .sometimes: "Občas"
        case .instant: "Hned"
        }
    }

    /// Popisek na karte spotu.
    var name: String {
        switch self {
        case .unknown: "Nevíme"
        case .chill: "V pohodě, nevyhazují"
        case .sometimes: "Občas vyhazují"
        case .instant: "Vyhazují hned"
        }
    }

    var color: Color {
        switch self {
        case .unknown: Color(uiColor: .systemGray)
        case .chill: Color(uiColor: UIColor(hex: 0x2EA44F))
        case .sometimes: Color(uiColor: UIColor(hex: 0xE08A00))
        case .instant: Color(uiColor: UIColor(hex: 0xE8413A))
        }
    }
}
