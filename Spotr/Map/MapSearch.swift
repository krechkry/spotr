import SwiftUI
import MapKit

/// Kulate tlacitko s lupou nahore na mape (vlevo od zvonku): hledani adresy, ulice, mesta nebo ctvrti.
struct SearchButton: View {
    var action: () -> Void

    var body: some View {
        MapCircleButton(systemImage: "magnifyingglass", label: "Search the map", action: action)
    }
}

/// Kulate tlacitko ve stylu ostatnich tlacitek na mape (zvonek, menu).
private struct MapCircleButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Hledani na mape: pole s navrhy pri psani, jen adresy, ulice, mesta, obce a ctvrti (zadne podniky).
/// Navrhy preferuji okoli vyrezu mapy. Vyber posune mapu na misto, poloha uzivatele se nikam neuklada.
struct MapSearchPanel: View {
    /// Aktualni vyrez mapy (kvuli navrhum z okoli).
    var region: () -> MKCoordinateRegion
    var onPick: (MKMapItem) -> Void
    var onClose: () -> Void

    @State private var text = ""
    @StateObject private var search = AddressSearch(scope: .addresses)
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                field
                MapCircleButton(systemImage: "xmark", label: "Close search") { close() }
            }
            if !search.suggestions.isEmpty && (isFocused || search.results.isEmpty) {
                PlaceSuggestionList(search: search) { pick($0) }
            } else if !search.results.isEmpty {
                PlaceResultList(search: search) { pick($0) }
            } else if search.didFindNothing {
                HintChip(text: "Nothing found. Try another address.", systemImage: "magnifyingglass")
            }
        }
        .onAppear {
            isFocused = true
            #if DEBUG
            debugStart()
            #endif
        }
        .onChange(of: text) { _, newValue in search.type(newValue, near: region()) }
    }

    private var field: some View {
        HStack(spacing: 6) {
            if search.isSearching {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            }
            TextField("Street, address or town", text: $text)
                .focused($isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .limitedText($text, .placeSearch)
                .onSubmit { search.run(text, near: PlaceSearchRules.biasRegion(region())) }
            if !text.isEmpty {
                Button {
                    text = ""
                    search.clear()
                    isFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .font(.body.weight(.medium))
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
    }

    private func pick(_ item: MKMapItem) {
        isFocused = false
        search.clear()
        onPick(item)
    }

    private func close() {
        isFocused = false
        search.clear()
        onClose()
    }

    #if DEBUG
    /// `-searchText <text>`: pole rovnou vyplnene, `-searchPick`: po chvili sam vybere prvni navrh.
    private func debugStart() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-searchText"), i + 1 < args.count else { return }
        text = args[i + 1]
        guard args.contains("-searchPick") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            guard let first = search.suggestions.first else { return }
            Task { if let item = await search.place(for: first) { pick(item) } }
        }
    }
    #endif
}

/// Nalezene misto: kratke zvyrazneni uprostred mapy (pulzujici kruh a nazev), zadny trvaly pin.
struct SearchHit: Identifiable, Equatable {
    let id = UUID()
    let name: String
}

struct SearchHighlight: View {
    let hit: SearchHit
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(Color.accentColor, lineWidth: 3)
                    .frame(width: 70, height: 70)
                    .scaleEffect(pulse ? 1.25 : 0.6)
                    .opacity(pulse ? 0 : 0.9)
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(.white, lineWidth: 2.5))
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
            }
            .frame(width: 90, height: 90)
            Text(hit.name)
                .font(.footnote.weight(.bold))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.16), radius: 4, y: 2)
        }
        // Stred kruhu presne ve stredu mapy (popisek visi pod nim).
        .offset(y: 19)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(.easeOut(duration: 1.1).repeatForever(autoreverses: false)) { pulse = true }
        }
    }
}
