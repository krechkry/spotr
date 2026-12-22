import Foundation
import SwiftData
import UIKit

/// Uklid mezipameti komunity a mereni mista v telefonu (od 2026-12-19). Pravidla v `CommunityCache.swift`.
///
/// - Kazde uspesne stazeni dlazdice si zapamatuje datum (`TileVisits`).
/// - Jednou denne po prvnim stazeni dlazdic se smazou cizi spoty z dlazdic, ktere jezdec 30 dni nevidel
///   (a nad 40 naposled videnych), i s jejich fotkami, hodnocenimi a street knowledge od ostatnich.
///   Prvni uklid po aktualizaci smaze i vsechnu starou mezipamet (dlazdice bez data).
/// - Nikdy se nemaze muj spot, crew spot ani cizi spot, ke kteremu mam neco svoje (`protectedSpotIDs`).
extension Community {
    private static let lastCleanKey = "community.cacheCleanedAt"

    /// Dlazdice se prave stahly: zapamatovat si kdy (pro uklid).
    func recordTileVisits(_ tiles: [String]) {
        tileVisits.record(tiles, at: Date())
        UserDefaults.standard.set(tileVisits.encoded(), forKey: TileVisits.key)
    }

    /// Uklid jednou denne, po prvnim uspesnem stazeni dlazdic (dlazdice aktualniho vyrezu jsou uz zapsane).
    func cleanCacheIfDue() {
        let last = UserDefaults.standard.object(forKey: Self.lastCleanKey) as? Date
        guard CommunityCacheRule.isDue(lastRun: last, now: Date()) else { return }
        UserDefaults.standard.set(Date(), forKey: Self.lastCleanKey)
        let removed = cleanCache(all: false)
        if removed > 0 { print("Community cache: removed \(removed) old spots") }
    }

