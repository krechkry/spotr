import SwiftUI

/// Cely filtr: jednotlive typy po kategoriich, "Jen moje" a odkud spoty jsou.
struct FilterSheet: View {
    @Binding var filter: SpotFilter
    /// Vsechny spoty, kvuli poctum u typu a seznamu zdroju.
    let spots: [Spot]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle(isOn: $filter.onlyMine) {
                        Label("Only mine", systemImage: "person.fill")
                    }
                } footer: {
                    Text("Spots you added yourself, in the app or by import. Hides the sample spots.")
                }

                ForEach(SpotCategory.allCases) { category in
                    Section {
                        ForEach(category.types) { type in
                            TypeRow(type: type, count: typeCounts[type, default: 0], isOn: filter.types.contains(type)) {
                                filter.toggle(type)
                            }
                        }
                    } header: {
                        HStack {
                            Circle().fill(category.color).frame(width: 9, height: 9)
                            Text(category.name)
                            Spacer()
                            if category.types.count > 1 {
                                Button(filter.selection(of: category) == .all ? "Deselect" : "Select all") {
                                    filter.toggle(category)
                                }
                                .font(.footnote.weight(.semibold))
                                .textCase(nil)
                            }
                        }
                    }
                }

                if sources.count > 1 {
                    Section {
                        ForEach(sources) { source in
                            Button {
                                filter.toggleSource(source.key)
                            } label: {
                                HStack {
                                    Text(source.name)
                                        .foregroundStyle(Color.primary)
                                        .lineLimit(2)
                                    Spacer()
                                    Text("\(source.count)")
                                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                                        .monospacedDigit()
                                    Checkmark(isOn: filter.sources.contains(source.key))
                                }
                            }
                        }
                    } header: {
                        Text("Source")
                    } footer: {
                        Text("Nothing selected = all sources.")
                    }
                }
            }
            .navigationTitle("Filter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Clear filter") { filter = SpotFilter() }
                        .disabled(!filter.isActive)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: filter)
    }

    /// Kolik spotu ma dany typ (hlavni nebo dalsi).
    private var typeCounts: [SpotType: Int] {
        var counts: [SpotType: Int] = [:]
        for spot in spots {
            for type in spot.allTypes { counts[type, default: 0] += 1 }
        }
        return counts
    }

    private var sources: [SpotSource] { SpotSource.all(in: spots) }
}

private struct TypeRow: View {
    let type: SpotType
    let count: Int
    let isOn: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(type.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30 * 84 / 72)
                Text(type.name)
                    .foregroundStyle(Color.primary)
                Spacer()
                Text("\(count)")
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                    .monospacedDigit()
                Checkmark(isOn: isOn)
            }
        }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

private struct Checkmark: View {
    let isOn: Bool

    var body: some View {
        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundStyle(isOn ? Color.accentColor : Color.secondary.opacity(0.5))
            .frame(width: 28)
    }
}
