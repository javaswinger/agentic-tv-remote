import Foundation

/// A movie or show, with ratings and where it can be watched in the US.
struct FoundTitle: Identifiable {
    let id: String
    let name: String
    /// Set when it differs from the English name.
    let originalName: String?
    /// For example "2026 · TV series · Dutch".
    let summary: String
    let overview: String
    let posterURL: URL?
    /// Our apps that stream it.
    let apps: [BoxApp]
    /// Other services that stream it.
    let otherServices: [String]
    let rentOrBuy: [String]
    /// Rotten Tomatoes critics and audience, out of 100.
    var critics: Int?
    var criticsCount: Int?
    var audience: Int?
    var audienceCount: Int?
    var rottenTomatoesPage: URL?
    /// Out of 4 stars, when the site reviewed it.
    var ebert: Double?
    var ebertPage: URL?
    /// Out of 10. Only shown when Rotten Tomatoes has no score.
    var imdb: Double?
    var imdbCount: Int?
    var imdbPage: URL?
}

enum FindError: LocalizedError {
    case noKey, badKey, offline, unavailable

    var errorDescription: String? {
        switch self {
        case .noKey: return "Find it needs a TMDB key. See the README."
        case .badKey: return "TMDB didn't accept the key."
        case .offline: return "Can't reach the internet. Check the iPhone's connection."
        case .unavailable: return "The lookup isn't working right now. Try again in a minute."
        }
    }
}

/// Looks up titles on TMDB (services come from JustWatch), and Rotten Tomatoes scores from MDBList if there's a key.
enum TitleFinder {
    private static let region = "US"
    private static let maxResults = 8

    private static func key(_ name: String) -> String? {
        let value = (Bundle.main.object(forInfoDictionaryKey: name) as? String)?
            .trimmingCharacters(in: CharacterSet(charactersIn: " \""))
        return value?.isEmpty == false ? value : nil
    }

    static var hasScores: Bool { key("MDBListKey") != nil }

    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 12
        return URLSession(configuration: c)
    }()

    static func search(_ words: String) async throws -> [FoundTitle] {
        guard let key = key("TMDBKey") else { throw FindError.noKey }
        let found: SearchResponse = try await tmdb("/search/multi", key, ["query": words])
        let hits = found.results.filter { $0.mediaType == "movie" || $0.mediaType == "tv" }.prefix(maxResults)
        return try await withThrowingTaskGroup(of: (Int, FoundTitle?).self) { group in
            for (i, hit) in hits.enumerated() {
                group.addTask { (i, try await title(hit, key)) }
            }
            var titles: [(Int, FoundTitle)] = []
            for try await (i, title) in group {
                if let title { titles.append((i, title)) }
            }
            return titles.sorted { $0.0 < $1.0 }.map(\.1)   // TMDB's order: best match first
        }
    }

    private static func title(_ hit: SearchResponse.Hit, _ key: String) async throws -> FoundTitle? {
        let isTV = hit.mediaType == "tv"
        let d: Details = try await tmdb("/\(hit.mediaType)/\(hit.id)", key,
                                        ["append_to_response": "watch/providers"])
        guard let name = d.title ?? d.name else { return nil }
        let original = d.originalTitle ?? d.originalName
        let year = (d.releaseDate ?? d.firstAirDate ?? "").prefix(4)
        let language = d.originalLanguage == "en" ? nil
            : Locale(identifier: "en_US").localizedString(forLanguageCode: d.originalLanguage ?? "")
        let summary = [year.isEmpty ? nil : String(year), isTV ? "TV series" : "Movie", language]
            .compactMap { $0 }.joined(separator: " · ")

        let offers = d.providers?.results[region]
        let streaming = (offers?.flatrate ?? []) + (offers?.free ?? []) + (offers?.ads ?? [])
        let ids = Set(streaming.map(\.id))
        let apps = BoxApp.all.filter { !ids.isDisjoint(with: $0.tmdbProviders) }
        let ours = Set(BoxApp.all.flatMap(\.tmdbProviders))
        var found = FoundTitle(
            id: "\(hit.mediaType)-\(hit.id)",
            name: name,
            originalName: original == name ? nil : original,
            summary: summary,
            overview: d.overview ?? "",
            posterURL: d.posterPath.flatMap { URL(string: "https://image.tmdb.org/t/p/w185\($0)") },
            apps: apps,
            otherServices: unique(streaming.filter { !ours.contains($0.id) }.map(\.name)),
            rentOrBuy: unique(((offers?.rent ?? []) + (offers?.buy ?? [])).map(\.name)))
        await addScores(to: &found, isTV: isTV, id: hit.id)
        return found
    }

    /// Scores are a bonus: the title is still shown if this fails.
    private static func addScores(to title: inout FoundTitle, isTV: Bool, id: Int) async {
        guard let key = key("MDBListKey"),
              let url = address("https://api.mdblist.com/tmdb/\(isTV ? "show" : "movie")/\(id)", ["apikey": key]),
              let (data, _) = try? await session.data(from: url),
              let scores = try? JSONDecoder().decode(Scores.self, from: data) else { return }
        for rating in scores.ratings ?? [] {
            switch rating.source {
            case "tomatoes":
                title.critics = rating.value.map { Int($0) }
                title.criticsCount = rating.votes
                if let path = rating.url, path.hasPrefix("/") {
                    title.rottenTomatoesPage = URL(string: "https://www.rottentomatoes.com" + path)
                }
            case "popcorn":
                title.audience = rating.value.map { Int($0) }
                title.audienceCount = rating.votes
            case "rogerebert":
                title.ebert = rating.value
                title.ebertPage = rating.url.flatMap { URL(string: "https://www.rogerebert.com/reviews/" + BoxApp.encoded($0)) }
            case "imdb":
                title.imdb = rating.value
                title.imdbCount = rating.votes
            default:
                break
            }
        }
        if let id = scores.ids?.imdb, !id.isEmpty {
            title.imdbPage = URL(string: "https://www.imdb.com/title/\(id)/")
        }
    }

    private static func tmdb<T: Decodable>(_ path: String, _ key: String, _ query: [String: String]) async throws -> T {
        var query = query
        query["api_key"] = key
        guard let url = address("https://api.themoviedb.org/3" + path, query) else { throw FindError.unavailable }
        let data: Data, response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if (error as? URLError)?.code == .cancelled { throw CancellationError() }
            throw FindError.offline
        }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200?: break
        case 401?: throw FindError.badKey
        default: throw FindError.unavailable
        }
        do { return try JSONDecoder().decode(T.self, from: data) } catch { throw FindError.unavailable }
    }

    private static func address(_ base: String, _ query: [String: String]) -> URL? {
        let pairs = query.map { "\($0.key)=\(BoxApp.encoded($0.value))" }.sorted()
        return URL(string: base + "?" + pairs.joined(separator: "&"))
    }

    private static func unique(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }
}