    /// Smaze cizi spoty z mezipameti (stare, nebo s `all` vsechny krome aktualniho vyrezu) a vrati jejich pocet.
    /// Spoty ani fotky z aktualniho vyrezu mapy se nemazou (karta muze byt otevrena).
    @discardableResult
    func cleanCache(all: Bool, now: Date = Date()) -> Int {
        guard let context else { return 0 }
        let cached = (try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { $0.isCommunity }))) ?? []
        guard !cached.isEmpty else { return 0 }
        let protected = protectedSpotIDs(in: context)
        let items = cached.map { spot in
            CommunityCacheRule.Item(id: spot.id, geohash: spot.geohash,
                                    isProtected: protected.contains(spot.id) || spot.photoIDs.contains(where: Self.isMyPhoto))
        }
        let visible = lastVisibleTiles
        let evictIDs: [UUID]
        if all {
            evictIDs = CommunityCacheRule.evictAll(items.filter { !Geohash.isCovered($0.geohash, by: visible) })
        } else {
            evictIDs = CommunityCacheRule.evict(items, visits: tileVisits, now: now, keepTiles: visible)
        }
        let evict = Set(evictIDs)
        guard !evict.isEmpty else { return 0 }

        var evictedPhotos: [[String]] = []
        var keptPhotos: [String] = []
        for spot in cached {
            if evict.contains(spot.id) {
                evictedPhotos.append(spot.photoIDs)
                context.delete(spot)
            } else {
                keptPhotos += spot.photoIDs
            }
        }
        // Moje a crew spoty: jejich fotky zustavaji vzdy (stejne id fotky by melo byt jen u jednoho spotu).
        let own = (try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { !$0.isCommunity }))) ?? []
        for spot in own { keptPhotos += spot.photoIDs }
        // Hodnoceni a street knowledge od ostatnich u smazanych spotu (moje u nich nejsou, takove spoty jsou chranene).
        let me = myID
        for rating in (try? context.fetch(FetchDescriptor<SpotRating>())) ?? []
        where evict.contains(rating.spotID) && rating.zone == .community && !Self.isMine(rating.authorID, me: me) {
            context.delete(rating)
        }
        for item in (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? []
        where evict.contains(item.spotID) && item.zone == .community && !Self.isMine(item.authorID, me: me) {
            context.delete(item)
        }
        saveCache(context)
        let kept = CommunityCacheRule.keptTiles(tileVisits, now: now).union(visible)
        tileVisits.forget(tileVisits.dates.keys.filter { !kept.contains($0) })
        UserDefaults.standard.set(tileVisits.encoded(), forKey: TileVisits.key)
        // Smazane dlazdice se pri navratu stahnou znovu (ne az za 5 minut).
        forgetFetchedTiles()
        let photos = CommunityCacheRule.photosToDelete(evicted: evictedPhotos, kept: keptPhotos)
        if !photos.isEmpty {
            Task.detached(priority: .utility) { PhotoStore.delete(photos) }
        }
        return evict.count
    }

    /// Ulozeni zmen jen v mezipameti komunity: `isSavingCache` rekne ostatnim (iCloud, zverejnovani, mesta),
    /// ze se jich to netyka. Notifikace `didSave` chodi na hlavnim vlakne hned behem `save()`.
    func saveCache(_ context: ModelContext) {
        guard context.hasChanges else { return }
        isSavingCache = true
        defer { isSavingCache = false }
        do {
            try context.save()
        } catch {
            print("Community cache save failed: \(error)")
        }
    }

    /// Cizi spoty, ke kterym mam neco svoje: v mem seznamu nebo crew, moje hodnoceni, street knowledge,
    /// navrh upravy nebo poslane fotky. Ty uklid nemaze.
    func protectedSpotIDs(in context: ModelContext) -> Set<UUID> {
        let me = myID
        var ids = Set(((try? context.fetch(FetchDescriptor<ListEntry>())) ?? []).map(\.spotID))
        ids.formUnion(((try? context.fetch(FetchDescriptor<SpotRating>())) ?? []).filter { Self.isMine($0.authorID, me: me) }.map(\.spotID))
        ids.formUnion(((try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? []).filter { Self.isMine($0.authorID, me: me) }.map(\.spotID))
        ids.formUnion(suggestions.keys.compactMap(UUID.init(uuidString:)))
        ids.formUnion(EditSuggestionCenter.shared.mine.map(\.spotID))
        return ids
    }

    private static func isMine(_ authorID: String, me: String) -> Bool {
        authorID.isEmpty || authorID == "me" || (!me.isEmpty && authorID == me)
    }

    /// Fotka vznikla v mem telefonu (pridana v appce nebo z importu), ne stazena z verejne databaze.
    private static func isMyPhoto(_ id: String) -> Bool {
        guard let fact = PhotoFacts.fact(id) else { return false }
        return fact.own == true || fact.imported == true
    }

    // MARK: - Misto v telefonu

    /// Kolik mista appka zabira (menu > Ucet). Soubory se prochazeji mimo hlavni vlakno.
    func measureStorage() async -> StorageUsage {
        var communityPhotos = Set<String>()
        var count = 0
        if let context {
            let cached = (try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { $0.isCommunity }))) ?? []
            count = cached.count
            for spot in cached { communityPhotos.formUnion(spot.photoIDs) }
        }
        let photos = communityPhotos, spots = count
        return await Task.detached(priority: .utility) { StorageUsage.measure(communityPhotoIDs: photos, communitySpots: spots) }.value
    }
}

extension StorageUsage {
    /// Projde slozky appky (mimo hlavni vlakno).
    static func measure(communityPhotoIDs: Set<String>, communitySpots: Int) -> StorageUsage {
        let fm = FileManager.default
        var usage = StorageUsage(communitySpots: communitySpots)
        for (url, size) in files(in: PhotoStore.folder) {
            if let id = photoID(fromFileName: url.lastPathComponent), communityPhotoIDs.contains(id) {
                usage.communityPhotos += size
            } else {
                usage.myPhotos += size
            }
        }
        let support = URL.applicationSupportDirectory
        let names = (try? fm.contentsOfDirectory(atPath: support.path)) ?? []
        for name in names where name.hasPrefix("default.store") {
            usage.database += files(in: support.appending(path: name)).reduce(0) { $0 + $1.1 }
        }
        usage.caches = total(URL.cachesDirectory) + total(fm.temporaryDirectory)
        usage.total = total(URL.homeDirectory)
        if let group = fm.containerURL(forSecurityApplicationGroupIdentifier: SharedInbox.appGroup) {
            usage.total += total(group)
        }
        return usage
    }

