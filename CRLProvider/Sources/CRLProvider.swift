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
   
    /// Supplies the bytes of the CRL at `url`.
    ///
    /// The cache does the freshness work: with the default policy a stored response is reused while
    /// its own `max-age` allows, and otherwise revalidated with the server. If the request fails, or
    /// the server answers with a non-success status, any stored copy is returned, however old.
    /// Only if nothing is stored is the result `.unavailable`.
    ///
    /// URLs passed here are never added to ``prefetchURLs``.
    ///
    /// - Parameters:
    ///   - url: The CRL URL, which doesn't need to be one of the configured prefetch URLs.
    ///   - forceRevalidation: Ask the server regardless of how fresh the stored copy is.
    func getCRL(for url: URL, forceRevalidation: Bool = false) async throws -> CRLLookup {
        let policy: URLRequest.CachePolicy = forceRevalidation ? .reloadRevalidatingCacheData : .useProtocolCachePolicy

        do {
            return .available(try await fetcher.data(for: URLRequest(url: url, cachePolicy: policy)))
        } catch {
            if error is CancellationError || (error as? URLError)?.code == .cancelled {
                throw error
            }
            // The request failed: fall back to whatever is stored. This never touches the network.
            let storedOnly = URLRequest(url: url, cachePolicy: .returnCacheDataDontLoad)
            if let stored = try? await fetcher.data(for: storedOnly) {
                return .available(stored)
            }
            
            /// A transport error (offline, timeout, …) is a network failure; anything else, including a
            /// non-success status from the server, is a response failure.
            let lookupFailure: CRLLookupFailure = error is URLError ? .network : .response
            return .unavailable(lookupFailure)
        }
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
    case available(Data)
    case unavailable(CRLLookupFailure)
}

enum CRLLookupFailure: Sendable, Equatable {
    case network, storage, response
}
