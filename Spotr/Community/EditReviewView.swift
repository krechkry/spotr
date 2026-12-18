import SwiftUI
import MapKit

// Navrhnout upravu: nahled navrhu pro autora spotu (krok 3 ze 4, od 2026-12-18) a pro moderaci (krok 4).
// Kdo a kdy, komentar, radek na kazde navrzene pole (stara hodnota preskrtnuta sede, nova zelene, typ s ikonkou
// pinu, poloha mapkou se dvema piny a posunem). Tlacitka Prijmout / Odmitnout (u Odmitnout "Zaroven zablokovat
// jezdce") jsou volitelna (`EditReviewDecision`), at nahled jde pouzit i v Moderaci s jinymi texty a akcemi.
// Radky pocita `EditReviewRows` v `EditOwner.swift`, prijeti a odmitnuti `EditSuggestionCenter`.

/// Barva nove hodnoty v nahledu.
private let editNewColor = Color(red: 0.12, green: 0.56, blue: 0.27)
/// Barva navrhu uprav (upozorneni, radek na karte).
let editSuggestionColor = Color(red: 0.36, green: 0.42, blue: 0.95)

/// Tlacitka nahledu. Autor spotu: Prijmout / Odmitnout. Moderace (krok 4) muze dat jine texty a akce.
struct EditReviewDecision {
    var acceptTitle: LocalizedStringKey = "Accept"
    var rejectTitle: LocalizedStringKey = "Reject"
    /// U Odmitnout prepinac "Zaroven zablokovat jezdce".
    var offersBlock = true
    var accept: () async -> Void
    var reject: (_ block: Bool) async -> Void
}

// MARK: - Obsah nahledu (bez posuvu a tlacitek)

/// Kdo a kdy, komentar a radky zmen. Bez `ScrollView`, at jde vlozit i do karty moderace (krok 4).
struct EditReviewContent: View {
    let suggestion: EditSuggestion
    var spotName: String
    /// Dnesni hodnoty spotu: pole, ktera autor mezitim zmenil, se oznaci (nil = neoznacovat).
    var current: EditSnapshot?
    /// Text u oznaceneho pole. Autor: "zmenil jsi", moderace: "zmenil autor".
    var skippedNote: LocalizedStringKey = "You changed this in the meantime. Your value stays."

    private var rows: [EditReviewRow] { EditReviewRows.make(suggestion.changes, current: current) }

    /// Typ pinu na mapce: navrzeny, jinak dnesni.
    private var pinType: SpotType {
        SpotType(rawValue: suggestion.changes.type?.to ?? current?.typeRaw ?? "") ?? .other
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            ForEach(rows) { row in
                EditFieldChange(row: row, pinType: pinType, skippedNote: skippedNote)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !spotName.isEmpty {
                Text(spotName)
                    .font(.title3.weight(.heavy))
            }
            Label {
                Text(verbatim: "\(suggestion.authorName.isEmpty ? String(localized: "A rider") : suggestion.authorName) · \(suggestion.createdAt.formatted(.relative(presentation: .named)))")
            } icon: {
                Image(systemName: "person.fill")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            if !suggestion.comment.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "quote.opening")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text(suggestion.comment)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }
}

/// Jedno pole: nazev, stara hodnota preskrtnuta sede, nova zelene. Poloha jako mapka se dvema piny.
private struct EditFieldChange: View {
    let row: EditReviewRow
    let pinType: SpotType
    let skippedNote: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(row.field.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            if let from = row.from, let to = row.to {
                EditMoveMap(from: from.coordinate, to: to.coordinate, type: pinType)
                    .frame(height: 170)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                Text(row.new)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(editNewColor)
            } else {
                value(row.old, type: row.oldType)
                    .strikethrough(true, color: .secondary)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("Now: \(row.old)"))
                value(row.new, type: row.newType)
                    .fontWeight(.semibold)
                    .foregroundStyle(editNewColor)
                    .accessibilityLabel(Text("Suggested: \(row.new)"))
            }
            if row.isSkipped {
                Text(skippedNote)
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .opacity(row.isSkipped ? 0.6 : 1)
    }

