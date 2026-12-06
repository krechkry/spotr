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

/// Co ukazat v otazce "Tohle nevypada jako spot": pri pridani spotu (`PendingNotSpot`)
/// nebo u fotky pridane v Upravit (`EditorNotSpot`, od 2026-12-06).
struct NotSpotContent {
    /// Nahledy fotek, ktere nevypadaji jako spot (nejvys tri se ukazou).
    var thumbnails: [UIImage?]
    var reason: PhotoBlockReason
    /// Kolik fotek nevypada jako spot.
    var count: Int
    /// Vsechny fotky jsou spatne: "Vybrat jinou fotku" misto "Odebrat fotku".
    var isAll: Bool
    /// Upravit: jde jen o fotku (spot uz existuje), bez Zrusit, "Odebrat fotku" je nepridat.
    var isEditing = false

    init(_ pending: PendingNotSpot) {
        thumbnails = pending.blocked.map(\.photo.thumbnail)
        reason = pending.blocked.first?.reason ?? .home
        count = pending.blocked.count
        isAll = pending.isAll
    }

    init(editing thumbnails: [UIImage?], reason: PhotoBlockReason) {
        self.thumbnails = thumbnails
        self.reason = reason
        count = thumbnails.count
        isAll = false
        isEditing = true
    }
}

/// Otazka hned po vyberu fotky: proc to nevypada jako spot a co dal.
/// Vybrat jinou fotku (vsechny fotky spatne) nebo Odebrat fotku (nektere), Pridat jen pro me, Zrusit.
/// V Upravit: Odebrat fotku, nebo Pridat jen pro me (fotka zustane u spotu, verejna nebude).
struct NotSpotSheet: View {
    let content: NotSpotContent
    /// Vybrat jinou fotku / odebrat ty, co nevypadaji jako spot.
    var onReplace: () -> Void
    /// Pridat jen pro me: pridavaci okno s Nesdilet verejne (v Upravit fotka jen pro me).
    var onKeepPrivate: () -> Void
    var onCancel: () -> Void = {}

    init(pending: PendingNotSpot, onReplace: @escaping () -> Void, onKeepPrivate: @escaping () -> Void, onCancel: @escaping () -> Void) {
        content = NotSpotContent(pending)
        self.onReplace = onReplace
        self.onKeepPrivate = onKeepPrivate
        self.onCancel = onCancel
    }

    init(content: NotSpotContent, onReplace: @escaping () -> Void, onKeepPrivate: @escaping () -> Void) {
        self.content = content
        self.onReplace = onReplace
        self.onKeepPrivate = onKeepPrivate
    }

    private var reason: PhotoBlockReason { content.reason }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                thumbnails
                VStack(alignment: .leading, spacing: 6) {
                    Text(content.count > 1 && !content.isAll
                         ? Loc.string("\(CountText.photos(content.count)) don't look like a spot")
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
                    Label(content.isAll ? "Choose another photo" : content.count == 1 ? "Remove the photo" : "Remove those photos",
                          systemImage: content.isAll ? "photo.on.rectangle.angled" : "minus.circle")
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
                Group {
                    if content.isEditing {
                        Text(content.count == 1 ? "The photo stays with the spot just for you, it won't be public"
                                                : "The photos stay with the spot just for you, they won't be public")
                    } else {
                        Text("Just for you, won't be public")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                if !content.isEditing {
                    Button("Cancel", role: .cancel, action: onCancel)
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                }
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
            ForEach(Array(content.thumbnails.prefix(3).enumerated().reversed()), id: \.offset) { i, thumbnail in
                Group {
                    if let image = thumbnail {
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
