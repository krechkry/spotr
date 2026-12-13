import Foundation

/// Odkaz na pozvanku do crew (od 2026-12-06). Pozvanka neposila iCloud odkaz primo, ale stranku Spotru
/// na GitHub Pages: `https://krechkry.github.io/spotr/crew#<kod>`. Kod je kus iCloud odkazu za `/share/`.
/// Je za znakem #, takze se nikdy neposle na server (GitHub ho nevidi). Stranka ma tlacitko
/// `spotr://crew?share=<kod>`, appka z kodu zase slozi iCloud odkaz a pozvanku prijme sama.
/// Tak to funguje i z vestavenych prohlizecu (Messenger, Instagram), kde se iCloud odkaz do appky neotevre.
enum CrewInvite {
    static let pageBase = SpotrWeb.base + SpotrWeb.Page.crew.rawValue
    static let iCloudBase = "https://www.icloud.com/share/"
    static let appScheme = "spotr"
    static let appHost = "crew"

    /// Kod pozvanky: jen pismena, cisla, `_` a `-` (tak vypada iCloud token), rozumna delka.
    static func isValid(code: String) -> Bool {
        guard (6...200).contains(code.count) else { return false }
        return code.unicodeScalars.allSatisfy { scalar in
            (scalar.isASCII && CharacterSet.alphanumerics.contains(scalar)) || scalar == "_" || scalar == "-"
        }
    }

    /// Kod z iCloud odkazu na sdileni (`https://www.icloud.com/share/<kod>#Nazev`). Jiny odkaz = nil.
    static func code(fromShareURL url: URL) -> String? {
        guard let host = url.host?.lowercased(), host == "icloud.com" || host.hasSuffix(".icloud.com") else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        guard parts.count >= 2, parts[0] == "share" else { return nil }
        let code = parts[1]
        return isValid(code: code) ? code : nil
    }

    /// Odkaz do pozvanky: stranka Spotru s kodem za #. Kdyz iCloud odkaz nema cekany tvar, zustane iCloud odkaz.
    static func pageURL(forShareURL url: URL) -> URL {
        guard let code = code(fromShareURL: url), let page = URL(string: "\(pageBase)#\(code)") else { return url }
        return page
    }

    /// Je to odkaz `spotr://crew...` ze stranky pozvanky?
    static func isAppLink(_ url: URL) -> Bool {
        url.scheme?.lowercased() == appScheme && url.host?.lowercased() == appHost
    }

    /// Kod z odkazu `spotr://crew?share=<kod>`. Bere i cely iCloud odkaz v `share` (pro jistotu).
    /// Prazdny nebo neplatny kod = nil.
    static func code(fromAppLink url: URL) -> String? {
        guard isAppLink(url),
              let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "share" })?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else { return nil }
        if raw.contains("/"), let shareURL = URL(string: raw) { return code(fromShareURL: shareURL) }
        return isValid(code: raw) ? raw : nil
    }

    /// Je to pozvanka: `spotr://crew...`, nebo primo stranka pozvanky (Universal Links, od verze 1.1)?
    static func isLink(_ url: URL) -> Bool {
        isAppLink(url) || SpotrWeb.isPage(url, .crew)
    }

    /// Kod z pozvanky v obou podobach. Na strance je kod za #.
    static func code(fromLink url: URL) -> String? {
        if isAppLink(url) { return code(fromAppLink: url) }
        guard SpotrWeb.isPage(url, .crew), let code = url.fragment(percentEncoded: false), isValid(code: code) else { return nil }
        return code
    }

    /// Pozvanka uplne bez kodu: otevrel se jen nahled pod odkazem (Messenger), ne odkaz sam.
    static func isMissingCode(_ url: URL) -> Bool {
        guard isLink(url) else { return false }
        if isAppLink(url) {
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            return (items.first { $0.name == "share" }?.value ?? "").isEmpty
        }
        return (url.fragment(percentEncoded: true) ?? "").isEmpty
    }

    /// iCloud odkaz na sdileni slozeny z kodu.
    static func iCloudURL(code: String) -> URL? {
        guard isValid(code: code) else { return nil }
        return URL(string: iCloudBase + code)
    }
}
