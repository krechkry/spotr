import Foundation

/// Zverejneni hotovych spotu z importu (od 2026-12-06, Krystof: varianta 1).
/// Import se sam nezverejni nikdy (jedna mapa muze mit stovky cizich spotu). Po importu se jednou nabidne
/// "Zverejnit N hotovych spotu?", jednou i u starych importu v telefonu a kdykoli rucne v Moje importy.
/// Ano = spoty dostanou `Spot.importPublishApproved` a zverejni se stejnou cestou jako vlastni
/// (`Community.publishReadySpots`: pravidla komunity, filtr fotek, rozmazani obliceju, anonymne podle nastaveni).
/// Ne = nic, spoty zustanou jen pro jezdce. Cista logika bez databaze, kvuli testum.
enum ImportPublishRule {
    /// Spot z importu jde nabidnout ke zverejneni: muj importovany, jeste neverejny, ne v crew (crew slouzi
    /// k neverejnemu sdileni, stejne jako u vlastnich spotu), ne odstraneny moderatorem a hotovy.
    static func isCandidate(isImport: Bool, isPublished: Bool, isCommunity: Bool, inCrew: Bool,
                            isRemoved: Bool, alreadyApproved: Bool, isReady: Bool) -> Bool {
        isImport && !isPublished && !isCommunity && !inCrew && !isRemoved && !alreadyApproved && isReady
    }

    /// Hotovy spot z importu (`SpotCompleteness.isReady`). Fotka, ktera se z mapy jeste stahuje, se pocita:
    /// hned po importu jsou fotky na ceste a spot se zverejni, az dorazi.
    static func isReady(name: String, hasPhoto: Bool, hasPhotoComing: Bool) -> Bool {
        SpotCompleteness(hasType: true, name: name, hasPhoto: hasPhoto || hasPhotoComing, note: "", hasBestTime: false).isReady
    }

    /// Nabidka po novem importu: jen kdyz je co zverejnit a tenhle import se jeste nenabizel.
    static func offersAfterImport(source: String, ready: Int, offered: Set<String>) -> Bool {
        ready > 0 && !source.isEmpty && !offered.contains(source)
    }

    /// Jednorazova nabidka u starych importu (pri spusteni): vsechny importy, ktere maji hotove spoty
    /// a jeste se nenabizely, v jedne otazce. Nil = nic nenabizet.
    static func launchOffer(readyBySource: [String: Int], offered: Set<String>) -> (sources: [String], count: Int)? {
        let open = readyBySource.filter { $0.value > 0 && !$0.key.isEmpty && !offered.contains($0.key) }
        guard !open.isEmpty else { return nil }
        return (open.keys.sorted(), open.values.reduce(0, +))
    }
}

/// Ktere importy uz nabidku dostaly (jmena zdroju, `Spot.importSource`). Jen v telefonu.
/// Nabidka se ukaze jednou na import, at Ano i Teď ne, pak uz jen rucne v Moje importy.
enum ImportPublishMemory {
    private static let key = "import.publishOffered"

    static var offered: Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: key) ?? [])
    }

    static func markOffered(_ sources: [String]) {
        UserDefaults.standard.set(Array(offered.union(sources)).sorted(), forKey: key)
    }

    #if DEBUG
    /// `-importPublishOffer`: nabidka se ukaze znovu (zkouseni v simulatoru).
    static func forgetAll() { UserDefaults.standard.removeObject(forKey: key) }
    #endif

    /// Prejmenovany import si nabidku pamatuje pod novym jmenem.
    static func rename(_ old: String, to new: String) {
        var set = offered
        guard set.remove(old) != nil else { return }
        set.insert(new)
        UserDefaults.standard.set(Array(set).sorted(), forKey: key)
    }
}
