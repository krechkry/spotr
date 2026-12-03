import SwiftUI
import SwiftData

/// Moje importy (burger menu, od 2026-12-02): vsechny importovane mapy a soubory s poctem spotu.
/// Tuk na import otevre jeho stranku s hromadnymi akcemi, tah doleva rovnou smaze.
struct ImportsView: View {
    /// Filtr mapy, kvuli Schovat z mapy.
    @Binding var filter: SpotFilter

    @Environment(\.modelContext) private var context
    @Query private var spots: [Spot]
    @State private var deleting: ImportSummary?
    @State private var result: String?

    var body: some View {
        List {
            if imports.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No imports yet")
                            .font(.headline)
                        Text("Spots you bring in from Google My Maps, KML, GPX or other files show up here, one row per map.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
            } else {
                Section {
                    ForEach(imports) { item in
                        NavigationLink(value: MenuPage.importSource(item.name)) {
                            ImportRow(item: item, isHidden: filter.isSourceHidden(item.name))
                        }
                        .swipeActions {
                            Button {
                                deleting = item
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(.red)
                        }
                    }
                } footer: {
                    Text("Tap an import to rename it, add it to a list, hide it from the map or delete its spots.")
                }
            }
        }
        .navigationTitle("My imports")
        .navigationBarTitleDisplayMode(.inline)
        .importDeleteDialog(item: $deleting, filter: $filter, result: $result)
        .alert(result ?? "", isPresented: Binding(get: { result != nil }, set: { if !$0 { result = nil } })) {
            Button("OK") { result = nil }
        }
    }

    private var imports: [ImportSummary] { ImportLibrary.summaries(of: spots) }
}

/// Jeden radek importu: ikonka, jmeno, pocet spotu a datum.
private struct ImportRow: View {
    let item: ImportSummary
    let isHidden: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: isHidden ? "eye.slash.fill" : "square.and.arrow.down.on.square.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(isHidden ? Color.gray : SpotrColors.box, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .foregroundStyle(Color.primary)
                    .lineLimit(2)
                Text(ImportsText.details(item, isHidden: isHidden))
                    .font(.footnote)
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                    .lineLimit(1)
            }
        }
    }
}

/// Jeden import: prejmenovat, do seznamu, schovat z mapy, smazat.
struct ImportDetailView: View {
    let name: String
    @Binding var filter: SpotFilter

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var spots: [Spot]
    @Query private var entries: [ListEntry]
    @State private var isRenaming = false
    @State private var newName = ""
    @State private var isChoosingList = false
    @State private var deleting: ImportSummary?
    @State private var result: String?
    /// Jmeno po prejmenovani (stranka pak ukazuje nove jmeno).
    @State private var currentName: String?
    /// Parovani s fotkami z galerie (od 2026-12-03).
    @State private var isPairing = false

