import SwiftUI
import SwiftData
import ImageIO
import CoreLocation

/// Spot, ktery uz telefon ma (muj nebo verejny od ostatnich), jako kandidat na duplicitu pri pridani.
/// Snimek bez SwiftData, at jde poslat do vypoctu mimo hlavni vlakno.
struct KnownSpot: Identifiable {
    let id: UUID
    let name: String
    let type: SpotType
    let latitude: Double
    let longitude: Double
    let photoIDs: [String]
    /// Jak ukazat titulni fotku (u zverejneneho spotu rozmazana verejna kopie, `PublicCopy`).
    let coverShown: PhotoShown
    /// Verejny spot od nekoho jineho: fotky jdou autorovi ke schvaleni.
    let isCommunity: Bool
    let authorName: String

    @MainActor
    init(_ spot: Spot) {
        id = spot.id
        name = spot.name
        type = spot.type
        latitude = spot.latitude
        longitude = spot.longitude
        // Bez nahlasenych a zamitnutych fotek (u verejnych spotu).
        photoIDs = Community.shared.visiblePhotos(of: spot)
        coverShown = photoIDs.first.map(spot.photoShown) ?? .original
        isCommunity = spot.isCommunity
        authorName = spot.addedByName
    }

    /// Vsechny spoty, se kterymi se ma novy spot porovnat (bez skrytych a zablokovanych verejnych).
    @MainActor
    static func all(_ spots: [Spot]) -> [KnownSpot] {
        spots.filter { !Community.shared.isHidden($0) }.map(KnownSpot.init)
    }
}

/// Otisk fotky pro hledani stejne fotky (`DuplicateCheck.dHash`). Ulozene fotky spotu nemaji metadata,
/// takze stejnou fotku jde poznat jen podle obrazu. Otisk se pocita z malinkeho nahledu, je to levne.
enum PhotoFingerprint {
    private static let lock = NSLock()
    private static var cache: [String: UInt64] = [:]

    /// Otisk fotky ze souboru (original z vyberu nebo nahled ulozene fotky).
    static func hash(of url: URL) -> UInt64? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 64,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        var gray = [UInt8](repeating: 0, count: 72)
        let drawn = gray.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: 9, height: 8, bitsPerComponent: 8, bytesPerRow: 9,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: 9, height: 8))
            return true
        }
        return drawn ? DuplicateCheck.dHash(gray: gray) : nil
    }

    /// Otisk ulozene fotky spotu (z nahledu 300 px), zapamatovany do konce behu appky.
    static func hash(photoID: String) -> UInt64? {
        lock.lock()
        let cached = cache[photoID]
        lock.unlock()
        if let cached { return cached }
        guard let hash = hash(of: PhotoStore.url(for: photoID, .thumb)) else { return nil }
        lock.lock()
        cache[photoID] = hash
        lock.unlock()
        return hash
    }

    /// Spoty pro `DuplicateCheck` s otisky fotek u tech do 3 km od mista (mimo hlavni vlakno).
    static func existing(_ known: [KnownSpot], latitude: Double?, longitude: Double?) async -> [DuplicateCheck.Existing] {
        await Task.detached(priority: .utility) {
            known.map { spot in
                var e = DuplicateCheck.Existing(id: spot.id, latitude: spot.latitude, longitude: spot.longitude, isPark: spot.type.isPark)
                let near = latitude.map { DuplicateCheck.inSamePhotoArea(e, latitude: $0, longitude: longitude ?? 0) } ?? true
                if near { e.hashes = spot.photoIDs.prefix(6).compactMap { hash(photoID: $0) } }
                return e
            }
        }.value
    }

    /// Otisky novych fotek podle souboru (mimo hlavni vlakno).
    static func hashes(of files: [URL]) async -> [URL: UInt64] {
        await Task.detached(priority: .userInitiated) {
            var result: [URL: UInt64] = [:]
            for file in files { result[file] = hash(of: file) }
            return result
        }.value
    }
}

// MARK: - Otazka "Neni to tenhle spot?"

