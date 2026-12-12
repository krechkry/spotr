import Foundation

/// Odkaz na jeden spot (od verze 1.2). Krystof 2026-12-12: "Chci aby kdyz dam sdilet spot ve Spotr jeho
/// odkaz odkazoval do aplikace a ne na apple/google maps." Cista logika bez site (testy `SpotLinkTests`).
///
/// Sdili se stranka Spotru `https://krechkry.github.io/spotr/spot#<udaje>`. Udaje jsou za #, takze je
/// prohlizec neposila na server (GitHub je nevidi). Stranka ma tlacitko `spotr://spot?<stejne udaje>`.
/// - Verejny spot: `id` verejneho zaznamu. Nazev, typ a poloha jsou jen pro stranku (odkaz do map),
///   appka si spot stahne podle id a ukaze jen ten, ktery je opravdu videt i ostatnim.
/// - Soukromy a crew spot: jen nazev, typ a poloha. Zadna fotka, id, jmeno jezdce ani crew.
///
/// Odkaz muze napsat kdokoli: pri cteni se overi id, rozsah souradnic a typ a nazev se orizne (`TextLimits`).
enum SpotLink {
    static let appScheme = "spotr"
    static let appHost = "spot"
    /// Delsi odkaz urcite neni od Spotru.
    static let maxLength = 2000

    /// Co odkaz o spotu rika.
    struct Info: Equatable {
        var name: String
        /// Nil = odkaz typ nema, nebo ho tahle verze nezna.
        var type: SpotType?
        var latitude: Double
        var longitude: Double
    }

    enum Target: Equatable {
        /// Spot ve verejne databazi. `info` je jen zaloha pro stranku, appka ukazuje stazeny spot.
        case publicSpot(UUID, info: Info?)
        /// Soukromy spot: nabidne se k ulozeni na vlastni mapu.
        case privateSpot(Info)
    }

    private enum Key {
        static let id = "id", name = "n", type = "t", location = "ll"
    }

    // MARK: Slozeni odkazu

    /// Odkaz ke sdileni (stranka Spotru, udaje za #).
    static func pageURL(_ target: Target) -> URL {
        URL(string: SpotrWeb.base + SpotrWeb.Page.spot.rawValue + "#" + query(target))!
    }

    /// Udaje odkazu `klic=hodnota&...`. Vsechno krome pismen bez hacku, cislic a `-_.~` je zakodovane,
    /// at odkaz cely prezije Messenger, WhatsApp i SMS.
    private static func query(_ target: Target) -> String {
        var parts: [(String, String)] = []
        let info: Info?
        switch target {
        case .publicSpot(let id, let backup):
            parts.append((Key.id, id.uuidString))
            info = backup
        case .privateSpot(let own):
            info = own
        }
        if let info {
            let name = cleanName(info.name)
            if !name.isEmpty { parts.append((Key.name, name)) }
            if let type = info.type { parts.append((Key.type, type.rawValue)) }
            parts.append((Key.location, String(format: "%.6f,%.6f", info.latitude, info.longitude)))
        }
        return parts.map { "\($0.0)=\(encode($0.1))" }.joined(separator: "&")
    }

    private static let unreserved = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~,")