    var body: some View {
        let importName = currentName ?? name
        let importSpots = ImportLibrary.spots(of: importName, in: spots)
        let summary = ImportLibrary.summaries(of: importSpots).first
        let isHidden = filter.isSourceHidden(importName)
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(importName)
                        .font(.title3.weight(.bold))
                    if let summary {
                        Text(ImportsText.details(summary, isHidden: isHidden))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if let link = importSpots.lazy.map(\.importSourceURL).first(where: { !$0.isEmpty }) {
                        Text(link)
                            .font(.footnote)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                Button {
                    newName = importName
                    isRenaming = true
                } label: {
                    Label("Rename", systemImage: "pencil")
                }
                Button {
                    isChoosingList = true
                } label: {
                    Label("Add all to a list", systemImage: "bookmark")
                }
                .disabled(importSpots.isEmpty)
                Button {
                    toggleHidden(importName)
                } label: {
                    Label(isHidden ? "Show on the map" : "Hide from the map", systemImage: isHidden ? "eye" : "eye.slash")
                }
                .disabled(!isHidden && allSourceKeys.count < 2)
            } footer: {
                Text("Hide from the map only changes the filter (Filter > Source). The spots stay in the app.")
            }

            Section {
                Button {
                    isPairing = true
                } label: {
                    Label("Pair with photos from the gallery", systemImage: "photo.on.rectangle.angled")
                }
                .disabled(withoutPhoto(importSpots).isEmpty)
            } footer: {
                let missing = withoutPhoto(importSpots).count
                Text(missing == 0
                     ? Loc.string("Every spot of this import has your own photo.")
                     : Loc.string("Finds photos you took near the spots without your own photo (\(missing)). You pick which ones to add."))
            }

            Section {
                Button(role: .destructive) {
                    deleting = summary
                } label: {
                    Label("Delete spots of this import", systemImage: "trash")
                        .foregroundStyle(.red)
                }
                .disabled(importSpots.isEmpty)
            } footer: {
                if keptCount(importSpots) > 0 {
                    Text("Spots shared publicly, in a crew or in a list stay: \(keptCount(importSpots)). You can delete them one by one on the spot card.")
                }
            }
        }
        .navigationTitle("Import details")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Rename the import", isPresented: $isRenaming) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Save") { rename(from: importName) }
        } message: {
            Text("All its spots get the new name as their source.")
        }
        .sheet(isPresented: $isChoosingList) {
            NavigationStack {
                ListChooser(picksSpotsAfter: false) { list in
                    let added = ListActions.add(importSpots, to: list, myID: CloudSync.shared.myID, in: context)
                    isChoosingList = false
                    result = ListActions.message(added, listName: list.name)
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { isChoosingList = false }
                    }
                }
            }
            .fontDesign(.rounded)
        }
        .importDeleteDialog(item: $deleting, filter: $filter, result: $result)
        .sheet(isPresented: $isPairing) {
            NavigationStack {
                GalleryPairView(spots: withoutPhoto(ImportLibrary.spots(of: currentName ?? name, in: spots)), afterImport: false) {
                    isPairing = false
                }
            }
            .fontDesign(.rounded)
        }
        #if DEBUG
        // `-pairPhotos`: rovnou okno parovani s fotkami z galerie (s `-pairStart` i Sparovat, `-pairNoVision` bez Vision).
        .task {
            if ProcessInfo.processInfo.arguments.contains("-pairPhotos") {
                try? await Task.sleep(for: .milliseconds(700))
                isPairing = true
            }
        }
        // `-importDelete`: rovnou potvrzeni smazani, `-importDeleteYes`: rovnou smazat (zkouseni v simulatoru).
        .task {
            let args = ProcessInfo.processInfo.arguments
            try? await Task.sleep(for: .milliseconds(800))
            if args.contains("-importDeleteYes") {
                let done = ImportActions.delete(name, in: context)
                if done.kept == 0 { filter.forgetSource(name) }
                result = ImportActions.message(done)
            } else if args.contains("-importDelete") {
                deleting = ImportLibrary.summaries(of: ImportLibrary.spots(of: name, in: spots)).first
            }
        }
        #endif
        .alert(result ?? "", isPresented: Binding(get: { result != nil }, set: { if !$0 { result = nil } })) {
            Button("OK") {
                result = nil
                // Vsechny spoty importu jsou pryc: zpet na seznam importu.
                if ImportLibrary.spots(of: currentName ?? name, in: spots).isEmpty { dismiss() }
            }
        }
    }

    private var allSourceKeys: [String] { SpotSource.all(in: spots).map(\.key) }

    /// Spoty importu bez vlastni fotky (k parovani s galerii).
    private func withoutPhoto(_ importSpots: [Spot]) -> [Spot] {
        importSpots.filter { GalleryPairing.needsPhoto(isCommunity: $0.isCommunity, isSample: $0.isSample, hasOwnPhoto: $0.hasOwnPhoto) }
    }

    private func keptCount(_ importSpots: [Spot]) -> Int {
        let listed = Set(entries.map(\.spotID))
        return ImportLibrary.deletionPlan(importSpots, listedIDs: listed).keep.count
    }

    private func toggleHidden(_ key: String) {
        if filter.isSourceHidden(key) {
            filter.showSource(key, allKeys: allSourceKeys)
        } else {
            filter.hideSource(key, allKeys: allSourceKeys)
        }
    }

    private func rename(from old: String) {
        let new = ImportLibrary.cleanName(newName)
        guard !new.isEmpty, new != old else { return }
        ImportActions.rename(old, to: new, in: context)
        filter.renameSource(old, to: new)
        currentName = new
    }
}

/// Akce nad celym importem, ktere sahaji do databaze.
@MainActor
enum ImportActions {
    struct DeleteResult: Equatable {
        var deleted = 0
        var kept = 0
    }

    /// Smaze spoty importu i s fotkami v telefonu. Zverejnene, v crew a v seznamech necha
    /// (`ImportLibrary.keepReason`). Smazani se propise do iCloudu pri ulozeni, stejne jako
    /// smazani jednoho spotu.
    static func delete(_ name: String, in context: ModelContext) -> DeleteResult {
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        let listed = Set(((try? context.fetch(FetchDescriptor<ListEntry>())) ?? []).map(\.spotID))
        let plan = ImportLibrary.deletionPlan(ImportLibrary.spots(of: name, in: all), listedIDs: listed)
        for spot in plan.delete {
            PhotoStore.delete(spot.photoIDs)
            ListActions.cleanUp(afterDeleting: spot.id, in: context)
            context.delete(spot)
        }
        try? context.save()
        return DeleteResult(deleted: plan.delete.count, kept: plan.keep.count)
    }

    /// Prejmenuje import: nove jmeno zdroje u vsech jeho spotu.
    static func rename(_ old: String, to new: String, in context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        for spot in ImportLibrary.spots(of: old, in: all) { spot.importSource = new }
        try? context.save()
    }

