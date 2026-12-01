import Foundation
import SwiftData
import CloudKit

/// Street knowledge u spotu (pro fajnsmekry): ABD ("already been done", trik, ktery se tu uz odjel,
/// kdo a kdy) a video party, ve kterych se spot objevil (odkaz jen YouTube nebo Vimeo, cas ve videu).
///
/// Kazdy zapis je vlastni zaznam s autorem (jako hodnoceni), lezi ve stejne zone jako spot, takze
/// ho vidi crew. U verejneho spotu jde zapis i do verejne databaze (`PublicKnowledge`, stejne id) a vidi ho
/// vsichni. Cizi zapisy u verejnych spotu jsou v telefonu jako mezipamet se zonou `.community`
/// (do mojeho iCloudu nejdou). Upravit a smazat jde jen svoje.
@Model
final class SpotKnowledge {
    var id: UUID = UUID()
    var spotID: UUID = UUID()
    /// `KnowledgeKind.rawValue` ("abd" / "video").
    var kindRaw: String = KnowledgeKind.abd.rawValue
    /// `Sport.rawValue`.
    var sportRaw: String = Sport.bmx.rawValue
    /// ABD: trik ("double peg to 180 out"). Video: nazev partu nebo videa.
    var title: String = ""
    /// Jmeno jezdce volnym textem (u videa nepovinne).
    var rider: String = ""
    /// Kdy: rok nebo datum volnym textem ("2019", "5/2023").
    var when: String = ""
    /// Odkaz na video (jen YouTube nebo Vimeo, overuje `VideoLink`).
    var url: String = ""
    /// Cas ve videu v sekundach, 0 = od zacatku.
    var seconds: Int = 0
    /// Kdo zapis pridal: iCloud id v ramci appky ("me" = bez iCloudu) a prezdivka.
    var authorID: String = ""
    var authorName: String = ""
    /// U ciziho verejneho spotu: zapis ve verejne databazi bez prezdivky (u mych spotu podle spotu).
    var isAnonymous: Bool = false
    var createdAt: Date = Date()
    var zoneName: String = ""
    var zoneOwner: String = ""
    var recordData: Data? = nil

    init(spotID: UUID, kind: KnowledgeKind, sport: Sport, zone: SyncZone) {
        self.id = UUID()
        self.spotID = spotID
        self.kindRaw = kind.rawValue
        self.sportRaw = sport.rawValue
        self.createdAt = Date()
        self.zoneName = zone.name
        self.zoneOwner = zone.owner
    }

    var kind: KnowledgeKind {
        get { KnowledgeKind(rawValue: kindRaw) ?? .abd }
        set { kindRaw = newValue.rawValue }
    }

    var sport: Sport {
        get { Sport(rawValue: sportRaw) ?? .bmx }
        set { sportRaw = newValue.rawValue }
    }

    var zone: SyncZone {
        get { SyncZone(name: zoneName, owner: zoneOwner) }
        set {
            zoneName = newValue.name
            zoneOwner = newValue.owner
        }
    }

    /// Odkaz na video se spravnym casem (nil = neplatny odkaz).
    var videoURL: URL? { VideoLink.parse(url)?.url(at: seconds) }

    var fields: KnowledgeFields {
        KnowledgeFields(spotID: spotID.uuidString, kind: kindRaw, sport: sportRaw, title: title, rider: rider,
                        when: when, url: url, seconds: seconds, authorID: authorID, authorName: authorName, createdAt: createdAt)
    }

    func apply(_ fields: KnowledgeFields) {
        if let uuid = UUID(uuidString: fields.spotID) { spotID = uuid }
        kindRaw = fields.kind
        sportRaw = fields.sport
        title = fields.title
        rider = fields.rider
        when = fields.when
        url = fields.url
        seconds = fields.seconds
        authorID = fields.authorID
        authorName = fields.authorName
        createdAt = fields.createdAt
    }
}

enum KnowledgeKind: String, CaseIterable, Identifiable, Codable {
    case abd, video
    var id: String { rawValue }

    var name: String {
        switch self {
        case .abd: "ABD"
        case .video: String(localized: "Video part")
        }
    }
}

/// Hodnoty zapisu pro iCloud (zaznam `Knowledge`). Bez databaze, kvuli testum.
struct KnowledgeFields: Codable, Equatable {
    var spotID = ""
    var kind = ""
    var sport = ""
    var title = ""
    var rider = ""
    var when = ""
    var url = ""
    var seconds = 0
    var authorID = ""
    var authorName = ""
    var createdAt = Date(timeIntervalSince1970: 0)

