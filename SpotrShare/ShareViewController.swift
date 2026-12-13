import UIKit
import SwiftUI
import UniformTypeIdentifiers
import CoreLocation

/// "Sdilet > Spotr" z Galerie a jinych appek. Prevezme jednu nebo vic fotek, precte z nich polohu,
/// polozi je do sdilene slozky (App Group) a otevre appku Spotr. U jedne fotky appka ukaze
/// dolazovani pinu, u vic fotek se zepta, jestli je to jeden spot, nebo vic spotu.
/// Od 2026-12-09 i odkaz nebo text z Google a Apple Map: misto (`PlaceLink`) otevre pridani spotu,
/// My Maps nebo seznam otevre import. Rozbaleni zkraceneho odkazu dela az appka.
///
/// Extension sama nic neuklada do databaze spotu, jen predava fotky. Kdyz se appku otevrit
/// nepodari, fotky pockaji a Spotr si je vezme pri dalsim otevreni.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        // Jen svetly vzhled jako appka (Info.plist plati jen pro okna extension, ne vzdy pro list sdileni).
        overrideUserInterfaceStyle = .light
        model.onOpenApp = { [weak self] in self?.openAppAndFinish() }
        model.onCancel = { [weak self] in self?.finish() }

        let host = UIHostingController(rootView: ShareView(model: model))
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)

        model.load(from: extensionContext)
    }

    private func finish() {
        extensionContext?.completeRequest(returningItems: nil)
    }

    private func openAppAndFinish() {
        if openContainingApp(SharedInbox.openURL) {
            // Chvili pockat, at se prepnuti do appky stihne, pak zavrit sdileni.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.finish() }
        } else {
            model.state = .openManually
        }
    }

    /// Extension nesmi volat `UIApplication.shared`, appku jde otevrit jen pres retez responderu.
    /// Kdyz to iOS nekdy zakaze, fotka zustane ve schrance a appka si ji vezme sama.
    private func openContainingApp(_ url: URL) -> Bool {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                return true
            }
            responder = current.next
        }
        return false
    }
}

@MainActor
final class ShareModel: ObservableObject {
    enum State: Equatable {
        case loading
        /// `count` fotek predano, `withLocation` z nich ma polohu.
        case ready(count: Int, withLocation: Int)
        /// Odkaz na misto nebo mapu je predany (od 2026-12-09).
        case linkReady
        case openManually
        case failed(String)
    }

    /// Nejvic fotek z jednoho sdileni (stejne cislo je v `Info.plist`).
    static let maxPhotos = 100

    @Published var state: State = .loading
    @Published var thumbnail: UIImage?
    @Published var count = 0
    /// Sdili se odkaz nebo text, ne fotky.
    @Published var isLink = false

    /// Predano, jde otevrit appku.
    var isReady: Bool {
        switch state {
        case .ready, .linkReady: true
        default: false
        }
    }
    var onOpenApp: () -> Void = {}
    var onCancel: () -> Void = {}

    func load(from context: NSExtensionContext?) {
        let items = context?.inputItems as? [NSExtensionItem] ?? []
        let attachments = items.flatMap { $0.attachments ?? [] }
        let providers = attachments
            .filter { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }
            .prefix(Self.maxPhotos)
        guard !providers.isEmpty else {
            loadLink(items: items, attachments: attachments)
            return
        }
        count = providers.count
        let boxes = providers.map(ProviderBox.init)
        Task {
            var files: [URL] = []
            // Postupne, ne vsechny naraz: extension ma malo pameti.
            for box in boxes {
                if let file = await Self.copy(box.provider) { files.append(file) }
            }
            received(files)
        }
    }

    // MARK: Odkaz nebo text (od 2026-12-09)

