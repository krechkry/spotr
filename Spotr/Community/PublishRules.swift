import Foundation
import CloudKit

// Opravy z auditu komunity a moderace (2026-12-23, verze 1.2.1). Ciste pravidla bez site a databaze,
// testy `PublishRulesTests`. Napojeni v `Community.swift`.

// MARK: - Stahovani fotek komunity

/// Ktere fotky komunity se nedavno nepodarilo stahnout (od 1.2.1). Driv se neuspesna fotka zapsala
/// navzdy a do restartu appky se uz nezkusila (slaby signal = sede fotky az do zabiti appky).
/// Ted se zkusi znovu po kratke pauze a hned po navratu do appky. Fotka, ktera ve verejne databazi
/// uz neni (smazana), se do restartu nezkousi.
struct PhotoFetchMemory {
    /// Pauza po neuspesnem stazeni, nez se stejna fotka zkusi znovu.
    static let retryAfter: TimeInterval = 30

    private(set) var failures: [String: Date] = [:]
    private(set) var gone: Set<String> = []

    /// Jde fotku (klic s variantou) zkusit stahnout?
    func canTry(_ key: String, now: Date) -> Bool {
        if gone.contains(key) { return false }
        guard let date = failures[key] else { return true }
        return now.timeIntervalSince(date) >= Self.retryAfter
    }

    /// Stazeni selhalo. `isGone` = zaznam ve verejne databazi neni, zkouset znovu nema smysl.
    mutating func failed(_ key: String, at date: Date, isGone: Bool = false) {
        if isGone { gone.insert(key) } else { failures[key] = date }
    }

    mutating func succeeded(_ key: String) {
        failures[key] = nil
    }

    /// Pauza pred dalsim pokusem podle nejstarsi chyby, ktera jeste ceka (od buildu 50). Nil = nic neceka.
    /// Driv se naplanoval jen jeden pokus po prvni chybe: fotka, ktera selhala o chvili pozdeji, byla
    /// v tu chvili jeste v pauze a dalsi pokus uz se nenaplanoval.
    func nextRetry(now: Date) -> TimeInterval? {
        guard let oldest = failures.values.min() else { return nil }
        return max(Self.minimumDelay, Self.retryAfter - now.timeIntervalSince(oldest))
    }

    /// Nejkratsi pauza mezi dvema pokusy (pojistka proti pokusum dokola). Kratka, at fotka, ktera selhala
    /// tesne po jine, neceka o moc dele nez svych 30 s.
    static let minimumDelay: TimeInterval = 0.1

    /// Pokus probehl (karta se zkusi nacist znovu): chyby po pauze zapomenout, karta je zkusi sama.
    /// Vraci pauzu pred dalsim pokusem pro chyby, ktere jsou jeste v pauze. Nil = uz nic neceka.
    mutating func retryFired(now: Date) -> TimeInterval? {
        failures = failures.filter { now.timeIntervalSince($0.value) < Self.retryAfter }
        return nextRetry(now: now)
    }

    /// Navrat do appky: vse kvuli siti zkusit znovu. Vraci, jestli neco selhalo (karta se pak zkusi nacist znovu).
    mutating func forgetAll() -> Bool {
        defer { failures = [:] }
        return !failures.isEmpty
    }
}

/// Smi se fotka stahnout z verejne databaze (od 1.2.1)? Jen fotky, o kterych vim, ze tam jsou: fotky
/// cizich spotu, fotky ke schvaleni a nahlasene fotky. Moje soukrome fotky, ktere v telefonu chybi,
/// se ve verejne databazi nehledaji.
///
/// Driv to appka vedela jen ze stazenych dlazdic (v pameti, plnilo se az pri stazeni). Karta ciziho spotu
/// z mezipameti otevrena hned po startu, nez se dlazdice stahly, tak mela fotky sede a uz se nenacetly.
/// Ted se pocitaji i fotky cizich spotu v mezipameti telefonu.
enum PhotoFetchRule {
    static func isKnown(_ id: String, known: Set<String>, cachedCommunityPhotos: Set<String>) -> Bool {
        known.contains(id) || cachedCommunityPhotos.contains(id)
    }

    /// Po stazeni dlazdic: nektera odmitnuta fotka uz je znama, karta ji ma zkusit nacist znovu.
    static func shouldRetry(refused: Set<String>, nowKnown: Set<String>) -> Bool {
        !refused.isDisjoint(with: nowKnown)
    }
}

// MARK: - Kolo zverejnovani

/// Kdy zkusit kolo zverejnovani znovu po chybe (od 1.2.1). Driv se neuspesne nahrani (spatny signal)
/// zopakovalo az po dalsi ulozene zmene nebo novem startu appky a karta mezitim hlasila "verejny".
/// Ted se zkusi samo po pauze, ktera se prodluzuje, a hned po navratu do appky.
struct PublishRetry {
    /// Pauzy pred dalsim pokusem v sekundach. Pak uz az pri navratu do appky, dalsi zmene nebo startu.
    static let delays: [TimeInterval] = [30, 60, 120, 300, 600, 900]

