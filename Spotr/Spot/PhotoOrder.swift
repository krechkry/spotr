import SwiftUI

/// Poradi fotek podrzenim prstu (od 2026-12-06): podrzet fotku a posunout ji doleva nebo doprava,
/// ostatni uhybaji. Prvni fotka je titulni. Cista logika, at jde otestovat (`PhotoOrderTests`).
enum PhotoOrder {
    /// Presune polozku z `from` na `to` (ostatni se posunou). Mimo rozsah se nic nezmeni.
    static func move<T>(_ items: [T], from: Int, to: Int) -> [T] {
        guard items.indices.contains(from), from != to else { return items }
        var result = items
        let item = result.remove(at: from)
        result.insert(item, at: min(max(to, 0), result.count))
        return result
    }

    /// Kam fotka pri tazeni patri: o kolik mist se posunula (pul mista uz staci), v rozsahu radku.
    static func target(from: Int, translation: CGFloat, step: CGFloat, count: Int) -> Int {
        guard count > 0, step > 0 else { return from }
        let moved = Int((translation / step).rounded())
        return min(max(from + moved, 0), count - 1)
    }

    /// O kolik uhne jina fotka, kdyz se fotka z `from` tahne na `to`: o jedno misto opacnym smerem,
    /// kdyz lezi mezi nimi.
    static func shift(of index: Int, from: Int, to: Int, step: CGFloat) -> CGFloat {
        if from < to, index > from, index <= to { return -step }
        if from > to, index >= to, index < from { return step }
        return 0
    }

    /// Titulni fotka spotu je prvni. Prvni fotka, ktera jde do komunity (zverejnena), je titulni i tam.
    static func publicOrder(photoIDs: [String], published: [String]) -> [String] {
        let set = Set(published)
        return photoIDs.filter(set.contains)
    }
}

/// Vodorovny radek fotek, ktere jde preradit podrzenim a posunutim. Kazda dlazdice ma stejnou sirku.
/// Kratke tuknuti (`onTap`) zustava. Krizek na smazani (`onRemove`) kresli radek sam, mimo podrzeni (od 2026-12-17).
///
/// Overeno UI testy (2026-12-06): SwiftUI gesto podrzeni s tazenim blokovalo scrollovani radku
/// a systemove tazeni (`onDrag` / `onDrop`) ve formulari Upravit nefunguje (pusteni si bere seznam).
/// Proto od iOS 18 podrzeni pozna UIKit (`HoldToDrag`), to scroll necha. iOS 17 SwiftUI gesto.
struct ReorderableRow<ID: Hashable, Tile: View, Trailing: View>: View {
    let ids: [ID]
    let tileWidth: CGFloat
    var spacing: CGFloat = 10
    /// Prerazeni: z, na (indexy v `ids`).
    var onMove: (Int, Int) -> Void
    var onTap: ((Int) -> Void)?
    /// Krizek na smazani v rohu dlazdice (index v `ids`). Nil = bez krizku.
    var onRemove: ((Int) -> Void)?
    /// Radek se nescrolluje (napr. jedna fotka pres celou sirku).
    var isScrollDisabled = false
    @ViewBuilder var tile: (ID, Int) -> Tile
    @ViewBuilder var trailing: () -> Trailing

    fileprivate struct Drag: Equatable {
        var id: ID
        var from: Int
        var translation: CGFloat
    }

    @State private var drag: Drag?

    private var step: CGFloat { tileWidth + spacing }

    private var target: Int? {
        drag.map { PhotoOrder.target(from: $0.from, translation: $0.translation, step: step, count: ids.count) }
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: spacing) {
                ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                    let isDragged = drag?.id == id
                    tile(id, index)
                        .frame(width: tileWidth)
                        .scaleEffect(isDragged ? 1.06 : 1)
                        .shadow(color: .black.opacity(isDragged ? 0.25 : 0), radius: 10, y: 4)
                        .offset(x: offset(of: index, id: id))
                        .zIndex(isDragged ? 1 : 0)
                        .animation(.snappy(duration: 0.22), value: target)
                        .animation(.snappy(duration: 0.18), value: isDragged)
                        .modifier(OptionalTap(action: onTap.map { tap in { tap(index) } }))
                        .modifier(HoldToMove(isEnabled: ids.count > 1) { translation in
                            drag = Drag(id: id, from: index, translation: translation)
                        } onEnd: { translation in
                            finish(from: index, translation: translation)
                        })
                        // Krizek az nad podrzenim, ne uvnitr dlazdice s gestem, at se tuknuti na nej nikdy nebije s podrzenim (od 2026-12-17).
                        // Behem tazeni schovany, dlazdice se posouvaji a krizek by zustal na starem miste.
                        .overlay(alignment: .topTrailing) {
                            if let onRemove, drag == nil {
                                RemoveTileButton(id: "\(id)") { onRemove(index) }
                            }
                        }
                        .accessibilityActions {
                            if index > 0 {
                                Button("Move left") { onMove(index, index - 1) }
                            }
                            if index < ids.count - 1 {
                                Button("Move right") { onMove(index, index + 1) }
                            }
                        }
                }
                trailing()
            }
            .padding(.vertical, 4)
        }
        // Behem tazeni se radek nescrolluje.
        .scrollDisabled(drag != nil || isScrollDisabled)
        // Lehka haptika: zvednuti fotky a kazde nove misto.
        .sensoryFeedback(.impact(weight: .light), trigger: drag?.id) { _, new in new != nil }
        .sensoryFeedback(.selection, trigger: target) { old, new in old != nil && new != nil && old != new }
    }

    private func offset(of index: Int, id: ID) -> CGFloat {
        guard let drag, let target else { return 0 }
        if drag.id == id { return drag.translation }
        return PhotoOrder.shift(of: index, from: drag.from, to: target, step: step)
    }

    /// Pusteni: fotka na nove misto (nil = zruseno, zpet).
    private func finish(from index: Int, translation: CGFloat?) {
        let to = translation.map { PhotoOrder.target(from: index, translation: $0, step: step, count: ids.count) } ?? index
        withAnimation(.snappy(duration: 0.25)) {
            drag = nil
            if to != index { onMove(index, to) }
        }
    }
}

