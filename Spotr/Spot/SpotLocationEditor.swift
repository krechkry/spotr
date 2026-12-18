import SwiftUI
import MapKit
import CoreLocation

/// Poloha v uprave spotu (od 2026-12-05). Driv uprava polohu vubec nemela, spot z importu
/// (nebo s chybnym pinem) nesel posunout. Ted u kazdeho mého spotu: mapka a "Posunout pin".

/// Ciste pravidla posunu pinu (testy `SpotLocationTests`).
enum PinMoveRule {
    /// Posunout jde jen muj spot (i z importu, i zverejneny, i v crew). Cizi verejny spot nikdy.
    static func canMove(isCommunity: Bool) -> Bool { !isCommunity }

    /// Mensi posun nez tohle je jen chveni mapy, ne zmena polohy.
    static let minimumMove: CLLocationDistance = 0.5

    /// Posunuty pin, nebo nil, kdyz se poloha prakticky nezmenila.
    static func moved(from old: CLLocationCoordinate2D, to new: CLLocationCoordinate2D) -> CLLocationCoordinate2D? {
        OnSiteCheck.distance(old, new) >= minimumMove ? new : nil
    }

    /// "Overeno na miste" po posunu: fotka byla do 250 m od stareho pinu. Male doladeni ho necha,
    /// velky posun ho zrusi (fotka uz nemusi byt od noveho mista). Poloha fotky se neuklada, nejde prepocitat.
    static let keepVerifiedDistance: CLLocationDistance = 100

    static func keepsVerified(wasVerified: Bool, from old: CLLocationCoordinate2D, to new: CLLocationCoordinate2D) -> Bool {
        wasVerified && OnSiteCheck.distance(old, new) <= keepVerifiedDistance
    }

    // MARK: Navrh upravy (od verze 1.2)

    /// Cizi verejny spot jde posunout jen v navrhu upravy (rozhodne autor), nejvys o 150 m.
    static func canSuggestMove(isCommunity: Bool) -> Bool { isCommunity }

    /// Nejvetsi posun pinu v navrhu (`EditApplyRule.maxMove`). Vetsi = jine misto, na to je Nahlasit.
    static var maxSuggestionMove: CLLocationDistance { EditApplyRule.maxMove }

    /// Posun pinu, ktery jde pouzit: nil = bez omezeni, jinak jen do `maxDistance` od puvodniho mista.
    static func isWithin(_ maxDistance: CLLocationDistance?, from old: CLLocationCoordinate2D, to new: CLLocationCoordinate2D) -> Bool {
        guard let maxDistance else { return true }
        return OnSiteCheck.distance(old, new) <= maxDistance
    }
}

/// Sekce Poloha v uprave: mapka s pinem (tuk ji otevre) a tlacitko Posunout pin.
/// Samotne okno posunu je `pinMover(...)` na cele uprave: `fullScreenCover` na sekci formulare
/// by SwiftUI rozkopirovalo na kazdy radek a misto otevreni by zavrelo celou upravu.
struct SpotLocationSection: View {
    let type: SpotType
    /// Poloha spotu pred upravou.
    let original: CLLocationCoordinate2D
    /// Nova poloha (nil = beze zmeny).
    @Binding var movedTo: CLLocationCoordinate2D?
    /// Otevreny posun pinu.
    @Binding var isMoving: Bool
    /// Zverejneny spot: nova poloha pujde i na komunitni mapu.
    var isPublic: Bool
    /// Navrh upravy ciziho spotu (od verze 1.2): jiny text pod sekci.
    var isSuggestion = false