/// Nabidka pri pridani: novy spot je blizko jineho nebo ma stejnou fotku.
struct DuplicateQuestion: Identifiable {
    let id = UUID()
    let spots: [KnownSpot]
    let candidates: [DuplicateCheck.Candidate]
    /// Kolik novych fotek jde k vybranemu spotu pridat (stejne fotky, ktere uz ma, se nepocitaji).
    let addablePhotos: (UUID) -> Int
}

/// Vysledek kontroly pred otevrenim pridani: spoty s otisky, otisky mych fotek a kandidati.
struct DuplicatePrecheck {
    var pool: [DuplicateCheck.Existing]
    var hashes: [URL: UInt64]
    var candidates: [DuplicateCheck.Candidate]

    /// Krystof (build 17): "nemelo by vubec vyjet to pridavaci menu, prvne check na shodu - teprve pak
    /// pridavaci okno, pokud o shodu nejde." Fotka s polohou: blizke spoty i stejna fotka,
    /// fotka bez polohy jen stejna fotka (poloha se zna az po posunuti pinu).
    /// `place` = misto z odkazu (od 2026-12-09): poloha je znama i bez fotky, hledaji se blizke spoty.
    static func run(photos: [NewSpotPhoto], known: [KnownSpot], reference: CLLocationCoordinate2D,
                    place: CLLocationCoordinate2D? = nil) async -> DuplicatePrecheck {
        let hashes = await PhotoFingerprint.hashes(of: photos.map(\.file))
        let pool = await PhotoFingerprint.existing(known, latitude: reference.latitude, longitude: reference.longitude)
        let located = photos.first?.coordinate ?? place
        let at = located ?? reference
        var found = DuplicateCheck.candidates(
            latitude: at.latitude, longitude: at.longitude, hashes: photos.compactMap { hashes[$0.file] }, among: pool
        )
        if located == nil { found = found.filter(\.samePhoto) }
        return DuplicatePrecheck(pool: pool, hashes: hashes, candidates: found)
    }

    func question(known: [KnownSpot], photos: [NewSpotPhoto]) -> DuplicateQuestion {
        let ids = Set(candidates.map(\.id))
        let pool = self.pool, hashes = self.hashes
        return DuplicateQuestion(
            spots: known.filter { ids.contains($0.id) },
            candidates: candidates,
            addablePhotos: { id in DuplicateActions.addable(photos, hashes: hashes, to: id, pool: pool).count }
        )
    }
}

/// "Ano, je to on": novy spot nevznikne, moje fotky jdou k existujicimu spotu.
@MainActor
enum DuplicateActions {
    /// Moje fotky, ktere spot jeste nema (stejnou fotku znovu nepridavat).
    nonisolated static func addable(_ photos: [NewSpotPhoto], hashes: [URL: UInt64], to id: UUID, pool: [DuplicateCheck.Existing]) -> [NewSpotPhoto] {
        let theirs = pool.first { $0.id == id }?.hashes ?? []
        return photos.filter { photo in
            guard let mine = hashes[photo.file] else { return true }
            return !theirs.contains { DuplicateCheck.distance(mine, $0) <= DuplicateCheck.samePhotoBits }
        }
    }

