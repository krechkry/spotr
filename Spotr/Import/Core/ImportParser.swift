import Foundation

/// Pozna format podle obsahu (a jmena souboru) a zavola spravny parser.
enum ImportParser {
    /// Pripony, ktere appka umi otevrit.
    static let extensions = ["kml", "kmz", "gpx", "geojson", "json", "csv", "tsv", "txt"]

    static func parse(_ data: Data, filename: String) throws -> ImportBatch {
        var batch = try parseContent(data, filename: filename)
        batch.fileName = (filename as NSString).lastPathComponent
        return batch
    }

    private static func parseContent(_ data: Data, filename: String) throws -> ImportBatch {
        let ext = (filename as NSString).pathExtension.lowercased()
        let baseName = ((filename as NSString).lastPathComponent as NSString).deletingPathExtension

        if ZipReader.isZip(data) {
            let entries = ZipReader.entries(data)
            let kmlEntry = entries.keys.filter { $0.lowercased().hasSuffix(".kml") }
                .sorted { a, b in
                    // doc.kml v koreni ma prednost, pak nejkratsi cesta
                    if a.lowercased() == "doc.kml" { return true }
                    if b.lowercased() == "doc.kml" { return false }
                    return a.count < b.count
                }.first
            guard let kmlEntry, let kml = entries[kmlEntry], let result = KMLParser.parse(kml, archive: entries) else {
                throw ImportError.notRecognized
            }
            var batch = ImportBatch(title: title(result.title, baseName), format: .kmz, places: result.places, skipped: result.skipped)
            // Fotky z archivu, na ktere nektery spot odkazuje (ikonky stylu se nenactou).
            let used = Set(result.places.flatMap(\.embeddedPhotos))
            var archive: [String: Data] = [:]
            for path in used {
                let probe = ImportBatch(title: "", format: .kmz, places: [], archive: entries)
                if let d = probe.embeddedData(path) { archive[path] = d }
            }
            batch.archive = archive
            return try checked(batch)
        }

        let head = String(decoding: data.prefix(2048), as: UTF8.self).lowercased()
        if head.contains("<kml") || ext == "kml" {
            guard let r = KMLParser.parse(data) else { throw ImportError.notRecognized }
            return try checked(ImportBatch(title: title(r.title, baseName), format: .kml, places: r.places, skipped: r.skipped))
        }
        if head.contains("<gpx") || ext == "gpx" {
            guard let r = GPXParser.parse(data) else { throw ImportError.notRecognized }
            return try checked(ImportBatch(title: title(r.title, baseName), format: .gpx, places: r.places, skipped: r.skipped))
        }
        let trimmed = head.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("{") || ext == "geojson" || ext == "json" {
            guard let r = GeoJSONParser.parse(data) else { throw ImportError.notRecognized }
            return try checked(ImportBatch(title: title(r.title, baseName), format: .geojson, places: r.places, skipped: r.skipped))
        }
        if trimmed.hasPrefix("<") { throw ImportError.notRecognized }
        guard let r = CSVParser.parse(data) else {
            throw ImportError.noCoordinates(
                String(localized: "I couldn't find coordinates in the table. I need lat and lon columns (or latitude and longitude), or one column with coordinates. List exports from Google Takeout have no coordinates, paste a shared link to the list instead.")
            )
        }
        if r.places.isEmpty, r.skipped > 0 {
            throw ImportError.noCoordinates(
                String(localized: "The rows in the table have no coordinates (\(r.skipped) rows). List exports from Google Takeout have no coordinates, paste a shared link to the list instead.")
            )
        }
        return try checked(ImportBatch(title: baseName, format: .csv, places: r.places, skipped: r.skipped))
    }

    private static func title(_ fromFile: String, _ fallback: String) -> String {
        let t = fromFile.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? fallback : t
    }

    private static func checked(_ batch: ImportBatch) throws -> ImportBatch {
        guard !batch.places.isEmpty else { throw ImportError.noPlaces }
        return batch
    }
}