    private(set) var failures = 0

    /// Konec kola: pauza pred dalsim pokusem, nil = neni potreba (vse proslo) nebo uz bylo dost pokusu.
    mutating func roundFinished(failed: Bool) -> TimeInterval? {
        guard failed else {
            failures = 0
            return nil
        }
        failures += 1
        return failures <= Self.delays.count ? Self.delays[failures - 1] : nil
    }

    /// Navrat do appky: zase od kratke pauzy.
    mutating func reset() {
        failures = 0
    }
}

/// Kdo nahrava zverejneny spot (od 1.2.1). Spot kamarada v crew ma v mem telefonu taky datum zverejneni
/// (prijde z iCloudu crew), ale do verejne databaze ho nahrava jen jeho telefon. Driv ho telefony ostatnich
/// clenu braly jako svuj: zkousely ho nahrat pod svym jmenem, pocet nenahranych v Uctu nikdy nedosel
/// na nulu a clen s roli Moderator mohl kamaraduv verejny spot prepsat, po odchodu z crew i smazat.
enum PublishOwner {
    /// Muj zverejneny spot, ktery ma tenhle telefon nahravat: pridal ho jezdec sam (nebo bez autora,
    /// spoty pridane pred iCloudem), ne kamarad z crew.
    static func uploadsHere(isPublished: Bool, addedByID: String, me: String) -> Bool {
        isPublished && (addedByID.isEmpty || addedByID == me)
    }

    /// Zaznam spotu ve verejne databazi smazat jde jen, kdyz je muj (kamaraduv z drivejsiho buildu ne).
    /// Nil = tvurce neznam (zaznam neni nebo neprisel): mazat jako drive.
    static func deletes(creatorID: String?, me: String) -> Bool {
        guard let creatorID else { return true }
        return !me.isEmpty && creatorID == me
    }

    /// Na karte "Ceka na nahrani": muj zverejneny spot, ktery jeste neni ve verejne databazi.
    static func isWaitingForUpload(isPublished: Bool, addedByID: String, me: String, uploadedFingerprint: String) -> Bool {
        uploadsHere(isPublished: isPublished, addedByID: addedByID, me: me) && uploadedFingerprint.isEmpty
    }
}

/// Kdo smi spot zverejnit a zrusit mu zverejneni (od buildu 50). Jen jezdec, ktery spot pridal (nebo spot
/// bez autora, pridany pred iCloudem), ne kamarad z crew. Driv zakladatel crew mohl v Upravit zverejnit
/// spot kamarada (hlidalo se jen, ze je zona crew moje) a tlacitko Prestat sdilet na karte videl kazdy clen
/// crew: kamaraduv spot sel ven pod jeho jmenem bez jeho souhlasu, nebo mu zverejneni zmizelo.
enum PublishControl {
    /// Muj spot, ne cizi verejny ani kamaraduv z crew.
    static func isMine(isCommunity: Bool, addedByID: String, me: String) -> Bool {
        !isCommunity && (addedByID.isEmpty || addedByID == me)
    }

    /// Tlacitko Zverejnit pro komunitu (Upravit) a samo zverejneni: muj spot, jeste neverejny, v mojí zone,
    /// neodstraneny moderatorem.
    static func canShare(isCommunity: Bool, isPublished: Bool, zoneIsMine: Bool, isRemoved: Bool, addedByID: String, me: String) -> Bool {
        isMine(isCommunity: isCommunity, addedByID: addedByID, me: me) && !isPublished && zoneIsMine && !isRemoved
    }

    /// Tlacitko Prestat sdilet na karte a zruseni zverejneni: jen muj zverejneny spot.
    static func canStop(isPublished: Bool, addedByID: String, me: String) -> Bool {
        isPublished && isMine(isCommunity: false, addedByID: addedByID, me: me)
    }
}

/// Novy spot (`review` = check): jestli pujde k moderatorovi, se rozhodne az po nahrani vsech fotek (od 1.2.1).
/// Driv se pri neuspesnem nahrani fotky rozhodlo jen podle fotek, ktere uz byly nahore (treba zadne), spot
/// sel ven bez moderatora a sporna fotka se pak nahrala k uz schvalenemu spotu bez kontroly.
enum PublishReview {
    enum Step: Equatable {
        /// Spot uz je rozhodnuty (nebo ceka), nic.
        case keep
        /// Rozhodnout ted a spot nahrat.
        case decide
        /// Nektera fotka se nenahrala: spot zatim nenahravat, zkusit v dalsim kole.
        case wait
        /// Ze zadne fotky nejde vyrobit verejna kopie (vsechny vynechane, `PublicCopyFailures`): spot nezverejnit,
        /// karta rekne proc (od buildu 50).
        case noPhoto
    }

