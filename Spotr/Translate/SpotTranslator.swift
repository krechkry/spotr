import SwiftUI
import Translation

/// Preklad textu na karte spotu (od 2026-12-04): nazev, popis, nejlepsi doba a street knowledge.
/// Preklada Apple Translation primo v telefonu ctenare, nic se neposila ven ani neuklada do iCloudu.
/// Jazyky, ktere Apple neumi (cestina), maji tlacitko do Google Prekladace v prohlizeci (jen po tuknuti).
///
/// Chovani: kdyz je jazykovy balicek v telefonu stazeny, karta se prelozi sama. Kdyz neni, ukaze se
/// tlacitko Prelozit a o stazeni si system rekne az po tuknuti. Po stazeni uz se dalsi karty prekladaji samy.
/// iOS 17.4 az 17.x: jen tlacitko se systemovym oknem prekladu, pod 17.4 jen Google Prekladac.
@MainActor
@Observable
final class SpotTranslation {
    enum Phase: Equatable {
        /// Neni co prekladat (moje texty, jazyk ctenare, nejisty jazyk).
        case none
        /// Jde prelozit po tuknuti (balicek neni stazeny, nebo iOS 17 se systemovym oknem).
        case offer
        case working
        case done
        /// Apple tenhle jazyk neumi (treba cestina): tlacitko do Google Prekladace v prohlizeci (`webURL`).
        case unsupported
    }

    private(set) var phase: Phase = .none
    /// Google Prekladac s textem spotu, kdyz Apple jazyk neumi. Otevre se jen po tuknuti ctenare.
    private(set) var webURL: URL?
    /// Jazyk spotu (nebo prvniho prekladaneho zapisu) pro stitek "Prelozeno z ...".
    private(set) var sourceLanguage: String?
    /// Ukazovat preklad (jinak original). Posledni volba se pamatuje pro dalsi karty.
    var showTranslated: Bool = !UserDefaults.standard.bool(forKey: SpotTranslation.preferOriginalKey) {
        didSet { UserDefaults.standard.set(!showTranslated, forKey: Self.preferOriginalKey) }
    }
    /// Texty k prekladu podle jazyka originalu, a kam (jazyk ctenare, ktery Apple umi).
    private(set) var jobs: [Job] = []
    /// Zvyseni = spustit preklad (sleduje ho `TranslationHost`).
    private(set) var runToken = 0
    private var results: [String: String] = [:]
    private var signature = ""

    static let preferOriginalKey = "translate.preferOriginal"

    struct Job: Equatable {
        let source: String
        let target: String
        let texts: [String]
    }

    /// Text na kartu: preklad, kdyz je a ma se ukazat, jinak original.
    func text(_ original: String) -> String {
        guard showTranslated, let translated = results[original] else { return original }
        return translated
    }

    func isTranslated(_ original: String) -> Bool { showTranslated && results[original] != nil }

    var hasResults: Bool { !results.isEmpty }

    /// Pripravi preklad karty. Spot (nazev, popis, nejlepsi doba) se rozpozna dohromady, zapisy street knowledge
    /// kazdy zvlast. Moje texty se neprekladaji.
    func prepare(spotTexts: [String], spotIsMine: Bool, knowledge: [(text: String, isMine: Bool)]) async {
        let sig = ([spotIsMine ? "1" : "0"] + spotTexts + knowledge.map { ($0.isMine ? "1" : "0") + $0.text }).joined(separator: "\u{1}")
        guard sig != signature else { return }
        signature = sig

        let readers = TranslationRule.readerLanguages(preferred: Locale.preferredLanguages, app: Bundle.main.preferredLocalizations.first)
        var bySource: [(String, [String])] = []
        func add(_ texts: [String], _ source: String) {
            let texts = texts.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            guard !texts.isEmpty else { return }
            if let index = bySource.firstIndex(where: { $0.0 == source }) {
                bySource[index].1 += texts.filter { !bySource[index].1.contains($0) }
            } else {
                bySource.append((source, texts))
            }
        }
        let spotSource = TranslationRule.language(ofSpot: spotTexts)
        if TranslationRule.shouldTranslate(source: spotSource, readerLanguages: readers, isMine: spotIsMine), let spotSource {
            add(spotTexts, spotSource)
        }
        if #available(iOS 18, *) {
            for item in knowledge {
                let source = TranslationRule.language(of: item.text)
                if TranslationRule.shouldTranslate(source: source, readerLanguages: readers, isMine: item.isMine), let source {
                    add([item.text], source)
                }
            }
        }
        sourceLanguage = bySource.first?.0
        webURL = nil
        guard !bySource.isEmpty else { jobs = []; phase = .none; return }
        let targets = TranslationRule.targets(preferred: Locale.preferredLanguages, app: Bundle.main.preferredLocalizations.first)
        /// Nepodporovany jazyk: verejny text spotu (a zapisy ve stejnem jazyce) do Google Prekladace.
        func offerWeb(_ source: String, _ texts: [String]) {
            webURL = targets.first.flatMap { WebTranslation.url(text: texts.joined(separator: "\n\n"), source: source, target: $0) }
            phase = webURL == nil ? .none : .unsupported
        }