    /// K mojemu spotu se fotky rovnou pridaji, k cizimu verejnemu jdou autorovi ke schvaleni
    /// (pravidla komunity odsouhlasi `DuplicateSheet`). Docasne kopie originalu se vzdy smazou.
    static func useExisting(_ id: UUID, photos: [NewSpotPhoto], hashes: [URL: UInt64], pool: [DuplicateCheck.Existing],
                            addPhotos: Bool, in context: ModelContext) async {
        let exists = context.liveSpot(id) != nil
        let adding = addPhotos && exists ? addable(photos, hashes: hashes, to: id, pool: pool) : []
        var ids: [String] = []
        if !adding.isEmpty {
            // Ulozi se nove prekreslene kopie bez metadat, originaly (s GPS) se smazou.
            let files = adding.map(\.file)
            ids = await Task.detached(priority: .userInitiated) {
                files.compactMap { PhotoStore.save(imageAt: $0) }
            }.value
        }
        for photo in photos { photo.discard() }
        guard exists, !ids.isEmpty else { return }
        // Spot znovu po ukladani fotek: mezitim ho mohl jezdec smazat (`ModelContext.liveSpot`).
        guard let spot = context.liveSpot(id) else {
            PhotoStore.delete(ids)
            return
        }
        if spot.isCommunity {
            Task { await Community.shared.suggestPhotos(ids, for: spot) }
        } else {
            // Nejvys 2 videa na spot (`VideoRules`), video navic se nepouzije.
            let limited = VideoRules.limit(existing: spot.photoIDs, adding: ids)
            PhotoStore.delete(limited.dropped)
            spot.photoIDs.append(contentsOf: limited.accepted)
            // Overeno na miste: fotka s polohou do 250 m od spotu (poloha fotky se nikam neuklada).
            if OnSiteCheck.isVerified(photos: adding.map(\.coordinate), pin: spot.coordinate) { spot.verifiedOnSite = true }
            try? context.save()
            Task { await Community.shared.publishReadySpots(explain: true) }
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

/// "Neni to tenhle spot?" / "Neni to jeden z techto spotu?". Ano = nic noveho nevznikne,
/// muj spot dostane moje fotky (u ciziho jdou autorovi ke schvaleni) a otevre se jeho karta.
/// Pred pridanim samostatny sheet nad mapou, pri Ulozit primo v panelu pridani (ne sheet pres panel).
struct DuplicateSheet: View {
    let question: DuplicateQuestion
    /// Ano, je to on: id spotu a jestli k nemu pridat moje fotky.
    var onYes: (UUID, Bool) -> Void
    /// Ne, je to jiny spot: pridani pokracuje.
    var onNo: () -> Void

    @State private var selected: UUID?
    @State private var isConfirmed = false
    /// Fotky k cizimu spotu: napred pravidla komunity (jednou).
    @State private var isAskingRules = false

    init(question: DuplicateQuestion, onYes: @escaping (UUID, Bool) -> Void, onNo: @escaping () -> Void) {
        self.question = question
        self.onYes = onYes
        self.onNo = onNo
        // Jeden kandidat, nebo skoro jisty prvni (stejna fotka, do 25 m): rovnou vybrany.
        let first = question.candidates.first
        _selected = State(initialValue: question.candidates.count == 1 || first?.isLikely == true ? first?.id : nil)
    }

    private var isSingle: Bool { question.candidates.count == 1 }

    private var selectedSpot: KnownSpot? { question.spots.first { $0.id == selected } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isConfirmed, let spot = selectedSpot {
                photosStep(spot)
            } else {
                chooseStep
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .frame(maxHeight: .infinity, alignment: .top)
        .fontDesign(.rounded)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled()
        .animation(.snappy(duration: 0.25), value: isConfirmed)
        .sheet(isPresented: $isAskingRules) {
            CommunityRulesSheet {
                isAskingRules = false
                if let id = selected { onYes(id, true) }
            }
        }
        #if DEBUG
        // `-duplicateNo`: po chvilce samo "Ne, je to jiny spot".
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-duplicateNo") else { return }
            try? await Task.sleep(for: .seconds(2))
            onNo()
        }
        // `-duplicateYes`: po chvilce samo "Ano, je to on" a pak "Pridat fotky" (zkouseni v simulatoru).
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-duplicateYes"), let id = selected ?? question.candidates.first?.id else { return }
            try? await Task.sleep(for: .seconds(2))
            selected = id
            guard question.addablePhotos(id) > 0 else { return onYes(id, false) }
            isConfirmed = true
            try? await Task.sleep(for: .seconds(2.5))
            onYes(id, true)
        }
        #endif
    }

    // MARK: Krok 1: je to on?

    private var chooseStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(isSingle ? "Is it this spot?" : "Is it one of these spots?")
                    .font(.title2.weight(.heavy))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(question.candidates, id: \.id) { candidate in
                        if let spot = question.spots.first(where: { $0.id == candidate.id }) {
                            row(spot, candidate)
                        }
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 8) {
                Button {
                    guard let id = selected else { return }
                    if question.addablePhotos(id) > 0 {
                        isConfirmed = true
                    } else {
                        onYes(id, false)
                    }
                } label: {
                    Label(isSingle ? "Yes, it's this one" : "Yes, it's the one I picked", systemImage: "checkmark")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(selected == nil ? Color.secondary : Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(
                            selected == nil ? AnyShapeStyle(Color(uiColor: .secondarySystemFill)) : AnyShapeStyle(Color.accentColor),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(selected == nil)
                Button(action: onNo) {
                    Text("No, it's a different spot")
                        .font(.headline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }
        }
    }

    private var subtitle: LocalizedStringKey {
        if question.candidates.contains(where: \.samePhoto) { return "The same photo is already on a spot. Add to it instead of making a second one." }
        return isSingle ? "There's already a spot right here." : "There are already spots right here."
    }

    private func row(_ spot: KnownSpot, _ candidate: DuplicateCheck.Candidate) -> some View {
        let isSelected = selected == spot.id
        return Button {
            withAnimation(.snappy(duration: 0.2)) { selected = spot.id }
        } label: {
            HStack(spacing: 12) {
                SpotThumb(spot: spot, size: 64)
                VStack(alignment: .leading, spacing: 3) {
                    Text(spot.name)
                        .font(.headline)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 6) {
                        Text(spot.type.shortName)
                        if spot.isCommunity && !spot.authorName.isEmpty {
                            Text(verbatim: "·")
                            Text("Added by \(spot.authorName)").lineLimit(1)
                        }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    Label(distanceText(candidate), systemImage: candidate.samePhoto ? "photo.on.rectangle" : "location.fill")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(candidate.samePhoto ? Color.orange : Color.accentColor)
                }
                Spacer(minLength: 4)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            }
            .padding(10)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? Color.accentColor : .clear, lineWidth: 2)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func distanceText(_ candidate: DuplicateCheck.Candidate) -> String {
        let meters = Int(candidate.meters.rounded())
        if candidate.samePhoto {
            return meters > Int(DuplicateCheck.radius) ? String(localized: "Same photo, \(Self.distance(candidate.meters)) away") : String(localized: "Same photo")
        }
        return String(localized: "\(meters) m away")
    }

    /// Vzdalenost do textu: metry, od kilometru km s jednim desetinnym mistem.
    static func distance(_ meters: Double) -> String {
        if meters < 1000 { return "\(Int(meters.rounded())) m" }
        return (meters / 1000).formatted(.number.precision(.fractionLength(1))) + " km"
    }

    // MARK: Krok 2: pridat moje fotky?

    private func photosStep(_ spot: KnownSpot) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                SpotThumb(spot: spot, size: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text(spot.isCommunity ? "Send your photos to the author?" : "Add your photos to the spot?")
                        .font(.title3.weight(.heavy))
                    Text(spot.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Text(spot.isCommunity
                 ? "Nothing new gets created. \(spot.authorName.isEmpty ? String(localized: "The author") : spot.authorName) approves the photos before they show on the spot."
                 : "Nothing new gets created. The photos go to your spot and its card opens.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Button {
                if spot.isCommunity && !Community.shared.rulesAccepted {
                    isAskingRules = true
                } else {
                    onYes(spot.id, true)
                }
            } label: {
                Label(spot.isCommunity ? String(localized: "Send for approval") : String(localized: "Add my photos"),
                      systemImage: spot.isCommunity ? "paperplane.fill" : "plus")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            Button {
                onYes(spot.id, false)
            } label: {
                Text("No, just open the spot")
                    .font(.headline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.accentColor)
        }
    }
}

/// Titulni fotka spotu (nahled), bez fotky ikonka typu.
struct SpotThumb: View {
    let spot: KnownSpot
    let size: CGFloat

    var body: some View {
        Group {
            if let id = spot.photoIDs.first, let image = PhotoStore.load(id, .thumb, shown: spot.coverShown) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(spot.type.iconName)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.18)
                    .background(spot.type.color.opacity(0.16))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityHidden(true)
    }
}
