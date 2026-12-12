import Foundation

/// Stranky Spotru na GitHub Pages (slozka `web/`), na ktere vedou sdilene odkazy (od verze 1.1).
/// Od 1.1 je iPhone otevre rovnou v appce (Universal Links, `applinks:krechkry.github.io`),
/// bez appky se otevre stranka v prohlizeci. Pozvanka a soukromy spot maji data za #, takze nejdou na server.
/// Pred # smi jen kratky kod verejneho spotu (`SpotLink`).
enum SpotrWeb {
    static let host = "krechkry.github.io"
    static let base = "https://krechkry.github.io/spotr/"

    enum Page: String {
        case spot
        case crew
    }

    /// Je to odkaz na tuhle stranku (`/spotr/spot`, i s `.html`)?
    static func isPage(_ url: URL, _ page: Page) -> Bool {
        guard url.scheme?.lowercased() == "https", url.host?.lowercased() == host,
              url.user == nil, url.port == nil || url.port == 443 else { return false }
        var path = url.path
        if path.hasSuffix("/") { path.removeLast() }
        return path == "/spotr/\(page.rawValue)" || path == "/spotr/\(page.rawValue).html"
    }
}