        guard #available(iOS 18, *) else {
            // iOS 17: dostupnost jazyka nejde zjistit za behu. Jazyk, ktery Apple umi, od 17.4 systemove okno
            // prekladu (jen spot), ostatni (cestina) a starsi iOS Google Prekladac.
            guard let first = bySource.first, first.0 == spotSource else { phase = .none; return }
            if #available(iOS 17.4, *), WebTranslation.appleLanguages.contains(first.0) {
                phase = .offer
            } else {
                offerWeb(first.0, first.1)
            }
            return
        }
        var found: [Job] = []
        var allInstalled = true
        let availability = LanguageAvailability()
        for (source, texts) in bySource {
            for target in targets {
                var status = await availability.status(from: Locale.Language(identifier: source), to: Locale.Language(identifier: target))
                #if DEBUG
                // Simulator Apple preklad neumi (vsechno "unsupported"): na zkouseni vzhledu jako nestazeny jazyk.
                if Self.isFake { status = .supported }
                #endif
                if status == .unsupported { continue }
                if status != .installed { allInstalled = false }
                found.append(Job(source: source, target: target, texts: texts))
                break
            }
        }
        guard sig == signature else { return }
        jobs = found
        sourceLanguage = found.first?.source ?? bySource.first?.0
        guard !found.isEmpty else {
            if let first = bySource.first { offerWeb(first.0, first.1) } else { phase = .none }
            return
        }

        // Uz prelozene drive (mezipamet v pameti appky): hned, bez prekladace.
        if found.allSatisfy({ job in job.texts.allSatisfy { TranslationCache.get(job.source, job.target, $0) != nil } }) {
            for job in found { for text in job.texts { results[text] = TranslationCache.get(job.source, job.target, text) } }
            phase = .done
            return
        }
        if allInstalled {
            start()
        } else {
            phase = .offer
            #if DEBUG
            // `-translateTap`: samo tukne na Prelozit (zkouseni v simulatoru).
            if ProcessInfo.processInfo.arguments.contains("-translateTap") {
                try? await Task.sleep(for: .milliseconds(800))
                start()
            }
            #endif
        }
    }

    /// Tuk na Prelozit (nebo samo, kdyz je balicek stazeny).
    func start() {
        guard !jobs.isEmpty else { return }
        phase = .working
        showTranslated = true
        runToken += 1
    }

    /// Prelozene texty jedne skupiny (vola `TranslationHost`).
    func store(_ translated: [String: String], job: Job) {
        for (original, text) in translated {
            results[original] = text
            TranslationCache.set(job.source, job.target, original, text)
        }
    }

    func finish(failed: Bool) {
        phase = failed && results.isEmpty ? .offer : .done
    }

    #if DEBUG
    /// `-fakeTranslation`: kazdy jazyk jako podporovany a nestazeny, misto Apple prekladu "[en] text".
    /// Aby slo vzhled zkouset v simulatoru, kde Apple preklad nefunguje.
    static let isFake = ProcessInfo.processInfo.arguments.contains("-fakeTranslation")
    #endif
}

/// Mezipamet prekladu v pameti appky (po zavreni appky se zapomene, preklad je v telefonu rychly).
@MainActor
enum TranslationCache {
    private static var store: [String: String] = [:]

    static func get(_ source: String, _ target: String, _ text: String) -> String? {
        store["\(source)>\(target)|\(text)"]
    }

    static func set(_ source: String, _ target: String, _ text: String, _ translated: String) {
        if store.count > 2000 { store.removeAll() }
        store["\(source)>\(target)|\(text)"] = translated
    }
}

// MARK: - Napojeni na Apple Translation

extension View {
    /// Prekladac pro kartu: na iOS 18 `translationTask`, na iOS 17.4 systemove okno prekladu.
    func translationHost(_ translation: SpotTranslation, presentText: String, isPresenting: Binding<Bool>) -> some View {
        modifier(TranslationHost(translation: translation, presentText: presentText, isPresenting: isPresenting))
    }
}

