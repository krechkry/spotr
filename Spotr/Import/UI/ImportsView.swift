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
                    Text("Tap an import to rename it, add it to a list, hide it from the map or delete it.")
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

    private var imports: [ImportSummary] { ImportLibrary.summaries(of: spots, myID: CloudSync.shared.myID) }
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
    /// Zverejnit hotove spoty importu (od 2026-12-06).
    @State private var publishOffer: ImportPublishOffer?

    var body: some View {
        let importName = currentName ?? name
        let importSpots = ImportLibrary.spots(of: importName, in: spots, myID: myID)
        let summary = ImportLibrary.summaries(of: importSpots, myID: myID).first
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

            // Zverejnit hotove spoty importu (od 2026-12-06), kdykoli rucne.
            let ready = Community.shared.readyImportSpots(importSpots)
            Section {
                Button {
                    publishOffer = ImportPublishOffer(spotIDs: ready.map(\.id), kind: .manual)
                } label: {
                    Label(ready.isEmpty ? String(localized: "Share with the community")
                                        : Loc.string("Share \(CountText.readySpots(ready.count)) with the community"),
                          systemImage: "globe.europe.africa.fill")
                }
                .disabled(ready.isEmpty || !Community.shared.canPublish)
            } footer: {
                if !Community.shared.canPublish {
                    Text("Sign in to iCloud to share spots with the community.")
                } else if ready.isEmpty {
                    Text("No ready spots to share. A spot needs a photo, a name and a type. Spots in a crew stay in the crew.")
                } else {
                    Text("Spots with a photo, a name and a type that aren't public yet. Drafts stay only for you.")
                }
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
                    Label("Delete this import", systemImage: "trash")
                        .foregroundStyle(.red)
                }
                .disabled(importSpots.isEmpty)
            } footer: {
                Text(ImportsText.deleteFooter(plan(importSpots)))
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
        .importPublishPrompt($publishOffer)
        .sheet(isPresented: $isPairing) {
            NavigationStack {
                GalleryPairView(spots: withoutPhoto(ImportLibrary.spots(of: currentName ?? name, in: spots, myID: myID)), afterImport: false) {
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
                filter.forgetSource(name)
                result = ImportActions.message(done)
            } else if args.contains("-importDelete") {
                deleting = ImportLibrary.summaries(of: ImportLibrary.spots(of: name, in: spots, myID: myID), myID: myID).first
            }
        }
        #endif
        .alert(result ?? "", isPresented: Binding(get: { result != nil }, set: { if !$0 { result = nil } })) {
            Button("OK") {
                result = nil
                // Vsechny spoty importu jsou pryc: zpet na seznam importu.
                if ImportLibrary.spots(of: currentName ?? name, in: spots, myID: myID).isEmpty { dismiss() }
            }
        }
    }

    private var allSourceKeys: [String] { SpotSource.all(in: spots).map(\.key) }

    private var myID: String { CloudSync.shared.myID }

    /// Spoty importu bez vlastni fotky (k parovani s galerii).
    private func withoutPhoto(_ importSpots: [Spot]) -> [Spot] {
        importSpots.filter { GalleryPairing.needsPhoto(isCommunity: $0.isCommunity, isSample: $0.isSample, hasOwnPhoto: $0.hasOwnPhoto) }
    }

    private func plan(_ importSpots: [Spot]) -> ImportDeletionPlan {
        ImportLibrary.deletionPlan(importSpots, listedIDs: Set(entries.map(\.spotID)))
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
        ImportPublishMemory.rename(old, to: new)
        filter.renameSource(old, to: new)
        currentName = new
    }
}

/// Akce nad celym importem, ktere sahaji do databaze.
@MainActor
enum ImportActions {
    struct DeleteResult: Equatable {
        var deleted = 0
        /// Zverejnene spoty, ktere zustaly (uz bez importu).
        var kept = 0
    }

    /// Smaze import uplne, aby sel kdykoli nahrat znovu nacisto (pravidlo od 2026-12-03):
    /// - spoty, ktere nejsou zverejnene, se smazou i s fotkami, vyradi se ze seznamu a z crew
    ///   (u crew zmizi i ostatnim). Seznamy, ve kterych byly jen tyhle spoty, se smazou taky
    ///   (crew seznamy ne, ty patri cele crew).
    /// - zverejnene spoty zustanou, ale ztrati prislusnost k importu (zdroj, odkaz a datum).
    /// Smazani i zmeny se propisou do iCloudu pri ulozeni (`CloudSync.scan`), stejne jako smazani
    /// jednoho spotu na karte.
    static func delete(_ name: String, in context: ModelContext) -> DeleteResult {
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        let entries = (try? context.fetch(FetchDescriptor<ListEntry>())) ?? []
        let plan = ImportLibrary.deletionPlan(ImportLibrary.spots(of: name, in: all, myID: CloudSync.shared.myID),
                                              listedIDs: Set(entries.map(\.spotID)))
        let deleting = Set(plan.delete.map(\.id))
        let emptied = ImportLibrary.emptiedLists(entries: entries.map { ($0.listID, $0.spotID) }, deleting: deleting)
        for spot in plan.delete {
            PhotoStore.delete(spot.photoIDs)
            ListActions.cleanUp(afterDeleting: spot.id, in: context)
            context.delete(spot)
        }
        for spot in plan.detach {
            spot.importSource = ""
            spot.importSourceURL = ""
            spot.importedAt = nil
        }
        if !emptied.isEmpty {
            for list in (try? context.fetch(FetchDescriptor<SpotList>())) ?? [] where emptied.contains(list.id) && !list.isCrew {
                context.delete(list)
            }
        }
        try? context.save()
        return DeleteResult(deleted: plan.delete.count, kept: plan.detach.count)
    }

