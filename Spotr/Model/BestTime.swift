import SwiftUI

/// Nejlepsi doba jako bublinky na tuk (vic najednou). Vlastni text jde dopsat navic (`Spot.bestTime`).
/// Ulozene jako text (`rawValue`) v `Spot.bestTimeTagsRaw`, at pridani dalsi bublinky nerozbije stara data.
enum BestTimeTag: String, CaseIterable, Identifiable, Codable {
    case morning, daytime, evening, night, weekend, weekdays, afterHours, dry

    var id: String { rawValue }

    /// Predvyplnene u noveho spotu v appce (Krystof 2026-12-02: default "pres den").
    /// Jen pri pridavani, stare spoty, import a uprava ho nedostanou (nikdo ho tam nezadal).
    static let newSpotDefault: [BestTimeTag] = [.daytime]

    var name: String {
        switch self {
        case .morning: Loc.string("Morning")
        case .daytime: Loc.string("Daytime")
        case .evening: Loc.string("Evening")
        case .night: Loc.string("Night")
        case .weekend: Loc.string("Weekend")
        case .weekdays: Loc.string("Weekdays")
        case .afterHours: Loc.string("After closing")
        case .dry: Loc.string("When dry")
        }
    }

    var systemImage: String {
        switch self {
        case .morning: "sunrise.fill"
        case .daytime: "sun.max.fill"
        case .evening: "sunset.fill"
        case .night: "moon.stars.fill"
        case .weekend: "calendar"
        case .weekdays: "briefcase.fill"
        case .afterHours: "door.left.hand.closed"
        case .dry: "sun.dust.fill"
        }
    }

    /// Slova, ktera v puvodnim textu znamenaji tuhle bublinku (cesky i anglicky, bez diakritiky, malym).
    fileprivate var synonyms: [String] {
        switch self {
        case .morning: ["rano", "rana", "dopoledne", "morning", "mornings", "in the morning"]
        case .daytime: ["pres den", "ve dne", "odpoledne", "daytime", "during the day", "afternoon", "day"]
        case .evening: ["vecer", "vecery", "k veceru", "evening", "evenings", "in the evening"]
        case .night: ["noc", "v noci", "night", "at night", "nights"]
        case .weekend: ["vikend", "o vikendu", "vikendy", "weekend", "weekends", "at the weekend", "on weekends"]
        case .weekdays: ["pracovni dny", "vsedni dny", "v tydnu", "pres tyden", "weekdays", "on weekdays"]
        case .afterHours: ["po zaviracce", "po pracovni dobe", "after closing", "after hours"]
        case .dry: ["za sucha", "kdyz je sucho", "sucho", "when dry", "dry"]
        }
    }

    static func list(_ raw: [String]) -> [BestTimeTag] {
        let set = Set(raw.compactMap(BestTimeTag.init(rawValue:)))
        return allCases.filter(set.contains)
    }
}

/// Prevod a zobrazeni nejlepsi doby. Ciste vypocty, kvuli testum.
enum BestTime {
    /// Stary volny text na bublinky a zbytek. Bublinkou se stane jen cast textu, ktera se cela shoduje
    /// s nekterou bublinkou ("vecer, vikend"). Ostatni zustane jako vlastni text, nic se neztrati.
    /// Kdyz se nic neshoduje, text zustane presne, jak byl.
    static func convert(_ text: String) -> (tags: [BestTimeTag], rest: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ([], "") }
        var found = Set<BestTimeTag>()
        var kept: [String] = []
        for part in split(trimmed) {
            let key = normalize(part)
            if let tag = BestTimeTag.allCases.first(where: { $0.synonyms.contains(key) }) {
                found.insert(tag)
            } else {
                kept.append(part)
            }
        }
        guard !found.isEmpty else { return ([], trimmed) }
        return (BestTimeTag.allCases.filter(found.contains), kept.joined(separator: ", "))
    }

    /// Bublinky a vlastni text jednim radkem, treba "Vecer, Vikend, po 19:00".
    static func display(tags: [BestTimeTag], text: String) -> String {
        let custom = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return (tags.map(\.name) + (custom.isEmpty ? [] : [custom])).joined(separator: ", ")
    }

    private static func split(_ text: String) -> [String] {
        var parts = [text]
        for separator in [",", ";", "\n", "/", "+", "&", " a ", " and ", " nebo ", " or "] {
            parts = parts.flatMap { $0.components(separatedBy: separator) }
        }
        return parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".!"))) }.filter { !$0.isEmpty }
    }

    private static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en"))
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

extension Spot {
    var bestTimeTags: [BestTimeTag] {
        get { BestTimeTag.list(bestTimeTagsRaw) }
        set { bestTimeTagsRaw = BestTimeTag.allCases.filter(newValue.contains).map(\.rawValue) }
    }

    /// Je nejlepsi doba vyplnena (bublinka nebo text)?
    var hasBestTime: Bool {
        !bestTimeTagsRaw.isEmpty || !bestTime.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Bublinky nejlepsi doby na tuk (vic najednou) a pole na vlastni text.
struct BestTimePicker: View {
    @Binding var tags: [BestTimeTag]
    @Binding var text: String
    /// Sede pozadi textoveho pole (formular pri pridavani neni systemovy Form).
    var boxed = false
    /// Pole na vlastni text. V navrhu upravy ne (navrhnout jde jen bublinky, od verze 1.2).
    var allowsText = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            FlowLayout(spacing: 6) {
                ForEach(BestTimeTag.allCases) { tag in
                    BestTimeChip(tag: tag, isOn: tags.contains(tag)) { toggle(tag) }
                }
            }
            .sensoryFeedback(.selection, trigger: tags)
            if !allowsText {
                EmptyView()
            } else if boxed {
                TextField("Something else? e.g. after 7 pm", text: $text)
                    .submitLabel(.done)
                    .limitedText($text, .bestTime)
                    .modifier(FieldBox())
            } else {
                TextField("Something else? e.g. after 7 pm", text: $text)
                    .submitLabel(.done)
                    .limitedText($text, .bestTime)
            }
        }
    }

    private func toggle(_ tag: BestTimeTag) {
        if tags.contains(tag) {
            tags.removeAll { $0 == tag }
        } else {
            tags = BestTimeTag.allCases.filter { tags.contains($0) || $0 == tag }
        }
    }
}

struct BestTimeChip: View {
    let tag: BestTimeTag
    let isOn: Bool
    var action: (() -> Void)? = nil

    var body: some View {
        let label = HStack(spacing: 5) {
            Image(systemName: tag.systemImage)
                .font(.system(size: 12, weight: .semibold))
            Text(tag.name)
                .font(.footnote.weight(.bold))
        }
        .fixedSize()
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .foregroundStyle(isOn ? Color.primary : Color.secondary)
        .background(
            isOn ? AnyShapeStyle(Color.accentColor.opacity(0.18)) : AnyShapeStyle(Color(uiColor: .secondarySystemFill).opacity(0.6)),
            in: Capsule()
        )
        .overlay(Capsule().strokeBorder(isOn ? Color.accentColor : .clear, lineWidth: 2))

        if let action {
            Button(action: action) { label }
                .buttonStyle(.plain)
                .accessibilityLabel(tag.name)
                .accessibilityAddTraits(isOn ? .isSelected : [])
        } else {
            label
        }
    }
}
