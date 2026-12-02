import SwiftUI
import UIKit

/// Barevna skupina typu. Z dalky na mape (tecky, kolac u shluku) je videt jen tahle barva.
/// Je to jen barva: v UI se o kategoriich nemluvi, vsechny typy jsou si rovny (filtr, vyber typu).
/// Barvy odpovidaji `design/generate_icons.py` (CATS).
enum SpotCategory: String, CaseIterable, Identifiable {
    case rail, box, drop, trans, other

    var id: String { rawValue }

    /// Nazev nadkategorie pro legendu barev na mape (`MapLegend`).
    var name: String {
        switch self {
        case .rail: String(localized: "Rail")
        case .box: String(localized: "Ledge")
        case .drop: String(localized: "Stairs & gaps")
        case .trans: String(localized: "Transition")
        case .other: String(localized: "Random jib")
        }
    }

    var uiColor: UIColor {
        switch self {
        case .rail: UIColor(hex: 0xE8413A)
        case .box: UIColor(hex: 0x2F7DE1)
        case .drop: UIColor(hex: 0xF5C518)
        case .trans: UIColor(hex: 0x9B4DDB)
        case .other: UIColor(hex: 0x4ADE80)
        }
    }

    var color: Color { Color(uiColor: uiColor) }

    /// Barva symbolu nebo fajfky na plne barve kategorie: na zlute a svetle zelene tmava, jinak bila.
    var glyphColor: Color {
        switch self {
        case .drop: SpotrColors.darkGlyph
        case .other: SpotrColors.greenGlyph
        default: .white
        }
    }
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
    /// Drop: vysoka hrana, ze ktere se seskakuje dolu (pridany 2026-11-30).
    case drop
    case quarter
    case bank
    case wallride
    /// Zakrivena zed (pridany 2026-11-30).
    case curvedWallride = "curved-wallride"
    /// Random jib: cokoli divneho na jizdu (socha, kameny, pneumatika). Driv "Ostatni",
    /// id zustava "other", aby ulozene spoty a importy dal fungovaly. Nepoznany typ z importu je taky tady.
    case other

    var id: String { rawValue }

    var name: String {
        switch self {
        case .railFlat: String(localized: "Rail")
        case .railDown: String(localized: "Up / down rail")
        case .boxFlat: String(localized: "Ledge")
        case .boxDown: String(localized: "Up / down ledge")
        case .manualPad: String(localized: "Manual pad")
        case .stairs: String(localized: "Stairs")
        case .gap: String(localized: "Gap")
        case .drop: String(localized: "Drop")
        case .quarter: String(localized: "Transition")
        case .bank: String(localized: "Bank")
        case .wallride: String(localized: "Wallride")
        case .curvedWallride: String(localized: "Curved wallride")
        case .other: String(localized: "Random jib")
        }
    }

    /// Kratky nazev pod ikonkou ve vyberu typu (nove pridavany spot).
    var shortName: String {
        switch self {
        case .railDown: String(localized: "Handrail", comment: "Short spot type name under the icon")
        case .boxDown: String(localized: "Hubba", comment: "Short spot type name under the icon")
        case .manualPad: String(localized: "Manual", comment: "Short spot type name under the icon")
        case .curvedWallride: String(localized: "Curved wall", comment: "Short spot type name under the icon")
        default: name
        }
    }

    var category: SpotCategory {
        switch self {
        case .railFlat, .railDown: .rail
        case .boxFlat, .boxDown, .manualPad: .box
        case .stairs, .gap, .drop: .drop
        case .quarter, .bank, .wallride, .curvedWallride: .trans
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
        case .drop: UIColor(hex: 0xFFD84A)
        case .quarter: UIColor(hex: 0x9B4DDB)
        case .bank: UIColor(hex: 0xA562E3)
        case .wallride: UIColor(hex: 0x6E2FB0)
        case .curvedWallride: UIColor(hex: 0xC45BD9)
        case .other: UIColor(hex: 0x4ADE80)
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
