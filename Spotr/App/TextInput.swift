import SwiftUI
import UIKit

/// Schovani klavesnice odkudkoli (at pise kterekoli pole).
enum Keyboard {
    @MainActor static func hide() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// Limit znaku a Enter bez noveho radku u jednoho pole. Pravidla jsou v `TextLimits`.
private struct LimitedText: ViewModifier {
    @Binding var text: String
    let kind: TextKind
    let onEnter: (() -> Void)?

    func body(content: Content) -> some View {
        VStack(alignment: .trailing, spacing: 4) {
            content
            if TextLimits.showsCounter(count: text.count, kind: kind) {
                Text(verbatim: "\(text.count)/\(kind.limit)")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(text.count >= kind.limit ? Color.red : Color.secondary)
                    .transition(.opacity)
            }
        }
        .onChange(of: text) { old, new in
            let edit = TextLimits.edit(old: old, new: new, kind: kind)
            if edit.text != new { text = edit.text }
            if edit.submitted {
                if let onEnter { onEnter() } else { Keyboard.hide() }
            }
        }
    }
}

/// Tlacitko se sipkou dolu v liste nad klavesnici: schova klavesnici. Patri jednou na obrazovku nebo sheet.
private struct KeyboardHideButton: ViewModifier {
    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button {
                    Keyboard.hide()
                } label: {
                    Image(systemName: "keyboard.chevron.compact.down")
                        .fontWeight(.semibold)
                }
                .accessibilityLabel("Hide keyboard")
            }
        }
    }
}

extension View {
    /// Pole s limitem znaku: vlozeny text se orizne, u delsich textu se blizko limitu ukaze pocitadlo,
    /// Enter nevlozi novy radek, ale schova klavesnici (nebo udela `onEnter`).
    func limitedText(_ text: Binding<String>, _ kind: TextKind, onEnter: (() -> Void)? = nil) -> some View {
        modifier(LimitedText(text: text, kind: kind, onEnter: onEnter))
    }

    /// Lista nad klavesnici s tlacitkem na schovani klavesnice.
    func keyboardHideButton() -> some View {
        modifier(KeyboardHideButton())
    }
}
