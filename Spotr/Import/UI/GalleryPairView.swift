import SwiftUI
import SwiftData

/// Okno "Sparovat spoty s fotkami z galerie podle polohy?" (od 2026-12-03). Po importu mapy
/// a v Menu > Moje importy. Appka sama nic neprida: navrhy jezdec odskrta a potvrdi.
struct GalleryPairView: View {
    @State private var pairer: GalleryPairer
    /// Po importu (Ted ne) nebo pozdeji z Mojich importu (Zavrit).
    let afterImport: Bool
    var onClose: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL

    init(spots: [Spot], afterImport: Bool, onClose: @escaping () -> Void) {
        _pairer = State(initialValue: GalleryPairer(spots: spots))
        self.afterImport = afterImport
        self.onClose = onClose
    }

    var body: some View {
        content
            .navigationTitle("Photos from your gallery")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .interactiveDismissDisabled(pairer.isWorking)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !pairer.isWorking {
                        Button(closeTitle, action: close)
                    }
                }
            }
            #if DEBUG
            // `-pairStart`: rovnou Sparovat, `-pairAdd`: navic samo Pridat vybrane (zkouseni v simulatoru).
            // `-pairSkip`: nabidka po importu se sama zavre jako Ted ne.
            .task {
                let args = ProcessInfo.processInfo.arguments
                if args.contains("-pairSkip") {
                    try? await Task.sleep(for: .milliseconds(800))
                    close()
                    return
                }
                if args.contains("-pairStart"), pairer.phase == .offer, !pairer.spots.isEmpty {
                    try? await Task.sleep(for: .milliseconds(600))
                    pairer.start()
                    guard args.contains("-pairAdd") else { return }
                    while pairer.phase != .results {
                        try? await Task.sleep(for: .milliseconds(300))
                        if Task.isCancelled { return }
                    }
                    try? await Task.sleep(for: .seconds(1))
                    pairer.save(context: context)
                }
            }
            #endif
            .onDisappear { pairer.cancelAll() }
    }

    private var closeTitle: LocalizedStringKey {
        switch pairer.phase {
        case .offer, .noAccess: afterImport ? "Not now" : "Close"
        case .finished: "Done"
        default: "Close"
        }
    }

    private func close() {
        pairer.cancelAll()
        onClose()
    }

    @ViewBuilder
    private var content: some View {
        switch pairer.phase {
        case .offer:
            offer
        case .noAccess:
            noAccess
        case .scanning(let done, let total):
            progress(title: "Looking through your gallery…",
                     detail: total > 0 ? Loc.string("Photo \(done) of \(total)") : "",
                     value: total > 0 ? Double(done) / Double(total) : 0,
                     cancel: "Cancel")
        case .checking(let done, let total):
            progress(title: "Checking the photos…",
                     detail: Loc.string("Spot \(done) of \(total)"),
                     value: total > 0 ? Double(done) / Double(total) : 0,
                     cancel: "Stop and show what's found")
        case .results:
            results
        case .saving(let done, let total):
            progress(title: "Adding photos…", detail: Loc.string("Photo \(done) of \(total)"),
                     value: total > 0 ? Double(done) / Double(total) : 0, cancel: nil)
        case .finished(let photos, let spots):
            finished(photos: photos, spots: spots)
        }
    }

    // MARK: Nabidka

    private var offer: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(SpotrColors.box)
                    .padding(.top, 24)
                Text("Pair spots with photos from your gallery by location?")
                    .font(.title3.weight(.bold))
                    .multilineTextAlignment(.center)
                if pairer.spots.isEmpty {
                    Text("Every spot here already has your own photo.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                } else {
                    Text("Spots without your own photo: \(pairer.spots.count). Spotr looks for photos in your gallery taken within \(Int(GalleryPairing.radius)) m of them. You pick which ones to add.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Only photos that show a spot. No selfies, people, screenshots or saved pictures.", systemImage: "checkmark.seal")
                        Label("Your photos and their location stay on this iPhone. Only the photos you add go to the spots.", systemImage: "lock")
                        Label("Spots from an import don't go public on their own. Share one with the community in Edit.", systemImage: "globe")
                    }
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .padding(.horizontal, 22)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if !pairer.spots.isEmpty {
                    Button {
                        pairer.start()
                    } label: {
                        Text("Pair")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                }
                Button(afterImport ? LocalizedStringKey("Not now") : "Close", action: close)
                    .padding(.vertical, 4)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 10)
            .background(.bar)
        }
    }

    private var noAccess: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.badge.exclamationmark")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(.secondary)
            Text("Spotr can't see your photos")
                .font(.title3.weight(.bold))
            Text("To pair spots with your photos, allow access in Settings > Spotr > Photos. Adding photos one by one works without it.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            Button("Try again") { pairer.start() }
        }
        .padding(28)
        .frame(maxHeight: .infinity)
    }

    // MARK: Prubeh

    private func progress(title: LocalizedStringKey, detail: String, value: Double, cancel: LocalizedStringKey?) -> some View {
        VStack(spacing: 14) {
            ProgressView(value: value)
                .progressViewStyle(.linear)
                .frame(maxWidth: 260)
            Text(title)
                .font(.headline)
            if !detail.isEmpty {
                Text(detail)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            if let cancel {
                Button(cancel) { pairer.cancel() }
                    .padding(.top, 6)
            }
        }
        .padding(28)
        .frame(maxHeight: .infinity)
    }

    // MARK: Navrhy

    @ViewBuilder
    private var results: some View {
        if pairer.order.isEmpty {
            VStack(spacing: 14) {
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("No matching photos found")
                    .font(.title3.weight(.bold))
                Text("No photo of a spot was taken within \(Int(GalleryPairing.radius)) m of these spots. Photos need location turned on in the Camera.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if pairer.isLimited {
                    Button("Select more photos") { pairer.selectMorePhotos() }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                }
                Button(afterImport ? LocalizedStringKey("Done") : "Close", action: close)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
            }
            .padding(28)
            .frame(maxHeight: .infinity)
        } else {
            List {
                Section {
                    Text("Tap a photo to select it. Only the best photo of each spot is selected. Photos marked Not sure are at the end.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if pairer.isLimited {
                        Button("Spotr sees only some of your photos. Select more") { pairer.selectMorePhotos() }
                            .font(.subheadline)
                    }
                }
                ForEach(pairer.order, id: \.self) { spotID in
                    if let spot = pairer.spot(spotID) {
                        Section {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(pairer.offers[spotID] ?? [], id: \.photoID) { offer in
                                        PairPhotoTile(offer: offer, isSelected: pairer.selected.contains(offer.photoID)) {
                                            pairer.toggle(offer.photoID)
                                        }
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        } header: {
                            HStack(spacing: 8) {
                                Image(spot.type.iconName)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 22, height: 22)
                                Text(spot.name)
                                    .lineLimit(1)
                            }
                            .textCase(nil)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    pairer.save(context: context)
                } label: {
                    Text(pairer.selectedCount == 0 ? Loc.string("Select photos to add") : Loc.string("Add photos (\(pairer.selectedCount))"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .disabled(pairer.selectedCount == 0)
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
                .background(.bar)
            }
        }
    }

    private func finished(photos: Int, spots: Int) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.green)
            Text(Loc.string("Photos added: \(photos), spots: \(spots)"))
                .font(.title3.weight(.bold))
                .multilineTextAlignment(.center)
            Text("Spots with your own photo, a name and a type go public on their own, unless they are set to Don't share publicly. Faces get blurred in the public version.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Done", action: close)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
        }
        .padding(28)
        .frame(maxHeight: .infinity)
    }
}

/// Jedna navrzena fotka: nahled, zatrzitko, vzdalenost a pripadne "Nejisté".
private struct PairPhotoTile: View {
    let offer: GalleryPairing.Offer
    let isSelected: Bool
    var onTap: () -> Void
    @State private var image: UIImage?

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Group {
                        if let image {
                            Image(uiImage: image).resizable().scaledToFill()
                        } else {
                            Color(uiColor: .secondarySystemBackground)
                                .overlay { ProgressView() }
                        }
                    }
                    .frame(width: 112, height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(isSelected ? Color.accentColor : .clear, lineWidth: 3)
                    }
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.9), isSelected ? Color.accentColor : .clear)
                        .shadow(radius: 2)
                        .padding(6)
                }
                Text(offer.isUnsure ? Loc.string("\(Int(offer.distance.rounded())) m · Not sure") : Loc.string("\(Int(offer.distance.rounded())) m"))
                    .font(.caption)
                    .foregroundStyle(offer.isUnsure ? Color.orange : Color.secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isSelected ? Text("Selected photo") : Text("Photo"))
        .task(id: offer.photoID) {
            image = await GalleryPairer.thumbnail(offer.photoID)
        }
    }
}
