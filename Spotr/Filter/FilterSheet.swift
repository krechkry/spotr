import SwiftUI
import SwiftData

/// Cely filtr: hlavni kategorie (Skate/bikeparky, Pumptracky, Street spoty, od 2026-12-05) a pod nimi typy
/// v kompaktnich radcich (dva sloupce, ikonka, nazev a pocet), verejne a soukrome spoty a zdroj.
/// Barevne kategorie z mapy (`SpotCategory`) se tu neukazuji.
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
            ScrollViewReader { proxy in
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

                // Hlavni kategorie (od 2026-12-05): Skate/bikeparky, Pumptracky, Street spoty. Tuk na kategorii
                // vybere nebo zrusi celou skupinu, pod ni jednotlive typy. Skate/bikepark nema podkategorie.
                ForEach(SpotGroup.allCases) { group in
                    Section {
                        GroupRow(group: group, count: groupCount(group), mark: filter.state(of: group)) {
                            filter.toggle(group)
                        }
                        if group.types.count > 1 {
                            LazyVGrid(columns: columns, spacing: 6) {
                                ForEach(group.types) { type in
                                    TypeRow(type: type, count: typeCounts[type, default: 0],
                                            mark: CheckState(isSelected: filter.types.contains(type), noneSelected: filter.types.isEmpty)) {
                                        filter.toggle(type)
                                    }
                                }
                            }
                            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                        }
                    } header: {
                        if group == SpotGroup.allCases.first { Text("Spots") }
                    } footer: {
                        if group == SpotGroup.allCases.last {
                            Text("Grey ticks = everything is shown. Tap a category or a type to show only the ones you pick (blue). A spot shows up when it has any of them.")
                        }
                    }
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
                                    Checkmark(state: CheckState(isSelected: filter.sources.contains(source.key),
                                                                noneSelected: filter.sources.isEmpty))
                                }
                            }
                            .accessibilityValue(CheckState(isSelected: filter.sources.contains(source.key),
                                                           noneSelected: filter.sources.isEmpty).accessibilityValue)
                            .accessibilityAddTraits(filter.sources.contains(source.key) ? .isSelected : [])
                        }
                    } header: {
                        Text("Source")
                            .id("source")
                    } footer: {
                        Text("Grey ticks = all sources are shown. Tap a source to show only the ones you pick (blue).")
                    }
                }
            }
            .listSectionSpacing(.compact)
            #if DEBUG
            // `-filterSource`: filtr rovnou odscrollovany na Zdroj (kvuli screenshotum v simulatoru).
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-filterSource") else { return }
                try? await Task.sleep(for: .milliseconds(600))
                withAnimation { proxy.scrollTo("source", anchor: .top) }
            }
            #endif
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

    /// Kolik spotu je v hlavni kategorii (podle hlavniho nebo dalsiho typu, kazdy spot jednou).
    private func groupCount(_ group: SpotGroup) -> Int {
        spots.filter { $0.allTypes.contains { $0.group == group } }.count
    }

    private var sources: [SpotSource] { SpotSource.all(in: spots) }

    private var publicCount: Int { spots.filter(\.isPublic).count }
}

/// Jeden typ v kompaktnim radku: mala ikonka, kratky nazev, pocet a fajfka. Vybrany ma podklad v barve typu
/// a modrou fajfku, kdyz neni vybrane nic, maji vsechny matnou sedou fajfku (od 2026-12-04).
private struct TypeRow: View {
    let type: SpotType
    let count: Int
    let mark: CheckState
    private var isOn: Bool { mark == .selected }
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
                CheckSymbol(state: mark)
                    .font(.system(size: 17, weight: .semibold))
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
        .accessibilityValue(mark.accessibilityValue)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Hlavni kategorie: vetsi radek s ikonkou, nazvem, poctem a fajfkou (cela vybrana modre, cast pomlckou).
private struct GroupRow: View {
    let group: SpotGroup
    let count: Int
    let mark: CheckState
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(group.iconType.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26 * 84 / 72)
                Text(group.name)
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(Color.primary)
                Spacer()
                Text("\(count)")
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                    .monospacedDigit()
                CheckSymbol(state: mark)
                    .font(.title3)
                    .frame(width: 28)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(group.name), \(count)"))
        .accessibilityValue(mark.accessibilityValue)
        .accessibilityAddTraits(mark == .selected ? .isSelected : [])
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

/// Fajfka u typu a zdroje (od 2026-12-04). Logika filtru zustava: nic vybrane = vsechno videt.
/// Jen vzhled: kdyz neni vybrane nic, jsou zaskrtnute vsechny, ale matne sede. Kdyz neco vybrane je,
/// ma to modrou fajfku a ostatni prazdne kolecko.
enum CheckState: Equatable {
    /// Vybrane jezdcem: modra fajfka.
    case selected
    /// Nic neni vybrane, takze je videt vsechno: matna seda fajfka.
    case allByDefault
    /// Neco jineho je vybrane a tohle ne: prazdne kolecko.
    case off
    /// Hlavni kategorie, ze ktere je vybrana jen cast typu: modra pomlcka (od 2026-12-05).
    case partial

    init(isSelected: Bool, noneSelected: Bool) {
        self = isSelected ? .selected : (noneSelected ? .allByDefault : .off)
    }

    /// Co rekne VoiceOver (vybrane rika samo pres `isSelected`).
    var accessibilityValue: Text {
        switch self {
        case .selected: Text(verbatim: "")
        case .allByDefault: Text("All, nothing selected")
        case .off: Text("Not shown")
        case .partial: Text("Some selected")
        }
    }
}

/// Samotny symbol fajfky podle stavu, velikost a tloustka podle okoli.
private struct CheckSymbol: View {
    let state: CheckState

    var body: some View {
        switch state {
        case .selected:
            Image(systemName: "checkmark.circle.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(Color.white, Color.accentColor)
        case .allByDefault:
            Image(systemName: "checkmark.circle.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(Color.white, Color(uiColor: .systemGray3))
        case .off:
            Image(systemName: "circle")
                .foregroundStyle(Color.secondary.opacity(0.5))
        case .partial:
            Image(systemName: "minus.circle.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(Color.white, Color.accentColor)
        }
    }
}

private struct Checkmark: View {
    let state: CheckState

    init(state: CheckState) { self.state = state }
    init(isOn: Bool) { state = isOn ? .selected : .off }

    var body: some View {
        CheckSymbol(state: state)
            .font(.title3)
            .frame(width: 28)
    }
}
