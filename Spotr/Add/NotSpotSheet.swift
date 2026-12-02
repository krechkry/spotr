import SwiftUI

/// Pridani, ktere ceka na odpoved "Tohle nevypada jako spot" (pridavaci okno se jeste neotevrelo).
/// Krystof: "Důležitý je aby se na to díval před začátkem vyplňování čehokoliv. Musí ti to flagnout hned
/// a říct že to vypadá jako něco co není spot." (2026-12-02)
struct PendingNotSpot: Identifiable {
    let id = UUID()
    let request: AddRequest
    /// Fotky, ktere nevypadaji jako spot, a proc (titulni prvni).
    let blocked: [(photo: NewSpotPhoto, reason: PhotoBlockReason)]
    /// Kontrola shody probehla soucasne: po "Pridat jen pro me" se pokracuje k ni.
    let duplicates: DuplicatePrecheck

    /// Vsechny fotky pridani nevypadaji jako spot (zadna by nezbyla).
    var isAll: Bool { blocked.count == request.allPhotos.count }
}

/// Otazka hned po vyberu fotky: proc to nevypada jako spot a co dal.
/// Vybrat jinou fotku (vsechny fotky spatne) nebo Odebrat fotku (nektere), Pridat jen pro me, Zrusit.
struct NotSpotSheet: View {
    let pending: PendingNotSpot
    /// Vybrat jinou fotku / odebrat ty, co nevypadaji jako spot.
    var onReplace: () -> Void
    /// Pridat jen pro me: pridavaci okno s Nesdilet verejne.
    var onKeepPrivate: () -> Void
    var onCancel: () -> Void

    private var reason: PhotoBlockReason { pending.blocked.first?.reason ?? .home }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                thumbnails
                VStack(alignment: .leading, spacing: 6) {
                    Text(pending.blocked.count > 1 && !pending.isAll
                         ? Loc.string("\(CountText.photos(pending.blocked.count)) don't look like a spot")
                         : String(localized: "This doesn't look like a spot"))
                        .font(.title3.weight(.heavy))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(PhotoGate.addingNotice(reason))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(spacing: 10) {
                Button(action: onReplace) {
                    Label(pending.isAll ? "Choose another photo" : pending.blocked.count == 1 ? "Remove the photo" : "Remove those photos",
                          systemImage: pending.isAll ? "photo.on.rectangle.angled" : "minus.circle")
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .foregroundStyle(.white)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                Button(action: onKeepPrivate) {
                    Label("Add just for me", systemImage: "lock.fill")
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .foregroundStyle(Color.accentColor)
                        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                Text("Just for you, won't be public")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                Button("Cancel", role: .cancel, action: onCancel)
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
            }
            .font(.headline.weight(.bold))
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .frame(maxHeight: .infinity, alignment: .top)
        .fontDesign(.rounded)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled()
        #if DEBUG
        // `-notSpotPrivate`: po chvilce samo "Pridat jen pro me" (zkouseni v simulatoru).
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-notSpotPrivate") else { return }
            try? await Task.sleep(for: .seconds(2.5))
            onKeepPrivate()
        }
        #endif
    }

    /// Nahled fotek, ktere nevypadaji jako spot (nejvys tri pres sebe).
    private var thumbnails: some View {
        ZStack {
            ForEach(Array(pending.blocked.prefix(3).enumerated().reversed()), id: \.offset) { i, item in
                Group {
                    if let image = item.photo.thumbnail {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Color(uiColor: .tertiarySystemFill)
                    }
                }
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color(uiColor: .systemBackground), lineWidth: 2))
                .rotationEffect(.degrees(Double(i) * -6))
                .offset(x: CGFloat(i) * -4)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Color.orange, in: Circle())
                .offset(x: 6, y: 6)
        }
        .accessibilityHidden(true)
    }
}
