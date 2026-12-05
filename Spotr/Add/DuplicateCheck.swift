import Foundation

/// Je novy spot duplicita? Cista logika bez UI (testy v `DuplicateCheckTests`).
///
/// Krystof (2026-12-02): "Potrebujeme aby appka chytla duplicitni spoty. Prave jsem pridal identicky
/// spot na identicke misto a dokonce ze stejne fotky." Pri pridani se proto hledaji:
/// - spoty do 40 m od pinu (moje i verejne od ostatnich, co telefon ma),
/// - spoty se stejnou fotkou (otisk obrazku `dHash`), i dal od pinu.
enum DuplicateCheck {
    /// Okruh kolem pinu. GPS fotky byva mimo i 15 m, pin se doladuje rucne a dve fotky jedne prekazky
    /// jsou az 30 m od sebe (`PhotoGrouper`). 40 m chyti stejny spot a jen obcas souseda vedle.
    static let radius: Double = 40
    /// Skatepark a pumptrack (od 2026-12-05): park je velky a pin muze byt kdekoli v nem, okruh 150 m.
    /// Plati jen kdyz je park novy spot i ten existujici, at street spot vedle parku nedostane otazku.
    static let parkRadius: Double = 150

    /// Okruh pro dvojici spotu.
    static func radius(newIsPark: Bool, existingIsPark: Bool) -> Double {
        newIsPark && existingIsPark ? parkRadius : radius
    }
    /// Do takove vzdalenosti se dva spoty povazuji za "skoro jiste totez" i bez stejne fotky
    /// (stejne jako duplicity pri importu, `DuplicateFinder`).
    static let likelyRadius: Double = DuplicateFinder.radius
    /// Stejna fotka se hleda u spotu do 3 km od mista pridani (dal by to bylo pocitani zbytecne).
    static let samePhotoArea: Double = 3000
    /// Otisky lisici se nejvic v tolika bitech z 64 jsou stejna fotka (prepocitana, zmensena, jinak
    /// zkomprimovana). Ruzne fotky se lisi zhruba v polovine bitu.
    static let samePhotoBits = 8
    /// Nejvic tolik kandidatu v nabidce.
    static let maxCandidates = 3

    struct Existing {
        let id: UUID
        let latitude: Double
        let longitude: Double
        /// Otisky fotek spotu (jen ty, ktere jdou spocitat).
        var hashes: [UInt64] = []
        /// Skatepark nebo pumptrack (vetsi okruh, `parkRadius`).
        var isPark = false
    }

    struct Candidate: Equatable {
        let id: UUID
        let meters: Double
        /// Nektera nova fotka je stejna jako fotka tohoto spotu.
        let samePhoto: Bool

        /// Skoro jiste stejny spot: stejna fotka nebo do 25 m. Jinak jen "neni to tenhle?".
        var isLikely: Bool { samePhoto || meters <= DuplicateCheck.likelyRadius }
    }

    /// Kandidati na duplicitu pro novy spot na `lat`, `lon` s otisky novych fotek `hashes`.
    /// Napred stejna fotka, pak podle vzdalenosti. `ignoring` = spoty, ktere uz uzivatel odmitl.
    /// `newIsPark` = novy spot je skatepark nebo pumptrack (u parku okruh 150 m, `parkRadius`).
    static func candidates(
        latitude lat: Double, longitude lon: Double, hashes: [UInt64], among existing: [Existing],
        ignoring: Set<UUID> = [], limit: Int = maxCandidates, newIsPark: Bool = false
    ) -> [Candidate] {
        let mine = hashes.filter(isUsable)
        var found: [Candidate] = []
        for e in existing where !ignoring.contains(e.id) {
            let d = GeoMath.meters(lat, lon, e.latitude, e.longitude)
            let same = d <= samePhotoArea && e.hashes.contains { theirs in
                isUsable(theirs) && mine.contains { distance($0, theirs) <= samePhotoBits }
            }
            if d <= radius(newIsPark: newIsPark, existingIsPark: e.isPark) || same { found.append(Candidate(id: e.id, meters: d, samePhoto: same)) }
        }
        found.sort { a, b in a.samePhoto != b.samePhoto ? a.samePhoto : a.meters < b.meters }
        return Array(found.prefix(limit))
    }

    /// Spoty, u kterych ma smysl pocitat otisky fotek (do 3 km od mista).
    static func inSamePhotoArea(_ e: Existing, latitude: Double, longitude: Double) -> Bool {
        GeoMath.meters(latitude, longitude, e.latitude, e.longitude) <= samePhotoArea
    }

    // MARK: Otisk obrazku

    /// Pocet ruznych bitu dvou otisku.
    static func distance(_ a: UInt64, _ b: UInt64) -> Int { (a ^ b).nonzeroBitCount }

    /// Rovnomerna plocha (cerna, bila fotka) ma otisk skoro same nuly nebo jednicky a "shodovala" by se
    /// se vsim podobnym. Takovy otisk se nepouziva.
    static func isUsable(_ hash: UInt64) -> Bool {
        let ones = hash.nonzeroBitCount
        return ones >= 4 && ones <= 60
    }

    /// Rozdilovy otisk (dHash) z obrazku zmenseneho na 9 x 8 bodu v odstinech sedi (radek po radku).
    /// Bit = bod je svetlejsi nez soused vpravo. Vydrzi zmenseni, prepocitani i jinou kompresi.
    static func dHash(gray: [UInt8]) -> UInt64? {
        guard gray.count == 72 else { return nil }
        var hash: UInt64 = 0
        var bit: UInt64 = 1
        for y in 0..<8 {
            for x in 0..<8 {
                if gray[y * 9 + x] > gray[y * 9 + x + 1] { hash |= bit }
                bit <<= 1
            }
        }
        return hash
    }
}