private struct TranslationHost: ViewModifier {
    let translation: SpotTranslation
    let presentText: String
    @Binding var isPresenting: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.modifier(TranslationTaskHost(translation: translation))
        } else if #available(iOS 17.4, *) {
            content.translationPresentation(isPresented: $isPresenting, text: presentText)
        } else {
            content
        }
    }
}

@available(iOS 18, *)
private struct TranslationTaskHost: ViewModifier {
    let translation: SpotTranslation
    @State private var configuration: TranslationSession.Configuration?
    @State private var queue: [SpotTranslation.Job] = []
    @State private var failed = false

    func body(content: Content) -> some View {
        content
            .translationTask(configuration) { session in
                guard let job = queue.first else { return }
                await run(job, session: session)
            }
            .onChange(of: translation.runToken) { _, _ in
                failed = false
                queue = translation.jobs
                next()
            }
    }

    private func next() {
        guard let job = queue.first else {
            translation.finish(failed: failed)
            configuration = nil
            return
        }
        #if DEBUG
        if SpotTranslation.isFake {
            translation.store(Dictionary(job.texts.map { ($0, "[\(TranslationRule.base(job.target))] \($0)") }, uniquingKeysWith: { a, _ in a }), job: job)
            queue.removeFirst()
            next()
            return
        }
        #endif
        let wanted = TranslationSession.Configuration(source: Locale.Language(identifier: job.source), target: Locale.Language(identifier: job.target))
        if configuration?.source == wanted.source, configuration?.target == wanted.target {
            configuration?.invalidate()
        } else {
            configuration = wanted
        }
    }

    private func run(_ job: SpotTranslation.Job, session: TranslationSession) async {
        let requests = job.texts.enumerated().map { TranslationSession.Request(sourceText: $0.element, clientIdentifier: String($0.offset)) }
        do {
            let responses = try await session.translations(from: requests)
            var out: [String: String] = [:]
            for response in responses {
                guard let id = response.clientIdentifier, let index = Int(id), job.texts.indices.contains(index) else { continue }
                out[job.texts[index]] = response.targetText
            }
            translation.store(out, job: job)
        } catch {
            // Zruseno stazeni, chyba prekladace: zustane original a tlacitko Prelozit.
            failed = true
        }
        if !queue.isEmpty { queue.removeFirst() }
        next()
    }
}

// MARK: - Stitek na karte

/// Pod nazvem spotu: tlacitko Prelozit, nebo stitek "Prelozeno z cestiny" s prepinacem Original / Prelozeno.
struct TranslationBar: View {
    @Bindable var translation: SpotTranslation
    /// iOS 17.4: tuk otevre systemove okno prekladu.
    var onPresent: () -> Void
    @Environment(\.openURL) private var openURL

    private var languageName: String {
        guard let code = translation.sourceLanguage else { return "" }
        return Locale.current.localizedString(forLanguageCode: code) ?? code
    }

    var body: some View {
        switch translation.phase {
        case .none:
            EmptyView()
        case .unsupported:
            // Apple jazyk neumi: Google Prekladac v prohlizeci, jen po tuknuti.
            if let url = translation.webURL {
                HStack(spacing: 8) {
                Button {
                    openURL(url)
                } label: {
                    HStack(spacing: 6) {
                        Label(String(localized: "Translate from \(languageName)"), systemImage: "translate")
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.heavy))
                    }
                    .lineLimit(1)
                    .fixedSize()
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .accessibilityHint(Text("Opens Google Translate in the browser"))
                Text("Opens Google Translate")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                }
                #if DEBUG
                // `-translateTap`: samo tukne i na Google Prekladac (zkouseni v simulatoru).
                .task {
                    guard ProcessInfo.processInfo.arguments.contains("-translateTap") else { return }
                    try? await Task.sleep(for: .milliseconds(1200))
                    openURL(url)
                }
                #endif
            }
        case .offer:
            Button {
                if #available(iOS 18, *) { translation.start() } else { onPresent() }
            } label: {
                Label(String(localized: "Translate from \(languageName)"), systemImage: "translate")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.accentColor)
        case .working:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Translating…")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
        case .done:
            if translation.hasResults {
                HStack(spacing: 10) {
                    Label(String(localized: "Translated from \(languageName)"), systemImage: "translate")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                    Picker("Show", selection: $translation.showTranslated) {
                        Text("Original").tag(false)
                        Text("Translated").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .controlSize(.small)
                    .fixedSize()
                }
            }
        }
    }
}
