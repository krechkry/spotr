import UIKit

/// Filtr fotek i pro fotky pridane v Upravit (od 2026-12-06). Krystof pridal k hotovemu spotu kresbu
/// rukou a prosla bez otazky. Stejna pravidla (`PhotoGate`, `PhotoCheckRules`) a stejna otazka
/// (`NotSpotSheet`) jako pri pridani spotu: Odebrat fotku, Pridat jen pro me, nebo od verze 1.2
/// Je to spot, poslat ke schvaleni (`PhotoOverrule`).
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
        /// "Je to spot, poslat ke schvaleni": zustanou u spotu, do komunity pujdou jako sporne (`PhotoFacts.markOverruled`).
        var overruled: [String] = []
    }

    /// Odpoved v otazce "Tohle nevypada jako spot".
    enum Answer: Equatable {
        /// Odebrat fotku (u ciziho spotu: neposilat).
        case remove
        /// Pridat jen pro me.
        case keepPrivate
        /// Je to spot, poslat ke schvaleni (od verze 1.2).
        case overrule
    }

    /// - Parameters:
    ///   - saved: nove ulozene fotky v poradi vyberu.
    ///   - blocked: ty z nich, ktere nevypadaji jako spot.
    ///   - keepPrivate: odpoved "Pridat jen pro me" (jinak "Odebrat fotku").
    static func resolve(saved: [String], blocked: Set<String>, keepPrivate: Bool) -> Outcome {
        resolve(saved: saved, blocked: blocked, answer: keepPrivate ? .keepPrivate : .remove)
    }

    static func resolve(saved: [String], blocked: Set<String>, answer: Answer) -> Outcome {
        switch answer {
        case .remove:
            return Outcome(added: saved.filter { !blocked.contains($0) }, discarded: saved.filter(blocked.contains), keptPrivate: [])
        case .keepPrivate:
            return Outcome(added: saved, discarded: [], keptPrivate: saved.filter(blocked.contains))
        case .overrule:
            return Outcome(added: saved, discarded: [], keptPrivate: [], overruled: saved.filter(blocked.contains))
        }
    }

    /// Fotky spotu po Ulozit (od 2026-12-23). Odebrane se pocitaji proti fotkam pri otevreni upravy,
    /// ne proti spotu pri ulozeni: behem upravy muzou fotky pribyt (stahovani z importu, crew, druhy
    /// telefon) a ty se nesmi smazat. Nove fotky spotu jdou na konec, fotku smazanou jinde uprava nevrati.
    /// - Parameters:
    ///   - current: fotky spotu ted (pri ulozeni).
    ///   - original: fotky spotu pri otevreni upravy (nebo pri poslednim ulozeni).
    ///   - draft: fotky v uprave (poradi, odebrane, nove pridane).
    static func savedPhotos(current: [String], original: [String], draft: [String]) -> (photoIDs: [String], removed: [String]) {
        let before = Set(original)
        let now = Set(current)
        let edited = Set(draft)
        let removed = original.filter { !edited.contains($0) }
        let kept = draft.filter { !before.contains($0) || now.contains($0) }
        let arrived = current.filter { !before.contains($0) && !edited.contains($0) }
        return (kept + arrived, removed)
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
    /// Fotky k cizimu verejnemu spotu (od verze 1.2): jen Neposilat nebo Je to spot, jen pro me nejde.
    var isForeignSpot = false

    var content: NotSpotContent {
        var content = NotSpotContent(editing: blocked.map { PhotoStore.load($0.id, .thumb) }, reason: blocked.first?.reason ?? .home,
                                     canOverrule: PhotoOverrule.canOverrule(blocked.map(\.reason)))
        content.isForeignSpot = isForeignSpot
        return content
    }
}
