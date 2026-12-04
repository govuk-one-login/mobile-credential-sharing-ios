import Foundation
import Networking

/// Performs a CRL request and returns the response bytes.
///
/// The request's cache policy decides how the cache is used, so callers pick between reusing a
/// fresh entry, forcing a server check, and reading only what is stored.
public protocol CRLDataFetching: Sendable {
    func data(for request: URLRequest) async throws -> Data
}

/// Fetches CRLs with the GDS `NetworkClient`, storing responses in one disk-backed cache that only
/// CRLs use.
///
/// Every `CRLProvider` uses ``shared``, so a CRL fetched by one provider is available to later
/// providers and sharing sessions through the same cache.
///
/// `@unchecked Sendable`: `NetworkClient` is not `Sendable` because it has mutable authorisation
/// properties. This class never sets them and never changes the client after `init`, and the
/// underlying `URLSession` and `URLCache` are safe to use from multiple threads.
final class NetworkClientCRLFetcher: CRLDataFetching, @unchecked Sendable {
    /// The one process-wide fetcher. There must be a single instance: two `URLCache` objects over
    /// the same directory would conflict.
    static let shared = NetworkClientCRLFetcher(urlCache: makeSharedCache())

    /// In-memory capacity of the CRL cache, in bytes.
    static let memoryCapacity = 1_000_000

    /// On-disk capacity of the CRL cache, in bytes.
    ///
    /// A single response larger than roughly 5% of this is not stored, so keep it well above the
    /// largest CRL expected.
    static let diskCapacity = 20_000_000

    private let client: NetworkClient

    init(urlCache: URLCache) {
        client = NetworkClient(urlCache: urlCache)
    }

    func data(for request: URLRequest) async throws -> Data {
        try await client.request(request).execute()
    }

    /// A cache in Application Support, so iOS does not purge it under storage pressure the way it
    /// can purge `Library/Caches`. CRLs can be downloaded again, so the cache is excluded from
    /// backups.
    private static func makeSharedCache() -> URLCache {
        var directory = URL.applicationSupportDirectory.appending(path: "CRLCache", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? directory.setResourceValues(values)

        return CRLURLCache(memoryCapacity: memoryCapacity, diskCapacity: diskCapacity, directory: directory)
    }
}

/// A cache that stores only successful (2xx) responses whose body decodes as a CRL, and makes every
/// stored response without a `max-age` revalidate.
///
/// A CRL host can answer an error such as 403 or 404 with caching headers, and `URLCache` would store
/// it under the same URL, replacing the CRL we hold. A 200 can also carry something that isn't a CRL,
/// such as a captive portal page. Then the stale copy that `CRLProvider.getCRL` falls back to when a
/// request fails would be gone, and every later lookup would be `.malformed`. Refusing to store
/// either keeps the last good CRL until a newer valid one replaces it. A response that isn't stored
/// is still returned to the caller of that request, so `getCRL` reports `.malformed` for it.
///
/// Without `max-age`, `URLCache` can still treat a response as fresh from `Expires` or a heuristic
/// based on `Last-Modified`, and serve it with no request. A CRL we hold must be checked with the
/// server unless the server gave it a `max-age`, so for such a response `max-age=0` is added to its
/// `Cache-Control`. Its other directives and headers are kept, and `max-age` takes precedence over
/// `Expires`. It keeps its `ETag` and `Last-Modified`, so the check is a conditional GET.
/// A stored response is still returned when a request fails, however old, because the fallback
/// request ignores freshness.
final class CRLURLCache: URLCache {
    override func storeCachedResponse(_ cachedResponse: CachedURLResponse, for request: URLRequest) {
        guard Self.isSuccess(cachedResponse) else { return }
        super.storeCachedResponse(Self.requiringRevalidationWithoutMaxAge(cachedResponse), for: request)
    }

    override func storeCachedResponse(_ cachedResponse: CachedURLResponse, for dataTask: URLSessionDataTask) {
        guard Self.isSuccess(cachedResponse) else { return }
        super.storeCachedResponse(Self.requiringRevalidationWithoutMaxAge(cachedResponse), for: dataTask)
    }

    private static func isSuccess(_ cachedResponse: CachedURLResponse) -> Bool {
        guard let response = cachedResponse.response as? HTTPURLResponse,
              (200..<300).contains(response.statusCode) else { return false }
        return (try? ParsedCRL(derEncoded: cachedResponse.data)) != nil
    }

    /// Returns `cachedResponse` unchanged if the server gave it a `max-age`, and otherwise a copy
    /// whose `Cache-Control` also has `max-age=0`, so it is stale as soon as it is stored.
    private static func requiringRevalidationWithoutMaxAge(_ cachedResponse: CachedURLResponse) -> CachedURLResponse {
        guard let response = cachedResponse.response as? HTTPURLResponse, !hasMaxAge(response) else {
            return cachedResponse
        }

        var headers: [String: String] = [:]
        var directives: [String] = []
        for (key, value) in response.allHeaderFields {
            guard let key = key as? String, let value = value as? String else { continue }
            if key.lowercased() == "cache-control" {
                directives = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            } else {
                headers[key] = value
            }
        }
        headers["Cache-Control"] = (directives + ["max-age=0"]).joined(separator: ", ")

        guard let url = response.url,
              let revalidating = HTTPURLResponse(
                url: url,
                statusCode: response.statusCode,
                httpVersion: nil,
                headerFields: headers
              ) else {
            return cachedResponse
        }
        return CachedURLResponse(
            response: revalidating,
            data: cachedResponse.data,
            userInfo: cachedResponse.userInfo,
            storagePolicy: cachedResponse.storagePolicy
        )
    }

    /// Whether the server gave the response a `max-age`. `s-maxage` is not counted: it applies only
    /// to shared caches, and this is a private cache.
    private static func hasMaxAge(_ response: HTTPURLResponse) -> Bool {
        guard let value = response.value(forHTTPHeaderField: "Cache-Control") else { return false }
        return value.split(separator: ",").contains { directive in
            directive.trimmingCharacters(in: .whitespaces).lowercased().hasPrefix("max-age=")
        }
    }
}
