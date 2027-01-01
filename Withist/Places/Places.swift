import Foundation
import Observation
import UIKit

struct PlaceSuggestion: Identifiable, Hashable {
    let id: String
    let name: String
    let address: String
}

struct PlacePhoto {
    let image: UIImage
    /// 撮影者名。写真を大きく出すときは必ず添える
    let credit: String
}

enum PlacesError: LocalizedError {
    case noKey
    case api(String)

    var errorDescription: String? {
        switch self {
        case .noKey: "設定でGoogleのAPIキーを登録すると、場所を検索できます。"
        case .api(let message): "Googleから応答がありました: \(message)"
        }
    }
}

/// Google Places API (New)
@MainActor @Observable
final class Places {
    static let shared = Places()
    /// 写真の無料枠は月1,000回。超えないように手前で止める
    static let monthlyLimit = 900

    private(set) var apiKey = APIKey.load() ?? ""
    private(set) var photoCount = 0
    var hasKey: Bool { !apiKey.isEmpty }

    @ObservationIgnored private var memory: [String: PlacePhoto] = [:]
    @ObservationIgnored private var noPhoto: Set<String> = []
    @ObservationIgnored private var loading: [String: Task<PlacePhoto?, Never>] = [:]
    @ObservationIgnored private let folder = URL.cachesDirectory.appending(path: "PlacePhotos")

    private init() { photoCount = storedCount }

    func setKey(_ key: String) -> Bool {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard APIKey.save(key) else { return false }
        apiKey = key
        noPhoto = []
        return true
    }

    // MARK: 検索

