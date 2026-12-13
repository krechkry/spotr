import SwiftUI
import UIKit

/// Karta spotu, ktera jde posunout do strany na dalsi spot v okoli (od verze 1.2).
/// Prst doleva = dalsi spot prijede zprava, doprava = zpet. Behem tahu je vedle videt kraj dalsi karty
/// (`SwipePeek`). Svisly tah dal scrolluje kartu, swipe po fotce spotu s vic fotkami dal listuje fotky
/// (pravidla v `SpotSwipeRules.swift`). Poradi spotu a prepnuti dela `ContentView` (`onStep`).
struct SpotSwipeCard<Card: View>: View {
    let spot: Spot
    let previous: Spot?
    let next: Spot?
    var onStep: (SwipeStep) -> Void
    @ViewBuilder var card: (Spot) -> Card

    /// Posun karty do strany (za prstem, pri prepnuti, pri napovede).
    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 0
    /// Smer a vlastnik prave probihajiciho tahu (rozhodne se jednou na zacatku).
    @State private var axis: SwipeAxis?
    @State private var owner: SwipeOwner?
    /// Karta prave odjizdi nebo se vraci: dalsi tah az potom.
    @State private var isMoving = false
    @GestureState private var isDragging = false
    /// Kde je fotka (meri `SpotCard`). Obycejna trida: meri se i pri scrollovani, nesmi prekreslovat.
    @State private var photo = SwipePhotoBox()

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .top) {
                if offset > 0.5, let previous {
                    SwipePeek(spot: previous)
                        .offset(x: offset - geometry.size.width - SwipeLayout.gap)
                }
                if offset < -0.5, let next {
                    SwipePeek(spot: next)
                        .offset(x: offset + geometry.size.width + SwipeLayout.gap)
                }
                card(spot)
                    .offset(x: offset)
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
            .coordinateSpace(.named(SwipeLayout.space))
            .simultaneousGesture(drag)
            .onAppear { width = geometry.size.width }
            .onChange(of: geometry.size.width) { _, value in width = value }
        }
        .onPreferenceChange(SwipePhotoArea.self) { [photo] area in photo.area = area }
        // Tah prerusil system (treba jine okno): karta zpet na misto.
        .onChange(of: isDragging) { _, dragging in
            guard !dragging else { return }
            axis = nil
            owner = nil
            if !isMoving && offset != 0 { settleBack() }
        }
        .accessibilityActions {
            if next != nil { Button("Next spot") { complete(.next) } }
            if previous != nil { Button("Previous spot") { complete(.previous) } }
        }
        // Napoveda: jednou za zivot karta kratce naznaci, ze jde posunout (kdyz je kam).
        .task(id: HintKey(spot: spot.id, next: next?.id)) { await showHintIfNeeded() }
        #if DEBUG
        // Pro kazdy spot znovu, at ukazka vidi jeho aktualni sousedy.
        .task(id: spot.id) { await demoSwipe() }
        #endif
    }

    // MARK: Tah prstem

    private var drag: some Gesture {
        DragGesture(minimumDistance: SwipeAxis.decideAfter, coordinateSpace: .named(SwipeLayout.space))
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { value in
                guard !isMoving else { return }
                if axis == nil {
                    guard let decided = SwipeAxis.decide(dx: value.translation.width, dy: value.translation.height) else { return }
                    axis = decided
                    let area = photo.area
                    let onPhoto = area?.frame.contains(value.startLocation) ?? false
                    owner = SwipeOwner.of(startedOnPhoto: onPhoto, photoCount: area?.count ?? 0)
                }
                guard axis == .horizontal, owner == .spots else { return }
                offset = SwipeStep.follow(translation: value.translation.width,
                                          hasNext: next != nil, hasPrevious: previous != nil)
            }
            .onEnded { value in
                defer {
                    axis = nil
                    owner = nil
                }
                guard axis == .horizontal, owner == .spots, !isMoving else { return }
                if let step = SwipeStep.decide(translation: value.translation.width,
                                               predicted: value.predictedEndTranslation.width, width: width,
                                               hasNext: next != nil, hasPrevious: previous != nil) {
                    complete(step)
                } else {
                    settleBack()
                }
            }
    }

    private func settleBack() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { offset = 0 }
    }

    /// Karta odjede do strany, na jejim miste je dalsi spot (kraj, ktery byl videt, se vymeni za celou kartu).
    private func complete(_ step: SwipeStep) {
        guard !isMoving else { return }
        guard step == .next ? next != nil : previous != nil else { return settleBack() }
        SwipeHintRule.markShown()
        isMoving = true
        UISelectionFeedbackGenerator().selectionChanged()
        let out = (max(width, 1) + SwipeLayout.gap) * (step == .next ? -1 : 1)
        let animation: Animation = UIAccessibility.isReduceMotionEnabled ? .easeOut(duration: 0.01) : .easeOut(duration: 0.22)
        withAnimation(animation) {
            offset = out
        } completion: {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                onStep(step)
                offset = 0
            }
            isMoving = false
        }
    }

    // MARK: Napoveda

    private struct HintKey: Equatable {
        let spot: UUID
        let next: UUID?
    }

    private func showHintIfNeeded() async {
        guard SwipeHintRule.shouldShow(alreadyShown: SwipeHintRule.wasShown, hasNext: next != nil),
              !UIAccessibility.isReduceMotionEnabled else { return }
        try? await Task.sleep(for: .seconds(SwipeHintRule.delay))
        guard !Task.isCancelled, !SwipeHintRule.wasShown, !isDragging, !isMoving, offset == 0 else { return }
        SwipeHintRule.markShown()
        isMoving = true
        withAnimation(.easeInOut(duration: 0.38)) { offset = -SwipeHintRule.nudge }
        try? await Task.sleep(for: .milliseconds(520))
        withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) { offset = 0 }
        try? await Task.sleep(for: .milliseconds(450))
        isMoving = false
    }

    #if DEBUG
    /// Kolikaty krok ukazky `-demoSpotSwipe` je na rade.
    @State private var demoStep = 0

    /// `-demoSpotSwipe`: karta sama prepne na dalsi spot, dalsi a zpet (na video, stejna animace jako prstem).
    private func demoSwipe() async {
        let steps: [SwipeStep] = [.next, .next, .previous]
        guard ProcessInfo.processInfo.arguments.contains("-demoSpotSwipe"), demoStep < steps.count else { return }
        try? await Task.sleep(for: .seconds(2.5))
        guard !Task.isCancelled else { return }
        let step = steps[demoStep]
        demoStep += 1
        // Jako prst: karta kus jede za nim, pak odjede.
        withAnimation(.easeIn(duration: 0.18)) { offset = step == .next ? -70 : 70 }
        try? await Task.sleep(for: .milliseconds(200))
        complete(step)
    }
    #endif
}

