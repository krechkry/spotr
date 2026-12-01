import UIKit
import UniformTypeIdentifiers

/// Systemove okno Sdilet otevrene z kodu. Pro radky v `List`: `ShareLink` s pridanym gestem
/// (zapis odznaku) tam na iOS 18+ prestane reagovat, obycejne tlacitko s timhle funguje vzdy.
enum SystemShare {
    /// `copyLink`: misto systemoveho Kopirovat (to da do schranky text, odkaz i obrazek jako samostatne
    /// polozky a vlozi se pak treba jen obrazek) vlastni Kopirovat odkaz, ktere da do schranky jen odkaz.
    @MainActor
    static func present(_ items: [Any], subject: String? = nil, copyLink: URL? = nil) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        // Hlavni okno appky, ne okno s oznamenim odznaku nad nim.
        let window = scene?.windows.first { $0.isKeyWindow && $0.windowLevel == .normal }
            ?? scene?.windows.first { $0.windowLevel == .normal }
        guard var top = window?.rootViewController else { return }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        let controller = UIActivityViewController(activityItems: items,
                                                  applicationActivities: copyLink.map { [CopyLinkActivity(url: $0)] })
        if copyLink != nil { controller.excludedActivityTypes = [.copyToPasteboard] }
        if let subject { controller.setValue(subject, forKey: "subject") }
        controller.popoverPresentationController?.sourceView = top.view
        top.present(controller, animated: true)
    }

    /// Odkaz do schranky jako jedna polozka: text i URL, at ho vlozi kazda appka.
    @MainActor
    static func copy(_ url: URL) {
        UIPasteboard.general.items = [[UTType.url.identifier: url, UTType.plainText.identifier: url.absoluteString]]
    }
}

/// Akce Kopirovat odkaz v okne Sdilet.
private final class CopyLinkActivity: UIActivity {
    private let url: URL

    init(url: URL) {
        self.url = url
        super.init()
    }

    override class var activityCategory: UIActivity.Category { .action }
    override var activityType: UIActivity.ActivityType? { UIActivity.ActivityType("cz.krechler.spotr.copyLink") }
    override var activityTitle: String? { String(localized: "Copy link") }
    override var activityImage: UIImage? { UIImage(systemName: "link") }
    override func canPerform(withActivityItems activityItems: [Any]) -> Bool { true }

    override func perform() {
        MainActor.assumeIsolated { SystemShare.copy(url) }
        activityDidFinish(true)
    }
}
