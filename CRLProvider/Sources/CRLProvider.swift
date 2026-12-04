import Foundation

protocol CRLProviderProtocol: Sendable {
    var prefetchURLs: [URL] { get }
    
    init() throws(CRLConfigurationError)
    
    func refresh() async throws -> CRLRefreshResult
    func getCRL(for url: URL, forceRevalidation: Bool) async throws -> CRLLookup
}

public final class CRLProvider: CRLProviderProtocol {
    let prefetchURLs: [URL]
    
    /// How CRL bytes are retrieved. Every provider uses the same shared fetcher by default, so they
    /// share one cache.
    let fetcher: any CRLDataFetching
    
    /// Loads the CRL configuration from `CredentialSharingCRL.plist` in the main app bundle.
    ///
    /// - Throws: ``CRLConfigurationError/missingResource`` if the host app does not bundle the file,
    ///   or ``CRLConfigurationError/invalidResource(reason:)`` if it cannot be read or is invalid.
    public convenience init() throws(CRLConfigurationError) {
        try self.init(bundle: .main)
    }
    
    /// - Parameter bundle: The bundle that should contain `CredentialSharingCRL.plist`.
    convenience init(bundle: Bundle) throws(CRLConfigurationError) {
        try self.init(
            configurationURL: bundle.url(
                forResource: CRLConfiguration.resourceName,
                withExtension: CRLConfiguration.resourceExtension
            )
        )
    }
    
    /// - Parameters:
    ///   - configurationURL: The configuration plist, or `nil` if the host app has none.
    ///   - fetcher: How CRL bytes are retrieved. Defaults to the shared, cache-backed fetcher.
    init(
        configurationURL: URL?,
        fetcher: any CRLDataFetching = NetworkClientCRLFetcher.shared
    ) throws(CRLConfigurationError) {
        guard let configurationURL else {
            throw .missingResource
        }
        prefetchURLs = try CRLConfiguration.loadPrefetchURLs(from: configurationURL)
        self.fetcher = fetcher
    }
    
    @discardableResult
    public func refresh() async throws -> CRLRefreshResult {
        // TODO: DCMAW-24669 Implement in refresh ticket
        return .ready
    }
   
    /// Supplies the decoded CRL at `url`.
    ///
    /// The cache does the freshness work. A stored response is reused without a request only while
    /// the `max-age` the server gave it allows. A stored response with no `max-age` is always
    /// revalidated with the server (see ``CRLURLCache``), as is any response whose `max-age` has
    /// passed. If the request fails, the server answers with a non-success status, or the response
    /// cannot be decoded as a CRL, any stored copy is returned, however old. Only if nothing is
    /// stored is the result `.unavailable` (the request failed) or `.malformed` (the response was
    /// not a CRL). A stored copy that cannot be decoded is `.malformed` too.
    ///
    /// URLs passed here are never added to ``prefetchURLs``.
    ///
    /// - Parameters:
    ///   - url: The CRL URL, which doesn't need to be one of the configured prefetch URLs.
    ///   - forceRevalidation: Ask the server regardless of how fresh the stored copy is.
    func getCRL(for url: URL, forceRevalidation: Bool = false) async throws -> CRLLookup {
        let policy: URLRequest.CachePolicy = forceRevalidation ? .reloadRevalidatingCacheData : .useProtocolCachePolicy

        do {
            let data = try await fetcher.data(for: URLRequest(url: url, cachePolicy: policy))
            if let crl = try? ParsedCRL(derEncoded: data) {
                return .available(crl)
            }
            // The server answered with something that isn't a CRL. `CRLURLCache` did not store it, so
            // the copy we hold, if any, is still the last good one.
            return await storedCRL(for: url) ?? .malformed
        } catch {
            if error is CancellationError || (error as? URLError)?.code == .cancelled {
                throw error
            }
            // The request failed: fall back to whatever is stored. This never touches the network.
            if let stored = await storedCRL(for: url) {
                return stored
            }

            /// A transport error (offline, timeout, …) is a network failure; anything else, including a
            /// non-success status from the server, is a response failure.
            let lookupFailure: CRLLookupFailure = error is URLError ? .network : .response
            return .unavailable(lookupFailure)
        }
    }

    /// The stored copy of the CRL at `url`, or `nil` if there is none. This never touches the network.
    private func storedCRL(for url: URL) async -> CRLLookup? {
        let storedOnly = URLRequest(url: url, cachePolicy: .returnCacheDataDontLoad)
        guard let stored = try? await fetcher.data(for: storedOnly) else { return nil }
        return Self.decode(stored)
    }

    /// Decodes CRL bytes. Only the encoding is checked: the list is not authenticated, and its dates
    /// and extensions are left for `CoseVerification` to evaluate.
    private static func decode(_ data: Data) -> CRLLookup {
        guard let crl = try? ParsedCRL(derEncoded: data) else { return .malformed }
        return .available(crl)
    }
}

public enum CRLRefreshResult: Equatable, Sendable {
    case ready, updateRequired
}

public enum CRLConfigurationError: Error, Equatable, Sendable {
    case missingResource
    case invalidResource(reason: String)
}

enum CRLLookup: Sendable, Equatable {
    case available(ParsedCRL)
    /// CRL bytes were obtained but cannot be decoded as a CRL.
    case malformed
    case unavailable(CRLLookupFailure)
}

enum CRLLookupFailure: Sendable, Equatable {
    case network, storage, response
}
