import SwiftUI

/// Moje profilovka v kruhu: ikonka hlavniho sportu.
struct RiderAvatar: View {
    var size: CGFloat = 64
    private var sync: CloudSync { .shared }

    var body: some View {
        ZStack {
            Circle().fill(SpotrColors.box.opacity(0.12))
            SportIcon(sport: sync.sports.first ?? .bmx, size: size * 0.62)
                .foregroundStyle(SpotrColors.box)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