    var body: some View {
        Section {
            Button { isMoving = true } label: {
                LocationPreview(type: type, coordinate: movedTo ?? original)
                    .frame(height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            .accessibilityLabel("Move pin")
            Button { isMoving = true } label: {
                Label("Move pin", systemImage: "hand.draw.fill")
            }
            if movedTo != nil {
                Button("Back to the original location", role: .destructive) {
                    movedTo = nil
                }
            }
        } header: {
            Text("Location")
        } footer: {
            if let movedTo {
                if isSuggestion {
                    Text("Moved by \(Int(OnSiteCheck.distance(original, movedTo).rounded())) m. The author of the spot decides.")
                } else {
                    Text(isPublic ? "Moved. The new location saves with the spot, on the community map too." : "Moved. The new location saves with the spot.")
                }
            } else if isSuggestion {
                Text("Up to \(Int(PinMoveRule.maxSuggestionMove)) m. A different place is a new spot.")
            }
        }
    }
}

extension View {
    /// Okno posunu pinu pres celou obrazovku (k sekci `SpotLocationSection`), na cele uprave spotu.
    /// `maxDistance`: posun jen do tolika metru od puvodniho mista (navrh upravy, od verze 1.2).
    func pinMover(isPresented: Binding<Bool>, type: SpotType, original: CLLocationCoordinate2D,
                  movedTo: Binding<CLLocationCoordinate2D?>, maxDistance: CLLocationDistance? = nil) -> some View {
        fullScreenCover(isPresented: isPresented) {
            PinMover(type: type, start: movedTo.wrappedValue ?? original, origin: original, maxDistance: maxDistance) { coordinate in
                movedTo.wrappedValue = PinMoveRule.moved(from: original, to: coordinate)
            }
        }
        #if DEBUG
        // `-editMovePin`: rovnou otevre posun pinu (zkouseni v simulatoru, s `-editSpot`).
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-editMovePin") else { return }
            try? await Task.sleep(for: .seconds(1))
            isPresented.wrappedValue = true
        }
        #endif
    }
}

/// Mapka bez ovladani: satelit s pinem spotu uprostred.
private struct LocationPreview: View {
    let type: SpotType
    let coordinate: CLLocationCoordinate2D

    var body: some View {
        Map(initialPosition: .region(.around(coordinate, meters: 160)), interactionModes: []) {
            Annotation("", coordinate: coordinate, anchor: .bottom) {
                Image(type.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 34, height: 34 * 84 / 72)
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
            }
            .annotationTitles(.hidden)
        }
        .mapStyle(.hybrid(elevation: .flat, pointsOfInterest: .excludingAll))
        // Nova poloha = nova mapka (pocatecni vyrez se jinak nezmeni).
        .id("\(coordinate.latitude),\(coordinate.longitude)")
        .allowsHitTesting(false)
    }
}

/// Posun pinu pres celou obrazovku: satelit, pin pevne uprostred, posouva se mapa (jako pri pridani spotu).
struct PinMover: View {
    let type: SpotType
    let start: CLLocationCoordinate2D
    /// Puvodni misto spotu (od nej se meri `maxDistance`).
    var origin: CLLocationCoordinate2D
    /// Nejvetsi posun od puvodniho mista (navrh upravy), nil = bez omezeni.
    var maxDistance: CLLocationDistance?
    var onDone: (CLLocationCoordinate2D) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var camera: MapCameraPosition
    @State private var center: CLLocationCoordinate2D
    @State private var isDragging = false
    @State private var drops = 0
    @StateObject private var locator = LocateMe()

    init(type: SpotType, start: CLLocationCoordinate2D, origin: CLLocationCoordinate2D? = nil, maxDistance: CLLocationDistance? = nil,
         onDone: @escaping (CLLocationCoordinate2D) -> Void) {
        self.type = type
        self.start = start
        self.origin = origin ?? start
        self.maxDistance = maxDistance
        self.onDone = onDone
        _camera = State(initialValue: .region(.around(start, meters: PinPlacer.photoSpanMeters)))
        _center = State(initialValue: start)
    }

