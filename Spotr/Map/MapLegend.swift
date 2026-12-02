import SwiftUI

/// Legenda barev vlevo dole na mape: nadkategorie pod sebou (rail, bedna, schody a gapy,
/// transition, random jib), pod carou stitky Nove a Top. Tuk ji sbali na sloupec tecek, appka si to pamatuje.
struct MapLegend: View {
    @AppStorage("map.legendOpen") private var isOpen = true

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) { isOpen.toggle() }
        } label: {
            VStack(alignment: .leading, spacing: isOpen ? 5 : 4) {
                ForEach(SpotCategory.allCases) { category in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(category.color)
                            .overlay(Circle().stroke(.white, lineWidth: 1.5))
                            .frame(width: isOpen ? 11 : 9, height: isOpen ? 11 : 9)
                        if isOpen {
                            Text(category.name)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.primary.opacity(0.8))
                                .lineLimit(1)
                                .fixedSize()
                                .transition(.opacity.combined(with: .move(edge: .leading)))
                        }
                    }
                }
                if isOpen {
                    // Stitky zvyraznenych spotu (ikonka i v teckach), stejne obrazky jako na mape.
                    badgeRow(.new, Text("New")).padding(.top, 3)
                    badgeRow(.top, Text("Top"))
                }
            }
            .padding(.horizontal, isOpen ? 9 : 6)
            .padding(.vertical, isOpen ? 8 : 6)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: isOpen ? 12 : 10, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
        }
        .buttonStyle(.plain)
        .fontDesign(.rounded)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Colors on the map"))
        .accessibilityValue((SpotCategory.allCases.map(\.name) + [String(localized: "New"), String(localized: "Top")]).joined(separator: ", "))
        .accessibilityHint(isOpen ? Text("Tap to collapse") : Text("Tap to expand"))
    }

    private func badgeRow(_ badge: PinBadge, _ title: Text) -> some View {
        HStack(spacing: 5) {
            if let image = PinImages.badge(badge) {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: 13, height: 13)
                    .padding(-1)
            }
            title
                .font(.caption2.weight(.bold))
                .foregroundStyle(.primary.opacity(0.8))
                .lineLimit(1)
                .fixedSize()
        }
        .transition(.opacity.combined(with: .move(edge: .leading)))
    }
}
