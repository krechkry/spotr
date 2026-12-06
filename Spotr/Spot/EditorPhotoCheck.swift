import UIKit

/// Filtr fotek i pro fotky pridane v Upravit (od 2026-12-06). Krystof pridal k hotovemu spotu kresbu
/// rukou a prosla bez otazky. Stejna pravidla (`PhotoGate`, `PhotoCheckRules`) a stejna otazka
/// (`NotSpotSheet`) jako pri pridani spotu: Odebrat fotku, nebo Pridat jen pro me.
enum EditorPhotoRule {
    /// Ptat se jen u spotu, ktery muze byt verejny: muj a ne v crew.
    /// Crew spot ani cizi verejny spot do komunity moji fotku nikdy neposle.
    static func shouldAsk(isCommunity: Bool, inCrew: Bool) -> Bool {
        !isCommunity && !inCrew
    }

    /// Co se stane s nove vybranymi fotkami podle odpovedi.
    struct Outcome: Equatable {
        /// Do upravy (v poradi vyberu).
        var added: [String]
        /// Odebrat: soubory pryc.
        var discarded: [String]
        /// "Pridat jen pro me": zustanou u spotu, do komunity nepujdou.
        var keptPrivate: [String]
    }

    /// - Parameters:
    ///   - saved: nove ulozene fotky v poradi vyberu.
    ///   - blocked: ty z nich, ktere nevypadaji jako spot.
    ///   - keepPrivate: odpoved "Pridat jen pro me" (jinak "Odebrat fotku").
    static func resolve(saved: [String], blocked: Set<String>, keepPrivate: Bool) -> Outcome {
        if keepPrivate {
            return Outcome(added: saved, discarded: [], keptPrivate: saved.filter(blocked.contains))
        }
        return Outcome(added: saved.filter { !blocked.contains($0) }, discarded: saved.filter(blocked.contains), keptPrivate: [])
    }

    /// Pri Ulozit: fotky "jen pro me", ktere v uprave zustaly, se pridaji k soukromym fotkam spotu
    /// (`Spot.privatePhotoIDs`, synchronizace zverejnenych spotu je nenahraje). Bez dvojic.
    static func privatePhotos(existing: [String], keptPrivate: [String], photoIDs: [String]) -> [String] {
        var result = existing
        for id in keptPrivate where photoIDs.contains(id) && !result.contains(id) { result.append(id) }
        return result
    }
}

/// Otazka "Tohle nevypada jako spot" v Upravit: nove fotky a ktere z nich nevypadaji jako spot.
struct EditorNotSpot: Identifiable {
    let id = UUID()
    let saved: [PhotoImport.Saved]
    let blocked: [(id: String, reason: PhotoBlockReason)]

    var content: NotSpotContent {
        NotSpotContent(editing: blocked.map { PhotoStore.load($0.id, .thumb) }, reason: blocked.first?.reason ?? .home)
    }
}
