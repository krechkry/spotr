import SwiftUI

/// Kam posunout mapu po otevreni karty spotu (od verze 1.2): pin doprostred volne mapy
/// mezi listou nahore (menu, filtr, souhrn filtru) a kartou dole. Zoom se nemeni, jen posun.
/// Cista logika v bodech obrazovky, at jde otestovat (`MapCenteringTests`).
enum MapCentering {
    /// Hrot pinu je dole, ikonka nad nim. Hrot o tolik pod stred, at je uprostred cela ikonka
    /// (pin 40 x 47 bodu, hrot 42 bodu od horniho okraje).
    static let pinLift: CGFloat = 20
    /// Mene volne mapy nez tolik (karta vytazena nahoru): neposouvat, pin by stejne nebyl videt.
    static let minFreeHeight: CGFloat = 140
    /// Pin uz skoro uprostred: neposouvat (mapa by se jen zachvela).
    static let tolerance: CGFloat = 6

    /// Bod obrazovky, kam patri hrot pinu. `top` = spodni okraj listy nahore, `cardTop` = horni okraj karty,
    /// `width` = sirka mapy. Bez mista na mape `nil`.
    static func target(top: CGFloat, cardTop: CGFloat, width: CGFloat) -> CGPoint? {
        let top = max(0, top)
        guard width > 0, cardTop - top >= minFreeHeight else { return nil }
        return CGPoint(x: width / 2, y: (top + cardTop) / 2 + pinLift)
    }

    /// O kolik posunout stred mapy (v bodech obrazovky), aby se pin z `pin` dostal na `target`.
    /// Skoro na miste `nil`.
    static func shift(pin: CGPoint, target: CGPoint) -> CGVector? {
        let dx = pin.x - target.x, dy = pin.y - target.y
        guard dx.isFinite, dy.isFinite, hypot(dx, dy) > tolerance else { return nil }
        return CGVector(dx: dx, dy: dy)
    }
}

// MARK: Mereni listy a karty

extension View {
    /// Hlasi spodni okraj listy nahore mape (`MapSelection.topBarBottom`), at vi, kde zacina volna mapa.
    func reportsMapTopBar() -> some View {
        background {
            GeometryReader { geometry in
                let bottom = geometry.frame(in: .global).maxY
                Color.clear
                    .onAppear { MapSelection.shared.topBarBottom = bottom }
                    .onChange(of: bottom) { _, value in MapSelection.shared.topBarBottom = value }
            }
        }
    }

    /// Hlasi horni okraj karty spotu mape (`MapSelection.cardTop`), at vi, kde konci volna mapa.
    func reportsCardTop() -> some View {
        background {
            GeometryReader { geometry in
                let top = geometry.frame(in: .global).minY
                Color.clear
                    .onAppear { MapSelection.shared.cardTop = top }
                    .onChange(of: top) { _, value in MapSelection.shared.cardTop = value }
                    .onDisappear { MapSelection.shared.cardTop = nil }
            }
        }
    }
}
