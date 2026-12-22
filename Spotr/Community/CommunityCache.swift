import Foundation

// Mezipamet cizich verejnych spotu v telefonu (od verze 1.2, 2026-12-19). Cista logika, testy `CommunityCacheTests`.
//
// Tester buildu 45: aplikace mela 1 GB dat, sekala se a cizi spoty se nenacitaly. Cizi spoty a jejich fotky
// se do te doby ukladaly navzdy (mazaly se jen, kdyz zmizely ze stazene dlazdice). Kazde stazeni dlazdice
// navic prepsalo vsechny spoty v ni i beze zmeny a kazde ulozeni spustilo kolo zverejnovani, ktere pro
// kazdy muj verejny spot nacetlo celou databazi (stovky spotu = minuty zaseknuteho telefonu).
// Napojeni je v `CommunityCacheSync.swift`.

/// Kdy se ktera dlazdice komunity naposled stahla (geohash -> datum). Jen v telefonu (UserDefaults).
struct TileVisits: Equatable {
    static let key = "community.tileVisits"

    private(set) var dates: [String: Date] = [:]

    init(_ dates: [String: Date] = [:]) { self.dates = dates }

    mutating func record(_ tiles: some Sequence<String>, at date: Date) {
        for tile in tiles where !tile.isEmpty { dates[tile] = date }
    }

    mutating func forget(_ tiles: some Sequence<String>) {
        for tile in tiles { dates[tile] = nil }
    }

    func encoded() -> [String: Double] { dates.mapValues(\.timeIntervalSince1970) }

    static func decode(_ value: Any?) -> TileVisits {
        guard let raw = value as? [String: Double] else { return TileVisits() }
        return TileVisits(raw.mapValues { Date(timeIntervalSince1970: $0) })
    }
}

/// Co z mezipameti komunity smazat. Smaze se jen to, co jde kdykoli stahnout znovu z verejne databaze.
enum CommunityCacheRule {
    /// Dlazdice, kterou jezdec 30 dni nevidel, z telefonu zmizi (pri navratu se stahne znovu).
    static let maxAge: TimeInterval = 30 * 86_400
    /// Nejvic tolik naposled videnych oblasti (dlazdice asi 39 x 20 km, z dalky i vetsi). Zbytek pryc, i kdyz
    /// je cerstvy. Od 1.2.1 se z dalky stahuje cely vyrez (cela CR asi 230 dlazdic), proto vic nez drive 40.
    /// Co je zrovna videt, se nemaze nikdy (`keepTiles`).
    static let maxTiles = 500
    /// Uklid nejvys jednou za tolik (pri spusteni, po prvnim stazeni dlazdic).
    static let interval: TimeInterval = 86_400

    /// Cizi spot v mezipameti, jen hodnoty pro rozhodnuti.
    struct Item: Equatable {
        let id: UUID
        let geohash: String
        /// Spot patri k necemu mojemu: je v mem seznamu nebo crew, mam u nej hodnoceni, street knowledge,
        /// navrh upravy, poslanou fotku, nebo ma fotku z mojeho telefonu. Takovy spot zustava.
        let isProtected: Bool
    }

    /// Dlazdice, ktere zustanou: videne za poslednich 30 dni, nejvys `maxTiles` nejnovejsich.
    static func keptTiles(_ visits: TileVisits, now: Date) -> Set<String> {
        let fresh = visits.dates.filter { now.timeIntervalSince($0.value) <= maxAge }
        let newest = fresh.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(maxTiles)
        return Set(newest.map(\.key))
    }

    /// Cizi spoty ke smazani: v dlazdici, ktera nezustava (i v nikdy nezapsane, treba z doby pred touto
    /// verzi), a nechranene. `keepTiles` navic: oblasti aktualniho vyrezu mapy. Oblast muze byt i hrubsi
    /// (kratsi geohash), pak zustava vsechno v ni.
    static func evict(_ items: [Item], visits: TileVisits, now: Date, keepTiles: Set<String> = []) -> [UUID] {
        let kept = keptTiles(visits, now: now).union(keepTiles)
        return items.filter { !$0.isProtected && !Geohash.isCovered($0.geohash, by: kept) }.map(\.id)
    }

    /// Vsechno nechranene (tlacitko Vycistit mezipamet komunity v menu > Ucet).
    static func evictAll(_ items: [Item]) -> [UUID] {
        items.filter { !$0.isProtected }.map(\.id)
    }

