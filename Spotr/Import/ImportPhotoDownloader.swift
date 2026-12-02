import Foundation
import SwiftData
import Observation

/// Stahuje fotky z importu na pozadi (odkazy na fotky v My Maps apod.). Odkazy cekaji u spotu
/// v `pendingPhotoURLs`, takze kdyz se appka zavre, pokracuje se pri dalsim spusteni.
@MainActor
@Observable
final class ImportPhotoDownloader {
    private(set) var total = 0
    private(set) var done = 0
    private(set) var isRunning = false
    @ObservationIgnored private var rerun = false

    /// Kolik fotek se stahuje najednou.
    private let parallel = 4

    func start(context: ModelContext) {
        guard !isRunning else {
            rerun = true
            return
        }
        isRunning = true
        Task {
            repeat {
                rerun = false
                await run(context)
            } while rerun
            isRunning = false
            total = 0
            done = 0
        }
    }

    private enum Outcome: Sendable {
        case saved(String)
        /// Fotka uz neexistuje nebo to neni obrazek: zahodit.
        case gone
        /// Bez internetu apod.: zkusit priste.
        case retry
    }

    private func run(_ context: ModelContext) async {
        let spots = ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).filter { !$0.pendingPhotoURLs.isEmpty }
        guard !spots.isEmpty else { return }
        var byID: [UUID: Spot] = [:]
        var work: [(UUID, [String])] = []
        for s in spots {
            byID[s.id] = s
            work.append((s.id, s.pendingPhotoURLs))
        }
        total = done + work.reduce(0) { $0 + $1.1.count }

        var sinceSave = 0
        await withTaskGroup(of: (UUID, [(String, Outcome)]).self) { group in
            var next = 0
            func addNext() {
                guard next < work.count else { return }
                let (id, urls) = work[next]
                next += 1
                group.addTask {
                    var results: [(String, Outcome)] = []
                    for u in urls { results.append((u, await Self.fetch(u))) }
                    return (id, results)
                }
            }
            for _ in 0..<parallel { addNext() }
            for await (id, results) in group {
                // Spot mezitim smazany (treba cely import v Moje importy): stazene fotky zahodit.
                if let spot = byID[id], spot.isDeleted || spot.modelContext == nil {
                    for case .saved(let photoID) in results.map(\.1) { PhotoStore.delete([photoID]) }
                } else if let spot = byID[id] {
                    var finished: Set<String> = []
                    for (url, outcome) in results {
                        switch outcome {
                        case .saved(let photoID):
                            spot.photoIDs.append(photoID)
                            spot.downloadedPhotoURLs.append(url)
                            finished.insert(url)
                        case .gone:
                            finished.insert(url)
                        case .retry:
                            break
                        }
                    }
                    spot.pendingPhotoURLs.removeAll { finished.contains($0) }
                }
                done += results.count
                sinceSave += 1
                if sinceSave >= 10 {
                    try? context.save()
                    sinceSave = 0
                }
                addNext()
            }
        }
        try? context.save()
    }

    nonisolated private static func fetch(_ string: String) async -> Outcome {
        guard let url = URL(string: string) else { return .gone }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                return (500..<600).contains(http.statusCode) || http.statusCode == 429 ? .retry : .gone
            }
            guard let id = PhotoStore.save(imageData: data, imported: true) else { return .gone }
            return .saved(id)
        } catch {
            return .retry
        }
    }
}
