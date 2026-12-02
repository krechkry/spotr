import SwiftUI
import SwiftData

/// Komu novy spot patri (od buildu 15). Krystof: "Chtel bych aby se spoty jako default sdilely verejne.
/// Jen 'nesdilet verejne' jako switch na konci pridavani." a "Crews slouzi ke sdileni seznamu a neverejnych spotu."
enum ShareChoice: Hashable {
    /// Vychozi: spot se zverejni, jakmile je hotovy (hned po ulozeni, nebo po doplneni).
    case everyone
    /// Nesdilet verejne: jen u me.
    case onlyMe
    /// Nesdilet verejne: jen pro crew (spot se presune do zony crew, sam se nezverejni nikdy).
    case crew(UUID)

    var isPublic: Bool { self == .everyone }

    /// Zapise volbu do novych spotu (po vlozeni do databaze).
    @MainActor
    func apply(to spots: [Spot], in context: ModelContext) {
        for spot in spots { spot.autoPublish = isPublic }
        if case .crew(let id) = self,
           let crew = ((try? context.fetch(FetchDescriptor<SpotCrew>())) ?? []).first(where: { $0.id == id }) {
            for spot in spots { ListActions.addToCrew(spot, crew: crew, myID: CloudSync.shared.myID, in: context) }
        }
        try? context.save()
    }
}

/// Prepinac "Nesdilet verejne" na konci pridani, po zapnuti volba "Jen pro mne / crew".
struct ShareChoiceRow: View {
    @Binding var choice: ShareChoice
    @Query(sort: \SpotCrew.name) private var crews: [SpotCrew]

    private var isPrivate: Binding<Bool> {
        Binding(get: { !choice.isPublic }, set: { choice = $0 ? .onlyMe : .everyone })
    }

    var body: some View {
        HStack(spacing: 10) {
            Toggle(isOn: isPrivate) {
                Label("Don't share publicly", systemImage: choice.isPublic ? "globe.europe.africa.fill" : "lock.fill")
                    .font(.subheadline.weight(.semibold))
            }
            .toggleStyle(.switch)
            .fixedSize()
            Spacer(minLength: 4)
            if !choice.isPublic {
                Menu {
                    Picker("Only for", selection: $choice) {
                        Label("Just me", systemImage: "person.fill").tag(ShareChoice.onlyMe)
                        ForEach(crews) { crew in
                            Label(crew.name, systemImage: "person.2.fill").tag(ShareChoice.crew(crew.id))
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(targetName)
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.weight(.bold))
                }
            }
        }
        .tint(.orange)
        .animation(.snappy(duration: 0.2), value: choice)
    }

    private var targetName: String {
        if case .crew(let id) = choice, let crew = crews.first(where: { $0.id == id }) {
            return String(localized: "Only \(crew.name)")
        }
        return String(localized: "Just me")
    }
}

/// "Nesdilet verejne" jako posledni vec formulare pridani (od 2026-12-02). Krystof: "Tu nezverejnovat
/// message nedavej do tohohle pinned okna. Nech tam jen progress a zverejnit. Nech to v ramci uprav
/// uplne na konci scrollu."
struct ShareChoiceSection: View {
    @Binding var choice: ShareChoice

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldTitle(title: "Sharing", systemImage: "globe.europe.africa.fill")
            VStack(alignment: .leading, spacing: 6) {
                ShareChoiceRow(choice: $choice)
                Text(choice.isPublic
                     ? "Spots are public by default, so everyone can find them. Faces in the photos get blurred in the public version. Turn this on to keep it for yourself or your crew."
                     : "Only you, or only the crew you pick, will see this spot.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .modifier(FieldBox())
        }
    }
}