// MARK: - Responses

private struct SearchResponse: Decodable {
    struct Hit: Decodable {
        let id: Int
        let mediaType: String
        enum CodingKeys: String, CodingKey { case id, mediaType = "media_type" }
    }
    let results: [Hit]
}

private struct Details: Decodable {
    struct Providers: Decodable { let results: [String: Offers] }
    struct Offers: Decodable { let flatrate, free, ads, rent, buy: [Provider]? }
    struct Provider: Decodable {
        let id: Int
        let name: String
        enum CodingKeys: String, CodingKey { case id = "provider_id", name = "provider_name" }
    }
    let title, name, originalTitle, originalName, originalLanguage: String?
    let releaseDate, firstAirDate, overview, posterPath: String?
    let providers: Providers?

    enum CodingKeys: String, CodingKey {
        case title, name, overview
        case originalTitle = "original_title", originalName = "original_name"
        case originalLanguage = "original_language", posterPath = "poster_path"
        case releaseDate = "release_date", firstAirDate = "first_air_date"
        case providers = "watch/providers"
    }
}

private struct Scores: Decodable {
    struct Rating: Decodable {
        let source: String
        let value: Double?
        let votes: Int?
        let url: String?

        enum CodingKeys: CodingKey { case source, value, votes, url }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            source = try c.decode(String.self, forKey: .source)
            // Other sites' entries vary in type; only the ones we use matter.
            value = try? c.decodeIfPresent(Double.self, forKey: .value)
            votes = try? c.decodeIfPresent(Int.self, forKey: .votes)
            url = try? c.decodeIfPresent(String.self, forKey: .url)
        }
    }
    struct IDs: Decodable { let imdb: String? }
    let ratings: [Rating]?
    let ids: IDs?

    enum CodingKeys: CodingKey { case ratings, ids }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ratings = try c.decodeIfPresent([Rating].self, forKey: .ratings)
        ids = try? c.decodeIfPresent(IDs.self, forKey: .ids)
    }
}
