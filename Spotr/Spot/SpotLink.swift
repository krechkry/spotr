import Foundation

/// Odkaz na jeden spot (od verze 1.1). Krystof 2026-12-12: "Chci aby kdyz dam sdilet spot ve Spotr jeho
/// odkaz odkazoval do aplikace a ne na apple/google maps." Cista logika bez site (testy `SpotLinkTests`).
///
/// Sdili se stranka Spotru, jeji tlacitko vede na `spotr://spot?<stejny kod nebo udaje>`.
/// - Verejny spot: `https://krechkry.github.io/spotr/spot?<kod>`, kod je id verejneho zaznamu (`shortCode`,
///   22 znaku). Zadny nazev, typ ani poloha. Appka si spot stahne podle id a ukaze jen ten, ktery je opravdu
///   videt i ostatnim.
/// - Soukromy a crew spot: `spot#n=<nazev>&t=<typ>&ll=<poloha>`. Udaje jsou za #, takze je prohlizec neposila
///   na server (GitHub je nevidi). Pred # nic soukromeho nesmi. Zadna fotka, id, jmeno jezdce ani crew.
/// - Starsi odkaz na verejny spot (do buildu 42): `spot#id=<id>&n=...&t=...&ll=...`, porad se cte.
///
/// Odkaz muze napsat kdokoli: pri cteni se overi kod a id, rozsah souradnic a typ a nazev se orizne (`TextLimits`).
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
        /// Spot ve verejne databazi, appka ho stahne podle id.
        case publicSpot(UUID)
        /// Soukromy spot: nabidne se k ulozeni na vlastni mapu.
        case privateSpot(Info)
    }

    /// Co vyslo ze cteni odkazu.
    enum Reading: Equatable {
        case target(Target)
        /// Zadne udaje: otevrel se jen nahled pod odkazem (Messenger), ne odkaz sam.
        case empty
        /// Udaje tu jsou, ale neplati.
        case broken
    }

    private enum Key {
        static let id = "id", name = "n", type = "t", location = "ll"
        static let all = [id, name, type, location]
    }

    // MARK: Slozeni odkazu

    /// Odkaz ke sdileni (stranka Spotru). Verejny spot = kratky kod za ?, soukromy = udaje za #.
    static func pageURL(_ target: Target) -> URL {
        let data = switch target {
        case .publicSpot(let id): "?" + shortCode(id)
        case .privateSpot(let info): "#" + query(info)
        }
        return URL(string: SpotrWeb.base + SpotrWeb.Page.spot.rawValue + data)!
    }

    /// 16 bajtu id jako base64url bez `=`: 22 znaku, jen pismena, cisla, `-` a `_`.
    static func shortCode(_ id: UUID) -> String {
        withUnsafeBytes(of: id.uuid) { Data($0) }.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// Udaje soukromeho spotu `klic=hodnota&...`. Vsechno krome pismen bez hacku, cislic a `-_.~` je zakodovane,
    /// at odkaz cely prezije Messenger, WhatsApp i SMS.
    private static func query(_ info: Info) -> String {
        var parts: [(String, String)] = []
        let name = cleanName(info.name)
        if !name.isEmpty { parts.append((Key.name, name)) }
        if let type = info.type { parts.append((Key.type, type.rawValue)) }
        parts.append((Key.location, String(format: "%.6f,%.6f", info.latitude, info.longitude)))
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

    /// Precte odkaz. Neuplny nebo rozbity = nil.
    static func target(of url: URL) -> Target? {
        if case .target(let target) = read(url) { target } else { nil }
    }

    /// Precte odkaz i s duvodem, kdyz to nejde.
    static func read(_ url: URL) -> Reading {
        guard isLink(url), url.absoluteString.count <= maxLength else { return .broken }
        let query = url.query(percentEncoded: true) ?? ""
        // Tlacitko na strance dava za ? i udaje `klic=hodnota`, u stranky jsou jen za #.
        switch code(in: query, stopAtKeys: isAppLink(url)) {
        case .id(let id): return .target(.publicSpot(id))
        case .broken: return .broken
        case .none: break
        }
        let raw = isAppLink(url) ? query : url.fragment(percentEncoded: true) ?? ""
        let values = values(in: raw)
        if let text = values[Key.id] {
            // Rozbite id: odkaz neplati, nebere se potichu jako soukromy spot.
            return UUID(uuidString: text).map { .target(.publicSpot($0)) } ?? .broken
        }
        if let info = info(from: values) { return .target(.privateSpot(info)) }
        return hasData(raw) ? .broken : .empty
    }

    private enum Code {
        case id(UUID), broken, none
    }

    /// Kratky kod z casti za ?. Rozhoduje prvni kus, ktery neni cizi parametr: co pridaji socialni site
    /// (`fbclid=...`, `utm_source=...`, `igsh=...`), se preskoci. Stejna pravidla ma `readCode` ve `web/spot.js`.
    private static func code(in query: String, stopAtKeys: Bool) -> Code {
        for part in query.split(separator: "&") {
            let text = String(part).removingPercentEncoding ?? String(part)
            if let id = id(fromCode: text) { return .id(id) }
            guard let key = foreignKey(text) else { return .broken }
            if stopAtKeys, Key.all.contains(key) { return .none }
        }
        return .none
    }

    /// Id z kratkeho kodu: presne 22 znaku base64url, 16 bajtu a jediny platny zapis (zpatky vyjde stejny kod).
    /// Co je za kodem prilepene (tecka, zavorka, `?utm=...`), se zahodi.
    private static func id(fromCode text: String) -> UUID? {
        guard let match = text.prefixMatch(of: /([A-Za-z0-9_\-]{22})(?![A-Za-z0-9_\-]|=.)/) else { return nil }
        let code = String(match.1)
        let base64 = code.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/") + "=="
        guard let data = Data(base64Encoded: base64), data.count == 16 else { return nil }
        let id = data.withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
        return shortCode(id) == code ? id : nil
    }

    /// Klic parametru `klic=...`. Cokoli jineho (treba useknuty kod) = nil.
    private static func foreignKey(_ text: String) -> String? {
        text.prefixMatch(of: /([A-Za-z0-9_.\[\]\-]+)=/).map { String($0.1) }
    }

    /// Je v udajich neco od Spotru, nebo aspon kus, ktery neni cizi parametr?
    private static func hasData(_ raw: String) -> Bool {
        raw.split(separator: "&").contains { part in
            foreignKey(String(part)).map { Key.all.contains($0) } ?? true
        }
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
        return sharesID ? .publicSpot(id) : .privateSpot(info)
    }
}
