import SwiftUI

/// Obrazovka moderace: fotka pres celou sirku, pod ni velky nazev, typ a popis. Swipe do stran jen listuje
/// fotkami (Krystof 2026-12-12, driv swipe rozhodoval). Rozhoduji jen tlacitka dole: fajfka schvali
/// (nahlaseni: Nechat), krizek odmitne (nahlaseni: Odstranit) s rychlym duvodem. Posledni rozhodnuti
/// se zapise az s dalsim nebo pri zavreni (`ModDeck`), takze Zpet ho jen vrati.
///
/// Novy spot s vic fotkami ma dva kroky (`PhotoReview`): napred kazda fotka a video zvlast (po rozhodnuti samo
/// na dalsi), pak cely spot. Krok rika nadpis nahore a otazka nad tlacitky, vysledek fotek prouzky a stitky.
struct ModerationDeckView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var deck = ModDeck<ModCard>([])
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var saveError: String?
    /// Karta po rozhodnuti odleti: -1 doleva, 1 doprava, 0 je na miste.
    @State private var fly: CGFloat = 0
    /// Karta odletela doleva, ceka se na duvod.
    @State private var askReason = false
    @State private var photoIndex = 0
    /// Bliknuti pozadi po rozhodnuti o fotce (-1 cervena, 1 zelena).
    @State private var flash: CGFloat = 0
    /// Kdy padlo posledni rozhodnuti: druhe rychle tuknuti omylem nerozhodne dalsi fotku.
    @State private var lastTap = Date.distantPast
    /// Smer posledniho rozhodnuti (Zpet vrati kartu z te strany).
    @State private var lastDirection: CGFloat = 0

    private var community: Community { .shared }
    /// Jezdec s LVL 21+ bez role Moderator: rozhodnuti je hlas (od 2026-12-06).
    private var isVoter: Bool { !community.isModerator }

    /// -1 (odmitnuto) az 1 (schvaleno): barva pozadi a razitko, kdyz karta odleta.
    private var progress: CGFloat { askReason ? -1 : fly != 0 ? fly : flash * 0.45 }

    /// Rozhoduje se ted o zobrazene fotce (ne o celem spotu nebo nahlaseni).
    private var isPhotoStep: Bool { deck.current.map { $0.isNewSpot && $0.photoReview.step == .photos } ?? false }
    private var canUndo: Bool { deck.canUndo || deck.current?.photoReview.canUndo == true }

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
                if let card = deck.current {
                    VStack(spacing: 10) {
                        question(card)
                        buttons
                    }
                }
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
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-demoSwipeAll") { await swipeAll() }
            if let i = args.firstIndex(of: "-demoPhotos"), args.indices.contains(i + 1) { await playSteps(args[i + 1]) }
            #endif
        }
        .onDisappear { if let last = deck.finish() { commit(last) } }
        .sensoryFeedback(.impact(weight: .medium), trigger: fly) { _, new in new != 0 }
        .sensoryFeedback(.selection, trigger: deck.current?.photoReview.decisions)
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
                Text(title)
                    .font(.headline.weight(.heavy))
                    .contentTransition(.numericText())
                if !deck.cards.isEmpty {
                    Text(verbatim: subtitle)
                        .font(.caption.weight(.semibold))
                        .opacity(0.7)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Color.clear.frame(width: 40, height: 40)
        }
        .foregroundStyle(.white)
        .padding(.top, 6)
    }

    /// Nadpis = krok: "Fotka 2 ze 3", pak "Celý spot". U spotu s jednou fotkou jeden krok.
    private var title: String {
        guard let card = deck.current else { return String(localized: "Moderation") }
        // Navrh upravy ciziho spotu (od verze 1.2), schvaleny hlasy jen k zapsani.
        if card.isEdit { return card.editWrite ? String(localized: "Approved by votes") : String(localized: "Suggested edit") }
        if card.isPhotoCheck {
            // Jezdec prebil filtr fotek (od verze 1.2): jedna fotka nebo video ke kontrole.
            return card.photoIDs.first.map(VideoRules.isVideo) == true ? String(localized: "Video to check") : String(localized: "Photo to check")
        }
        guard card.isNewSpot else { return String(localized: "Reported") }
        let photos = card.photoReview.photoIDs
        if isPhotoStep, photos.indices.contains(photoIndex) {
            return VideoRules.isVideo(photos[photoIndex])
                ? String(localized: "Video \(photoIndex + 1) of \(photos.count)", comment: "Moderation step: deciding about one video of the spot")
                : String(localized: "Photo \(photoIndex + 1) of \(photos.count)")
        }
        return photos.count == 1 ? String(localized: "Photo and spot", comment: "Moderation step: a spot with one photo is decided at once") : String(localized: "Whole spot", comment: "Moderation step after all photos are decided")
    }

    /// "Tvuj hlas · 1 / 4"
    private var subtitle: String {
        let count = "\(min(deck.index + 1, deck.cards.count)) / \(deck.cards.count)"
        if deck.current?.isPhotoCheck == true { return String(localized: "Filter overruled") + " · " + count }
        if let card = deck.current, card.isEdit {
            let what = isVoter ? String(localized: "Your vote")
                : card.editWrite ? String(localized: "Not on the spot yet") : String(localized: "No answer from the author")
            return what + " · " + count
        }
        guard let card = deck.current, card.isNewSpot else { return count }
        return (isVoter ? String(localized: "Your vote") : String(localized: "New spot")) + " · " + count
    }

    /// Otazka nad tlacitky: o cem fajfka a krizek prave ted rozhoduji.
    private func question(_ card: ModCard) -> some View {
        let text: String
        if card.isReport {
            text = String(localized: "Keep it, or take it down?")
        } else if card.isEdit {
            text = card.editWrite ? String(localized: "Write the edit to the spot?") : String(localized: "Apply the edit to the spot?")
        } else if card.isPhotoCheck {
            text = card.photoIDs.first.map(VideoRules.isVideo) == true ? String(localized: "Is this video OK?") : String(localized: "Is this photo OK?")
        } else if isPhotoStep {
            text = VideoRules.isVideo(card.photoReview.photoIDs[min(photoIndex, card.photoReview.photoIDs.count - 1)])
                ? String(localized: "Is this video OK?") : String(localized: "Is this photo OK?")
        } else {
            text = String(localized: "Put the whole spot on the map?")
        }
        return Text(text)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.white)
            .contentTransition(.opacity)
    }

    // MARK: Karta

    private func cardView(_ card: ModCard) -> some View {
        ModCardView(card: card, photoIndex: $photoIndex)
            .overlay(alignment: .top) { stamp(card) }
            .offset(x: fly * 700)
            .rotationEffect(.degrees(Double(fly * 14)), anchor: .bottom)
            .id(card.id)
            .accessibilityAction(named: !card.isReport ? Text("Approve") : Text("Keep")) { yes() }
            .accessibilityAction(named: !card.isReport ? Text("Reject") : Text("Take down")) { no() }
    }

    /// Velky napis pres kartu podle smeru (jako razitko).
    private func stamp(_ card: ModCard) -> some View {
        let right = progress > 0
        let text = right
            ? (!card.isReport ? String(localized: "APPROVE") : String(localized: "KEEP"))
            : (!card.isReport ? String(localized: "REJECT") : String(localized: "TAKE DOWN"))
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
            .opacity(Double(min(1, abs(fly) * 1.4)))
            .allowsHitTesting(false)
    }

    // MARK: Tlacitka

    private var buttons: some View {
        HStack(spacing: 28) {
            roundButton("xmark", color: .red, size: 66) { no() }
                .accessibilityLabel(deck.current?.isReport == true ? Text("Take down") : Text("Reject"))
            roundButton("arrow.uturn.backward", color: .white, size: 48) { undo() }
                .opacity(canUndo ? 1 : 0.35)
                .disabled(!canUndo)
                .accessibilityLabel("Undo")
            roundButton("checkmark", color: .green, size: 66) { yes() }
                .accessibilityLabel(deck.current?.isReport == true ? Text("Keep") : Text("Approve"))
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
                .padding(.bottom, deck.current == nil ? 24 : 122)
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
                Text(card.isReport ? "Why take it down?" : card.photoReview.isAllRejected ? "No photo passed. Why?" : "Why not?")
                    .font(.title3.weight(.heavy))
                Text(card.photoReview.isAllRejected ? "Without a photo the spot can't go on the map. The author keeps it and gets a notification with the reason."
                     : card.isEdit ? (isVoter ? "Your vote is a no. After 48 hours the majority decides." : "The spot stays as it is. The rider gets a notification.")
                     : card.isPhotoCheck ? "Nobody else will see the photo, the author keeps it. They get a notification."
                     : card.isReport ? "Nobody will see it anymore. The author gets a notification."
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

    /// Fajfka: u fotky tahle fotka projde, jinak se schvali cely spot (nahlaseni: Nechat).
    private func yes() {
        guard canTap else { return }
        if isPhotoStep { decidePhoto(true) } else { approve() }
    }

    /// Krizek: u fotky tahle fotka neprojde, jinak duvod a odmitnuti celeho spotu (nahlaseni: Odstranit).
    private func no() {
        guard canTap else { return }
        if isPhotoStep { decidePhoto(false) } else { startReject() }
    }

    private var canTap: Bool {
        guard fly == 0, !askReason, Date().timeIntervalSince(lastTap) > 0.35 else { return false }
        lastTap = Date()
        return true
    }

    private func decidePhoto(_ passes: Bool) {
        guard let card = deck.current, photoIndex < card.photoIDs.count else { return }
        var next = photoIndex
        flash = passes ? 1 : -1
        withAnimation(.easeOut(duration: 0.3)) {
            deck.updateCurrent { next = $0.photoReview.decide(passes, at: photoIndex) }
            photoIndex = next
        }
        withAnimation(.easeOut(duration: 0.35).delay(0.12)) { flash = 0 }
        // Neprosla zadna fotka: spot schvalit nejde, rovnou se vybere duvod (Zrusit vrati posledni fotku).
        if deck.current?.photoReview.isAllRejected == true {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9).delay(0.25)) { askReason = true }
        }
    }

    private func approve() {
        guard let card = deck.current, !askReason, fly == 0, !card.photoReview.isAllRejected else { return }
        withAnimation(.easeIn(duration: 0.22)) { fly = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { decide(.approve, direction: 1) }
    }

    private func startReject() {
        guard deck.current != nil, !askReason, fly == 0 else { return }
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
        }
        if deck.current?.photoReview.isAllRejected == true { undoPhoto() }
    }

    private func undoPhoto() {
        var index: Int?
        withAnimation(.easeOut(duration: 0.3)) {
            deck.updateCurrent { index = $0.photoReview.undo() }
            if let index { photoIndex = index }
        }
    }

    private func decide(_ verdict: ModVerdict, direction: CGFloat) {
        if let previous = deck.decide(verdict) { commit(previous) }
        lastDirection = direction
        var plain = Transaction()
        plain.disablesAnimations = true
        withTransaction(plain) {
            fly = 0
            photoIndex = 0
        }
    }

    /// Zpet: napred posledni rozhodnuti o fotce u teto karty, pak predchozi karta (na kroku Cely spot).
    private func undo() {
        if deck.current?.photoReview.canUndo == true { return undoPhoto() }
        guard deck.undo() else { return }
        // U vracene karty neprosla zadna fotka: samotny spot rozhodnout nejde, vrati se i posledni fotka.
        var index = deck.current?.photoReview.firstPassedIndex ?? 0
        if deck.current?.photoReview.isAllRejected == true { deck.updateCurrent { index = $0.photoReview.undo() ?? 0 } }
        var plain = Transaction()
        plain.disablesAnimations = true
        withTransaction(plain) {
            fly = lastDirection
            photoIndex = index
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
    /// Jen simulator (`-demoSwipe`): sam prolistuje fotky prvni karty, pak tlacitky schvali, odmitne s duvodem a vrati (na nahravani videa).
    private func playDemo() async {
        func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
        await wait(1.5)
        for index in [1, 2, 1, 0] where index < (deck.current?.photoIDs.count ?? 0) {
            withAnimation { photoIndex = index }
            await wait(1)
        }
        yes()
        await wait(1.5)
        no()
        await wait(1.5)
        undo()
        await wait(1.5)
        no()
        await wait(1.5)
        yes()
        await wait(2)
        yes()
        await wait(1.5)
        no()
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
            yes()
            try? await Task.sleep(for: .seconds(0.4))
        }
    }

    /// Jen simulator (`-demoPhotos <text>`): kroky prvni karty po jednom za sekundu. Kazde pismeno je tuknuti:
    /// `y` fajfka, `n` krizek, `u` Zpet, `c` Zrusit u duvodu, `r` duvod Neni to spot, `>` a `<` dalsi a predchozi fotka.
    private func playSteps(_ steps: String) async {
        try? await Task.sleep(for: .seconds(1))
        for step in steps {
            switch step {
            case "y": yes()
            case "n": no()
            case "u": undo()
            case "c": cancelReject()
            case "r": reject(.notASpot)
            case ">": withAnimation { photoIndex = min(photoIndex + 1, (deck.current?.photoIDs.count ?? 1) - 1) }
            case "<": withAnimation { photoIndex = max(photoIndex - 1, 0) }
            default: break
            }
            try? await Task.sleep(for: .seconds(1))
        }
    }
    #endif

    private func load() async {
        #if DEBUG
        // Jen simulator (`-demoReviewEmpty`): nic neceka.
        if ProcessInfo.processInfo.arguments.contains("-demoReviewEmpty") { isLoading = false; return }
        #endif
        do {
            var cards = try await community.fetchModCards()
            #if DEBUG
            // Jen simulator (`-reviewEditsOnly`): jen navrhy uprav, bez novych spotu a nahlaseni (od verze 1.2).
            if ProcessInfo.processInfo.arguments.contains("-reviewEditsOnly") { cards = cards.filter(\.isEdit) }
            #endif
            deck = ModDeck(cards)
            loadError = nil
        } catch {
            loadError = String(localized: "Can't load right now.")
        }
        isLoading = false
    }
}

/// Karta: fotky pres celou sirku (swipe do stran nebo tuk vlevo / vpravo listuje), pod nimi velky nazev, typ a popis.
struct ModCardView: View {
    let card: ModCard
    @Binding var photoIndex: Int

    private var review: PhotoReview { card.photoReview }
    /// Rozhoduje se o fotkach: fotka je vetsi, text spotu ustoupi.
    private var isPhotoStep: Bool { card.isNewSpot && review.step == .photos }

    var body: some View {
        GeometryReader { geo in
        if let edit = card.edit {
            editBody(edit, height: geo.size.height)
        } else {
        VStack(alignment: .leading, spacing: 0) {
            photo
                .frame(height: geo.size.height * (isPhotoStep ? 0.74 : 0.56))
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
                    if card.isNewSpot, review.isPerPhoto, !isPhotoStep { photoResults }
                    if case .report(_, let count) = card.source {
                        reportInfo(count: count)
                    }
                    if card.isPhotoCheck { photoCheckInfo }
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
            // Swipe pres text listuje fotky taky, at je jedno, kde prst zacne.
            .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { value in
                guard abs(value.translation.width) > max(50, abs(value.translation.height) * 1.5) else { return }
                browse(value.translation.width < 0 ? 1 : -1)
            })
        }
        }
        }
        .background(Color(uiColor: .systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
    }

    /// Navrh upravy (od verze 1.2): mensi fotka spotu, pod ni nahled navrhu jako u autora (stara hodnota preskrtnuta,
    /// nova zelene, poloha mapkou), u hlasovani hlasy a kdy rozhodnou.
    private func editBody(_ edit: EditSuggestion, height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !card.photoIDs.isEmpty {
                photo
                    .frame(height: height * 0.28)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    editInfo
                    if let decidesAt = card.decidesAt, !card.editWrite {
                        voteInfo(decidesAt)
                    }
                    EditReviewContent(suggestion: edit, spotName: card.name, current: card.editCurrent,
                                      skippedNote: "The author changed this in the meantime. Their value stays.")
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// Proc je navrh v moderaci: autor 7 dni nereagoval, nebo ho uz schvalily hlasy a chybi jen zapsat.
    private var editInfo: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(card.editWrite ? "Riders with LVL 21+ approved it" : "The author didn't answer in 7 days",
                  systemImage: card.editWrite ? "hand.thumbsup.fill" : "pencil.line")
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(editSuggestionColor)
            Text(card.editWrite
                 ? "The author's app hasn't written it to the spot yet. Approve writes it for everyone now."
                 : !Community.shared.isModerator ? "Your decision is a vote. After 48 hours the majority decides, a tie waits for a moderator."
                 : "Approve = the changes go to the spot for everyone. Reject = the spot stays as it is.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(editSuggestionColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// Dalsi (1) nebo predchozi (-1) fotka nebo video.
    private func browse(_ step: Int) {
        guard card.photoIDs.count > 1 else { return }
        withAnimation { photoIndex = min(max(photoIndex + step, 0), card.photoIDs.count - 1) }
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
                    TabView(selection: $photoIndex) {
                        ForEach(Array(card.photoIDs.enumerated()), id: \.element) { index, id in
                            StoredPhoto(id: id)
                                // Video hraje potichu dokola, at moderator vidi cele (od verze 1.1). Jen na zobrazene strance.
                                .overlay {
                                    if VideoRules.isVideo(id) {
                                        SpotVideo(id: id, shown: .publicIfAvailable, isActive: index == photoIndex)
                                    }
                                }
                                .frame(width: proxy.size.width, height: proxy.size.height)
                                .clipped()
                                .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
                if card.photoIDs.count > 1 {
                    HStack(spacing: 4) {
                        ForEach(card.photoIDs.indices, id: \.self) { i in
                            Capsule()
                                .fill(barColor(i).opacity(i == photoIndex ? 1 : review.decision(at: i) == nil ? 0.4 : 0.75))
                                .frame(height: i == photoIndex ? 6 : 4)
                        }
                    }
                    .frame(height: 6)
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
                    .shadow(color: .black.opacity(0.3), radius: 2)
                }
            }
            .overlay(alignment: .bottomTrailing) { photoBadges.padding(10) }
            .contentShape(Rectangle())
            .simultaneousGesture(SpatialTapGesture().onEnded { value in
                browse(value.location.x > proxy.size.width / 2 ? 1 : -1)
            })
        }
        .accessibilityLabel(card.photoIDs.count > 1 ? Text("Photo \(photoIndex + 1) of \(card.photoIDs.count)") : Text("Spot photo"))
        .accessibilityValue(review.decision(at: photoIndex).map { $0 ? Text("Passes") : Text("Doesn't pass") } ?? Text(verbatim: ""))
    }

    private func barColor(_ index: Int) -> Color {
        review.decision(at: index).map { $0 ? .green : .red } ?? .white
    }

    /// Na fotce vpravo dole: jak dopadla a dosavadni hlasy o ni.
    private var photoBadges: some View {
        HStack(spacing: 6) {
            if card.photoIDs.indices.contains(photoIndex), let votes = card.photoVotes[card.photoIDs[photoIndex]] {
                HStack(spacing: 8) {
                    Label("\(votes.yes)", systemImage: "hand.thumbsup.fill")
                    Label("\(votes.no)", systemImage: "hand.thumbsdown.fill")
                }
                .font(.footnote.weight(.heavy))
                .monospacedDigit()
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.black.opacity(0.55), in: Capsule())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Votes about this photo: yes \(votes.yes), no \(votes.no)"))
            }
            if let passes = review.decision(at: photoIndex) {
                Label(passes ? String(localized: "Passes", comment: "Moderation: this photo of the spot was approved")
                      : String(localized: "Doesn't pass", comment: "Moderation: this photo of the spot was rejected"),
                      systemImage: passes ? "checkmark" : "xmark")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(passes ? Color.green : Color.red, in: Capsule())
            }
        }
        .allowsHitTesting(false)
    }

    /// Krok Cely spot: nahledy vsech fotek s vysledkem, tuk ukaze fotku.
    private var photoResults: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(review.passedCount) of \(review.photoIDs.count) photos pass")
                .font(.subheadline.weight(.bold))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(review.photoIDs.enumerated()), id: \.element) { index, id in
                        let passes = review.decision(at: index) != false
                        Button {
                            withAnimation { photoIndex = index }
                        } label: {
                            StoredPhoto(id: id, variant: .thumb)
                                .frame(width: 56, height: 56)
                                .opacity(passes ? 1 : 0.35)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(passes ? Color.green : Color.red, lineWidth: 2.5))
                                .overlay(alignment: .topTrailing) {
                                    Image(systemName: passes ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(.white, passes ? Color.green : Color.red)
                                        .padding(3)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Photo \(index + 1) of \(review.photoIDs.count)"))
                        .accessibilityValue(passes ? Text("Passes") : Text("Doesn't pass"))
                    }
                }
            }
        }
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

    /// Fotka ke kontrole (od verze 1.2): co si myslel filtr a ze jezdec rika, ze je to spot.
    private var photoCheckInfo: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("The rider says it's a spot", systemImage: "checkmark.shield.fill")
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(.orange)
            if let reason = card.filterReason {
                Text("The photo filter thought: \(reason.why)")
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Approve = the photo goes to the spot. Reject = only the author keeps it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
