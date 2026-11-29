import Foundation

/// Ceske jmeno barvy pinu z puvodni mapy ("RRGGBB"), at je v prevodu na typy jasne, o kterou jde.
enum ColorName {
    static func czech(_ hex: String?) -> String {
        guard let hex, hex.count == 6, let v = UInt32(hex, radix: 16) else { return "bez barvy" }
        let r = Double((v >> 16) & 0xFF) / 255, g = Double((v >> 8) & 0xFF) / 255, b = Double(v & 0xFF) / 255
        let maxC = max(r, g, b), minC = min(r, g, b)
        let delta = maxC - minC
        let light = (maxC + minC) / 2
        if delta < 0.12 {
            if light > 0.85 { return "bílá" }
            if light < 0.2 { return "černá" }
            return "šedá"
        }
        var hue: Double
        if maxC == r { hue = (g - b) / delta } else if maxC == g { hue = (b - r) / delta + 2 } else { hue = (r - g) / delta + 4 }
        hue *= 60
        if hue < 0 { hue += 360 }
        let dark = light < 0.3
        let base: String
        switch hue {
        case ..<12, 345...: base = "červená"
        case ..<40: base = light > 0.6 ? "oranžová" : (dark ? "hnědá" : "oranžová")
        case ..<68: base = "žlutá"
        case ..<160: base = "zelená"
        case ..<200: base = "tyrkysová"
        case ..<255: base = "modrá"
        case ..<290: base = "fialová"
        default: base = "růžová"
        }
        return dark && base != "hnědá" ? "tmavě \(base)" : base
    }
}
