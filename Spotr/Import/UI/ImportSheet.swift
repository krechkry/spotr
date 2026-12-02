import SwiftUI
import UniformTypeIdentifiers

/// Prvni krok importu: vlozit odkaz na Google mapu nebo vybrat soubor. Po nacteni ukaze kontrolu (`ImportReview`).
struct ImportSheet: View {
    /// Soubor otevreny z Files ("Otevrit ve Spotr"), nacte se hned.
    var initialFile: URL? = nil
    /// Odkaz, ktery se ma rovnou nacist (jen pro testovani, `-importURL`).
    var initialLink: String? = nil
    var onDone: (ImportCommitter.Summary) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var link = ""
    @State private var isLoading = false
    @State private var errorText: String?
    @State private var isPickingFile = false
    @State private var review: ReviewItem?
    @State private var didOpenInitial = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Link to a Google map", text: $link, axis: .vertical)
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
                    Text("**Google My Maps:** link to the map (Share > Copy link). The map has to be shared with anyone who has the link.\n**Saved list from Google Maps:** Saved > list > Share. *Experimental:* Google has no official way to do this and can shut it down at any time.")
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
                    onDone(summary)
                    dismiss()
                }
            }
            .fileImporter(isPresented: $isPickingFile, allowedContentTypes: ImportFileTypes.all) { result in
                if case .success(let url) = result { loadFile(url) }
            }
        }
        .fontDesign(.rounded)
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

    private func loadLink() {
        let text = link
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        run { try await LinkImporter.load(text) }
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
