import SwiftUI

/// Lista filtru nahore na mape: tlacitko s celym filtrem, "Jen moje" a barevne kategorie.
/// Tuknuti na kategorii ukaze jen ji, dalsi tuknuti pridavaji dalsi kategorie.
struct FilterBar: View {
    @Binding var filter: SpotFilter
    var openSheet: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button(action: openSheet) {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "line.3.horizontal.decrease")
                            .font(.system(size: 16, weight: .bold))
                            .frame(width: 40, height: 36)
                            .foregroundStyle(filter.isActive ? Color.white : Color.primary)
                            .background(
                                filter.isActive ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.regularMaterial),
                                in: Capsule()
                            )
                        if filter.activeCount > 0 {
                            Text("\(filter.activeCount)")
                                .font(.caption2.weight(.heavy))
                                .fontDesign(.rounded)
                                .foregroundStyle(Color.accentColor)
                                .frame(minWidth: 17, minHeight: 17)
                                .background(.white, in: Circle())
                                .offset(x: 4, y: -4)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(filter.isActive ? Text("Filter, \(filter.activeCount) on") : Text("Filter"))

                Chip(title: "Only mine", systemImage: "person.fill", isOn: filter.onlyMine, tint: .accentColor) {
                    filter.onlyMine.toggle()
                }

                ForEach(SpotCategory.allCases) { category in
                    CategoryChip(category: category, selection: filter.selection(of: category)) {
                        withAnimation(.snappy(duration: 0.2)) { filter.toggle(category) }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
        }
        .shadow(color: .black.opacity(0.14), radius: 5, y: 2)
        .sensoryFeedback(.selection, trigger: filter)
    }
}

/// Cip kategorie: barevna tecka a jmeno. Vybrana = plna barva, castecne vybrana = barevny okraj.
private struct CategoryChip: View {
    let category: SpotCategory
    let selection: SpotFilter.Selection
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(selection == .all ? Color.white : category.color)
                    .frame(width: 10, height: 10)
                Text(category.name)
            }
            .font(.subheadline.weight(.semibold))
            .fontDesign(.rounded)
            .foregroundStyle(selection == .all ? labelOnColor : Color.primary)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(background, in: Capsule())
            .overlay {
                if selection == .some {
                    Capsule().strokeBorder(category.color, lineWidth: 2.5)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(category.name)
        .accessibilityAddTraits(selection == .none ? [] : .isSelected)
    }

    private var background: AnyShapeStyle {
        selection == .all ? AnyShapeStyle(category.color) : AnyShapeStyle(.regularMaterial)
    }

    /// Na zlute je bily text necitelny.
    private var labelOnColor: Color {
        category == .drop ? Color(uiColor: UIColor(hex: 0x2A2100)) : .white
    }
}

/// Obycejny prepinaci cip (Jen moje).
private struct Chip: View {
    let title: LocalizedStringKey
    let systemImage: String
    let isOn: Bool
    let tint: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .labelStyle(.titleAndIcon)
                .font(.subheadline.weight(.semibold))
                .fontDesign(.rounded)
                .foregroundStyle(isOn ? Color.white : Color.primary)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(isOn ? AnyShapeStyle(tint) : AnyShapeStyle(.regularMaterial), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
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
