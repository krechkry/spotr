import SwiftUI

/// Kulate tlacitko vpravo nahore vedle filtru: nabidka podkladu mapy (Mapa, Satelit, Vysky) a 3D.
/// Slozena mapa ve stejne barve jako trychtyr, bez modre. Ikonka ukazuje vybrany podklad.
struct MapStyleMenu: View {
    @Binding var style: MapStyle
    private var camera: MapCameraState { MapCameraState.shared }

    var body: some View {
        Menu {
            Picker(selection: Binding(get: { style }, set: { new in
                withAnimation(.snappy(duration: 0.2)) { style = new }
            })) {
                ForEach(MapStyle.allCases) { style in
                    Label(style.title, systemImage: style.symbol).tag(style)
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.inline)
            if style.allows3D {
                // Napoveda jako nadpis sekce (UIMenu ukazuje nadpisy, paticky ne).
                Section {
                    Button {
                        camera.perform(camera.isTilted ? .flat : .tilt)
                    } label: {
                        Label(camera.isTilted ? "Back to 2D" : "3D view", systemImage: camera.isTilted ? "square" : "view.3d")
                    }
                } header: {
                    Text("Or drag two fingers up")
                }
            } else {
                Section {
                    Text("Blue is low, red is high")
                }
            }
        } label: {
            Image(systemName: style.buttonSymbol)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Color.primary)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Map type")
        .accessibilityValue(Text(style.title))
    }
}

extension MapStyle {
    var title: LocalizedStringKey {
        switch self {
        case .standard: "Map"
        case .satellite: "Satellite"
        case .elevation: "Elevation"
        }
    }

    var symbol: String {
        switch self {
        case .standard: "map"
        case .satellite: "globe.europe.africa"
        case .elevation: "mountain.2"
        }
    }

    /// Ikonka tlacitka: obycejna mapa prazdna, letecka plna (jako dosud), vyskova hory.
    var buttonSymbol: String {
        switch self {
        case .standard: "map"
        case .satellite: "map.fill"
        case .elevation: "mountain.2.fill"
        }
    }
}

/// Kompas vpravo dole nad "+": jen kdyz je mapa sklopena (3D) nebo otocena. Tuk vrati plochou mapu severem nahoru.
struct MapCompassButton: View {
    private var camera: MapCameraState { MapCameraState.shared }

    var body: some View {
        if camera.showsCompass {
            Button {
                camera.perform(.flat)
            } label: {
                ZStack {
                    Image(systemName: "location.north.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.red)
                        .rotationEffect(.degrees(-camera.heading))
                    if camera.isTilted {
                        Text(verbatim: "3D")
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .foregroundStyle(.secondary)
                            .offset(y: 15)
                    }
                }
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .transition(.scale(scale: 0.6).combined(with: .opacity))
            .accessibilityLabel("Back to flat map facing north")
        }
    }
}

/// Mala legenda vyskove mapy vlevo dole: barevna stupnice s metry vyrezu a zdroj dat. Tuk ukaze zdroje.
struct ElevationLegend: View {
    private var model: ElevationLegendModel { ElevationLegendModel.shared }
    @State private var isSourcesOpen = false

    var body: some View {
        Button {
            isSourcesOpen = true
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                if model.failed && model.range == nil {
                    Label("No elevation data offline", systemImage: "wifi.slash")
                        .font(.caption2.weight(.semibold))
                } else {
                    gradient
                    HStack {
                        ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                            if index > 0 { Spacer(minLength: 4) }
                            Text(verbatim: "\(value) m")
                                .contentTransition(.numericText())
                        }
                    }
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .opacity(model.range == nil ? 0.3 : 1)
                }
                Text(verbatim: "Terrain Tiles: Mapzen, AWS")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 150)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
            .animation(.snappy(duration: 0.3), value: model.range)
        }
        .buttonStyle(.plain)
        .fontDesign(.rounded)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Elevation"))
        .accessibilityValue(Text("\(values[0]) to \(values[2]) m"))
        .sheet(isPresented: $isSourcesOpen) {
            NavigationStack { ElevationSourcesView() }
                .presentationDetents([.medium, .large])
        }
    }

    private var values: [Int] { model.range?.legendValues ?? [0, 0, 0] }

    private var gradient: some View {
        LinearGradient(stops: ElevationScale.stops.map { stop in
            Gradient.Stop(color: Color(red: Double(stop.color.r) / 255, green: Double(stop.color.g) / 255,
                                       blue: Double(stop.color.b) / 255),
                          location: stop.t)
        }, startPoint: .leading, endPoint: .trailing)
        .frame(height: 8)
        .clipShape(Capsule())
        .overlay {
            if model.isLoading { ProgressView().controlSize(.mini) }
        }
    }
}

/// Zdroje vyskovych dat (povinne uvedeni podle Terrain Tiles). Z legendy a z O appce.
struct ElevationSourcesView: View {
    var body: some View {
        List {
            Section {
                Text("The elevation map uses free Terrain Tiles by Mapzen (a Linux Foundation project), hosted on AWS Open Data. Tiles are downloaded only while the elevation map is on and kept on the phone for later.")
                Link(destination: ElevationCredits.infoURL) {
                    LabeledContent("Terrain Tiles") {
                        Image(systemName: "arrow.up.right").font(.footnote.weight(.bold))
                    }
                }
            }
            Section("Data sources") {
                ForEach(ElevationCredits.sources, id: \.self) { line in
                    Text(verbatim: line).font(.footnote)
                }
            }
        }
        .navigationTitle("Elevation data")
        .navigationBarTitleDisplayMode(.inline)
        .fontDesign(.rounded)
    }
}

/// Povinne uvedeni zdroju Terrain Tiles (doslova podle tilezen/joerd docs/attribution.md, anglicky).
enum ElevationCredits {
    static let infoURL = URL(string: "https://registry.opendata.aws/terrain-tiles/")!
    static let sources = [
        "Mapzen",
        "ArcticDEM terrain data DEM(s) were created from DigitalGlobe, Inc., imagery and funded under National Science Foundation awards 1043681, 1559691, and 1542736;",
        "Australia terrain data © Commonwealth of Australia (Geoscience Australia) 2017;",
        "Austria terrain data © offene Daten Österreichs – Digitales Geländemodell (DGM) Österreich;",
        "Canada terrain data contains information licensed under the Open Government Licence – Canada;",
        "Europe terrain data produced using Copernicus data and information funded by the European Union - EU-DEM layers;",
        "Global ETOPO1 terrain data U.S. National Oceanic and Atmospheric Administration",
        "Mexico terrain data source: INEGI, Continental relief, 2016;",
        "New Zealand terrain data Copyright 2011 Crown copyright (c) Land Information New Zealand and the New Zealand Government (All rights reserved);",
        "Norway terrain data © Kartverket;",
        "United Kingdom terrain data © Environment Agency copyright and/or database right 2015. All rights reserved;",
        "United States 3DEP (formerly NED) and global GMTED2010 and SRTM terrain data courtesy of the U.S. Geological Survey.",
    ]
}