    var body: some View {
        Map(position: $camera, interactionModes: [.pan, .zoom]) {}
            .mapStyle(.hybrid(elevation: .flat, pointsOfInterest: .excludingAll))
            .onMapCameraChange(frequency: .continuous) { change in
                center = change.region.center
                if !isDragging { withAnimation(.spring(duration: 0.18)) { isDragging = true } }
            }
            .onMapCameraChange(frequency: .onEnd) { change in
                center = change.region.center
                if isDragging {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.5)) { isDragging = false }
                    drops += 1
                }
            }
            .ignoresSafeArea()
            .overlay { pin }
            .overlay(alignment: .top) { topBar }
            .overlay(alignment: .bottom) { bottomBar }
            .fontDesign(.rounded)
            .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: drops)
            .alert("Location is off", isPresented: $locator.isDenied) {
                Button("Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Button("Close", role: .cancel) {}
            } message: {
                Text("Spotr only uses your location to move the map and never saves it. You can turn it on in Settings.")
            }
            #if DEBUG
            // `-movePinMeters <m>`: mapa se sama posune o tolik metru na vychod a potvrdi (zkouseni v simulatoru).
            .task {
                let args = ProcessInfo.processInfo.arguments
                guard let i = args.firstIndex(of: "-movePinMeters"), i + 1 < args.count, let m = Double(args[i + 1]) else { return }
                try? await Task.sleep(for: .seconds(1.5))
                var target = start
                target.longitude += m / (111_320 * cos(start.latitude * .pi / 180))
                withAnimation { camera = .region(.around(target, meters: PinPlacer.photoSpanMeters)) }
                try? await Task.sleep(for: .seconds(2))
                if args.contains("-movePinDone") { done() }
            }
            #endif
    }

    /// Pin pevne uprostred obrazovky, hrot (75/84 vysky ikonky) je presne ve stredu. Pri posunu se zvedne.
    private var pin: some View {
        let width: CGFloat = 54
        let height = width * 84 / 72
        let tipFromCenter = height * 75 / 84 - height / 2
        return ZStack {
            Ellipse()
                .fill(.black.opacity(isDragging ? 0.22 : 0.38))
                .frame(width: isDragging ? 10 : 14, height: isDragging ? 4 : 6)
            Image(type.iconName)
                .resizable()
                .scaledToFit()
                .frame(width: width, height: height)
                .shadow(color: .black.opacity(0.35), radius: isDragging ? 6 : 2, y: isDragging ? 6 : 1)
                .offset(y: -tipFromCenter - (isDragging ? 14 : 0))
                .scaleEffect(isDragging ? 1.06 : 1, anchor: .bottom)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var topBar: some View {
        VStack(spacing: 8) {
            HStack {
                circleButton("xmark", label: "Cancel") { dismiss() }
                Spacer()
                circleButton(locator.isLocating ? "location.circle" : "location.fill", label: "My location") {
                    locator.locate { coordinate in
                        withAnimation { camera = .region(.around(coordinate, meters: PinPlacer.photoSpanMeters)) }
                    }
                }
            }
            if isTooFar {
                HintChip(text: "Too far. A suggestion can move the pin up to \(Int(maxDistance ?? 0)) m.", systemImage: "exclamationmark.triangle.fill")
            } else {
                HintChip(text: "Move the map so the pin sits right on the obstacle.", systemImage: "hand.draw.fill")
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button {
                withAnimation { camera = .region(.around(start, meters: PinPlacer.photoSpanMeters)) }
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.body.weight(.bold))
                    .frame(width: 54, height: 54)
                    .background(.regularMaterial, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to the original location")
            Button(action: done) {
                Text("Use this location")
                    .font(.body.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .foregroundStyle(.white)
                    .background(isTooFar ? Color.gray : Color.accentColor, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isTooFar)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func circleButton(_ systemImage: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .bold))
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// Pin je dal nez `maxDistance` od puvodniho mista (navrh upravy).
    private var isTooFar: Bool { !PinMoveRule.isWithin(maxDistance, from: origin, to: center) }

    private func done() {
        guard !isTooFar else { return }
        onDone(center)
        dismiss()
    }
}
