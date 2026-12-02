import SwiftUI

/// Barvy z mapy (typy spotu): rail cervena, bedna modra, schody zluta, transition fialova, random jib zelena.
/// Menu, level a odznaky je pouzivaji, at appka vypada jako jedna vec.
enum SpotrColors {
    static let rail = Color(red: 0.91, green: 0.25, blue: 0.23)
    static let box = Color(red: 0.18, green: 0.49, blue: 0.88)
    static let drop = Color(red: 0.96, green: 0.77, blue: 0.09)
    static let trans = Color(red: 0.61, green: 0.30, blue: 0.86)
    /// Random jib: svetla zelena (od 2026-12-02, driv seda), symbol na ni tmave zeleny `greenGlyph`.
    static let other = Color(red: 0.29, green: 0.87, blue: 0.50)
    /// Tmavy text na zlute (bila je necitelna), jako u ikonek schodu.
    static let darkGlyph = Color(red: 0.16, green: 0.13, blue: 0)
    /// Tmave zeleny symbol na svetle zelene random jibu, jako v jeho ikonce (#0F3D1F).
    static let greenGlyph = Color(red: 0.06, green: 0.24, blue: 0.12)
}
