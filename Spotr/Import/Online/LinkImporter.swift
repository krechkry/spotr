import Foundation

/// Import z vlozeneho odkazu: Google My Maps (spolehlive, pres KML export) nebo sdileny seznam
/// ulozenych mist z Google Map (experimentalne, `GoogleSavedList`).
enum LinkImporter {
    enum Kind: Equatable {
        /// My Maps, `mid` mapy
        case myMaps(String)
        /// Seznam ulozenych mist, id seznamu
        case googleList(String)
        /// Kratky odkaz (maps.app.goo.gl), musi se napred rozbalit
        case shortLink(URL)
    }

    /// Najde v textu odkaz (pri sdileni byva pred odkazem i nazev mapy).
    static func firstURL(in text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue),
           let match = detector.firstMatch(in: trimmed, range: NSRange(location: 0, length: (trimmed as NSString).length)),
           let url = match.url {
            return url
        }
        return URL(string: trimmed)
    }

    static func classify(_ url: URL) -> Kind? {
        let host = (url.host ?? "").lowercased()
        let path = url.path
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        if host.hasSuffix("goo.gl") || host == "g.co" { return .shortLink(url) }
        guard host.contains("google.") else { return nil }
        if path.contains("/maps/d/"), let mid = items.first(where: { $0.name == "mid" })?.value, !mid.isEmpty {
            return .myMaps(mid)
        }
        // Souhlas s cookies v EU: puvodni adresa je v parametru continue
        if host.hasPrefix("consent."), let next = items.first(where: { $0.name == "continue" })?.value, let u = URL(string: next) {
            return classify(u)
        }
        if let id = GoogleSavedList.listID(from: url) { return .googleList(id) }
        return nil
    }

    /// Stahne a nacte mapu z odkazu.
    static func load(_ text: String) async throws -> ImportBatch {
        guard let url = firstURL(in: text), var kind = classify(url) else { throw ImportError.notALink }
        if case .shortLink(let short) = kind {
            let resolved = try await resolve(short)
            guard let k = classify(resolved), k != .shortLink(resolved) else { throw ImportError.notALink }
            kind = k
        }
        switch kind {
        case .myMaps(let mid):
            return try await loadMyMaps(mid: mid)
        case .googleList(let id):
            return try await GoogleSavedList.load(listID: id)
        case .shortLink:
            throw ImportError.notALink
        }
    }

    // MARK: My Maps

    static func myMapsExportURL(mid: String, forceKML: Bool = false) -> URL {
        var c = URLComponents(string: "https://www.google.com/maps/d/kml")!
        c.queryItems = [URLQueryItem(name: "mid", value: mid)] + (forceKML ? [URLQueryItem(name: "forcekml", value: "1")] : [])
        return c.url!
    }

    static func myMapsViewerURL(mid: String) -> String {
        var c = URLComponents(string: "https://www.google.com/maps/d/viewer")!
        c.queryItems = [URLQueryItem(name: "mid", value: mid)]
        return c.url!.absoluteString
    }

    private static func loadMyMaps(mid: String) async throws -> ImportBatch {
        // KMZ je mensi a obsahuje i fotky nahrane primo do mapy. Kdyby neslo rozbalit, zkusi se ciste KML.
        var data = try await download(myMapsExportURL(mid: mid))
        if isHTML(data) { throw ImportError.privateMap }
        var batch: ImportBatch
        do {
            batch = try ImportParser.parse(data, filename: "mapa.kmz")
        } catch {
            data = try await download(myMapsExportURL(mid: mid, forceKML: true))
            if isHTML(data) { throw ImportError.privateMap }
            batch = try ImportParser.parse(data, filename: "mapa.kml")
        }
        batch.sourceURL = myMapsViewerURL(mid: mid)
        return batch
    }

    // MARK: Sit

    static func isHTML(_ data: Data) -> Bool {
        let head = String(decoding: data.prefix(512), as: UTF8.self).lowercased()
        return head.contains("<!doctype html") || head.contains("<html")
    }

    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.httpAdditionalHeaders = ["Accept-Language": "cs,en;q=0.8"]
        return URLSession(configuration: config)
    }()

    static func download(_ url: URL) async throws -> Data {
        do {
            let (data, response) = try await session.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                if http.statusCode == 403 || http.statusCode == 401 { throw ImportError.privateMap }
                throw ImportError.download(String(localized: "the server returned error \(http.statusCode)."))
            }
            return data
        } catch let e as ImportError {
            throw e
        } catch {
            throw ImportError.download(String(localized: "check your internet connection."))
        }
    }

    /// Rozbali kratky odkaz: jde po presmerovanich, dokud nenarazi na adresu, ktere rozumi.
    static func resolve(_ url: URL) async throws -> URL {
        var current = url
        let stopper = RedirectStopper()
        let session = URLSession(configuration: .ephemeral, delegate: stopper, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        for _ in 0..<6 {
            var request = URLRequest(url: current)
            request.httpMethod = "GET"
            let (_, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (300..<400).contains(http.statusCode),
                  let location = http.value(forHTTPHeaderField: "Location"),
                  let next = URL(string: location, relativeTo: current)?.absoluteURL
            else { return current }
            current = next
            if let kind = classify(next), kind != .shortLink(next) { return next }
        }
        return current
    }

    /// Nenasleduje presmerovani (adresu z nej si appka precte sama).
    final class RedirectStopper: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest) async -> URLRequest? {
            nil
        }
    }
}
