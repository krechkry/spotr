import SwiftUI
import UniformTypeIdentifiers
import SwiftData

/// Prvni krok importu: vlozit odkaz na Google mapu nebo vybrat soubor. Po nacteni ukaze kontrolu (`ImportReview`).
struct ImportSheet: View {
    /// Soubor otevreny z Files ("Otevrit ve Spotr"), nacte se hned.
    var initialFile: URL? = nil
    /// Odkaz, ktery se ma rovnou nacist (jen pro testovani, `-importURL`).
    var initialLink: String? = nil
    /// Odkaz na jedno misto (ne seznam, od 2026-12-09): okno se zavre a otevre se pridani spotu na nem.
    var onPlace: (PlaceLink.Place) -> Void = { _ in }
    var onDone: (ImportCommitter.Summary) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var link = ""
    @State private var isLoading = false
    @State private var errorText: String?
    @State private var isPickingFile = false
    @State private var review: ReviewItem?
    @State private var didOpenInitial = false
    /// Po ulozeni importu: nabidka parovani s fotkami z galerie (od 2026-12-03).
    @State private var pairing: PairingItem?
    @State private var didFinish = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Link to a map or a place", text: $link, axis: .vertical)
                        .lineLimit(1...3)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit(loadLink)
                        .limitedText($link, .importLink, onEnter: loadLink)
                    HStack {
                        PasteButton(payloadType: String.self) { strings in
                            if let s = strings.first {
                                link = TextLimits.clean(s.trimmingCharacters(in: .whitespacesAndNewlines), .importLink)
                                loadLink()
                            }
                        }
                        .labelStyle(.titleAndIcon)
                        .buttonBorderShape(.capsule)
                        Spacer()
                        Button("Load", action: loadLink)
                            .buttonStyle(.borderedProminent)
                            .buttonBorderShape(.capsule)
                            .disabled(link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading)
                    }
                } header: {
                    Text("Link")
                } footer: {
                    Text("**Google My Maps:** link to the map (Share > Copy link). The map has to be shared with anyone who has the link.\n**Saved list from Google Maps:** Saved > list > Share. *Experimental:* Google has no official way to do this and can shut it down at any time.\n**One place from Google Maps or Apple Maps:** open the place > Share > Copy link. Spotr opens adding a new spot right there.")
                }

                Section {
                    Button {
                        isPickingFile = true
                    } label: {
                        Label("Choose a file", systemImage: "folder")
                    }
                    .disabled(isLoading)
                } header: {
                    Text("File")
                } footer: {
                    Text("KML and KMZ (export from My Maps: three dots next to the map > Export to KML/KMZ), GPX, GeoJSON and CSV with coordinates. You can also open a file in Spotr straight from the Files app.")
                }

                if let errorText {
                    Section {
                        Label(errorText, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }
            }
            .disabled(isLoading)
            .overlay {
                if isLoading {
                    ProgressView("Loading the map…")
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                }
            }
            .keyboardHideButton()
            .navigationTitle("Import spots")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .navigationDestination(item: $review) { item in
                ImportReview(batch: item.batch) { summary in
                    offerPairing(summary)
                }
                .navigationDestination(item: $pairing) { item in
                    GalleryPairView(spots: item.spots, afterImport: true) {
                        finish(item.summary)
                        dismiss()
                    }
                }
            }
            .fileImporter(isPresented: $isPickingFile, allowedContentTypes: ImportFileTypes.all) { result in
                if case .success(let url) = result { loadFile(url) }
            }
        }
        .fontDesign(.rounded)
        // Okno stazene dolu u nabidky parovani: import je ulozeny, dokoncit ho.
        .onDisappear {
            if let pairing { finish(pairing.summary) }
        }
        .onAppear {
            guard !didOpenInitial else { return }
            didOpenInitial = true
            if let initialFile {
                loadFile(initialFile)
            } else if let initialLink {
                link = initialLink
                loadLink()
            }
        }
    }

    /// Dalsi krok po importu: Sparovat spoty s fotkami z galerie? Jen kdyz je co parovat
    /// (spoty bez vlastni fotky), jinak se import rovnou zavre.
    private func offerPairing(_ summary: ImportCommitter.Summary) {
        let ids = Set(summary.spotIDs)
        let spots = ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).filter {
            ids.contains($0.id) && GalleryPairing.needsPhoto(isCommunity: $0.isCommunity, isSample: $0.isSample, hasOwnPhoto: $0.hasOwnPhoto)
        }
        if spots.isEmpty {
            finish(summary)
            dismiss()
        } else {
            pairing = PairingItem(summary: summary, spots: spots)
        }
    }

    /// Import je hotovy (mapa, hlaska, stahovani fotek). Jen jednou, i kdyz clovek okno stahne dolu.
    private func finish(_ summary: ImportCommitter.Summary) {
        guard !didFinish else { return }
        didFinish = true
        onDone(summary)
    }

    private func loadLink() {
        let text = link
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        errorText = nil
        isLoading = true
        Task {
            do {
                switch try await LinkImporter.target(of: text) {
                case .mapList(let list):
                    let batch = try await LinkImporter.load(list)
                    isLoading = false
                    review = ReviewItem(batch: batch)
                case .place(let place):
                    // Jedno misto: import se zavre a otevre se pridani spotu (ContentView).
                    isLoading = false
                    onPlace(place)
                    dismiss()
                }
            } catch {
                isLoading = false
                errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }

    private func loadFile(_ url: URL) {
        run {
            try await Task.detached(priority: .userInitiated) {
                let access = url.startAccessingSecurityScopedResource()
                defer {
                    if access { url.stopAccessingSecurityScopedResource() }
                    ImportFileTypes.removeIfInbox(url)
                }
                guard let data = try? Data(contentsOf: url) else { throw ImportError.notRecognized }
                return try ImportParser.parse(data, filename: url.lastPathComponent)
            }.value
        }
    }

    private func run(_ work: @escaping () async throws -> ImportBatch) {
        errorText = nil
        isLoading = true
        Task {
            do {
                let batch = try await work()
                isLoading = false
                review = ReviewItem(batch: batch)
            } catch {
                isLoading = false
                errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }
}

private struct PairingItem: Identifiable, Hashable {
    let id = UUID()
    let summary: ImportCommitter.Summary
    let spots: [Spot]
    static func == (a: PairingItem, b: PairingItem) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

private struct ReviewItem: Identifiable, Hashable {
    let id = UUID()
    let batch: ImportBatch
    static func == (a: ReviewItem, b: ReviewItem) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/// Typy souboru, ktere import bere (deklarovane v `Spotr/Info.plist`).
enum ImportFileTypes {
    static let kml = UTType(importedAs: "com.google.earth.kml", conformingTo: .xml)
    static let kmz = UTType(importedAs: "com.google.earth.kmz", conformingTo: .zip)
    static let gpx = UTType(importedAs: "com.topografix.gpx", conformingTo: .xml)
    static let geojson = UTType(importedAs: "public.geojson", conformingTo: .json)

    static let all: [UTType] = [kml, kmz, gpx, geojson, .json, .commaSeparatedText, .tabSeparatedText, .plainText, .xml, .zip]

    /// Soubor z "Otevrit ve Spotr" lezi v Documents/Inbox. Po nacteni uz neni potreba.
    static func removeIfInbox(_ url: URL) {
        let inbox = URL.documentsDirectory.appending(path: "Inbox").standardizedFileURL.path
        if url.standardizedFileURL.path.hasPrefix(inbox) { try? FileManager.default.removeItem(at: url) }
    }
}
