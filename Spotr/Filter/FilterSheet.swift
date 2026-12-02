import SwiftUI
import SwiftData

/// Cely filtr: typy spotu v kompaktnich radcich (dva sloupce, ikonka, nazev a pocet), verejne
/// a soukrome spoty a zdroj.
/// Zadne kategorie: vsechny typy jsou si rovny.
struct FilterSheet: View {
    @Binding var filter: SpotFilter
    /// Vsechny spoty, kvuli poctum u typu a seznamu zdroju.
    let spots: [Spot]
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SpotList.name) private var lists: [SpotList]
    @Query private var entries: [ListEntry]

    private let columns = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]

    var body: some View {
        NavigationStack {
            List {
                if !lists.isEmpty {
                    Section {
                        ForEach(lists) { list in
                            Button {
                                filter.listID = filter.listID == list.id ? nil : list.id
                            } label: {
                                HStack {
                                    ListIcon(list: list)
                                    Text(list.name)
                                        .foregroundStyle(Color.primary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text("\(ListActions.spotIDs(in: list, spots: spots, entries: entries).count)")
                                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                                        .monospacedDigit()
                                    Checkmark(isOn: filter.listID == list.id)
                                }
                            }
                        }
                    } header: {
                        Text("List")
                    } footer: {
                        Text("Nothing selected = all spots.")
                    }
                }

                Section {
                    LazyVGrid(columns: columns, spacing: 6) {
                        ForEach(SpotType.allCases) { type in
                            TypeRow(type: type, count: typeCounts[type, default: 0], isOn: filter.types.contains(type)) {
                                filter.toggle(type)
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                } header: {
                    Text("Spot types")
                } footer: {
                    Text("Nothing selected = all types. A spot shows up when it has any of the selected types.")
                }

                // Komunita: verejne a soukrome spoty (od 2026-12-02). Posledni zapnutou volbu vypnout nejde.
                Section {
                    VisibilityRow(title: "Public", systemImage: "globe.europe.africa.fill",
                                  count: publicCount, isOn: filter.showPublic, isLocked: filter.showPublic && !filter.showPrivate) {
                        filter.togglePublic()
                    }
                    VisibilityRow(title: "Private", systemImage: "lock.fill",
                                  count: spots.count - publicCount, isOn: filter.showPrivate, isLocked: filter.showPrivate && !filter.showPublic) {
                        filter.togglePrivate()
                    }
                } header: {
                    Text("Community")
                } footer: {
                    Text("Public = spots shared with the community, yours and other riders'. Private = your spots that are not shared.")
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
        .fontDesign(.rounded)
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

    private var publicCount: Int { spots.filter(\.isPublic).count }
}

/// Jeden typ v kompaktnim radku: mala ikonka, kratky nazev, pocet a fajfka. Vybrany ma podklad v barve typu.
private struct TypeRow: View {
    let type: SpotType
    let count: Int
    let isOn: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(type.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20 * 84 / 72)
                Text(type.shortName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 2)
                Text("\(count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                    .monospacedDigit()
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17, weight: .semibold))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(isOn ? type.category.glyphColor : Color.secondary.opacity(0.5), isOn ? type.color : Color.clear)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                isOn ? AnyShapeStyle(type.color.opacity(0.18)) : AnyShapeStyle(Color(uiColor: .tertiarySystemFill)),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isOn ? type.color : .clear, lineWidth: 1.5)
            }
            .opacity(count == 0 && !isOn ? 0.55 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(type.name), \(count)"))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Zaskrtavaci radek Verejne / Soukrome. Zamceny (posledni zapnuty) jde videt, ale vypnout nejde.
private struct VisibilityRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let count: Int
    let isOn: Bool
    let isLocked: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: systemImage)
                    .foregroundStyle(Color.primary)
                Spacer()
                Text("\(count)")
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                    .monospacedDigit()
                Checkmark(isOn: isOn)
                    .opacity(isLocked ? 0.45 : 1)
            }
        }
        .disabled(isLocked)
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
