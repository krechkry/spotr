import Foundation
import CloudKit

// Opravy z auditu komunity a moderace (2026-12-23, verze 1.2.1). Ciste pravidla bez site a databaze,
// testy `PublishRulesTests`. Napojeni v `Community.swift`.

// MARK: - Stahovani fotek komunity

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
