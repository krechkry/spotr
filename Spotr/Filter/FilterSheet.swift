import SwiftUI
import SwiftData

/// Cely filtr: vsechny typy spotu v jedne mrizce (s ikonkou a poctem) a odkud spoty jsou.
/// Zadne kategorie: vsechny typy jsou si rovny.
struct FilterSheet: View {
    @Binding var filter: SpotFilter
    /// Vsechny spoty, kvuli poctum u typu a seznamu zdroju.
    let spots: [Spot]
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SpotList.name) private var lists: [SpotList]
    @Query private var entries: [ListEntry]

    private let columns = [GridItem(.adaptive(minimum: 76), spacing: 8)]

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
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(SpotType.allCases) { type in
                            TypeTile(type: type, count: typeCounts[type, default: 0], isOn: filter.types.contains(type)) {
                                filter.toggle(type)
                            }
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
                } header: {
                    Text("Spot types")
                } footer: {
                    Text("Nothing selected = all types. A spot shows up when it has any of the selected types.")
                }

                // Komunita (faze 3): jen moje, nove a Top spoty.
                Section {
                    Toggle(isOn: $filter.onlyMine) {
                        Label("Only mine", systemImage: "person.fill")
                    }
                    Toggle(isOn: $filter.onlyNew) {
                        Label("New", systemImage: "sparkles")
                    }
                    Toggle(isOn: $filter.onlyTop) {
                        Label("Top rated", systemImage: "star.fill")
                    }
                } header: {
                    Text("Community")
                } footer: {
                    Text("Only mine = spots you added (in the app or by import). New = shared with the community in the last 2 weeks. Top = rated 4.5 or more by at least 3 riders.")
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
}

/// Jeden typ v mrizce: ikonka, nazev a pocet. Vybrany ma okraj v barve typu a fajfku.
private struct TypeTile: View {
    let type: SpotType
    let count: Int
    let isOn: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(type.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30 * 84 / 72)
                Text(type.shortName)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("\(count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                isOn ? AnyShapeStyle(type.color.opacity(0.18)) : AnyShapeStyle(Color(uiColor: .tertiarySystemFill)),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isOn ? type.color : .clear, lineWidth: 2.5)
            }
            .overlay(alignment: .topTrailing) {
                if isOn {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17, weight: .bold))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, type.color)
                        .padding(5)
                }
            }
            .opacity(count == 0 && !isOn ? 0.55 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(type.name), \(count)"))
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