    var fingerprint: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.dateEncodingStrategy = .secondsSince1970
        return SyncHash.of((try? encoder.encode(self)) ?? Data())
    }

    func write(to record: CKRecord) {
        record["spotID"] = spotID
        record["kind"] = kind
        record["sport"] = sport
        record["title"] = title
        record["rider"] = rider
        record["when"] = when
        record["url"] = url
        record["seconds"] = Int64(seconds)
        record["authorID"] = authorID
        record["authorName"] = authorName
        record["createdAt"] = createdAt
    }

    init(spotID: String, kind: String, sport: String, title: String, rider: String, when: String, url: String,
         seconds: Int, authorID: String, authorName: String, createdAt: Date) {
        self.spotID = spotID
        self.kind = kind
        self.sport = sport
        self.title = title
        self.rider = rider
        self.when = when
        self.url = url
        self.seconds = seconds
        self.authorID = authorID
        self.authorName = authorName
        self.createdAt = createdAt
    }

    init(record: CKRecord) {
        spotID = record["spotID"] as? String ?? ""
        kind = record["kind"] as? String ?? KnowledgeKind.abd.rawValue
        sport = record["sport"] as? String ?? ""
        title = record["title"] as? String ?? ""
        rider = record["rider"] as? String ?? ""
        when = record["when"] as? String ?? ""
        url = record["url"] as? String ?? ""
        seconds = Int(record["seconds"] as? Int64 ?? 0)
        authorID = record["authorID"] as? String ?? ""
        authorName = record["authorName"] as? String ?? ""
        createdAt = record["createdAt"] as? Date ?? record.creationDate ?? Date()
    }
}

// MARK: - Odkaz na video

/// Odkaz na video: jen YouTube a Vimeo (jine weby nejde otevrit na case a casto chteji ucet).
/// Ciste vypocty, kvuli testum.
struct VideoLink: Equatable {
    enum Site: String { case youtube, vimeo }

    let site: Site
    /// YouTube id videa, nebo cislo videa na Vimeu.
    let id: String
    /// Vimeo: tajny kod u neverejneho videa (vimeo.com/123/abcdef).
    var hash: String? = nil
    /// Cas, ktery byl primo v odkazu (t=1m30s), jinak nil.
    var seconds: Int? = nil

    var siteName: String {
        switch site {
        case .youtube: "YouTube"
        case .vimeo: "Vimeo"
        }
    }

    enum Problem: Error, Equatable {
        case empty, notALink, otherSite(String), noVideo

        var message: String {
            switch self {
            case .empty: String(localized: "Paste a YouTube or Vimeo link.")
            case .notALink: String(localized: "That's not a link. Paste a YouTube or Vimeo link.")
            case .otherSite(let host): String(localized: "Only YouTube and Vimeo links. \(host) can't open a video at the right moment and often needs an account.")
            case .noVideo: String(localized: "This link doesn't point to one video. Open the video and copy its link.")
            }
        }
    }

    static func parse(_ text: String) -> VideoLink? {
        if case .success(let link) = check(text) { return link }
        return nil
    }

    /// Overi odkaz. Bere i odkaz bez https:// (youtu.be/abc).
    static func check(_ text: String) -> Result<VideoLink, Problem> {
        var raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return .failure(.empty) }
        if !raw.lowercased().hasPrefix("http://") && !raw.lowercased().hasPrefix("https://") { raw = "https://" + raw }
        guard let components = URLComponents(string: raw), let rawHost = components.host?.lowercased(), rawHost.contains(".") else {
            return .failure(.notALink)
        }
        let host = rawHost.hasPrefix("www.") ? String(rawHost.dropFirst(4)) : rawHost
        let path = components.path.split(separator: "/").map(String.init)
        let query = components.queryItems ?? []
        let time = timeInLink(query: query, fragment: components.fragment)