    /// Google Mapy posilaji jmeno mista a odkaz, Apple Mapy odkaz (a vizitku). Vse se spoji do jednoho
    /// textu, appka z nej vezme polohu a jmeno (`PlaceLink`).
    private func loadLink(items: [NSExtensionItem], attachments: [NSItemProvider]) {
        isLink = true
        let contentTexts = items.compactMap { $0.attributedContentText?.string }
        let boxes = attachments.map(ProviderBox.init)
        Task {
            var texts = contentTexts
            var links: [String] = []
            var cards: [String] = []
            for box in boxes {
                let p = box.provider
                if p.hasItemConformingToTypeIdentifier(UTType.url.identifier), let url = await Self.loadURL(box), !url.isFileURL {
                    links.append(url.absoluteString)
                } else if p.hasItemConformingToTypeIdentifier(UTType.vCard.identifier), let card = await Self.loadText(box, type: .vCard) {
                    cards.append(card)
                } else if p.hasItemConformingToTypeIdentifier(UTType.plainText.identifier), let text = await Self.loadText(box, type: .plainText) {
                    texts.append(text)
                }
            }
            received(texts: texts, links: links, cards: cards)
        }
    }

    private func received(texts: [String], links: [String], cards: [String]) {
        var parts = texts.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        for link in links where !parts.contains(where: { $0.contains(link) }) { parts.append(link) }
        // Vizitka z Apple Map jen kdyz nic jineho neni: vezme se z ni odkaz na mapu.
        if parts.isEmpty {
            parts = cards.flatMap { PlaceLink.urls(in: $0) }.filter(PlaceLink.isMapLink).map(\.absoluteString)
        }
        let text = parts.joined(separator: "\n")
        let understood = PlaceLink.parse(text) != nil || PlaceLink.urls(in: text).contains(where: PlaceLink.isMapLink)
        guard understood else {
            state = .failed(String(localized: "Spotr takes photos and links to places or maps from Google Maps and Apple Maps. Share the place from the map app."))
            return
        }
        guard SharedInbox.put(text: text) else {
            state = .failed(String(localized: "Couldn't hand the link over to Spotr. Copy the link and paste it in Spotr under + > Import map."))
            return
        }
        state = .linkReady
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, self.state == .linkReady else { return }
            self.onOpenApp()
        }
    }

    nonisolated private static func loadURL(_ box: ProviderBox) async -> URL? {
        await withCheckedContinuation { continuation in
            _ = box.provider.loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
        }
    }

    nonisolated private static func loadText(_ box: ProviderBox, type: UTType) async -> String? {
        await withCheckedContinuation { continuation in
            if type == .plainText, box.provider.canLoadObject(ofClass: String.self) {
                _ = box.provider.loadObject(ofClass: String.self) { text, _ in
                    continuation.resume(returning: text.map { String($0.prefix(SharedInbox.maxTextLength)) })
                }
            } else {
                _ = box.provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
                    continuation.resume(returning: data.map { String(String(decoding: $0, as: UTF8.self).prefix(SharedInbox.maxTextLength)) })
                }
            }
        }
    }

    /// Zkopiruje fotku do docasne slozky. Soubor (ne UIImage), aby zustala metadata vcetne polohy.
    /// Soubor od systemu plati jen v callbacku, proto kopie. Zaloha pro appky, ktere neposilaji soubor: data.
    nonisolated private static func copy(_ provider: NSItemProvider) async -> URL? {
        let box = ProviderBox(provider)
        let file: URL? = await withCheckedContinuation { continuation in
            provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
                guard let url else { return continuation.resume(returning: nil) }
                let target = FileManager.default.temporaryDirectory
                    .appendingPathComponent("\(UUID().uuidString).\(url.pathExtension.isEmpty ? "jpg" : url.pathExtension)")
                let ok = (try? FileManager.default.copyItem(at: url, to: target)) != nil
                continuation.resume(returning: ok ? target : nil)
            }
        }
        if let file { return file }
        return await withCheckedContinuation { continuation in
            _ = box.provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                guard let data else { return continuation.resume(returning: nil) }
                let target = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
                continuation.resume(returning: (try? data.write(to: target)) != nil ? target : nil)
            }
        }
    }

    private func received(_ files: [URL]) {
        defer { for file in files { try? FileManager.default.removeItem(at: file) } }
        guard let first = files.first else {
            state = .failed(count > 1 ? String(localized: "Couldn't load the photos.") : String(localized: "Couldn't load the photo."))
            return
        }
        thumbnail = PhotoLocation.thumbnail(of: first, maxPixels: 600)
        let withLocation = files.filter { PhotoLocation.coordinate(in: $0) != nil }.count
        guard SharedInbox.put(files) else {
            state = .failed(String(localized: "Couldn't hand the photos over to Spotr. Open Spotr and add the spot with the + button."))
            return
        }
        count = files.count
        state = .ready(count: files.count, withLocation: withLocation)
        // Rovnou pokracovat do appky, at je to co nejrychlejsi. Tlacitko zustava jako zaloha.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, case .ready = self.state else { return }
            self.onOpenApp()
        }
    }
}