extension ReorderableRow where Trailing == EmptyView {
    init(ids: [ID], tileWidth: CGFloat, spacing: CGFloat = 10, onMove: @escaping (Int, Int) -> Void,
         onTap: ((Int) -> Void)? = nil, isScrollDisabled: Bool = false, @ViewBuilder tile: @escaping (ID, Int) -> Tile) {
        self.init(ids: ids, tileWidth: tileWidth, spacing: spacing, onMove: onMove, onTap: onTap, isScrollDisabled: isScrollDisabled,
                  tile: tile, trailing: { EmptyView() })
    }
}

/// Krizek na smazani fotky: viditelne kolecko 22 bodu, na tuknuti roh 34 x 34 bodu. Vic ne: SwiftUI bere
/// tuknuti i kousek vedle tlacitka a podrzeni uprostred fotky (poradi) by pak chytil krizek (overeno UI testem).
private struct RemoveTileButton: View {
    /// Pro UI testy (`removePhoto.<id>`).
    let id: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 22))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, .black.opacity(0.55))
                .padding(4)
                .frame(width: 34, height: 34, alignment: .topTrailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove photo")
        .accessibilityIdentifier("removePhoto.\(id)")
    }
}

/// Podrzeni a posunuti dlazdice: `onChange` s posunem prstu do strany, `onEnd` s konecnym posunem (nil = zruseno).
private struct HoldToMove: ViewModifier {
    /// Jak dlouho podrzet, nez se fotka zvedne (sekundy).
    static var holdDuration: Double { 0.3 }

    let isEnabled: Bool
    var onChange: (CGFloat) -> Void
    var onEnd: (CGFloat?) -> Void

    func body(content: Content) -> some View {
        if !isEnabled {
            content
        } else if #available(iOS 18.0, *) {
            content.gesture(HoldToDrag(onChange: onChange, onEnd: onEnd))
        } else {
            content.gesture(
                LongPressGesture(minimumDuration: Self.holdDuration)
                    .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
                    .onChanged { value in
                        guard case .second(true, let drag) = value else { return }
                        onChange(drag?.translation.width ?? 0)
                    }
                    .onEnded { value in
                        guard case .second(true, let drag) = value else { return onEnd(nil) }
                        onEnd(drag?.translation.width ?? 0)
                    }
            )
        }
    }
}

/// UIKit podrzeni (`UILongPressGestureRecognizer`): dokud prst neni podrzeny, posun scrolluje radek.
@available(iOS 18.0, *)
private struct HoldToDrag: UIGestureRecognizerRepresentable {
    var onChange: (CGFloat) -> Void
    var onEnd: (CGFloat?) -> Void

    final class Coordinator {
        var startX: CGFloat = 0
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = HoldToMove.holdDuration
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let x = context.converter.location(in: .global).x
        switch recognizer.state {
        case .began:
            context.coordinator.startX = x
            onChange(0)
        case .changed:
            onChange(x - context.coordinator.startX)
        case .ended:
            onEnd(x - context.coordinator.startX)
        case .cancelled, .failed:
            onEnd(nil)
        default:
            break
        }
    }
}

/// Kratke tuknuti na dlazdici (zvetseni fotky), jen kdyz ho radek chce.
/// Zvlast od podrzeni: spojene `exclusively(before:)` tuknuti po neuspesnem podrzeni nepustilo.
private struct OptionalTap: ViewModifier {
    let action: (() -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.onTapGesture(perform: action)
        } else {
            content
        }
    }
}
