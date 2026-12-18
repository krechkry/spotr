import SwiftUI
import UserNotifications

/// Kulate tlacitko se zvonkem vpravo nahore vedle prepinace mapy. Cervena tecka = neprectene upozorneni.
struct BellButton: View {
    var action: () -> Void
    private var center: AlertCenter { .shared }

    var body: some View {
        let unread = center.unreadCount > 0
        Button(action: action) {
            Image(systemName: unread ? "bell.fill" : "bell")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
                .overlay(alignment: .topTrailing) {
                    if unread {
                        Circle()
                            .fill(SpotrColors.rail)
                            .frame(width: 13, height: 13)
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                            .offset(x: -3, y: 3)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: unread)
        .accessibilityLabel(unread ? Text("Notifications, new") : Text("Notifications"))
    }
}

/// Seznam upozorneni: nejnovejsi nahore, tuk vede na spot, fotky ke schvaleni nebo crew.
/// Nova (jeste nevidena) jsou tucne s modrou teckou, zobrazena normalnim pismem a sedsi (Krystof 2026-12-06).
/// Zobrazene = videl jsem ho v seznamu: po zavreni seznamu, nebo hned po tuknuti na nej.
struct AlertsView: View {
    var open: (SpotrAlert) -> Void
    @Environment(\.dismiss) private var dismiss
    private var center: AlertCenter { .shared }

    var body: some View {
        NavigationStack {
            List {
                if !center.settings.isOn {
                    Section {
                        Text("Notifications are off.")
                            .foregroundStyle(.secondary)
                        Button("Turn on notifications") { center.settings.isOn = true }
                            .fontWeight(.semibold)
                    }
                } else {
                    if center.permission == .notDetermined && Community.shared.canContribute {
                        PushOfferCard()
                    }
                    if center.visible.isEmpty {
                        ContentUnavailableView {
                            Label("No notifications", systemImage: "bell")
                        } description: {
                            Text("Ratings and photos for your shared spots and news from your crews show up here.")
                        }
                        .listRowBackground(Color.clear)
                    }
                    ForEach(center.visible) { alert in
                        Button {
                            center.markRead(alert)
                            open(alert)
                        } label: {
                            AlertRow(alert: alert, isNew: !alert.isRead)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        AlertSettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Notification settings")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .refreshable {
                await Community.shared.refreshPending()
                await center.refresh()
            }
        }
        .fontDesign(.rounded)
        .task {
            await center.refreshPermission()
            await center.refresh()
        }
        // Po zavreni je vsechno, co bylo videt, zobrazene (tecka na zvonku a cislo na ikone zmizi).
        .onDisappear { center.markAllRead() }
    }
}

/// Nabidka push upozorneni (jen kdyz jeste nebylo rozhodnuto, zadny dotaz hned po spusteni).
private struct PushOfferCard: View {
    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("Get a push when someone rates your spot, adds a photo or joins your crew. Nothing else, no reminders.")
                    .font(.subheadline)
                Button {
                    Task { await AlertCenter.shared.requestPermissionIfNeeded() }
                } label: {
                    Text("Allow push notifications")
                        .font(.subheadline.weight(.bold))
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.vertical, 4)
        }
    }
}

/// Jeden radek: ikonka druhu, nadpis, spot nebo crew a kdo, cas.
struct AlertRow: View {
    let alert: SpotrAlert
    var isNew = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AlertIcon(kind: alert.kind)
                .opacity(isNew ? 1 : 0.55)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(AlertText.title(alert))
                        .font(.subheadline.weight(isNew ? .heavy : .regular))
                        .foregroundStyle(isNew ? .primary : .secondary)
                    if alert.kind == .rating, alert.stars > 0 {
                        Text(String(repeating: "★", count: min(alert.stars, 5)))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(SpotrColors.drop)
                            .opacity(isNew ? 1 : 0.6)
                            .accessibilityLabel(Text("\(alert.stars) stars"))
                    }
                }
                Text(AlertText.detail(alert))
                    .font(.subheadline)
                    .foregroundStyle(isNew ? .secondary : .tertiary)
                    .lineLimit(2)
                Text(alert.date, format: .relative(presentation: .named))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
            if isNew {
                Circle()
                    .fill(Color.blue)
                    .frame(width: 9, height: 9)
                    .padding(.top, 6)
                    .accessibilityLabel(Text("New"))
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

/// Ikonka druhu v barvach mapy.
struct AlertIcon: View {
    let kind: AlertKind
    var size: CGFloat = 36

    var body: some View {
        Image(systemName: Self.symbol(kind))
            .font(.system(size: size * 0.42, weight: .bold))
            .foregroundStyle(Self.color(kind) == SpotrColors.drop ? SpotrColors.darkGlyph : .white)
            .frame(width: size, height: size)
            .background(Self.color(kind).gradient, in: Circle())
            .accessibilityHidden(true)
    }

    static func symbol(_ kind: AlertKind) -> String {
        switch kind {
        case .rating: "star.fill"
        case .photoToApprove: "photo.badge.checkmark.fill"
        case .photoApproved: "checkmark.seal.fill"
        case .crewJoined: "person.3.fill"
        case .report: "flag.fill"
        case .spotRemoved: "eye.slash.fill"
        case .knowledge: "flame.fill"
        case .spotToReview: "hand.thumbsup.fill"
        case .spotApproved: "checkmark.circle.fill"
        case .spotRejected: "xmark.circle.fill"
        case .photoRejected: "eye.slash.fill"
        case .editSuggested: "pencil.line"
        case .editApplied: "checkmark.circle.fill"
        case .editAccepted: "pencil.and.outline"
        case .editRejected: "xmark.circle.fill"
        case .editToReview: "pencil.line"
        }
    }

    static func color(_ kind: AlertKind) -> Color {
        switch kind {
        case .rating: SpotrColors.drop
        case .photoToApprove: Color(red: 0.91, green: 0.33, blue: 0.55)
        case .photoApproved: SpotrColors.box
        case .crewJoined: Color(red: 0.96, green: 0.55, blue: 0.15)
        case .report: SpotrColors.rail
        case .spotRemoved: Color(red: 0.45, green: 0.47, blue: 0.52)
        case .knowledge: SpotrColors.trans
        case .spotToReview: SpotrColors.rail
        case .spotApproved: SpotrColors.box
        case .spotRejected, .photoRejected, .editRejected: Color(red: 0.45, green: 0.47, blue: 0.52)
        case .editSuggested, .editToReview: Color(red: 0.36, green: 0.42, blue: 0.95)
        case .editApplied, .editAccepted: SpotrColors.box
        }
    }
}

/// Menu > Upozorneni: hlavni vypinac a vypinac pro kazdy druh. Vypnute se neukazuje ani nepushuje.
struct AlertSettingsView: View {
    private var center: AlertCenter { .shared }

    var body: some View {
        @Bindable var alerts = AlertCenter.shared
        List {
            Section {
                Toggle("Notifications", isOn: $alerts.settings.isOn)
                    .fontWeight(.semibold)
            } footer: {
                Text("Only things about your spots and crews. Spotr never reminds you to come back.")
            }
            if center.settings.isOn {
                Section {
                    ForEach(center.kinds) { kind in
                        Toggle(isOn: binding(kind)) {
                            HStack(spacing: 12) {
                                AlertIcon(kind: kind, size: 30)
                                Text(AlertText.kindName(kind))
                            }
                        }
                    }
                } header: {
                    Text("Notify me about")
                }
                Section {
                    switch center.permission {
                    case .denied:
                        Text("Push notifications are off in iPhone Settings. The red dot on the bell still works.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Link("Open iPhone Settings", destination: URL(string: UIApplication.openSettingsURLString)!)
                    case .notDetermined:
                        Button("Allow push notifications") {
                            Task { await center.requestPermissionIfNeeded() }
                        }
                    default:
                        Label("Push notifications are on", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Push")
                }
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .fontDesign(.rounded)
        .task { await center.refreshPermission() }
    }

    private func binding(_ kind: AlertKind) -> Binding<Bool> {
        Binding {
            !center.settings.disabled.contains(kind)
        } set: { on in
            center.settings.set(kind, on: on)
        }
    }
}
