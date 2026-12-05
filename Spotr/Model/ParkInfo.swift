import Foundation

/// Kryty, nebo venku (skatepark a pumptrack, od 2026-12-05).
enum ParkCover: String, Codable, CaseIterable, Identifiable {
    case indoor, outdoor

    var id: String { rawValue }

    var name: String {
        switch self {
        case .indoor: String(localized: "Indoor")
        case .outdoor: String(localized: "Outdoor")
        }
    }
}

/// Zdarma, nebo placene.
enum ParkFee: String, Codable, CaseIterable, Identifiable {
    case free, paid

    var id: String { rawValue }

    var name: String {
        switch self {
        case .free: String(localized: "Free")
        case .paid: String(localized: "Paid")
        }
    }
}

/// Odkud udaje o parku prisly (kvuli uvedeni zdroje). Prazdne = vyplnil jezdec.
enum ParkSource: String, Codable {
    /// OpenStreetMap (ODbL): u udaju je "© OpenStreetMap contributors".
    case osm
    /// Apple Mapy.
    case apple
}

/// Nepovinne udaje u skateparku a pumptracku (od 2026-12-05): kryty / venku, zdarma / placene,
/// oteviraci doba, web a adresa. U spotu se uklada jako jeden text (`Spot.parkInfoRaw`, kratky JSON),
/// v iCloudu jedno pole `parkInfo`, ktere se posila jen kdyz neco obsahuje. Starsi verze appky ho neznaji
/// a nevadi jim. Cista logika bez UI (testy v `ParkTests`).
struct ParkInfo: Codable, Equatable {
    var cover: ParkCover?
    var fee: ParkFee?
    var hours = ""
    var website = ""
    var address = ""
    var source: ParkSource?

    private enum CodingKeys: String, CodingKey {
        case cover = "c", fee = "f", hours = "h", website = "w", address = "a", source = "s"
    }

    init(cover: ParkCover? = nil, fee: ParkFee? = nil, hours: String = "", website: String = "",
         address: String = "", source: ParkSource? = nil) {
        self.cover = cover
        self.fee = fee
        self.hours = hours
        self.website = website
        self.address = address
        self.source = source
    }

    /// Neznama hodnota z novejsi verze (treba jiny druh krytu) se precte jako prazdna, nespadne.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cover = (try? c.decodeIfPresent(String.self, forKey: .cover)).flatMap { $0.flatMap(ParkCover.init(rawValue:)) }
        fee = (try? c.decodeIfPresent(String.self, forKey: .fee)).flatMap { $0.flatMap(ParkFee.init(rawValue:)) }
        hours = TextLimits.clean((try? c.decodeIfPresent(String.self, forKey: .hours)) ?? nil ?? "", .openingHours)
        website = TextLimits.clean((try? c.decodeIfPresent(String.self, forKey: .website)) ?? nil ?? "", .website)
        address = TextLimits.clean((try? c.decodeIfPresent(String.self, forKey: .address)) ?? nil ?? "", .address)
        source = (try? c.decodeIfPresent(String.self, forKey: .source)).flatMap { $0.flatMap(ParkSource.init(rawValue:)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(cover?.rawValue, forKey: .cover)
        try c.encodeIfPresent(fee?.rawValue, forKey: .fee)
        if !hours.isEmpty { try c.encode(hours, forKey: .hours) }
        if !website.isEmpty { try c.encode(website, forKey: .website) }
        if !address.isEmpty { try c.encode(address, forKey: .address) }
        try c.encodeIfPresent(source?.rawValue, forKey: .source)
    }

    /// Nic vyplneneho (zdroj sam o sobe se nepocita).
    var isEmpty: Bool { cover == nil && fee == nil && hours.isEmpty && website.isEmpty && address.isEmpty }

    /// Text do databaze a iCloudu. Prazdne udaje = prazdny text.
    var raw: String {
        guard !isEmpty else { return "" }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Z textu v databazi. Prazdny nebo poskozeny text = prazdne udaje.
    init(raw: String) {
        guard !raw.isEmpty, let data = raw.data(using: .utf8),
              let info = try? JSONDecoder().decode(ParkInfo.self, from: data)
        else { self.init(); return }
        self = info
    }

    /// Udaje oriznute na limity a bez mezer okolo (pred ulozenim).
    var cleaned: ParkInfo {
        var copy = self
        copy.hours = TextLimits.clean(hours.trimmingCharacters(in: .whitespacesAndNewlines), .openingHours)
        copy.website = TextLimits.clean(website.trimmingCharacters(in: .whitespacesAndNewlines), .website)
        copy.address = TextLimits.clean(address.trimmingCharacters(in: .whitespacesAndNewlines), .address)
        return copy
    }

    /// Doplni prazdna pole z nalezeneho parku. Co uz jezdec vyplnil, zustane.
    func filling(from other: ParkInfo) -> ParkInfo {
        var copy = self
        if copy.cover == nil { copy.cover = other.cover }
        if copy.fee == nil { copy.fee = other.fee }
        if copy.hours.isEmpty { copy.hours = other.hours }
        if copy.website.isEmpty { copy.website = other.website }
        if copy.address.isEmpty { copy.address = other.address }
        if copy.source == nil { copy.source = other.source }
        return copy.cleaned
    }

    /// Odkaz na web jen kdyz vypada jako webova adresa (http, https, nebo bez schematu "skatepark.cz").
    var websiteURL: URL? {
        let text = website.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, !text.contains(" ") else { return nil }
        let full = text.lowercased().hasPrefix("http://") || text.lowercased().hasPrefix("https://") ? text : "https://" + text
        guard let url = URL(string: full), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host, host.contains(".") else { return nil }
        return url
    }
}

extension Spot {
    /// Udaje o parku (jen u skateparku a pumptracku, u street spotu prazdne).
    var park: ParkInfo {
        get { ParkInfo(raw: parkInfoRaw) }
        set { parkInfoRaw = newValue.cleaned.raw }
    }
}
