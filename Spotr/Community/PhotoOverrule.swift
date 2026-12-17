import Foundation

// Prebiti filtru fotek (od verze 1.2, 2026-12-17). Tester: "Pridej moznost overrule filtr fotek, s tim ze se
// fotka posle ke schvaleni. Tohle je spot a filtr to nespravne urcil." (spot uvnitr, filtr ho mel za byt).
// Jezdec v otazce "Tohle nevypada jako spot" tukne "Je to spot, poslat ke schvaleni": fotka neni zablokovana,
// do komunity jde jako sporna a rozhodne moderator. Cista pravidla bez iCloudu a UI, at jde testovat.
// Zapamatovane v telefonu u fotky (`PhotoFacts.overruled`), napojeni v `PhotoGate.verdict(for:)`.

enum PhotoOverrule {
    /// Jde tenhle duvod prebit? Screenshot ne: do komunity jdou jen fotky z fotaku (i kdyz je na nem spot).
    static func canOverrule(_ reason: PhotoBlockReason) -> Bool {
        reason != .screenshot
    }

    /// Nabidnout "Je to spot" v otazce: jen kdyz jde prebit kazda fotka, na kterou se otazka pta.
    static func canOverrule(_ reasons: [PhotoBlockReason]) -> Bool {
        !reasons.isEmpty && reasons.allSatisfy(canOverrule)
    }

    /// Vysledek filtru po prebiti: blok se zmeni na sporne (stejny duvod, moderator ho uvidi).
    /// Ok a sporne zustanou, screenshot zustane blok.
    static func verdict(_ base: PhotoVerdict, overruled: Bool) -> PhotoVerdict {
        guard overruled, let reason = base.reason, canOverrule(reason) else { return base }
        return .unsure(reason)
    }
}

/// Kam prebita fotka pujde pri zverejneni, at ve vsech pripadech skonci u moderatora.
///
/// - Novy spot (nebo muj spot, ktery jeste ceka na schvaleni): fotka jde se spotem, sporna fotka posle
///   cely spot ke schvaleni (`ReviewRule.needsReview`), moderator rozhodne fotku po fotce (`PhotoReview`).
/// - Muj uz schvaleny verejny spot: fotka se nahraje jen pro moderatora (zaznam `PublicPhoto`, do seznamu
///   fotek spotu zatim ne, takze ji nikdo jiny nevidi) a vznikne zaznam `ModQueue` "photocheck.<fotka>.<duvod>".
///   Az moderator schvali, autor ji prida ke spotu. Zamitnuta zustane jen u autora.
/// - Cizi spot: fotka jde autorovi spotu ke schvaleni jako drive a navic moderatorovi (`ModQueue`).
///   Zamitnuta moderatorem se skryje vsem (`Moderation` u fotky, umi i starsi verze appky).
///
/// Zadne nove pole ani typ zaznamu: `ModQueue` a `Moderation` uz ve schematu jsou.
enum PhotoCheckRule {
    /// Ke kteremu spotu fotka patri.
    enum Target: Equatable {
        /// Muj spot, ktery se prave zverejnuje nebo ceka na schvaleni.
        case spotInReview
        /// Muj verejny spot, uz schvaleny (nebo zverejneny pred frontou ke schvaleni).
        case approvedSpot
        /// Cizi verejny spot.
        case foreignSpot
    }

    static func target(isCommunity: Bool, reviewRaw: String) -> Target {
        if isCommunity { return .foreignSpot }
        return reviewRaw == ReviewState.check.rawValue || reviewRaw == ReviewState.pending.rawValue ? .spotInReview : .approvedSpot
    }

    /// Co s fotkou mojeho verejneho spotu, ktera jeste neni verejna.
    enum Step: Equatable {
        /// Nahrat a pridat ke spotu jako drive.
        case upload
        /// Nahrat jen pro moderatora a zalozit zaznam ve fronte, ke spotu zatim ne.
        case uploadForCheck
        /// Uz ve fronte, moderator jeste nerozhodl: nic.
        case waiting
        /// Moderator schvalil: pridat ke spotu (fotka uz je nahrana).
        case publish
        /// Moderator zamitl: nenahravat, zustane jen u autora (zaznam pro moderatora, pokud je, smazat).
        case drop
    }

    /// - Parameters:
    ///   - overruled: jezdec prebil filtr (jinak plati filtr jako drive).
    ///   - queued: fotka uz je nahrana pro moderatora a ma zaznam ve fronte.
    ///   - decision: rozhodnuti moderatora o fotce (zaznam `Moderation`).
    static func step(overruled: Bool, target: Target, queued: Bool, decision: ModerationAction?) -> Step {
        if decision?.hides == true { return .drop }
        if queued {
            return decision?.clears == true ? .publish : .waiting
        }
        guard overruled else { return .upload }
        switch target {
        case .spotInReview: return .upload
        case .approvedSpot: return decision?.clears == true ? .upload : .uploadForCheck
        case .foreignSpot: return .uploadForCheck
        }
    }

    /// Zaznam ve fronte moderatora: jmeno nese fotku a duvod filtru (pole ve schematu na nej neni).
    static let queuePrefix = "photocheck."

    static func queueName(photoID: String, reason: PhotoBlockReason?) -> String {
        queuePrefix + photoID + "." + (reason?.rawValue ?? "")
    }

    /// Fotka a duvod filtru ze jmena zaznamu. Nil = jiny zaznam fronty (nahlaseni, `Moderation.queueName`).
    static func parse(queueName: String) -> (photoID: String, reason: PhotoBlockReason?)? {
        guard queueName.hasPrefix(queuePrefix) else { return nil }
        let rest = queueName.dropFirst(queuePrefix.count)
        let parts = rest.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard let photo = parts.first, !photo.isEmpty else { return nil }
        let reason = parts.count > 1 ? PhotoBlockReason(rawValue: String(parts[1])) : nil
        return (String(photo), reason)
    }

    /// Patri fotka do balicku moderatora? Jen dokud o ni nikdo nerozhodl.
    static func needsModerator(decision: ModerationDecision?) -> Bool {
        decision == nil
    }
}
