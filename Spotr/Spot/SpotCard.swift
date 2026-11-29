import SwiftUI

/// Jednoducha karta spotu, ktera vyjede zespodu po tuknuti na pin. Fotky a dalsi udaje prijdou v kroku 1.2.
struct SpotCard: View {
    let spot: Spot

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                Image(spot.type.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 48, height: 56)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(spot.name)
                        .font(.title2.weight(.heavy))
                        .lineLimit(2)
                    HStack(spacing: 8) {
                        TypeChip(text: spot.type.name, color: spot.type.color)
                        if spot.type.name != spot.type.category.name {
                            Text(spot.type.category.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            if !spot.note.isEmpty {
                Text(spot.note)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .fontDesign(.rounded)
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct TypeChip: View {
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
                .overlay(Circle().stroke(.white, lineWidth: 1.5))
            Text(text)
                .font(.subheadline.weight(.bold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.16), in: Capsule())
    }
}
