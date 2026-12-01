import UIKit

/// Systemove okno Sdilet otevrene z kodu. Pro radky v `List`: `ShareLink` s pridanym gestem
/// (zapis odznaku) tam na iOS 18+ prestane reagovat, obycejne tlacitko s timhle funguje vzdy.
enum SystemShare {
    @MainActor
    static func present(_ items: [Any], subject: String? = nil) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        // Hlavni okno appky, ne okno s oznamenim odznaku nad nim.
        let window = scene?.windows.first { $0.isKeyWindow && $0.windowLevel == .normal }
            ?? scene?.windows.first { $0.windowLevel == .normal }
        guard var top = window?.rootViewController else { return }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let subject { controller.setValue(subject, forKey: "subject") }
        controller.popoverPresentationController?.sourceView = top.view
        top.present(controller, animated: true)
    }
}
