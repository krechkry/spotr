import SwiftUI
import SwiftData

/// Hlavni obrazovka: mapa pres celou obrazovku, po tuknuti na spot karta zespodu.
struct ContentView: View {
    @Query private var spots: [Spot]
    @State private var selectedID: UUID?

    var body: some View {
        SpotMapView(spots: spots.map(SpotPin.init)) { id in
            selectedID = id
        }
        .ignoresSafeArea()
        // Karta zustava otevrena a pri tuknuti na jiny spot jen vymeni obsah.
        .sheet(isPresented: isCardPresented) {
            Group {
                if let spot = selectedSpot {
                    SpotCard(spot: spot)
                }
            }
            .presentationDetents([.height(200), .medium])
            .presentationBackgroundInteraction(.enabled(upThrough: .height(200)))
            .presentationCornerRadius(28)
            .presentationDragIndicator(.visible)
        }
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
}
