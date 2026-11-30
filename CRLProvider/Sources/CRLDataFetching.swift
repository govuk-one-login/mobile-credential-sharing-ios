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

        return URLCache(memoryCapacity: memoryCapacity, diskCapacity: diskCapacity, directory: directory)
    }
}