    private static func encode(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: unreserved) ?? ""
    }

    // MARK: Cteni odkazu

    /// Je to odkaz na spot: `spotr://spot?...` ze stranky, nebo primo stranka (Universal Links)?
    static func isLink(_ url: URL) -> Bool {
        isAppLink(url) || SpotrWeb.isPage(url, .spot)
    }

    private static func isAppLink(_ url: URL) -> Bool {
        url.scheme?.lowercased() == appScheme && url.host?.lowercased() == appHost
    }

    /// Precte odkaz. Neuplny nebo rozbity = nil (appka rekne, ze odkaz nefunguje).
    static func target(of url: URL) -> Target? {
        guard isLink(url), url.absoluteString.count <= maxLength,
              let raw = isAppLink(url) ? url.query(percentEncoded: true) : url.fragment(percentEncoded: true)
        else { return nil }
        let values = values(in: raw)
        let info = info(from: values)
        if let text = values[Key.id] {
            // Rozbite id: odkaz neplati, nebere se potichu jako soukromy spot.
            guard let id = UUID(uuidString: text) else { return nil }
            return .publicSpot(id, info: info)
        }
        return info.map { .privateSpot($0) }
    }

    /// `klic=hodnota` oddelene &. Z opakovaneho klice plati prvni.
    private static func values(in raw: String) -> [String: String] {
        var result: [String: String] = [:]
        for part in raw.split(separator: "&") {
            let pair = part.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard pair.count == 2, let value = String(pair[1]).removingPercentEncoding else { continue }
            let key = String(pair[0])
            if result[key] == nil { result[key] = value }
        }
        return result
    }

    private static func info(from values: [String: String]) -> Info? {
        guard let location = values[Key.location], let c = coordinates(location) else { return nil }
        return Info(name: cleanName(values[Key.name] ?? ""), type: values[Key.type].flatMap(SpotType.init(rawValue:)),
                    latitude: c.latitude, longitude: c.longitude)
    }

    /// `50.087500,14.421300`. Mimo rozsah, 0,0 nebo jiny tvar = nil. Co za cisla prilepila jina appka
    /// (tecka, `?utm=...`), se zahodi, stejne jako na strance (`web/spot.js`).
    private static func coordinates(_ text: String) -> (latitude: Double, longitude: Double)? {
        guard let match = text.prefixMatch(of: /(-?[0-9]{1,3}(?:\.[0-9]{1,10})?),(-?[0-9]{1,3}(?:\.[0-9]{1,10})?)(?!\.?[0-9])/),
              let lat = Double(match.1), let lon = Double(match.2),
              abs(lat) <= 90, abs(lon) <= 180, !(lat == 0 && lon == 0)
        else { return nil }
        return (lat, lon)
    }

    /// Nazev na jeden radek, v limitu a bez neviditelnych ridicich znaku (i tech, co obraci smer textu).
    private static func cleanName(_ text: String) -> String {
        let visible = String(String.UnicodeScalarView(text.unicodeScalars.filter { scalar in
            if CharacterSet.newlines.contains(scalar) { return true } // zlom radku udela mezeru v `TextLimits`
            if scalar.properties.generalCategory == .control { return false }
            return !(0x202A...0x202E).contains(scalar.value) && !(0x2066...0x2069).contains(scalar.value)
        }))
        return TextLimits.clean(visible, .spotName).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Ktery spot jde sdilet s id

/// Kdy odkaz nese id verejneho zaznamu: jen u spotu, ktery ostatni opravdu vidi.
enum SpotLinkRule {
    /// - Parameters:
    ///   - isUploaded: muj spot uz je nahrany ve verejne databazi.
    ///   - review: stav schvalovani mojeho spotu (`Spot.reviewRaw`).
    ///   - isHidden: ostatni ho nevidi (odstranil ho moderator nebo ma 3 nahlaseni).
    static func sharesID(isCommunity: Bool, isPublished: Bool, isUploaded: Bool, review: ReviewState?, isHidden: Bool) -> Bool {
        if isCommunity { return true }
        guard isPublished, isUploaded, !isHidden else { return false }
        return review == nil || review == .approved
    }

    /// Co se stane po otevreni odkazu na verejny spot.
    enum Access: Equatable {
        case show
        /// Smazany, nahlaseny, odstraneny moderatorem nebo ceka na schvaleni.
        case unavailable
        /// Pridal ho jezdec, ktereho mam zablokovaneho.
        case blocked
    }

    static func access(isBlocked: Bool, isHidden: Bool, isWaiting: Bool) -> Access {
        if isBlocked { return .blocked }
        return isHidden || isWaiting ? .unavailable : .show
    }
}

extension Spot {
    /// Co se o spotu sdili odkazem.
    @MainActor var linkTarget: SpotLink.Target {
        let info = SpotLink.Info(name: name, type: type, latitude: latitude, longitude: longitude)
        let sharesID = SpotLinkRule.sharesID(
            isCommunity: isCommunity, isPublished: isPublished, isUploaded: !publicFingerprint.isEmpty,
            review: ReviewState(rawValue: reviewRaw), isHidden: Community.shared.isRemoved(self) || Community.shared.hiddenIDs.contains(id.uuidString)
        )
        return sharesID ? .publicSpot(id, info: info) : .privateSpot(info)
    }
}
