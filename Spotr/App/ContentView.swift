import SwiftUI
import SwiftData

/// Hlavni obrazovka: mapa pres celou obrazovku, po tuknuti na spot karta zespodu.
struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Query private var spots: [Spot]
    @State private var selectedID: UUID?
    /// Spot ke smazani. Maze se az po zavreni karty, aby na nej uz nic nesahalo.
    @State private var pendingDelete: Spot?
    /// Vyska karty. Kazdy spot se otevre na pul obrazovky, vytazenim nahoru je pres celou.
    @State private var detent: PresentationDetent = .medium

    var body: some View {
        SpotMapView(spots: spots.map(SpotPin.init)) { id in
            detent = .medium
            selectedID = id
        }
        .ignoresSafeArea()
        // Karta zustava otevrena a pri tuknuti na jiny spot jen vymeni obsah.
        .sheet(isPresented: isCardPresented, onDismiss: deletePending) {
            Group {
                if let spot = selectedSpot {
                    SpotCard(spot: spot) {
                        pendingDelete = spot
                        selectedID = nil
                    }
                    .id(spot.id)
                }
            }
            .presentationDetents([.medium, .large], selection: $detent)
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
            // Plne pozadi misto pruhledneho skla, at mapa neprosvita pod textem.
            .presentationBackground(Color(uiColor: .systemBackground))
            .presentationCornerRadius(28)
            .presentationDragIndicator(.visible)
        }
        #if DEBUG
        .onAppear {
            // Jen pro testovani v simulatoru: `-openFirstSpot` rovnou otevre kartu prvniho spotu.
            if ProcessInfo.processInfo.arguments.contains("-openFirstSpot") {
                selectedID = spots.sorted { $0.name < $1.name }.first?.id
            }
        }
        #endif
    }

    private var selectedSpot: Spot? {
        guard let selectedID else { return nil }
        return spots.first { $0.id == selectedID }
    }

    private var isCardPresented: Binding<Bool> {
        Binding(
            get: { selectedSpot != nil },
            set: { if !$0 { selectedID = nil } }
        )
    }

    private func deletePending() {
        guard let spot = pendingDelete else { return }
        pendingDelete = nil
        PhotoStore.delete(spot.photoIDs)
        context.delete(spot)
        try? context.save()
    }
}