    private static func total(_ folder: URL) -> Int64 {
        files(in: folder).reduce(0) { $0 + $1.1 }
    }

    /// Soubory ve slozce (i v podslozkach) s velikosti na disku. Samotny soubor = jen on.
    private static func files(in folder: URL) -> [(URL, Int64)] {
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileSizeKey, .isRegularFileKey]
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: folder.path, isDirectory: &isDir) else { return [] }
        func size(_ url: URL) -> Int64? {
            guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isRegularFile == true else { return nil }
            return Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
        }
        guard isDir.boolValue else { return size(folder).map { [(folder, $0)] } ?? [] }
        guard let enumerator = fm.enumerator(at: folder, includingPropertiesForKeys: keys) else { return [] }
        var result: [(URL, Int64)] = []
        for case let url as URL in enumerator {
            if let s = size(url) { result.append((url, s)) }
        }
        return result
    }
}

#if DEBUG

/// Jen simulator (`-demoCacheFill <pocet>`): mezipamet komunity jako u jezdce, ktery mesic projizdi mapu.
/// Tolik vymyslenych cizich spotu po Evrope ve starych dlazdicich, kazdy se 2 "stazenymi" fotkami
/// (jako z verejne databaze, bez `PhotoFacts`), kazdy desaty v mem seznamu (chraneny). Zalozi se jednou.
@MainActor
enum DemoCacheFill {
    static let name = "Demo mezipamet"

    static func make(count: Int, in context: ModelContext) {
        let marker = "\(name) 0"
        let existing = (try? context.fetchCount(FetchDescriptor<Spot>(predicate: #Predicate { $0.name == marker }))) ?? 0
        guard existing == 0, let photo = photoData(), let thumb = photoData(size: CGSize(width: 300, height: 225)) else { return }
        let folder = FileManager.default.temporaryDirectory
        let fullFile = folder.appending(path: "demo-cache-full.jpg"), thumbFile = folder.appending(path: "demo-cache-thumb.jpg")
        try? photo.write(to: fullFile)
        try? thumb.write(to: thumbFile)
        let list = SpotList(name: "Demo mezipamet seznam")
        context.insert(list)
        var rng = DemoRandom(seed: 7)
        for i in 0..<count {
            let lat = 41 + rng.next() * 14, lon = -5 + rng.next() * 30
            let spot = Spot(name: "\(name) \(i)", type: .railFlat, latitude: lat, longitude: lon)
            spot.isCommunity = true
            spot.zone = .community
            spot.geohash = Geohash.encode(latitude: lat, longitude: lon)
            spot.addedByID = "_demoCache\(i % 9)"
            spot.addedByName = "Demo"
            spot.publishedAt = Date().addingTimeInterval(-Double(i % 90) * 86_400)
            var ids: [String] = []
            for _ in 0..<2 {
                let id = UUID().uuidString
                PhotoStore.replace(id, .full, with: fullFile)
                PhotoStore.replace(id, .thumb, with: thumbFile)
                ids.append(id)
            }
            spot.photoIDs = ids
            context.insert(spot)
            if i % 10 == 0 { context.insert(ListEntry(listID: list.id, spotID: spot.id)) }
        }
        try? context.save()
        print("DemoCacheFill: \(count) community spots with photos")
    }

    /// Sum v barvach, at ma JPEG velikost jako skutecna fotka (asi 0,5 MB na 1200 px).
    private static func photoData(size: CGSize = CGSize(width: 1200, height: 900)) -> Data? {
        let renderer = UIGraphicsImageRenderer(size: size, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }())
        var rng = DemoRandom(seed: UInt64(size.width))
        let image = renderer.image { ctx in
            for y in stride(from: 0, to: Int(size.height), by: 3) {
                for x in stride(from: 0, to: Int(size.width), by: 3) {
                    UIColor(hue: rng.next(), saturation: 0.5, brightness: 0.5 + rng.next() / 2, alpha: 1).setFill()
                    ctx.fill(CGRect(x: x, y: y, width: 3, height: 3))
                }
            }
        }
        return image.jpegData(compressionQuality: 0.8)
    }
}
#endif