enum SwipeLayout {
    static let space = "spotSwipe"
    /// Mezera mezi kartami pri posouvani.
    static let gap: CGFloat = 16
}

/// Fotka nahore na karte: kde je (v souradnicich `SwipeLayout.space`) a kolik fotek ma spot.
struct SwipePhotoArea: PreferenceKey {
    struct Area: Equatable {
        let frame: CGRect
        let count: Int
    }
    static let defaultValue: Area? = nil
    static func reduce(value: inout Area?, nextValue: () -> Area?) { value = nextValue() ?? value }
}

final class SwipePhotoBox {
    var area: SwipePhotoArea.Area?
}

extension View {
    /// Fotka karty hlasi, kde je, at swipe po ni listuje fotky (u vic fotek), ne spoty.
    func reportsSwipePhotoArea(count: Int) -> some View {
        background {
            GeometryReader { geometry in
                Color.clear.preference(key: SwipePhotoArea.self,
                                       value: .init(frame: geometry.frame(in: .named(SwipeLayout.space)), count: count))
            }
        }
    }
}

/// Kraj dalsi karty behem tahu: jen fotka, nazev a typ (lehke, plna karta se ukaze po prepnuti).
struct SwipePeek: View {
    let spot: Spot

    var body: some View {
        let photos = Community.shared.visiblePhotos(of: spot)
        VStack(alignment: .leading, spacing: 18) {
            if let first = photos.first {
                StoredPhoto(id: first, shown: spot.photoShown(first))
                    .frame(height: 210)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            } else {
                HStack {
                    Image(spot.type.iconName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 58, height: 68)
                    Spacer(minLength: 0)
                }
                .padding(18)
                .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(spot.name)
                    .font(.title2.weight(.heavy))
                    .lineLimit(2)
                Text(spot.type.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .fontDesign(.rounded)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
