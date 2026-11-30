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
        case .unknown: String(localized: "Not sure", comment: "Bust level, short")
        case .chill: String(localized: "Chill", comment: "Bust level, short")
        case .sometimes: String(localized: "Sometimes", comment: "Bust level, short")
        case .instant: String(localized: "Instant", comment: "Bust level, short")
        }
    }

    /// Popisek na karte spotu.
    var name: String {
        switch self {
        case .unknown: String(localized: "Unknown")
        case .chill: String(localized: "Chill, no bust", comment: "Bust level")
        case .sometimes: String(localized: "Sometimes get kicked out", comment: "Bust level")
        case .instant: String(localized: "Instant bust", comment: "Bust level")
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