        switch host {
        case "youtu.be":
            guard let id = path.first, isYouTubeID(id) else { return .failure(.noVideo) }
            return .success(VideoLink(site: .youtube, id: id, seconds: time))
        case "youtube.com", "m.youtube.com", "music.youtube.com", "youtube-nocookie.com":
            if let v = query.first(where: { $0.name == "v" })?.value, isYouTubeID(v) {
                return .success(VideoLink(site: .youtube, id: v, seconds: time))
            }
            if path.count >= 2, ["shorts", "embed", "live", "v"].contains(path[0]), isYouTubeID(path[1]) {
                return .success(VideoLink(site: .youtube, id: path[1], seconds: time))
            }
            return .failure(.noVideo)
        case "vimeo.com", "player.vimeo.com":
            // vimeo.com/123, vimeo.com/123/abcdef, vimeo.com/channels/x/123, player.vimeo.com/video/123?h=abcdef
            guard let index = path.firstIndex(where: { Int($0) != nil }) else { return .failure(.noVideo) }
            var hash = query.first(where: { $0.name == "h" })?.value
            if hash == nil, index + 1 < path.count, path[index + 1].allSatisfy(\.isHexDigit) { hash = path[index + 1] }
            return .success(VideoLink(site: .vimeo, id: path[index], hash: hash, seconds: time))
        default:
            return .failure(.otherSite(siteLabel(host)))
        }
    }

    /// Odkaz, ktery video otevre na danem case (YouTube `t=`, Vimeo `#t=`).
    func url(at seconds: Int) -> URL? {
        let t = max(seconds, 0)
        switch site {
        case .youtube:
            return URL(string: "https://www.youtube.com/watch?v=\(id)" + (t > 0 ? "&t=\(t)s" : ""))
        case .vimeo:
            let base = "https://vimeo.com/\(id)" + (hash.map { "/\($0)" } ?? "")
            return URL(string: base + (t > 0 ? "#t=\(t)s" : ""))
        }
    }

    private static func isYouTubeID(_ text: String) -> Bool {
        text.count >= 6 && text.count <= 20 && text.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
    }

    private static func timeInLink(query: [URLQueryItem], fragment: String?) -> Int? {
        if let t = query.first(where: { $0.name == "t" || $0.name == "start" })?.value, let s = VideoTime.parse(t) { return s }
        if let fragment, fragment.hasPrefix("t="), let s = VideoTime.parse(String(fragment.dropFirst(2))) { return s }
        return nil
    }

    /// Citelny nazev webu do hlasky ("Instagram", jinak adresa).
    private static func siteLabel(_ host: String) -> String {
        let known = ["instagram.com": "Instagram", "instagr.am": "Instagram", "tiktok.com": "TikTok",
                     "facebook.com": "Facebook", "fb.watch": "Facebook", "x.com": "X", "twitter.com": "X"]
        for (domain, name) in known where host == domain || host.hasSuffix("." + domain) { return name }
        return host
    }
}

/// Cas ve videu: "1:30", "1:02:03", "90", "1m30s", "90s".
enum VideoTime {
    static func parse(_ text: String) -> Int? {
        let raw = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard !raw.isEmpty else { return nil }
        if raw.contains(":") {
            let parts = raw.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
            guard (2...3).contains(parts.count), parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isNumber) }) else { return nil }
            let numbers = parts.compactMap(Int.init)
            // Minuty a sekundy za dvojteckou maji nejvys 59.
            guard numbers.dropFirst().allSatisfy({ $0 < 60 }) else { return nil }
            return numbers.reduce(0) { $0 * 60 + $1 }
        }
        if raw.allSatisfy(\.isNumber) { return Int(raw) }
        // 1h2m3s, 1m30s, 90s
        var total = 0, number = "", sawUnit = false
        for ch in raw {
            if ch.isNumber { number.append(ch); continue }
            guard let value = Int(number) else { return nil }
            switch ch {
            case "h": total += value * 3600
            case "m": total += value * 60
            case "s": total += value
            default: return nil
            }
            number = ""
            sawUnit = true
        }
        guard number.isEmpty, sawUnit else { return nil }
        return total
    }

    /// "1:30", "1:02:03".
    static func format(_ seconds: Int) -> String {
        let s = max(seconds, 0)
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
}

// MARK: - Razeni podle sportu

enum KnowledgeOrder {
    /// Sporty se zapisy, moje sporty napred (hlavni prvni). Uvnitr sportu napred ABD, pak videa, nejnovejsi nahore.
    static func groups(_ items: [SpotKnowledge], mySports: [Sport]) -> [(Sport, [SpotKnowledge])] {
        Sport.ordered(mine: mySports).compactMap { sport in
            let list = items.filter { $0.sport == sport }.sorted {
                if $0.kind != $1.kind { return $0.kind == .abd }
                return $0.createdAt > $1.createdAt
            }
            return list.isEmpty ? nil : (sport, list)
        }
    }
}
