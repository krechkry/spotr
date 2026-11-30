#if DEBUG
import SwiftUI

/// Ladici prehled vsech ikonek (jen v Debug buildu). Spusteni s argumentem `-iconSheet`,
/// napr. `xcrun simctl launch booted cz.krechler.spotr -iconSheet`.
struct IconSheet: View {
    static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("-iconSheet") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(SpotCategory.allCases) { cat in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: cat.rawValue).font(.headline.weight(.heavy))
                        HStack(alignment: .bottom, spacing: 16) {
                            ForEach(SpotType.allCases.filter { $0.category == cat }) { type in
                                VStack(spacing: 4) {
                                    Image(type.iconName).resizable().scaledToFit().frame(width: 72, height: 84)
                                    if let small = PinImages.icon(for: type) { Image(uiImage: small) }
                                    Text(type.name).font(.caption)
                                }
                            }
                        }
                    }
                }
            }
            .fontDesign(.rounded)
            .padding()
        }
    }
}
#endif
