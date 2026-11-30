import SwiftUI

/// Rychly filtr nahore na mape: vsechny typy spotu jako male ikonky v jednom radku, bez posouvani do stran.
/// Tuknuti na ikonku ukaze jen ten typ, dalsi tuknuti pridavaji dalsi typy, opakovane tuknuti typ zase odebere.
struct TypeStrip: View {
    @Binding var filter: SpotFilter

    var body: some View {
        HStack(spacing: 0) {
            ForEach(SpotType.allCases) { type in
                TypeStripIcon(type: type, state: state(of: type)) {
                    withAnimation(.snappy(duration: 0.2)) { filter.toggle(type) }
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.14), radius: 5, y: 2)
        .sensoryFeedback(.selection, trigger: filter.types)
    }

    private func state(of type: SpotType) -> TypeStripIcon.State {
        if filter.types.isEmpty { return .neutral }
        return filter.types.contains(type) ? .on : .off
    }
}

private struct TypeStripIcon: View {
    enum State { case neutral, on, off }

    let type: SpotType
    let state: State
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(type.iconName)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 30, maxHeight: 35)
                .saturation(state == .off ? 0 : 1)
                .opacity(state == .off ? 0.4 : 1)
                .scaleEffect(state == .on ? 1.08 : 1)
                .padding(.bottom, 4)
                .overlay(alignment: .bottom) {
                    // Tecka pod vybranym typem, at je jasne, co je zapnute.
                    Circle()
                        .fill(type.color)
                        .frame(width: 5, height: 5)
                        .opacity(state == .on ? 1 : 0)
                }
                .frame(maxWidth: .infinity, minHeight: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(type.name)
        .accessibilityAddTraits(state == .on ? .isSelected : [])
    }
}

/// Kulate tlacitko s celym filtrem (trychtyr). Kdyz je filtr zapnuty, je modre a ma odznak s poctem voleb.
struct FilterButton: View {
    let filter: SpotFilter
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            FunnelShape()
                .fill(filter.isActive ? Color.white : Color.primary)
                .frame(width: 19, height: 19)
                .frame(width: 44, height: 44)
                .background(
                    filter.isActive ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.regularMaterial),
                    in: Circle()
                )
                .overlay(alignment: .topTrailing) {
                    if filter.activeCount > 0 {
                        Text("\(filter.activeCount)")
                            .font(.caption2.weight(.heavy))
                            .fontDesign(.rounded)
                            .foregroundStyle(Color.white)
                            .frame(minWidth: 18, minHeight: 18)
                            .padding(.horizontal, filter.activeCount > 9 ? 3 : 0)
                            .background(Color.red, in: Capsule())
                            .overlay(Capsule().stroke(.white, lineWidth: 1.5))
                            .offset(x: 5, y: -4)
                    }
                }
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(filter.isActive ? Text("Filter, \(filter.activeCount) on") : Text("Filter"))
    }
}

/// Trychtyr (ikonka filtru): siroky vrsek, uzky kratky krk dole. Kulate rohy jako ostatni ikonky.
struct FunnelShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        let neckHalf = w * 0.12
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX + neckHalf, y: rect.minY + h * 0.5))
        path.addLine(to: CGPoint(x: rect.midX + neckHalf, y: rect.maxY - h * 0.06))
        path.addLine(to: CGPoint(x: rect.midX - neckHalf, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX - neckHalf, y: rect.minY + h * 0.5))
        path.closeSubpath()
        return path.strokedPath(StrokeStyle(lineWidth: w * 0.1, lineJoin: .round)).union(path)
    }
}

/// Pod listou, kdyz je filtr zapnuty: kolik spotu je videt a rychle zruseni.
struct FilterSummary: View {
    let shown: Int
    let total: Int
    var clear: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text("Showing \(shown) of \(total)")
                .monospacedDigit()
            Button("Clear filter", action: clear)
                .fontWeight(.bold)
        }
        .font(.footnote.weight(.semibold))
        .fontDesign(.rounded)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
    }
}
