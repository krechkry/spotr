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
