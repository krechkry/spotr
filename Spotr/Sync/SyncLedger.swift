import Foundation

/// Denicek synchronizace: co uz je v iCloudu a v jake podobe (otisk hodnot). Podle nej `CloudSync`
/// pozna zmeny v telefonu bez hacku v kazdem miste, kde se spot meni: porovna otisky a nahraje rozdily.
///
/// Klic = zona + jmeno zaznamu (`SyncRef.key`), hodnota = otisk. U fotky je hodnota id spotu,
/// ke kteremu patri (aby se fotka ze serveru nesmazala jen proto, ze jeji spot jeste nedorazil).
struct SyncLedger {
    private(set) var entries: [String: String] = [:]

    subscript(key: String) -> String? {
        get { entries[key] }
        set { entries[key] = newValue }
    }

    var keys: Dictionary<String, String>.Keys { entries.keys }

    mutating func removeZone(_ zone: SyncZone) {
        let prefix = zone.key + "|"
        entries = entries.filter { !$0.key.hasPrefix(prefix) }
    }

    mutating func removeAll() { entries = [:] }

    // MARK: Ulozeni do souboru

    static func load(from url: URL) -> SyncLedger {
        guard let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([String: String].self, from: data)
        else { return SyncLedger() }
        return SyncLedger(entries: entries)
    }

    func save(to url: URL) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

/// Rozdil mezi telefonem a denickem: co nahrat a co smazat. Ciste vypocty, kvuli testum.
enum SyncDiff {
    struct Item: Equatable {
        let ref: SyncRef
        let fingerprint: String
    }

    struct Result: Equatable {
        var save: [SyncRef] = []
        var delete: [SyncRef] = []
    }

    /// - Parameters:
    ///   - current: vsechno, co je ted v telefonu (klic -> polozka).
    ///   - ledger: co je v iCloudu.
    ///   - localSpots: spoty v telefonu (id spotu -> zona), kvuli fotkam.
    static func compute(current: [String: Item], ledger: SyncLedger, localSpots: [String: SyncZone]) -> Result {
        var result = Result()
        for (key, item) in current where ledger[key] != item.fingerprint {
            result.save.append(item.ref)
        }
        // Spoty, ktere v telefonu zmizely (smazane), aby sly smazat i jejich fotky.
        var deletedSpots = Set<String>()
        for key in ledger.keys where current[key] == nil {
            if let ref = SyncRef(key: key), let (kind, id) = SyncKind.parse(ref.recordName), kind == .spot {
                deletedSpots.insert(id)
            }
        }
        for key in ledger.keys where current[key] == nil {
            guard let ref = SyncRef(key: key), let (kind, _) = SyncKind.parse(ref.recordName) else { continue }
            if kind == .photo, let owner = ledger[key] {
                // Fotka bez spotu v telefonu: smazat jen kdyz se jeji spot smazal. Kdyz spot jeste
                // nedorazil ze serveru, fotka pocka.
                let spotGone = deletedSpots.contains(owner)
                let spotHere = localSpots[owner] != nil
                guard spotGone || spotHere else { continue }
            }
            result.delete.append(ref)
        }
        result.save.sort { $0.key < $1.key }
        result.delete.sort { $0.key < $1.key }
        return result
    }
}
