#if DEBUG
import SwiftUI
import ImageIO

/// Jen Debug: `-photoFilterTest <slozka na Macu>` projede vsechny fotky ve slozce filtrem fotek
/// (screenshot z metadat + Apple Vision) a ukaze, co by proslo a co ne, s nejsilnejsimi stitky.
struct PhotoFilterTestView: View {
    let folder: String

    struct Row: Identifiable {
        let id: String
        let image: UIImage?
        let verdict: PhotoVerdict
        let labels: String
    }

    @State private var rows: [Row] = []
    @State private var isRunning = true

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(summary)
                        .font(.headline)
                }
                ForEach(rows) { row in
                    HStack(spacing: 12) {
                        Color.gray.opacity(0.2)
                            .frame(width: 64, height: 64)
                            .overlay { if let image = row.image { Image(uiImage: image).resizable().scaledToFill() } }
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(row.id).font(.caption.weight(.bold)).lineLimit(1)
                            if let reason = row.verdict.reason {
                                Label(reason.why, systemImage: "eye.slash.fill")
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(.orange)
                            } else if let reason = row.verdict.unsureReason {
                                Label("Unsure (\(reason.rawValue)), moderator checks", systemImage: "questionmark.circle.fill")
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(.yellow)
                            } else {
                                Label("OK", systemImage: "checkmark.circle.fill")
                                    .font(.footnote.weight(.bold))
                                    .foregroundStyle(.green)
                            }
                            Text(row.labels).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                }
            }
            .navigationTitle("Photo filter test")
            .navigationBarTitleDisplayMode(.inline)
        }
        .task { await run() }
    }

    private var summary: String {
        let blocked = rows.filter { $0.verdict.reason != nil }.count
        let unsure = rows.filter { $0.verdict.unsureReason != nil }.count
        return (isRunning ? "Checking... " : "") + "\(rows.count) photos, \(rows.count - blocked - unsure) OK, \(unsure) unsure, \(blocked) blocked"
    }

    private func run() async {
        let url = URL(fileURLWithPath: folder)
        let files = ((try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? [])
            .filter { ["jpg", "jpeg", "heic", "png"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        for file in files {
            let row = await Task.detached(priority: .userInitiated) { () -> Row in
                let source = CGImageSourceCreateWithURL(file as CFURL, nil)
                let origin = source.map(PhotoStore.origin) ?? .camera
                let analysis = PhotoGate.analyze(file)
                let verdict: PhotoVerdict = origin == .screenshot ? .blocked(.screenshot)
                    : (analysis?.verdict(noCameraInfo: origin == .noCamera) ?? .ok)
                let top = (analysis?.labels ?? [:]).sorted { $0.value > $1.value }.prefix(4)
                    .map { "\($0.key) \(String(format: "%.2f", $0.value))" }.joined(separator: ", ")
                let face = (analysis?.largestFace ?? 0) > 0 ? ", face \(String(format: "%.2f", analysis!.largestFace))" : ""
                let text = (analysis?.textArea ?? 0) > 0 ? ", text \(String(format: "%.2f", analysis!.textArea))" : ""
                let camera = origin == .camera ? "" : ", \(origin == .screenshot ? "screenshot" : "no camera EXIF")"
                return Row(id: file.lastPathComponent, image: PhotoLocation.thumbnail(of: file, maxPixels: 160), verdict: verdict,
                           labels: analysis == nil ? "Vision failed" : top + face + text + camera)
            }.value
            rows.append(row)
        }
        isRunning = false
        print("PhotoFilterTest: \(summary)")
        for row in rows { print("PhotoFilterTest \(row.id): \(row.verdict.code) | \(row.labels)") }
    }
}
#endif