    /// Prejmenuje import: nove jmeno zdroje u vsech jeho spotu.
    static func rename(_ old: String, to new: String, in context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        for spot in ImportLibrary.spots(of: old, in: all, myID: CloudSync.shared.myID) { spot.importSource = new }
        try? context.save()
    }

    /// Hlaska po smazani, treba "Import je smazany. Smazano: 25 spotu. Zverejnene zustaly na mape: 3".
    static func message(_ result: DeleteResult) -> String {
        var text = String(localized: "The import is deleted.")
        if result.deleted > 0 {
            text += " " + Loc.string("Deleted: \(CountText.spots(result.deleted))") + "."
        }
        if result.kept > 0 {
            text += " " + Loc.string("Shared publicly, still on the map: \(result.kept)")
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

    /// Napoveda pod Smazat import: co se smaze a co zustane.
    static func deleteFooter(_ plan: ImportDeletionPlan) -> String {
        var lines = [String(localized: "Deletes the spots and their photos from this iPhone, your iCloud, your lists and crews, so you can import the map again from scratch.")]
        if plan.inCrew > 0 {
            lines.append(Loc.string("Spots in a crew disappear for the other members too: \(plan.inCrew)."))
        }
        if !plan.detach.isEmpty {
            lines.append(Loc.string("Spots shared publicly stay on the map, just without this import: \(plan.detach.count)."))
        }
        return lines.joined(separator: " ")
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
                if let item {
                    let count = plan(item).delete.count
                    Button(count > 0 ? Loc.string("Delete \(CountText.spots(count))") : String(localized: "Remove the import"), role: .destructive) {
                        let done = ImportActions.delete(item.name, in: context)
                        filter.forgetSource(item.name)
                        self.item = nil
                        result = ImportActions.message(done)
                    }
                }
                Button("Cancel", role: .cancel) { item = nil }
            } message: {
                Text(message)
            }
    }

    private func plan(_ item: ImportSummary) -> ImportDeletionPlan {
        ImportLibrary.deletionPlan(ImportLibrary.spots(of: item.name, in: spots, myID: CloudSync.shared.myID), listedIDs: Set(entries.map(\.spotID)))
    }

    private var title: String {
        guard let item else { return "" }
        return String(localized: "Delete the import \(item.name)?")
    }

    private var message: String {
        guard let item else { return "" }
        let plan = plan(item)
        if plan.delete.isEmpty {
            return Loc.string("Every spot of this import is shared publicly. They stay on the map, only the import disappears.")
        }
        var text = String(localized: "This can't be undone. The spots and their photos disappear from this iPhone, your iCloud and your lists.")
        if plan.inCrew > 0 {
            text += "\n\n" + Loc.string("\(CountText.spots(plan.inCrew)) in a crew disappear for the other crew members too.")
        }
        if !plan.detach.isEmpty {
            text += "\n\n" + Loc.string("Spots shared publicly stay on the map, just without this import: \(plan.detach.count).")
        }
        return text
    }
}

#if DEBUG
/// Jen pro zkouseni v simulatoru (`-demoImports`): dva vymyslene importy, jeden spot zverejneny
/// (pri smazani importu zustane, jen bez importu), jeden v seznamu (smaze se a vyradi ze seznamu)
/// a s `-demoLists` jeden v crew.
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
        // Fotka jako z importovane mapy: s ni je spot hotovy (nabidka Zverejnit N hotovych spotu).
        func photo(_ color: UIColor) -> [String] {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 800, height: 600)).image { ctx in
                color.setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: 800, height: 600))
                UIColor.darkGray.setFill()
                ctx.fill(CGRect(x: 100, y: 380, width: 600, height: 40))
            }
            return image.jpegData(compressionQuality: 0.8).flatMap { PhotoStore.save(imageData: $0, imported: true) }.map { [$0] } ?? []
        }
        let street = "Google My Maps: Street test"
        let a = add("Test rail 1", .railFlat, 50.087, 14.421, source: street, age: 2)
        a.photoIDs = photo(.systemTeal)
        let ledge = add("Test ledge", .boxFlat, 50.081, 14.428, source: street, age: 2)
        // S `-demoLists` je jeden spot v moji crew (pri smazani zmizi i ostatnim, potvrzeni to rekne).
        if let crew = ((try? context.fetch(FetchDescriptor<SpotCrew>())) ?? []).first(where: { !$0.isJoined }) {
            ledge.zone = crew.zone
        }
        ledge.photoIDs = photo(.systemOrange)
        add("Test stairs", .stairs, 50.079, 14.437, source: street, age: 2).photoIDs = photo(.systemGray)
        _ = add("Test bank", .bank, 50.092, 14.447, source: street, age: 2)
        let b = add("Test gap", .gap, 50.075, 14.409, source: street, age: 2)
        b.publishedAt = Date()
        let file = "demo-spots.gpx"
        add("GPX handrail", .railDown, 49.195, 16.606, source: file, age: 30).photoIDs = photo(.systemBrown)
        _ = add("GPX wallride", .wallride, 49.199, 16.611, source: file, age: 30)
        _ = add("GPX manual pad", .manualPad, 49.191, 16.601, source: file, age: 30)
        let list = ListActions.create(name: "Demo trip", in: context)
        context.insert(ListEntry(listID: list.id, spotID: a.id))
        try? context.save()
    }
}
#endif