    /// Fotky smazanych spotu, ktere nepouziva zadny spot, ktery zustava (stejne id fotky u dvou spotu).
    static func photosToDelete(evicted: [[String]], kept: some Sequence<String>) -> [String] {
        let keep = Set(kept)
        var seen = Set<String>()
        var result: [String] = []
        for id in evicted.joined() where !keep.contains(id) && seen.insert(id).inserted {
            result.append(id)
        }
        return result
    }

    /// Je cas na uklid (naposled pred vic nez `interval`, nebo jeste nikdy).
    static func isDue(lastRun: Date?, now: Date) -> Bool {
        guard let lastRun else { return true }
        return now.timeIntervalSince(lastRun) >= interval || now < lastRun
    }
}

extension PublishRound {
    /// Muj verejny spot, jak je v telefonu, jen hodnoty pro rychlou kontrolu v kole zverejnovani.
    struct Snapshot: Equatable {
        var photoIDs: [String]
        var publishedPhotoIDs: [String]
        var privatePhotoIDs: [String]
        var geohash: String
        /// Dlazdice podle polohy spotu (`Geohash.encode`).
        var tile: String
        var reviewRaw: String
        /// Otisk naposled nahrane verze (`Spot.publicFingerprint`).
        var uploadedFingerprint: String
        /// Otisk verze, ktera by se nahrala ted (`PublicSpotFields.make(...).fingerprint`).
        var currentFingerprint: String
        /// Spot ma fotky ve fronte moderatora (prebite filtrem).
        var hasPhotoChecks: Bool
    }

    /// Spot je ve verejne databazi aktualni a kolo zverejnovani s nim nema co delat (od 2026-12-19).
    /// Pak se preskoci bez cteni z databaze: drive se kazdy verejny spot v kazdem kole cetl nekolikrat
    /// a stovky spotu zasekly telefon na minuty. Kdyz je pochybnost, vraci false (projde se cely).
    /// - Parameters:
    ///   - exists: fotka je v telefonu (`PhotoStore.exists`).
    ///   - isRejected: fotka neprosla moderaci (`Community.isPhotoRejected`).
    static func isUpToDate(_ s: Snapshot, exists: (String) -> Bool, isRejected: (String) -> Bool) -> Bool {
        guard !s.hasPhotoChecks, s.geohash == s.tile, s.reviewRaw != ReviewState.check.rawValue,
              !s.uploadedFingerprint.isEmpty, s.uploadedFingerprint == s.currentFingerprint else { return false }
        let published = Set(s.publishedPhotoIDs), privateIDs = Set(s.privatePhotoIDs)
        // Nova fotka k nahrani (stejne podminky jako `syncPublishedSpot`).
        let newPhoto = s.photoIDs.contains { !published.contains($0) && !privateIDs.contains($0) && !isRejected($0) && exists($0) }
        if newPhoto { return false }
        return photosToRemove(published: s.publishedPhotoIDs, photoIDs: s.photoIDs, isRejected: isRejected).isEmpty
    }
}

/// Kolik mista appka v telefonu zabira (menu > Ucet, od 2026-12-19). Jen soucty, nic se nikam neposila.
struct StorageUsage: Equatable {
    /// Moje fotky a videa (a fotky crew a z iCloudu).
    var myPhotos: Int64 = 0
    /// Fotky a videa cizich verejnych spotu (stazene, jdou kdykoli znovu).
    var communityPhotos: Int64 = 0
    /// Pocet cizich spotu v mezipameti.
    var communitySpots = 0
    /// Databaze spotu (SwiftData).
    var database: Int64 = 0
    /// Mezipamet systemu a docasne soubory (iCloud, vyskova mapa), iOS je pri nedostatku mista maze sam.
    var caches: Int64 = 0
    /// Vsechno dohromady (cela slozka appky).
    var total: Int64 = 0

    /// Zbytek (nastaveni, profil, crew obrazky, iCloud stav...).
    var other: Int64 { max(0, total - myPhotos - communityPhotos - database - caches) }

    /// Id fotky ze jmena souboru v `PhotoStore.folder` ("<id>.jpg", "<id>-thumb.jpg", "<id>-public.jpg",
    /// "<id>-public-thumb.jpg", video "<id>.<pripona>", plakat videa je fotka se stejnym id).
    static func photoID(fromFileName name: String) -> String? {
        guard let dot = name.lastIndex(of: ".") else { return nil }
        var base = String(name[..<dot])
        for suffix in ["-public-thumb", "-thumb", "-public"] where base.hasSuffix(suffix) {
            base.removeLast(suffix.count)
            break
        }
        return base.isEmpty ? nil : base
    }
}