    /// Hlaska po smazani, treba "Smazano 25 spotu, 3 zustaly".
    static func message(_ result: DeleteResult) -> String {
        var text = Loc.string("Deleted: \(CountText.spots(result.deleted))")
        if result.kept > 0 {
            text += ". " + Loc.string("Kept (shared, in a crew or in a list): \(result.kept)")
        }
        return text
    }
}

/// Texty importu.
enum ImportsText {
    /// "25 spotu · 2. 12. 2026" (a "schovane z mapy").
    static func details(_ item: ImportSummary, isHidden: Bool) -> String {
        var parts = [CountText.spots(item.count)]
        if let date = item.importedAt {
            parts.append(date.formatted(date: .abbreviated, time: .omitted))
        }
        if isHidden { parts.append(String(localized: "hidden from the map")) }
        return parts.joined(separator: " · ")
    }
}

private extension View {
    /// Potvrzeni smazani spotu importu (s poctem a ze to nejde vratit).
    func importDeleteDialog(item: Binding<ImportSummary?>, filter: Binding<SpotFilter>, result: Binding<String?>) -> some View {
        modifier(ImportDeleteDialog(item: item, filter: filter, result: result))
    }
}

private struct ImportDeleteDialog: ViewModifier {
    @Binding var item: ImportSummary?
    @Binding var filter: SpotFilter
    @Binding var result: String?

    @Environment(\.modelContext) private var context
    @Query private var spots: [Spot]
    @Query private var entries: [ListEntry]

    func body(content: Content) -> some View {
        content
            .confirmationDialog(title, isPresented: Binding(get: { item != nil }, set: { if !$0 { item = nil } }), titleVisibility: .visible) {
                if let item, plan(item).delete.count > 0 {
                    Button(Loc.string("Delete \(CountText.spots(plan(item).delete.count))"), role: .destructive) {
                        let done = ImportActions.delete(item.name, in: context)
                        if done.kept == 0 { filter.forgetSource(item.name) }
                        self.item = nil
                        result = ImportActions.message(done)
                    }
                }
                Button("Cancel", role: .cancel) { item = nil }
            } message: {
                Text(message)
            }
    }

    private func plan(_ item: ImportSummary) -> (delete: [Spot], keep: [Spot]) {
        ImportLibrary.deletionPlan(ImportLibrary.spots(of: item.name, in: spots), listedIDs: Set(entries.map(\.spotID)))
    }

    private var title: String {
        guard let item else { return "" }
        return String(localized: "Delete the spots of \(item.name)?")
    }

    private var message: String {
        guard let item else { return "" }
        let plan = plan(item)
        var text = String(localized: "This can't be undone. The spots and their photos disappear from this iPhone and from your iCloud.")
        if !plan.keep.isEmpty {
            text += "\n\n" + Loc.string("Spots shared publicly, in a crew or in a list stay: \(plan.keep.count).")
        }
        if plan.delete.isEmpty {
            text = Loc.string("Nothing to delete: every spot of this import is shared publicly, in a crew or in a list.")
        }
        return text
    }
}

#if DEBUG
/// Jen pro zkouseni v simulatoru (`-demoImports`): dva vymyslene importy, jeden spot zverejneny
/// a jeden v seznamu (pri smazani importu zustanou).
@MainActor
enum ImportDemo {
    static func make(in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        guard !existing.contains(where: { $0.importSource == "Google My Maps: Street test" }) else { return }
        let day: TimeInterval = 86_400
        func add(_ name: String, _ type: SpotType, _ lat: Double, _ lon: Double, source: String, age: Double) -> Spot {
            let spot = Spot(name: name, type: type, latitude: lat, longitude: lon)
            spot.importSource = source
            spot.importSourceURL = source.hasPrefix("Google") ? "https://www.google.com/maps/d/viewer?mid=demo" : source
            spot.importedAt = Date().addingTimeInterval(-age * day)
            context.insert(spot)
            return spot
        }
        let street = "Google My Maps: Street test"
        let a = add("Test rail 1", .railFlat, 50.087, 14.421, source: street, age: 2)
        _ = add("Test ledge", .boxFlat, 50.081, 14.428, source: street, age: 2)
        _ = add("Test stairs", .stairs, 50.079, 14.437, source: street, age: 2)
        _ = add("Test bank", .bank, 50.092, 14.447, source: street, age: 2)
        let b = add("Test gap", .gap, 50.075, 14.409, source: street, age: 2)
        b.publishedAt = Date()
        let file = "demo-spots.gpx"
        _ = add("GPX handrail", .railDown, 49.195, 16.606, source: file, age: 30)
        _ = add("GPX wallride", .wallride, 49.199, 16.611, source: file, age: 30)
        _ = add("GPX manual pad", .manualPad, 49.191, 16.601, source: file, age: 30)
        let list = ListActions.create(name: "Demo trip", in: context)
        context.insert(ListEntry(listID: list.id, spotID: a.id))
        try? context.save()
    }
}
#endif
