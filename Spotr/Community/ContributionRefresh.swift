import Foundation

/// Kdy znovu spocitat moje body, level a misto v zebricku po nahravani do komunity (od 2026-12-07).
///
/// Hromadne nahrani (stovky spotu z importu) jde spot po spotu a trva i minuty. Body se driv prepocitaly
/// jen pri spusteni appky a pri otevreni nebo stazeni zebricku, takze kamosovi naskakovaly jen po swipu.
/// Ted se po nahranem spotu pocka na chvili klidu (`quiet`), ale pri dlouhem nahravani nejdyl `maxWait`
/// od prvni zmeny, at body pribyvaji i behem nahravani. Po konci kola se prepocita brzy (`afterRound`)
/// a jeste jednou za `settle`: CloudKit nove zaznamy v dotazech ukaze az za chvili.
enum ContributionRefreshRule {
    /// Klid po posledni zmene, nez se body prepocitaji.
    static let quiet: TimeInterval = 8
    /// Nejdelsi cekani od prvni neprepocitane zmeny (pri nepretrzitem nahravani).
    static let maxWait: TimeInterval = 45
    /// Prodleva po konci kola nahravani (uz nic dalsiho neprijde).
    static let afterRound: TimeInterval = 3
    /// Druhy prepocet po konci kola (CloudKit indexuje nove zaznamy se zpozdenim).
    static let settle: TimeInterval = 20
}

/// Stav cekani na prepocet bodu. Cista logika bez casovacu, testy `ContributionRefreshTests`.
struct ContributionRefreshTimer: Equatable {
    /// Prvni zmena od posledniho prepoctu.
    private(set) var firstChange: Date?
    /// Posledni zmena.
    private(set) var lastChange: Date?
    /// Po prepoctu pustit jeste jeden (`settle`), protoze skoncilo kolo nahravani.
    private(set) var followUp = false

    /// Neco se nahralo (`roundFinished`: skoncilo cele kolo). Vrati, kdy prepocitat.
    mutating func changed(at now: Date, roundFinished: Bool = false) -> Date {
        let first = firstChange ?? now
        firstChange = first
        lastChange = now
        if roundFinished { followUp = true }
        let wait = roundFinished ? ContributionRefreshRule.afterRound : ContributionRefreshRule.quiet
        let fire = min(now.addingTimeInterval(wait), first.addingTimeInterval(ContributionRefreshRule.maxWait))
        return max(now, fire)
    }

    /// Prepocet se pustil. Vrati prodlevu druheho prepoctu po konci kola (jinak nil).
    mutating func fired() -> TimeInterval? {
        let again = followUp
        self = ContributionRefreshTimer()
        return again ? ContributionRefreshRule.settle : nil
    }

    /// Ceka se na prepocet.
    var isWaiting: Bool { firstChange != nil }
}

/// Otevreny zebricek: kdy znovu nacist seznam a co ukazat nahore (od 2026-12-07).
enum LeaderboardRefresh {
    /// Seznam se nacte znovu, kdyz se dokoncil novy prepocet mych bodu (cislo verze se zvysilo).
    static func shouldReload(shown: Int, current: Int) -> Bool { current > shown }

    /// Radek "Nahrava se, zbyva N" nad body: jen kdyz neco ceka na nahrani.
    static func showsUploading(backlog: Int) -> Bool { backlog > 0 }
}