/// NSItemProvider neni oznaceny jako bezpecny mezi vlakny, ale nacitani z nej je.
private final class ProviderBox: @unchecked Sendable {
    let provider: NSItemProvider
    init(_ provider: NSItemProvider) { self.provider = provider }
}

struct ShareView: View {
    @ObservedObject var model: ShareModel

    var body: some View {
        VStack(spacing: 18) {
            Text(verbatim: "Spotr")
                .font(.title2.weight(.heavy))
            if let image = model.thumbnail {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 180, height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(alignment: .bottomTrailing) {
                        if model.count > 1 {
                            Text(CountText.photos(model.count))
                                .font(.subheadline.weight(.heavy))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(.regularMaterial, in: Capsule())
                                .padding(8)
                        }
                    }
            }
            status
            buttons
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
        .fontDesign(.rounded)
    }

    @ViewBuilder
    private var status: some View {
        switch model.state {
        case .loading where model.isLink:
            ProgressView("Loading the link")
        case .loading:
            ProgressView(model.count > 1 ? String(localized: "Loading \(CountText.photos(model.count))") : String(localized: "Loading the photo"))
        case .ready(let count, let withLocation):
            Label(readyText(count: count, withLocation: withLocation),
                  systemImage: withLocation > 0 ? "location.fill" : "location.slash.fill")
            .font(.headline)
            .multilineTextAlignment(.center)
        case .linkReady:
            Label("Got the link, opening Spotr", systemImage: "mappin.and.ellipse")
                .font(.headline)
                .multilineTextAlignment(.center)
        case .openManually:
            Text(model.isLink
                 ? "The link is ready. Open the Spotr app and it will pick up from there."
                 : model.count > 1
                 ? "The photos are ready. Open the Spotr app and it will pick up from there."
                 : "The photo is ready. Open the Spotr app and pin placing will show up by itself.")
                .font(.headline)
                .multilineTextAlignment(.center)
        case .failed(let message):
            Text(message)
                .font(.headline)
                .multilineTextAlignment(.center)
        }
    }

    private func readyText(count: Int, withLocation: Int) -> String {
        if count == 1 {
            return withLocation == 1
                ? String(localized: "The photo has a location, opening Spotr")
                : String(localized: "The photo has no location, you'll place the pin on the map")
        }
        if withLocation == count { return String(localized: "All photos have a location, opening Spotr") }
        if withLocation == 0 { return String(localized: "The photos have no location, you'll place the pins on the map") }
        return String(localized: "\(withLocation) of \(count) photos have a location, opening Spotr")
    }

    @ViewBuilder
    private var buttons: some View {
        VStack(spacing: 10) {
            if model.isReady {
                Button {
                    model.onOpenApp()
                } label: {
                    Text("Open Spotr")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color(red: 0x2F / 255, green: 0x7D / 255, blue: 0xE1 / 255), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            Button(model.state == .loading ? "Cancel" : "Close") { model.onCancel() }
                .font(.headline)
        }
    }
}
