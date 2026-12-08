import Foundation
import CoreGraphics

/// Kratka videa ze spotu (od verze 1.1). Krystof: "Dal bych 8s a 720p. Bez zvuku a max 2 videa na spot.
/// Postav to rovnou pro verejnost." Video funguje jako fotka a jde stejnou cestou (poradi, iCloud, crew,
/// komunita, moderace). Vsechna pravidla na jednom miste, cista logika kvuli testum (`VideoRulesTests`).
///
/// Video je v seznamu fotek spotu (`Spot.photoIDs`) a pozna se podle id (`idPrefix`). Vedle videa je
/// v `PhotoStore` jako fotka jeho prvni snimek (plakat), takze vsude, kde se ukazuje fotka (nahledy, pin,
/// starsi verze appky), je videt aspon ten.
enum VideoRules {
    /// Nejdelsi video (sekundy). Delsi si jezdec zkrati v orezu na usek teto delky.
    static let maxDuration: Double = 8
    /// Kratsi strana videa nejvys (720p). Mensi video se nezvetsuje.
    static let maxShortSide: CGFloat = 720
    /// Nejvic videi u jednoho spotu (moje, crew i verejne).
    static let maxPerSpot = 2
    /// Snimku za sekundu nejvys (zpomalene video 120 / 240 fps by bylo zbytecne velke).
    static let maxFrameRate: Double = 30
    /// Datovy tok HEVC (bity za sekundu): 8 s je asi 1,5 MB. Verejna databaze ma malo mista.
    static let bitRate = 1_500_000
    /// Kolik snimku z videa zkontroluje filtr fotek pro komunitu.
    static let checkFrames = 4
    /// Zacatek id videa (fotky maji jen UUID).
    static let idPrefix = "video-"
    /// Pripona souboru videa v telefonu.
    static let fileExtension = "mp4"

    // MARK: Id a soubory

    static func isVideo(_ id: String) -> Bool { id.hasPrefix(idPrefix) }

    static func newID() -> String { idPrefix + UUID().uuidString }

    /// Soubor je video (podle pripony), treba docasny orezany klip pri pridani spotu.
    static func isVideoFile(_ url: URL) -> Bool {
        ["mp4", "mov", "m4v"].contains(url.pathExtension.lowercased())
    }

    // MARK: Limit 2 videa na spot

    static func count(_ ids: [String]) -> Int { ids.filter(isVideo).count }

    /// Kolik videi se jeste vejde ke spotu.
    static func remaining(existing: [String]) -> Int { max(maxPerSpot - count(existing), 0) }

    /// Nove polozky ke spotu: fotky vsechny, videa jen do limitu (v poradi). Co se nevejde, je v `dropped`.
    static func limit(existing: [String], adding: [String], isVideo: (String) -> Bool = isVideo) -> (accepted: [String], dropped: [String]) {
        var free = max(maxPerSpot - existing.filter(isVideo).count, 0)
        var accepted: [String] = [], dropped: [String] = []
        for item in adding {
            if isVideo(item) {
                if free > 0 { accepted.append(item); free -= 1 } else { dropped.append(item) }
            } else {
                accepted.append(item)
            }
        }
        return (accepted, dropped)
    }

    // MARK: Orez a export

    /// Delsi video se musi zkratit (mala rezerva na zaokrouhleni delky z galerie).
    static func needsTrim(duration: Double) -> Bool { duration > maxDuration + 0.05 }

    /// Zacatek useku v orezu: okno `maxDuration` cele uvnitr videa.
    static func clampStart(_ start: Double, duration: Double) -> Double {
        let latest = max(duration - maxDuration, 0)
        guard start.isFinite else { return 0 }
        return min(max(start, 0), latest)
    }

    /// Usek videa, ktery se ulozi (sekundy od zacatku).
    static func window(start: Double, duration: Double) -> ClosedRange<Double> {
        let from = clampStart(start, duration: duration)
        return from...min(from + maxDuration, max(duration, from))
    }

    /// Velikost vysledneho videa: kratsi strana nejvys 720, pomer stran zustava, sude rozmery (kodek),
    /// nikdy se nezvetsuje. `natural` uz po otoceni (na vysku je vyssi nez sirsi).
    static func outputSize(natural: CGSize) -> CGSize {
        let width = abs(natural.width), height = abs(natural.height)
        guard width > 0, height > 0 else { return .zero }
        let scale = min(1, maxShortSide / min(width, height))
        func even(_ value: CGFloat) -> CGFloat { max(2, (value * scale / 2).rounded() * 2) }
        return CGSize(width: even(width), height: even(height))
    }

    /// Nechat snimek? Pri vic nez 30 snimcich za sekundu se ty navic vynechaji (mala tolerance na casovani).
    static func keepsFrame(time: Double, lastKept: Double?) -> Bool {
        guard let lastKept else { return true }
        return time - lastKept >= 1 / maxFrameRate - 0.002
    }

    /// Delka videa jako "0:08".
    static func durationText(_ seconds: Double) -> String {
        let total = max(Int(seconds.rounded()), 0)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Poloha z metadat videa (ISO 6709, treba "+50.0875+014.4213+000.000/"). Jen na zalozeni spotu
    /// z videa ze souboru (v galerii je poloha u videa primo), do ulozeneho videa se nedostane.
    static func parseISO6709(_ text: String) -> (latitude: Double, longitude: Double)? {
        var numbers: [Double] = []
        var current = ""
        for char in text {
            if char == "+" || char == "-" || char == "/" {
                if let value = Double(current) { numbers.append(value) }
                current = char == "/" ? "" : String(char)
            } else {
                current.append(char)
            }
        }
        if let value = Double(current) { numbers.append(value) }
        guard numbers.count >= 2, abs(numbers[0]) <= 90, abs(numbers[1]) <= 180 else { return nil }
        return (numbers[0], numbers[1])
    }

    // MARK: Filtr pro komunitu

    /// Kdy v useku videa vzit snimky na kontrolu: rovnomerne, ne uplne na kraji.
    static func sampleTimes(duration: Double, count: Int = checkFrames) -> [Double] {
        guard duration > 0, count > 0 else { return [] }
        return (0..<count).map { (Double($0) + 0.5) / Double(count) * duration }
    }

    /// Vysledek videa ze snimku. Radsi nechat projit nez zablokovat spot: blok jen kdyz vsechny snimky
    /// vypadaji jako ne-spot, jeden podezrely snimek = sporne (moderator se podiva). Lidi ve videu jsou
    /// normalni (jezdec dela trik), proto `people` video nezastavi; obliceje se rozmazou (`FaceBlur`).
    static func combine(_ verdicts: [PhotoVerdict]) -> PhotoVerdict {
        func relevant(_ reason: PhotoBlockReason?) -> PhotoBlockReason? { reason == .people ? nil : reason }
        let blocked = verdicts.compactMap { relevant($0.reason) }
        let unsure = verdicts.compactMap { relevant($0.unsureReason) }
        guard !verdicts.isEmpty else { return .ok }
        if blocked.count == verdicts.count, let reason = mostCommon(blocked) { return .blocked(reason) }
        if let reason = mostCommon(blocked + unsure) { return .unsure(reason) }
        return .ok
    }

    private static func mostCommon(_ reasons: [PhotoBlockReason]) -> PhotoBlockReason? {
        var counts: [PhotoBlockReason: Int] = [:]
        for reason in reasons { counts[reason, default: 0] += 1 }
        // Pri shode prvni podle poradi v seznamu (stabilni vysledek).
        return reasons.first { counts[$0] == counts.values.max() }
    }
}
