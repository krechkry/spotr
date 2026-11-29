import UIKit
import SwiftUI
import UniformTypeIdentifiers
import CoreLocation

/// "Sdilet > Spotr" z Galerie a jinych appek. Prevezme jednu fotku, precte z ni polohu,
/// polozi ji do sdilene slozky (App Group) a otevre appku Spotr, ktera ukaze dolazovani pinu.
///
/// Extension sama nic neuklada do databaze spotu, jen predava fotku. Kdyz se appku otevrit
/// nepodari, fotka pocka a Spotr si ji vezme pri dalsim otevreni.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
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
        case ready(hasLocation: Bool)
        case openManually
        case failed(String)
    }

    @Published var state: State = .loading
    @Published var thumbnail: UIImage?
    var onOpenApp: () -> Void = {}
    var onCancel: () -> Void = {}

    func load(from context: NSExtensionContext?) {
        let providers = (context?.inputItems as? [NSExtensionItem] ?? [])
            .flatMap { $0.attachments ?? [] }
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }) else {
            state = .failed("Tohle není fotka. Spotr umí přijmout jednu fotku.")
            return
        }
        // Soubor (ne UIImage), aby zustala metadata vcetne polohy. Soubor plati jen v callbacku, proto kopie.
        let box = ProviderBox(provider)
        provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
            var copy: URL?
            if let url {
                let target = FileManager.default.temporaryDirectory
                    .appendingPathComponent("\(UUID().uuidString).\(url.pathExtension.isEmpty ? "jpg" : url.pathExtension)")
                if (try? FileManager.default.copyItem(at: url, to: target)) != nil { copy = target }
            }
            Task { @MainActor in
                if let copy {
                    self.received(copy)
                } else {
                    self.loadAsData(box.provider)
                }
            }
        }
    }

    /// Zaloha pro appky, ktere fotku neposilaji jako soubor.
    private func loadAsData(_ provider: NSItemProvider) {
        _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
            var copy: URL?
            if let data {
                let target = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
                if (try? data.write(to: target)) != nil { copy = target }
            }
            Task { @MainActor in
                if let copy {
                    self.received(copy)
                } else {
                    self.state = .failed("Fotku se nepodařilo načíst.")
                }
            }
        }
    }

    private func received(_ file: URL) {
        defer { try? FileManager.default.removeItem(at: file) }
        thumbnail = PhotoLocation.thumbnail(of: file, maxPixels: 600)
        let hasLocation = PhotoLocation.coordinate(in: file) != nil
        guard SharedInbox.put(file) else {
            state = .failed("Fotku se nepodařilo předat appce Spotr. Otevři Spotr a přidej spot přes tlačítko +.")
            return
        }
        state = .ready(hasLocation: hasLocation)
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
            Text("Spotr")
                .font(.title2.weight(.heavy))
            if let image = model.thumbnail {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 180, height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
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
        case .loading:
            ProgressView("Načítám fotku")
        case .ready(let hasLocation):
            Label(
                hasLocation ? "Poloha z fotky je, otevírám Spotr" : "Fotka nemá polohu, pin dáš na mapě ručně",
                systemImage: hasLocation ? "location.fill" : "location.slash.fill"
            )
            .font(.headline)
            .multilineTextAlignment(.center)
        case .openManually:
            Text("Fotka je připravená. Otevři appku Spotr, dolaďování pinu se ukáže samo.")
                .font(.headline)
                .multilineTextAlignment(.center)
        case .failed(let message):
            Text(message)
                .font(.headline)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder
    private var buttons: some View {
        VStack(spacing: 10) {
            if case .ready = model.state {
                Button {
                    model.onOpenApp()
                } label: {
                    Text("Otevřít Spotr")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color(red: 0x2F / 255, green: 0x7D / 255, blue: 0xE1 / 255), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            Button(model.state == .loading ? "Zrušit" : "Zavřít") { model.onCancel() }
                .font(.headline)
        }
    }
}