    /// - Parameters:
    ///   - uploadedPhotos: kolik fotek spotu uz je ve verejne databazi.
    ///   - skippedPhotos: kolik fotek se vynechalo, protoze z nich nejde vyrobit verejna kopie.
    static func step(reviewRaw: String, failedUploads: Int, uploadedPhotos: Int = 0, skippedPhotos: Int = 0) -> Step {
        guard reviewRaw == ReviewState.check.rawValue else { return .keep }
        if failedUploads > 0 { return .wait }
        // Spot bez fotky jde zverejnit jen schvalne (Zverejnit bez fotek), ne kvuli fotce, ktera nejde nahrat.
        return uploadedPhotos == 0 && skippedPhotos > 0 ? .noPhoto : .decide
    }

    /// Zverejneny spot, ktery se jeste nenahral a telefon o nem nevi, ze je novy (`review` prazdne): zjistit,
    /// jestli zaznam ve verejne databazi je (od buildu 50). Stav `review` se nesynchronizuje, takze treba
    /// spot zverejneny z jineho telefonu (zakladatel crew ve starsim buildu) mel prazdne review a sel ven
    /// bez moderatora.
    static func needsServerCheck(reviewRaw: String, uploadedFingerprint: String) -> Bool {
        reviewRaw.isEmpty && uploadedFingerprint.isEmpty
    }

    /// Stav `review` po kontrole: zaznam neni = novy spot, jde pres moderaci (check). Zaznam je (treba novy
    /// telefon nebo nova instalace) = nahrat jako drive.
    static func reviewAfterServerCheck(recordExists: Bool) -> String {
        recordExists ? "" : ReviewState.check.rawValue
    }
}

/// Vysledek rozdeleni fotek mojeho verejneho spotu v `Community.routePhotoChecks` (od buildu 50).
/// Driv se pri chybe nahrani prebite fotky pro moderatora (nebo zalozeni zaznamu ve fronte) kolo
/// zverejnovani nedozvedelo, ze se neco nepovedlo, a dalsi pokus se sam nenaplanoval (`PublishRetry`).
struct PhotoCheckRoute: Equatable {
    /// Fotky k nahrani normalne.
    var upload: [String] = []
    /// Fotky, ktere moderator schvalil (uz nahrane, staci pridat ke spotu).
    var approved: [String] = []
    /// Nektera prebita fotka se nenahrala nebo nema zaznam ve fronte: kolo zopakovat.
    private(set) var failed = false

    /// Prebita fotka pro moderatora: povedlo se nahrat ji a zalozit zaznam ve fronte?
    mutating func sentForCheck(uploaded: Bool, queued: Bool) {
        if !uploaded || !queued { failed = true }
    }
}

/// Fotka nebo video mojeho verejneho spotu, ze ktereho nejde vyrobit verejna kopie (chybi soubor, vadny
/// soubor) (od buildu 50). Driv novy spot s takovou fotkou cekal na nahrani navzdy (`PublishReview` = wait).
/// Chyba muze byt docasna (export videa), proto se fotka vynecha az po `limit` neuspesnych pokusech v popredi
/// appky. Pokusy na pozadi se nepocitaji: iOS tam muze export videa omezit. Kolo se po chybe samo opakuje
/// po 30 s a 60 s (`PublishRetry`), takze tri pokusy znamenaji tri samostatne exporty v rozmezi aspon 1,5 min.
/// Vynechana fotka zustane jen u me a karta rekne, kolik jich je.
struct PublicCopyFailures: Codable, Equatable {
    static let limit = 3

    private(set) var counts: [String: Int] = [:]

    /// Fotka uz se do komunity nezkousi (zustava jen u me).
    func isSkipped(_ photo: String) -> Bool {
        (counts[photo] ?? 0) >= Self.limit
    }

    /// Verejna kopie se nevyrobila. Vraci, jestli se fotka tim vynechala.
    @discardableResult
    mutating func failed(_ photo: String, inForeground: Bool) -> Bool {
        if inForeground { counts[photo, default: 0] += 1 }
        return isSkipped(photo)
    }

    /// Kopie se vyrobila a fotka nahrala: pocitat znovu od nuly.
    mutating func succeeded(_ photo: String) {
        counts[photo] = nil
    }
}

/// Pojistka "spot bez novejsich poli" (overeno na miste, review, udaje parku) jen pri chybe schematu
/// (od 1.2.1). Driv se pouzila pri kazde chybe, i pri vypadku site: novy spot pak mohl jit ven bez
/// pole review, tedy bez moderatora.
enum SchemaFallback {
    /// Chyba, se kterou server odmita nezname pole (pole neni v produkcnim schematu). Bez
    /// `.serverRejectedRequest` (od buildu 50): tu CloudKit vraci i pri vnitrni chybe serveru a novy spot
    /// by pak sel ven bez pole review, tedy bez moderatora.
    static let schemaCodes: Set<CKError.Code> = [.invalidArguments]

    static func applies(to error: Error) -> Bool {
        guard let error = error as? CKError else { return false }
        if error.code == .partialFailure {
            return error.partialErrorsByItemID?.values.contains { applies(to: $0) } == true
        }
        return schemaCodes.contains(error.code)
    }
}
