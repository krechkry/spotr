import Foundation

/// Jmeno barvy pinu z puvodni mapy ("RRGGBB") v jazyce appky, at je v prevodu na typy jasne, o kterou jde.
enum ColorName {
    enum Base {
        case red, orange, brown, yellow, green, turquoise, blue, purple, pink

        var name: String {
            switch self {
            case .red: String(localized: "red", comment: "Pin color")
            case .orange: String(localized: "orange", comment: "Pin color")
            case .brown: String(localized: "brown", comment: "Pin color")
            case .yellow: String(localized: "yellow", comment: "Pin color")
            case .green: String(localized: "green", comment: "Pin color")
            case .turquoise: String(localized: "turquoise", comment: "Pin color")
            case .blue: String(localized: "blue", comment: "Pin color")
            case .purple: String(localized: "purple", comment: "Pin color")
            case .pink: String(localized: "pink", comment: "Pin color")
            }
        }
    }

    static func name(_ hex: String?) -> String {
        guard let hex, hex.count == 6, let v = UInt32(hex, radix: 16) else {
            return String(localized: "no color", comment: "Pin color")
        }
        let r = Double((v >> 16) & 0xFF) / 255, g = Double((v >> 8) & 0xFF) / 255, b = Double(v & 0xFF) / 255
        let maxC = max(r, g, b), minC = min(r, g, b)
        let delta = maxC - minC
        let light = (maxC + minC) / 2
        if delta < 0.12 {
            if light > 0.85 { return String(localized: "white", comment: "Pin color") }
            if light < 0.2 { return String(localized: "black", comment: "Pin color") }
            return String(localized: "gray", comment: "Pin color")
        }
        var hue: Double
        if maxC == r { hue = (g - b) / delta } else if maxC == g { hue = (b - r) / delta + 2 } else { hue = (r - g) / delta + 4 }
        hue *= 60
        if hue < 0 { hue += 360 }
        let dark = light < 0.3
        let base: Base
        switch hue {
        case ..<12, 345...: base = .red
        case ..<40: base = light > 0.6 ? .orange : (dark ? .brown : .orange)
        case ..<68: base = .yellow
        case ..<160: base = .green
        case ..<200: base = .turquoise
        case ..<255: base = .blue
        case ..<290: base = .purple
        default: base = .pink
        }
        guard dark && base != .brown else { return base.name }
        return String(localized: "dark \(base.name)", comment: "Pin color, e.g. dark blue")
    }
}