    func search(_ text: String) async throws -> [PlaceSuggestion] {
        struct Response: Decodable {
            struct Suggestion: Decodable { let placePrediction: Prediction? }
            struct Prediction: Decodable { let placeId: String; let text: Value?; let structuredFormat: Format? }
            struct Format: Decodable { let mainText: Value; let secondaryText: Value? }
            struct Value: Decodable { let text: String }
            let suggestions: [Suggestion]?
        }
        var request = try request("places:autocomplete")
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["input": text, "languageCode": "ja"])
        let (data, _) = try await send(request)
        return try JSONDecoder().decode(Response.self, from: data).suggestions?.compactMap(\.placePrediction).map {
            PlaceSuggestion(id: $0.placeId, name: $0.structuredFormat?.mainText.text ?? $0.text?.text ?? "",
                            address: $0.structuredFormat?.secondaryText?.text ?? "")
        } ?? []
    }

    // MARK: 写真

    func photo(_ placeID: String) async -> PlacePhoto? {
        if let hit = memory[placeID] { return hit }
        if noPhoto.contains(placeID) { return nil }
        if let task = loading[placeID] { return await task.value }
        let task = Task { await load(placeID) }
        loading[placeID] = task
        let photo = await task.value
        loading[placeID] = nil
        if let photo { memory[placeID] = photo }
        return photo
    }

    private struct CacheInfo: Codable { let expires: Date; let credit: String }

    private func load(_ placeID: String) async -> PlacePhoto? {
        if let hit = cached(placeID) { return hit }
        guard hasKey else { return nil }
        do {
            struct Details: Decodable {
                struct Photo: Decodable { let name: String; let authorAttributions: [Author]? }
                struct Author: Decodable { let displayName: String? }
                let photos: [Photo]?
            }
            var request = try request("places/\(placeID)", query: [URLQueryItem(name: "languageCode", value: "ja")])
            request.setValue("photos", forHTTPHeaderField: "X-Goog-FieldMask")
            let details = try JSONDecoder().decode(Details.self, from: try await send(request).0)
            guard let first = details.photos?.first else {
                noPhoto.insert(placeID)
                return nil
            }
            guard storedCount < Self.monthlyLimit else { return nil }
            addCount()
            let (data, response) = try await send(try self.request("\(first.name)/media", query: [
                URLQueryItem(name: "maxWidthPx", value: "1200"), URLQueryItem(name: "maxHeightPx", value: "1200"),
            ]))
            guard let image = UIImage(data: data) else { return nil }
            let credit = (first.authorAttributions ?? []).compactMap(\.displayName).joined(separator: ", ")
            store(placeID, data: data, credit: credit, maxAge: Self.maxAge(response))
            return PlacePhoto(image: image, credit: credit)
        } catch {
            return nil
        }
    }

    /// 応答の Cache-Control が許す間だけ端末に残す(長くても1日)
    static func maxAge(_ response: HTTPURLResponse) -> TimeInterval {
        let header = (response.value(forHTTPHeaderField: "Cache-Control") ?? "").lowercased()
        guard !header.contains("no-store"), !header.contains("no-cache"),
              let match = header.firstMatch(of: /max-age=(\d+)/), let seconds = TimeInterval(match.1) else { return 0 }
        return min(seconds, 86_400)
    }

    private func files(_ placeID: String) -> (image: URL, info: URL) {
        let name = placeID.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? placeID
        return (folder.appending(path: name + ".img"), folder.appending(path: name + ".json"))
    }

    private func cached(_ placeID: String) -> PlacePhoto? {
        let file = files(placeID)
        guard let info = try? JSONDecoder().decode(CacheInfo.self, from: Data(contentsOf: file.info)) else { return nil }
        guard info.expires > Date(), let data = try? Data(contentsOf: file.image), let image = UIImage(data: data) else {
            try? FileManager.default.removeItem(at: file.image)
            try? FileManager.default.removeItem(at: file.info)
            return nil
        }
        return PlacePhoto(image: image, credit: info.credit)
    }

    private func store(_ placeID: String, data: Data, credit: String, maxAge: TimeInterval) {
        guard maxAge > 0 else { return }
        let file = files(placeID)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: file.image)
        try? JSONEncoder().encode(CacheInfo(expires: Date().addingTimeInterval(maxAge), credit: credit)).write(to: file.info)
    }

    // MARK: 今月の回数

    private var month: String { Date().formatted(.iso8601.year().month()) }
    private var storedCount: Int {
        let store = UserDefaults.standard
        return store.string(forKey: "places.month") == month ? store.integer(forKey: "places.count") : 0
    }

    private func addCount() {
        let count = storedCount + 1
        UserDefaults.standard.set(month, forKey: "places.month")
        UserDefaults.standard.set(count, forKey: "places.count")
        photoCount = count
    }

    // MARK: 通信

    private func request(_ path: String, query: [URLQueryItem] = []) throws -> URLRequest {
        guard hasKey else { throw PlacesError.noKey }
        guard var parts = URLComponents(string: "https://places.googleapis.com/v1/\(path)") else { throw URLError(.badURL) }
        if !query.isEmpty { parts.queryItems = query }
        guard let url = parts.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue(apiKey, forHTTPHeaderField: "X-Goog-Api-Key")
        // キーを「このアプリだけ」に制限したときに必要
        request.setValue(Bundle.main.bundleIdentifier, forHTTPHeaderField: "X-Ios-Bundle-Identifier")
        return request
    }

    private func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard http.statusCode == 200 else {
            struct Failure: Decodable { struct Body: Decodable { let message: String }; let error: Body }
            let message = (try? JSONDecoder().decode(Failure.self, from: data))?.error.message
            throw PlacesError.api(message ?? "HTTP \(http.statusCode)")
        }
        return (data, http)
    }

    /// Google マップで開くリンク(APIは使わない)
    nonisolated static func mapURL(placeID: String, title: String) -> URL? {
        var parts = URLComponents(string: "https://www.google.com/maps/search/")
        parts?.queryItems = [URLQueryItem(name: "api", value: "1"), URLQueryItem(name: "query", value: title),
                             URLQueryItem(name: "query_place_id", value: placeID)]
        return parts?.url
    }

    #if DEBUG
    func setDemo(_ photos: [String: PlacePhoto]) { memory.merge(photos) { _, new in new } }
    #endif
}
