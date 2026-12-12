import SwiftUI

/// Obrazovka moderace jako Tinder (Krystof 2026-12-02): fotka pres celou obrazovku, pod ni velky nazev, typ
/// a popis. Swipe doprava schvali (nahlaseni: Nechat), doleva odmitne (nahlaseni: Odstranit) s rychlym duvodem.
/// Pozadi se pri tahu plynule barvi zelene nebo cervene. Tlacitka a Zpet pro jistotu: posledni rozhodnuti
/// se zapise az s dalsim nebo pri zavreni (`ModDeck`), takze Zpet ho jen vrati.
struct ModerationDeckView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var deck = ModDeck<ModCard>([])
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var saveError: String?
    /// Tah prstem (body).
    @State private var drag: CGSize = .zero
    /// Karta odleti: -1 doleva, 1 doprava, 0 je na miste.
    @State private var fly: CGFloat = 0
    /// Karta odletela doleva, ceka se na duvod.
    @State private var askReason = false
    @State private var photoIndex = 0
    /// Smer posledniho rozhodnuti (Zpet vrati kartu z te strany).
    @State private var lastDirection: CGFloat = 0
    @State private var crossed = false

    private var community: Community { .shared }
    private static let threshold: CGFloat = 110
    /// Jezdec s LVL 21+ bez role Moderator: swipe je hlas (od 2026-12-06).
    private var isVoter: Bool { !community.isModerator }

    /// -1 (odmitnout) az 1 (schvalit) podle tahu.
    private var progress: CGFloat {
        if askReason { return -1 }
        if fly != 0 { return fly }
        return max(-1, min(1, drag.width / Self.threshold))
    }

    var body: some View {
        ZStack {
            background
            VStack(spacing: 14) {
                header
                ZStack {
                    if isLoading {
                        ProgressView().controlSize(.large)
                    } else if let loadError {
                        ContentUnavailableView(loadError, systemImage: "wifi.exclamationmark")
                    } else if let card = deck.current {
                        if let next = deck.next {
                            ModCardView(card: next, photoIndex: .constant(0))
                                .scaleEffect(0.94)
                                .brightness(-0.25)
                                .allowsHitTesting(false)
                        }
                        cardView(card)
                    } else {
                        doneView
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Krizek a fajfka jen kdyz je karta na rozhodnuti (od verze 1.1, Krystof 2026-12-12).
                if deck.current != nil { buttons }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) { saveErrorBanner }
            if askReason, let card = deck.current {
                reasonPanel(card)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .fontDesign(.rounded)
        .task {
            await load()
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demoSwipe") { await playDemo() }
            if ProcessInfo.processInfo.arguments.contains("-demoSwipeAll") { await swipeAll() }
            #endif
        }
        .onDisappear { if let last = deck.finish() { commit(last) } }
        .sensoryFeedback(.impact(weight: .medium), trigger: crossed) { _, new in new }
        .onChange(of: abs(drag.width) > Self.threshold) { _, over in crossed = over }
    }

    // MARK: Pozadi a hlavicka

    private var background: some View {
        ZStack {
            Color(white: 0.09)
            Color.green.opacity(Double(max(progress, 0)) * 0.85)
            Color.red.opacity(Double(max(-progress, 0)) * 0.85)
        }
        .ignoresSafeArea()
        .animation(.easeOut(duration: 0.12), value: progress)
    }

    private var header: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .bold))
                    .frame(width: 40, height: 40)
                    .background(.white.opacity(0.14), in: Circle())
            }
            .accessibilityLabel("Close")
            Spacer()
            VStack(spacing: 1) {
                Text(deck.current.map { $0.isNewSpot ? (isVoter ? String(localized: "Your vote") : String(localized: "New spot")) : String(localized: "Reported") } ?? String(localized: "Moderation"))
                    .font(.headline.weight(.heavy))
                if !deck.cards.isEmpty {
                    Text(verbatim: "\(min(deck.index + 1, deck.cards.count)) / \(deck.cards.count)")
                        .font(.caption.weight(.semibold))
                        .opacity(0.7)
                }
            }
            Spacer()
            Color.clear.frame(width: 40, height: 40)
        }
        .foregroundStyle(.white)
        .padding(.top, 6)
    }

    // MARK: Karta

    private func cardView(_ card: ModCard) -> some View {
        ModCardView(card: card, photoIndex: $photoIndex)
            .overlay(alignment: .top) { stamp(card) }
            .offset(x: drag.width + fly * 700, y: drag.height * 0.15)
            .rotationEffect(.degrees(Double(drag.width / 22 + fly * 14)), anchor: .bottom)
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { drag = $0.translation }
                    .onEnded { value in
                        let width = value.translation.width + (value.predictedEndTranslation.width - value.translation.width) * 0.3
                        if width > Self.threshold {
                            approve()
                        } else if width < -Self.threshold {
                            startReject()
                        } else {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { drag = .zero }
                        }
                    }
            )
            .id(card.id)
            .accessibilityAction(named: card.isNewSpot ? Text("Approve") : Text("Keep")) { approve() }
            .accessibilityAction(named: card.isNewSpot ? Text("Reject") : Text("Take down")) { startReject() }
    }

    /// Velky napis pres kartu podle smeru (jako razitko).
    private func stamp(_ card: ModCard) -> some View {
        let right = progress > 0
        let text = right
            ? (card.isNewSpot ? String(localized: "APPROVE") : String(localized: "KEEP"))
            : (card.isNewSpot ? String(localized: "REJECT") : String(localized: "TAKE DOWN"))
        return Text(text)
            .font(.system(size: 34, weight: .black, design: .rounded))
            .foregroundStyle(right ? Color.green : Color.red)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(right ? Color.green : Color.red, lineWidth: 4))
            .rotationEffect(.degrees(right ? -12 : 12))
            .frame(maxWidth: .infinity, alignment: right ? .leading : .trailing)
            .padding(.top, 40)
            .padding(.horizontal, 22)
            .opacity(Double(min(1, abs(progress) * 1.4)))
            .allowsHitTesting(false)
    }

    // MARK: Tlacitka

    private var buttons: some View {
        HStack(spacing: 28) {
            roundButton("xmark", color: .red, size: 66) { startReject() }
                .accessibilityLabel(deck.current?.isNewSpot == false ? Text("Take down") : Text("Reject"))
            roundButton("arrow.uturn.backward", color: .white, size: 48) { undo() }
                .opacity(deck.canUndo ? 1 : 0.35)
                .disabled(!deck.canUndo)
                .accessibilityLabel("Undo")
            roundButton("checkmark", color: .green, size: 66) { approve() }
                .accessibilityLabel(deck.current?.isNewSpot == false ? Text("Keep") : Text("Approve"))
        }
    }

    /// Hlaska, ze se rozhodnuti neulozilo. Mimo tlacitka, at je videt i po posledni karte.
    @ViewBuilder private var saveErrorBanner: some View {
        if let saveError {
            Text(saveError)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.black.opacity(0.75), in: Capsule())
                .padding(.bottom, deck.current == nil ? 24 : 92)
                .transition(.opacity)
        }
    }

    private func roundButton(_ symbol: String, color: Color, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.4, weight: .heavy))
                .foregroundStyle(color == .white ? Color.black : color)
                .frame(width: size, height: size)
                .background(.white, in: Circle())
                .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }

    // MARK: Duvod odmitnuti

    private func reasonPanel(_ card: ModCard) -> some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(alignment: .leading, spacing: 12) {
                Text(card.isNewSpot ? "Why not?" : "Why take it down?")
                    .font(.title3.weight(.heavy))
                Text(!card.isNewSpot ? "Nobody will see it anymore. The author gets a notification."
                     : isVoter ? "Your vote is a no. After 48 hours the majority decides, the author gets the most common reason."
                     : "The author keeps the spot on their map and gets a notification with the reason.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(ReportReason.choices) { reason in
                        Button {
                            reject(reason)
                        } label: {
                            Text(reason.name)
                                .font(.subheadline.weight(.bold))
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .padding(.horizontal, 6)
                                .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .foregroundStyle(Color.red)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Button {
                    cancelReject()
                } label: {
                    Text("Cancel")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
            }
            .padding(18)
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .padding(10)
        }
    }

    // MARK: Hotovo

    private var doneView: some View {
        VStack(spacing: 14) {
            Image(systemName: deck.cards.isEmpty ? "checkmark.shield.fill" : "checkmark.circle.fill")
                .font(.system(size: 64, weight: .bold))
            Text(deck.cards.isEmpty ? "Nothing to decide" : "All done")
                .font(.title.weight(.heavy))
            Text(deck.cards.isEmpty
                 ? (isVoter ? String(localized: "No new spots are waiting for your vote.") : String(localized: "No new spots or reports are waiting."))
                 : isVoter ? String(localized: "Votes: \(deck.decided)") : String(localized: "Decided: \(deck.decided)"))
                .font(.body)
                .opacity(0.8)
            Button("Close") { dismiss() }
                .font(.headline)
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(.black)
                .padding(.top, 8)
            // Posledni rozhodnuti jde jeste vratit, proto tu zustava jen male Zpet.
            if deck.canUndo {
                Button {
                    undo()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .padding()
    }

    // MARK: Akce

    private func approve() {
        guard deck.current != nil, !askReason else { return }
        withAnimation(.easeIn(duration: 0.22)) { fly = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { decide(.approve, direction: 1) }
    }

    private func startReject() {
        guard deck.current != nil, !askReason else { return }
        withAnimation(.easeIn(duration: 0.22)) { fly = -1 }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9).delay(0.12)) { askReason = true }
    }

    private func reject(_ reason: ReportReason) {
        withAnimation(.easeOut(duration: 0.2)) { askReason = false }
        decide(.reject(reason), direction: -1)
    }

    private func cancelReject() {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
            askReason = false
            fly = 0
            drag = .zero
        }
    }

    private func decide(_ verdict: ModVerdict, direction: CGFloat) {
        if let previous = deck.decide(verdict) { commit(previous) }
        lastDirection = direction
        var plain = Transaction()
        plain.disablesAnimations = true
        withTransaction(plain) {
            fly = 0
            drag = .zero
            photoIndex = 0
        }
    }

    private func undo() {
        guard deck.undo() else { return }
        var plain = Transaction()
        plain.disablesAnimations = true
        withTransaction(plain) {
            fly = lastDirection
            photoIndex = 0
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) { fly = 0 }
    }

    private func commit(_ item: (card: ModCard, verdict: ModVerdict)) {
        Task {
            let ok = await community.decide(item.card, item.verdict)
            if !ok {
                withAnimation {
                    saveError = isVoter ? String(localized: "Vote not saved. Check your connection and iCloud.")
                        : String(localized: "Not saved. Your iCloud account needs the Moderator role.")
                }
                try? await Task.sleep(for: .seconds(3))
                withAnimation { saveError = nil }
            }
        }
    }

    #if DEBUG
    /// Jen simulator (`-demoSwipe`): sam prehraje tah doprava, schvaleni, tah doleva, duvod a Zpet (na nahravani videa).
    private func playDemo() async {
        func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        func dragTo(_ x: CGFloat, steps: Int = 20) async {
            let start = drag.width
            for i in 1...steps {
                drag = CGSize(width: start + (x - start) * CGFloat(i) / CGFloat(steps), height: 0)
                try? await Task.sleep(for: .milliseconds(30))
            }
        }
        await wait(1.5)
        photoIndex = 1
        await wait(1)
        photoIndex = 0
        await wait(0.8)
        await dragTo(70)
        await wait(0.6)
        await dragTo(0)
        await wait(0.4)
        await dragTo(140)
        await wait(0.3)
        approve()
        await wait(1.5)
        await dragTo(-140)
        await wait(0.3)
        startReject()
        await wait(2)
        reject(.notASpot)
        await wait(1.5)
        undo()
        await wait(1.5)
    }

    /// Jen simulator (`-demoSwipeAll`): schvali vsechny karty, at je videt obrazovka Hotovo s malym Zpet.
    private func swipeAll() async {
        while deck.current != nil {
            try? await Task.sleep(for: .seconds(0.6))
            approve()
            try? await Task.sleep(for: .seconds(0.4))
        }
    }
    #endif

    private func load() async {
        #if DEBUG
        // Jen simulator (`-demoReviewEmpty`): nic neceka.
        if ProcessInfo.processInfo.arguments.contains("-demoReviewEmpty") { isLoading = false; return }
        #endif
        do {
            deck = ModDeck(try await community.fetchModCards())
            loadError = nil
        } catch {
            loadError = String(localized: "Can't load right now.")
        }
        isLoading = false
    }
}

/// Karta: fotka pres celou sirku (tuk vlevo / vpravo listuje dalsi fotky), pod ni velky nazev, typ a popis.
struct ModCardView: View {
    let card: ModCard
    @Binding var photoIndex: Int

    var body: some View {
        GeometryReader { geo in
        VStack(alignment: .leading, spacing: 0) {
            photo
                .frame(height: geo.size.height * 0.6)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(card.name.isEmpty ? String(localized: "Untitled spot") : card.name)
                        .font(.system(size: 32, weight: .heavy, design: .rounded))
                        .lineLimit(3)
                        .minimumScaleFactor(0.7)
                    HStack(spacing: 8) {
                        if let type = card.type {
                            Label {
                                Text(type.name)
                            } icon: {
                                Circle().fill(type.color).frame(width: 12, height: 12)
                            }
                            .font(.title3.weight(.bold))
                        }
                        if card.verified {
                            Label("On site", systemImage: "checkmark.seal.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.green)
                        }
                    }
                    if case .report(_, let count) = card.source {
                        reportInfo(count: count)
                    }
                    if card.isNewSpot, let decidesAt = card.decidesAt {
                        voteInfo(decidesAt)
                    }
                    if !card.note.isEmpty {
                        Text(card.note)
                            .font(.title3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(byline)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        }
        .background(Color(uiColor: .systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
    }

    private var byline: String {
        let who = card.authorName.isEmpty ? String(localized: "Anonymous") : card.authorName
        return "\(who) · \(card.date.formatted(date: .abbreviated, time: .shortened))"
    }

    private var photo: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                if card.photoIDs.isEmpty {
                    Color(uiColor: .secondarySystemFill)
                        .overlay {
                            Label("No photo", systemImage: "photo")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                } else {
                    let index = min(photoIndex, card.photoIDs.count - 1)
                    StoredPhoto(id: card.photoIDs[index])
                        // Video hraje potichu dokola, at moderator vidi cele (od verze 1.1).
                        .overlay {
                            if VideoRules.isVideo(card.photoIDs[index]) {
                                SpotVideo(id: card.photoIDs[index], shown: .publicIfAvailable)
                            }
                        }
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .id(card.photoIDs[index])
                }
                if card.photoIDs.count > 1 {
                    HStack(spacing: 4) {
                        ForEach(card.photoIDs.indices, id: \.self) { i in
                            Capsule()
                                .fill(.white.opacity(i == photoIndex ? 0.95 : 0.4))
                                .frame(height: 4)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
                    .shadow(color: .black.opacity(0.3), radius: 2)
                }
            }
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { value in
                guard card.photoIDs.count > 1 else { return }
                if value.location.x > proxy.size.width / 2 {
                    photoIndex = min(photoIndex + 1, card.photoIDs.count - 1)
                } else {
                    photoIndex = max(photoIndex - 1, 0)
                }
            })
        }
        .accessibilityLabel(card.photoIDs.count > 1 ? Text("Photo \(photoIndex + 1) of \(card.photoIDs.count)") : Text("Spot photo"))
    }

    /// Hlasy jezdcu s LVL 21+ (ano, ne) a kdy rozhodnou.
    private func voteInfo(_ decidesAt: Date) -> some View {
        HStack(spacing: 12) {
            Label("\(card.votesYes)", systemImage: "hand.thumbsup.fill")
                .foregroundStyle(.green)
                .accessibilityLabel(Text("Yes votes: \(card.votesYes)"))
            Label("\(card.votesNo)", systemImage: "hand.thumbsdown.fill")
                .foregroundStyle(.red)
                .accessibilityLabel(Text("No votes: \(card.votesNo)"))
            Spacer(minLength: 0)
            Text(decidesAt > Date()
                 ? String(localized: "Votes decide \(decidesAt.formatted(.relative(presentation: .named)))", comment: "Moderation card: when the 48 hours of voting end, e.g. 'in 2 days'")
                 : String(localized: "48 hours are up", comment: "Moderation card: voting time is over, nobody decided"))
                .foregroundStyle(.secondary)
        }
        .font(.subheadline.weight(.bold))
        .monospacedDigit()
    }

    private func reportInfo(count: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(CountText.reports(count) + " · " + ModerationView.kindName(card.kind, targetID: card.id), systemImage: "flag.fill")
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(.red)
            ForEach(card.reasons, id: \.0) { reason, n in
                Text(verbatim: "\(reason.name) \(n)×")
                    .font(.subheadline.weight(.semibold))
            }
            ForEach(Array(card.notes.enumerated()), id: \.offset) { _, note in
                Text(verbatim: "\u{201C}\(note)\u{201D}")
                    .font(.subheadline.italic())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
