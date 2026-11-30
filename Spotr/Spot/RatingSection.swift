import SwiftUI
import SwiftData

/// Hodnoceni na karte spotu: prumer a pocet hodnoceni (od crew) a moje hvezdy na tuk.
/// Kazdy ma u spotu jedno hodnoceni 1 az 5, druhe tuknuti na stejnou hvezdu ho smaze.
struct RatingSection: View {
    let spot: Spot
    @Environment(\.modelContext) private var context
    @Query private var ratings: [SpotRating]

    init(spot: Spot) {
        self.spot = spot
        let id = spot.id
        _ratings = Query(filter: #Predicate<SpotRating> { $0.spotID == id })
    }

    private var summary: RatingSummary? { RatingSummary.make(ratings.map(\.stars)) }
    private var mine: Int {
        let me = CloudSync.shared.authorID
        return ratings.first { $0.authorID == me }?.stars ?? 0
    }
    /// Hodnoceni od ostatnich (jmena pod prumerem).
    private var others: [SpotRating] {
        let me = CloudSync.shared.authorID
        return ratings.filter { $0.authorID != me && (1...5).contains($0.stars) }.sorted { $0.updatedAt > $1.updatedAt }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Rating")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    if let summary {
                        HStack(spacing: 6) {
                            Text(summary.averageText)
                                .font(.body.weight(.heavy))
                                .monospacedDigit()
                            StarsView(value: summary.average)
                            Text("(\(CountText.ratings(summary.count)))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    } else {
                        Text("Nobody rated it yet")
                            .font(.body.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    if !others.isEmpty {
                        Text(othersText)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            }
            HStack(spacing: 6) {
                Text("Your rating")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                ForEach(1...5, id: \.self) { star in
                    Button {
                        ListActions.rate(spot, stars: star == mine ? 0 : star, in: context)
                    } label: {
                        Image(systemName: star <= mine ? "star.fill" : "star")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(star <= mine ? Color.yellow : Color(uiColor: .tertiaryLabel))
                            .frame(width: 32, height: 34)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("\(star) stars"))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .sensoryFeedback(.selection, trigger: mine)
        }
    }

    /// "Honza 5, Petr 4"
    private var othersText: String {
        others.prefix(4).map { rating in
            let name = rating.authorName.isEmpty ? String(localized: "Crew member") : rating.authorName
            return "\(name) \(rating.stars)★"
        }.joined(separator: ", ")
    }
}

/// Pet hvezd s pulkami podle prumeru.
struct StarsView: View {
    let value: Double

    var body: some View {
        HStack(spacing: 1) {
            ForEach(1...5, id: \.self) { star in
                Image(systemName: symbol(star))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.yellow)
            }
        }
        .accessibilityHidden(true)
    }

    private func symbol(_ star: Int) -> String {
        let rounded = (value * 2).rounded() / 2
        if Double(star) <= rounded { return "star.fill" }
        if Double(star) - 0.5 == rounded { return "star.leadinghalf.filled" }
        return "star"
    }
}
