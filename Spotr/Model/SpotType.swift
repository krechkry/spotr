import SwiftUI
import UIKit

/// Barevna kategorie spotu. Z dalky na mape je videt jen tahle barva.
/// Barvy odpovidaji `design/generate_icons.py` (CATS).
enum SpotCategory: String, CaseIterable, Identifiable {
    case rail, box, drop, trans, other

    var id: String { rawValue }

    var name: String {
        switch self {
        case .rail: "Rail"
        case .box: "Bedna"
        case .drop: "Schody a gap"
        case .trans: "Transition"
        case .other: "Random jib"
        }
    }

    var uiColor: UIColor {
        switch self {
        case .rail: UIColor(hex: 0xE8413A)
        case .box: UIColor(hex: 0x2F7DE1)
        case .drop: UIColor(hex: 0xF5C518)
        case .trans: UIColor(hex: 0x9B4DDB)
        case .other: UIColor(hex: 0x7D8794)
        }
    }

    var color: Color { Color(uiColor: uiColor) }
}

/// Konkretni typ spotu s vlastni ikonkou. `rawValue` je stejne id jako v `design/icons/*.svg`,
/// ikonka v asset katalogu se jmenuje `pin-<id>`.
enum SpotType: String, CaseIterable, Identifiable, Codable {
    case railFlat = "rail-flat"
    case railDown = "rail-down"
    case boxFlat = "box-flat"
    case boxDown = "box-down"
    case manualPad = "manual-pad"
    case stairs
    case gap
    case quarter
    case bank
    case wallride
    /// Random jib: cokoli divneho na jizdu (socha, kameny, pneumatika). Driv "Ostatni",
    /// id zustava "other", aby ulozene spoty a importy dal fungovaly. Nepoznany typ z importu je taky tady.
    case other

    var id: String { rawValue }

    var name: String {
        switch self {
        case .railFlat: "Rail"
        case .railDown: "Uprail / downrail"
        case .boxFlat: "Bedna"
        case .boxDown: "Upledge / downledge"
        case .manualPad: "Manual pad"
        case .stairs: "Schody"
        case .gap: "Gap"
        case .quarter: "Transition"
        case .bank: "Bank"
        case .wallride: "Wallride"
        case .other: "Random jib"
        }
    }

    /// Kratky nazev pod ikonkou ve vyberu typu (nove pridavany spot).
    var shortName: String {
        switch self {
        case .railDown: "Downrail"
        case .boxDown: "Downledge"
        case .manualPad: "Manual"
        default: name
        }
    }

    var category: SpotCategory {
        switch self {
        case .railFlat, .railDown: .rail
        case .boxFlat, .boxDown, .manualPad: .box
        case .stairs, .gap: .drop
        case .quarter, .bank, .wallride: .trans
        case .other: .other
        }
    }

    /// Odstin barvy kategorie, ve kterem je ikonka.
    var uiColor: UIColor {
        switch self {
        case .railFlat: UIColor(hex: 0xE8413A)
        case .railDown: UIColor(hex: 0xB3261E)
        case .boxFlat: UIColor(hex: 0x2F7DE1)
        case .boxDown: UIColor(hex: 0x1A4FA8)
        case .manualPad: UIColor(hex: 0x5B9DF0)
        case .stairs: UIColor(hex: 0xF5C518)
        case .gap: UIColor(hex: 0xE0A100)
        case .quarter: UIColor(hex: 0x9B4DDB)
        case .bank: UIColor(hex: 0xA562E3)
        case .wallride: UIColor(hex: 0x6E2FB0)
        case .other: UIColor(hex: 0x7D8794)
        }
    }

    var color: Color { Color(uiColor: uiColor) }

    var iconName: String { "pin-\(rawValue)" }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