    @ViewBuilder
    private func value(_ text: String, type: SpotType?) -> some View {
        HStack(spacing: 10) {
            if let type {
                Image(type.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 26)
            }
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Mapka bez ovladani: stare misto sedou teckou, nove pinem typu spotu.
private struct EditMoveMap: View {
    let from: CLLocationCoordinate2D
    let to: CLLocationCoordinate2D
    let type: SpotType

    private var region: MKCoordinateRegion {
        let center = CLLocationCoordinate2D(latitude: (from.latitude + to.latitude) / 2, longitude: (from.longitude + to.longitude) / 2)
        return .around(center, meters: max(OnSiteCheck.distance(from, to) * 2.8, 120))
    }

    var body: some View {
        Map(initialPosition: .region(region), interactionModes: []) {
            Annotation("", coordinate: from, anchor: .center) {
                Circle()
                    .fill(Color.gray)
                    .frame(width: 16, height: 16)
                    .overlay(Circle().stroke(.white, lineWidth: 3))
                    .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                    .accessibilityLabel(Text("Now"))
            }
            Annotation("", coordinate: to, anchor: .bottom) {
                Image(type.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 34, height: 34 * 84 / 72)
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                    .accessibilityLabel(Text("Suggested"))
            }
        }
        .mapStyle(.hybrid(pointsOfInterest: .excludingAll))
        .allowsHitTesting(false)
    }
}

// MARK: - Nahled s tlacitky

/// Nahled navrhu s posuvem a tlacitky dole (kdyz je `decision`).
struct EditReviewView: View {
    let suggestion: EditSuggestion
    var spotName: String
    var current: EditSnapshot?
    var decision: EditReviewDecision?

    @State private var isRejecting = false
    @State private var alsoBlock = false
    @State private var isWorking = false

    var body: some View {
        ScrollView {
            EditReviewContent(suggestion: suggestion, spotName: spotName, current: current)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
        }
        .safeAreaInset(edge: .bottom) {
            if let decision {
                buttons(decision)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(.bar)
            }
        }
        .animation(.snappy(duration: 0.2), value: isRejecting)
        #if DEBUG
        // `-editReviewAccept` / `-editReviewReject` (s `-editReviewBlock`): po 3 s samo rozhodne (zkouseni v simulatoru).
        .task {
            guard let decision else { return }
            let args = ProcessInfo.processInfo.arguments
            guard args.contains("-editReviewAccept") || args.contains("-editReviewReject") else { return }
            try? await Task.sleep(for: .seconds(3))
            if args.contains("-editReviewAccept") {
                await run { await decision.accept() }
            } else {
                isRejecting = true
                alsoBlock = args.contains("-editReviewBlock")
                try? await Task.sleep(for: .seconds(2))
                let block = alsoBlock
                await run { await decision.reject(block) }
            }
        }
        #endif
    }

    @ViewBuilder
    private func buttons(_ decision: EditReviewDecision) -> some View {
        if isWorking {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 50)
        } else if isRejecting {
            VStack(spacing: 12) {
                if decision.offersBlock && !suggestion.authorID.isEmpty {
                    Toggle("Also block this rider", isOn: $alsoBlock)
                        .font(.subheadline.weight(.semibold))
                }
                HStack(spacing: 12) {
                    Button {
                        isRejecting = false
                        alsoBlock = false
                    } label: {
                        Text("Cancel")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.bordered)
                    Button(role: .destructive) {
                        let block = alsoBlock
                        Task { await run { await decision.reject(block) } }
                    } label: {
                        Text(decision.rejectTitle)
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }
            }
        } else {
            HStack(spacing: 12) {
                Button {
                    isRejecting = true
                } label: {
                    Label(decision.rejectTitle, systemImage: "xmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.bordered)
                .tint(.red)
                Button {
                    Task { await run { await decision.accept() } }
                } label: {
                    Label(decision.acceptTitle, systemImage: "checkmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
        }
    }

    private func run(_ action: () async -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        await action()
        isWorking = false
    }
}

// MARK: - Autor spotu

/// Nahled navrhu k mému spotu s Prijmout / Odmitnout (z karty spotu nebo z upozorneni).
struct EditReviewSheet: View {
    let item: EditItem

    @Environment(\.dismiss) private var dismiss
    @State private var message: String?

    private var center: EditSuggestionCenter { EditSuggestionCenter.shared }
    private var spot: Spot? { Community.shared.context?.liveSpot(item.suggestion.spotID) }

    var body: some View {
        NavigationStack {
            EditReviewView(suggestion: item.suggestion, spotName: spot?.name ?? "", current: spot.map(EditSnapshot.init(spot:)),
                           decision: EditReviewDecision(accept: accept, reject: reject))
                .navigationTitle("Suggested edit")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { dismiss() }
                    }
                }
                .alert("Not saved", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(message ?? "")
                }
        }
        .fontDesign(.rounded)
    }

    private func accept() async {
        switch await center.accept(item) {
        case .done:
            Community.shared.notice = String(localized: "Accepted. The spot is updated for everyone.")
            dismiss()
        case .stale:
            Community.shared.notice = String(localized: "The spot changed in the meantime. Nothing left to apply.")
            dismiss()
        case .notSignedIn:
            message = String(localized: "Sign in to iCloud to decide about suggestions.")
        case .failed:
            message = String(localized: "Couldn't save your decision. Check your connection and try again.")
        }
    }

    private func reject(_ block: Bool) async {
        switch await center.reject(item, block: block) {
        case .done, .stale:
            // Zablokovani ma vlastni hlasku (`Community.block`).
            if !block { Community.shared.notice = String(localized: "Rejected. The spot stays as it is.") }
            dismiss()
        case .notSignedIn:
            message = String(localized: "Sign in to iCloud to decide about suggestions.")
        case .failed:
            message = String(localized: "Couldn't save your decision. Check your connection and try again.")
        }
    }
}

/// Radek na karte mého spotu: "Navrh upravy od Ema", co meni a kdy. Tuk otevre nahled.
struct EditOwnerRow: View {
    let item: EditItem
    var open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: "pencil.line")
                    .foregroundStyle(editSuggestionColor)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Suggested edit from \(item.suggestion.authorName.isEmpty ? String(localized: "a rider") : item.suggestion.authorName)")
                        .font(.subheadline.weight(.semibold))
                    Text(verbatim: "\(item.suggestion.changes.fields.map(\.title).joined(separator: ", ")) · \(item.suggestion.createdAt.formatted(.relative(presentation: .named)))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 8)
                Text("Check")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color(uiColor: .secondarySystemFill), in: Capsule())
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
