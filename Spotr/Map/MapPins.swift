import SwiftUI
import SwiftData
import MapKit

/// Ktere spoty jsou na mape a jako jake piny. Na jednom miste pro mapu i souhrn filtru.
@MainActor
enum MapPins {
    /// Spoty, ktere projdou filtrem. Nahlasene, skryte moderatorem a od zablokovanych jezdcu se neukazuji.
    static func visible(_ spots: [Spot], filter: SpotFilter, listMembers: Set<UUID>?) -> [Spot] {
        let community = Community.shared
        let shown = spots.filter { !community.isHidden($0) }
        guard filter.isActive else { return shown }
        return shown.filter { filter.matches($0, listMembers: listMembers) }
    }

    /// Piny na mapu (se stitkem Novy / Top a vybledle zbourane spoty).
    static func make(_ spots: [Spot], ratings: [SpotRating], filter: SpotFilter, listMembers: Set<UUID>?) -> [SpotPin] {
        let top = topIDs(ratings.lazy.filter { $0.zone == .community }.map { ($0.spotID, $0.stars) })
        let now = Date()
        return visible(spots, filter: filter, listMembers: listMembers).map { SpotPin($0, isTop: top.contains($0.id), now: now) }
    }

    /// Top verejne spoty podle hodnoceni (prumer 4,5 od aspon 3 lidi).
    static func topIDs(_ ratings: some Sequence<(UUID, Int)>) -> Set<UUID> {
        var stars: [UUID: [Int]] = [:]
        for (spot, value) in ratings { stars[spot, default: []].append(value) }
        return Set(stars.compactMap { Highlight.isTop(RatingSummary.make($0.value)) ? $0.key : nil })
    }
}

/// Mapa se spoty jako samostatny pohled (2026-12-07). Piny se pocitaji jen tady, takze je neprepocitava
/// kazda zmena na hlavni obrazovce (karta, vyska karty, hlasky, menu). Prepocet jen pri zmene spotu,
/// hodnoceni, skrytych, filtru, seznamu nebo podkladu mapy. Pri tisicich spotu to byla pul sekunda
/// pri kazdem tuknuti.
struct SpotMapLayer: View, Equatable {
    @Query private var spots: [Spot]
    @Query private var ratings: [SpotRating]
    let filter: SpotFilter
    let listMembers: Set<UUID>?
    let style: MapStyle
    let focus: MapFocus?
    var onSelect: (UUID) -> Void
    var onSelectMany: ([UUID]) -> Void
    var onRegionChange: (MKCoordinateRegion) -> Void

    /// Zpetna volani se neporovnavaji: jen nastavuji stav hlavni obrazovky, ktery zustava stejny.
    nonisolated static func == (a: SpotMapLayer, b: SpotMapLayer) -> Bool {
        a.filter == b.filter && a.listMembers == b.listMembers && a.style == b.style && a.focus == b.focus
    }

    var body: some View {
        SpotMapView(
            spots: MapPerf.measure("pins") { MapPins.make(spots, ratings: ratings, filter: filter, listMembers: listMembers) },
            style: style,
            focus: focus,
            onSelect: onSelect,
            onSelectMany: onSelectMany,
            onRegionChange: onRegionChange
        )
    }
}

/// "Zobrazeno X z Y" s vlastnim poctem spotu, at hlavni obrazovka kvuli nemu neprochazi vsechny spoty.
struct CountedFilterSummary: View, Equatable {
    @Query private var spots: [Spot]
    let filter: SpotFilter
    let listMembers: Set<UUID>?
    var clear: () -> Void
    var toList: () -> Void

    nonisolated static func == (a: CountedFilterSummary, b: CountedFilterSummary) -> Bool {
        a.filter == b.filter && a.listMembers == b.listMembers
    }

    var body: some View {
        FilterSummary(shown: MapPins.visible(spots, filter: filter, listMembers: listMembers).count,
                      total: spots.count, clear: clear, toList: toList)
    }
}
