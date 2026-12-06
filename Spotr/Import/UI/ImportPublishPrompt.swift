import SwiftUI
import SwiftData

/// Nabidka "Zverejnit N hotovych spotu?" (od 2026-12-06, pravidla v `ImportPublishRule`).
struct ImportPublishOffer: Identifiable {
    enum Kind {
        /// Hned po importu.
        case afterImport
        /// Jednou pri spusteni pro importy, ktere uz v telefonu byly.
        case oldImports
        /// Tlacitko v Moje importy > import.
        case manual
    }

    let id = UUID()
    let spotIDs: [UUID]
    let kind: Kind
}

extension View {
    /// Otazka se Zverejnit a Ted ne, poprve pak pravidla komunity.
    func importPublishPrompt(_ offer: Binding<ImportPublishOffer?>) -> some View {
        modifier(ImportPublishPrompt(offer: offer))
    }
}

private struct ImportPublishPrompt: ViewModifier {
    @Binding var offer: ImportPublishOffer?
    @Environment(\.modelContext) private var context
    @State private var waitingForRules: [UUID] = []
    @State private var isAskingRules = false

    func body(content: Content) -> some View {
        content
            .alert(title, isPresented: Binding(get: { offer != nil }, set: { if !$0 { offer = nil } })) {
                if let offer {
                    Button("Share spots") { accept(offer) }
                        .keyboardShortcut(.defaultAction)
                    Button("Not now", role: .cancel) { self.offer = nil }
                }
            } message: {
                Text(message)
            }
            #if DEBUG
            // `-importPublishYes`: nabidka se po chvili sama potvrdi (zkouseni v simulatoru).
            .onChange(of: offer?.id) { _, id in
                guard id != nil, ProcessInfo.processInfo.arguments.contains("-importPublishYes") else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    if let offer, offer.id == id { accept(offer) }
                }
            }
            #endif
            .sheet(isPresented: $isAskingRules) {
                CommunityRulesSheet {
                    isAskingRules = false
                    let ids = waitingForRules
                    waitingForRules = []
                    publish(ids)
                }
            }
    }

    private var title: String {
        guard let offer else { return "" }
        return Loc.string("Share \(CountText.readySpots(offer.spotIDs.count)) with the community?")
    }

    private var message: String {
        guard let offer else { return "" }
        var parts: [String] = []
        if offer.kind == .oldImports {
            parts.append(String(localized: "From your imported maps."))
        }
        parts.append(String(localized: "Each has a photo, a name and a type. Photos go through the spot check and faces get blurred."))
        let community = Community.shared
        parts.append(community.publishAnonymouslyByDefault || community.nickname.isEmpty
                     ? String(localized: "Shared anonymously.")
                     : String(localized: "Shared under your nickname."))
        var text = parts.joined(separator: " ")
        if offer.kind != .manual {
            text += "\n\n" + String(localized: "Not now keeps them only for you. You can share them later in Menu > My imports.")
        }
        return text
    }

    private func accept(_ offer: ImportPublishOffer) {
        self.offer = nil
        if Community.shared.rulesAccepted {
            publish(offer.spotIDs)
        } else {
            waitingForRules = offer.spotIDs
            // Alert se napred zavre, pak pravidla.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { isAskingRules = true }
        }
    }

    private func publish(_ ids: [UUID]) {
        let wanted = Set(ids)
        let spots = ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).filter { wanted.contains($0.id) }
        Task { await Community.shared.approveImportPublish(spots) }
    }
}

@MainActor
enum ImportPublishOffers {
    /// Kdy se appka spustila (staré importy = importovane pred timhle).
    static let launchedAt = Date()

    /// Nabidka po novem importu (spoty z `summary.spotIDs`), jednou na import.
    static func afterImport(spotIDs: [UUID], in context: ModelContext) -> ImportPublishOffer? {
        guard Community.shared.canPublish else { return nil }
        let wanted = Set(spotIDs)
        let ready = Community.shared.readyImportSpots(((try? context.fetch(FetchDescriptor<Spot>())) ?? []).filter { wanted.contains($0.id) })
        let offered = ImportPublishMemory.offered
        let bySource = Dictionary(grouping: ready, by: \.importSource)
        let sources = bySource.keys.filter { ImportPublishRule.offersAfterImport(source: $0, ready: bySource[$0]?.count ?? 0, offered: offered) }
        let open = sources.flatMap { bySource[$0] ?? [] }
        guard !open.isEmpty else { return nil }
        ImportPublishMemory.markOffered(sources)
        return ImportPublishOffer(spotIDs: open.map(\.id), kind: .afterImport)
    }

    /// Jednorazova nabidka u starych importu v telefonu (vsechny dosud nenabidnute importy v jedne otazce).
    static func oldImports(in context: ModelContext) -> ImportPublishOffer? {
        guard Community.shared.canPublish else { return nil }
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        // Jen importy, ktere v telefonu byly uz pred spustenim. Import z tohoto spusteni ma svou nabidku po ulozeni.
        let mine = all.filter { ImportLibrary.isImported($0, myID: CloudSync.shared.myID) && ($0.importedAt ?? .distantPast) < launchedAt }
        let ready = Community.shared.readyImportSpots(mine)
        let bySource = Dictionary(grouping: ready, by: \.importSource).mapValues(\.count)
        guard let offer = ImportPublishRule.launchOffer(readyBySource: bySource, offered: ImportPublishMemory.offered) else { return nil }
        ImportPublishMemory.markOffered(offer.sources)
        let sources = Set(offer.sources)
        return ImportPublishOffer(spotIDs: ready.filter { sources.contains($0.importSource) }.map(\.id), kind: .oldImports)
    }
}
