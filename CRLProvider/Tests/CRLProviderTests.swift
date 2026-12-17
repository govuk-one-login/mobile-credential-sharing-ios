import Foundation
import Networking
import Testing

@testable import CRLProvider

@Suite("CRLProvider.getCRL")
struct CRLProviderTests {
    private let url = URL(string: "http://dvs.verifier-ca.integration.account.gov.uk/crl/85b2ae92-97ab-406b-93b2-f765795de390.crl")!
    /// Two distinct, decodable CRLs: `fresh` revokes two certificates, `stale` revokes none.
    private let fresh = CRLFixtures.revoked
    private let stale = CRLFixtures.empty

    // MARK: - Successful retrieval

    @Test("Uses the default cache policy, so a fresh stored copy is reused and a stale one revalidated")
    func usesDefaultPolicy() async throws {
        let fetcher = MockCRLFetcher { [fresh] _ in fresh }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url)

        #expect(result == .available(try ParsedCRL(derEncoded: fresh)))
        #expect(fetcher.requests.count == 1)
        #expect(fetcher.requests.first?.url == url)
        #expect(fetcher.requests.first?.httpMethod == "GET")
        #expect(fetcher.requests.first?.cachePolicy == .useProtocolCachePolicy)
    }

    @Test("forceRevalidation asks the server regardless of how fresh the stored copy is")
    func forceRevalidationUsesRevalidatingPolicy() async throws {
        let fetcher = MockCRLFetcher { [fresh] _ in fresh }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url, forceRevalidation: true)

        #expect(result == .available(try ParsedCRL(derEncoded: fresh)))
        #expect(fetcher.requests.map(\.cachePolicy) == [.reloadRevalidatingCacheData])
    }

    // MARK: - Malformed data

    @Test("Bytes that are not a CRL are malformed")
    func undecodableBytesAreMalformed() async throws {
        let fetcher = MockCRLFetcher { _ in Data("<html>captive portal</html>".utf8) }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url)

        #expect(result == .malformed)
    }

    @Test("A malformed response falls back to the stored copy, however old")
    func malformedResponseFallsBackToStoredCopy() async throws {
        let stale = stale
        let fetcher = MockCRLFetcher { request in
            if request.cachePolicy == .returnCacheDataDontLoad { return stale }
            return Data("<html>captive portal</html>".utf8)
        }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url)

        #expect(result == .available(try ParsedCRL(derEncoded: stale)))
        #expect(fetcher.requests.map(\.cachePolicy) == [.useProtocolCachePolicy, .returnCacheDataDontLoad])
    }

    @Test("A malformed response with nothing stored is malformed")
    func malformedResponseWithoutStoredCopy() async throws {
        let fetcher = MockCRLFetcher { request in
            if request.cachePolicy == .returnCacheDataDontLoad { throw URLError(.resourceUnavailable) }
            return Data("<html>captive portal</html>".utf8)
        }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url)

        #expect(result == .malformed)
    }

    @Test("A stored copy that cannot be decoded is malformed, not unavailable")
    func undecodableStoredCopyIsMalformed() async throws {
        let fetcher = MockCRLFetcher { request in
            if request.cachePolicy == .returnCacheDataDontLoad { return Data([0x30, 0x03, 0x01]) }
            throw URLError(.notConnectedToInternet)
        }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url)

        #expect(result == .malformed)
    }

    @Test("A malformed 200 does not replace a valid stored CRL, and the valid copy is returned")
    func malformedResponseKeepsValidStoredCopy() async throws {
        let valid = try ParsedCRL(derEncoded: fresh)
        let fetcher = CacheBackedMockFetcher(responses: [
            .body(fresh),
            .body(Data("<html>captive portal</html>".utf8)),
            .failure(URLError(.notConnectedToInternet))
        ])
        let sut = try makeProvider(fetcher: fetcher)

        let first = try await sut.getCRL(for: url)
        let malformed = try await sut.getCRL(for: url, forceRevalidation: true)
        let afterwards = try await sut.getCRL(for: url, forceRevalidation: true)

        #expect(first == .available(valid))
        #expect(malformed == .available(valid))
        #expect(fetcher.cache.cachedResponse(for: URLRequest(url: url))?.data == fresh)
        // The next request fails, so the stored copy is the fallback, and it is still the valid CRL.
        #expect(afterwards == .available(valid))
    }

    @Test("A non-success status does not replace a valid stored CRL either")
    func errorResponseKeepsValidStoredCopy() async throws {
        let valid = try ParsedCRL(derEncoded: fresh)
        let fetcher = CacheBackedMockFetcher(responses: [.body(fresh), .body(Data("not found".utf8), status: 404)])
        let sut = try makeProvider(fetcher: fetcher)

        _ = try await sut.getCRL(for: url)
        let result = try await sut.getCRL(for: url, forceRevalidation: true)

        #expect(result == .available(valid))
    }

    // MARK: - Failure with a stored copy

    @Test("A network failure falls back to the stored copy, however old")
    func networkFailureReturnsStoredCopy() async throws {
        let stale = stale
        let fetcher = MockCRLFetcher { request in
            if request.cachePolicy == .returnCacheDataDontLoad { return stale }
            throw URLError(.notConnectedToInternet)
        }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url)

        #expect(result == .available(try ParsedCRL(derEncoded: stale)))
        #expect(fetcher.requests.map(\.cachePolicy) == [.useProtocolCachePolicy, .returnCacheDataDontLoad])
    }

    @Test("A non-success status falls back to the stored copy")
    func serverErrorReturnsStoredCopy() async throws {
        let stale = stale
        let fetcher = MockCRLFetcher { request in
            if request.cachePolicy == .returnCacheDataDontLoad { return stale }
            throw ServerError(endpoint: "crl", errorCode: 500)
        }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url)

        #expect(result == .available(try ParsedCRL(derEncoded: stale)))
    }

    @Test("A failed forced revalidation also falls back to the stored copy")
    func forcedRevalidationFailureReturnsStoredCopy() async throws {
        let stale = stale
        let fetcher = MockCRLFetcher { request in
            if request.cachePolicy == .returnCacheDataDontLoad { return stale }
            throw URLError(.timedOut)
        }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url, forceRevalidation: true)

        #expect(result == .available(try ParsedCRL(derEncoded: stale)))
    }

    // MARK: - Failure with nothing stored

    @Test("A network failure with nothing stored is unavailable (network)")
    func networkFailureWithoutStoredCopy() async throws {
        let fetcher = MockCRLFetcher { _ in throw URLError(.notConnectedToInternet) }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url)

        #expect(result == .unavailable(.network))
    }

    @Test("A non-success status with nothing stored is unavailable (response)")
    func serverErrorWithoutStoredCopy() async throws {
        let fetcher = MockCRLFetcher { request in
            if request.cachePolicy == .returnCacheDataDontLoad { throw URLError(.resourceUnavailable) }
            throw ServerError(endpoint: "crl", errorCode: 404)
        }
        let sut = try makeProvider(fetcher: fetcher)

        let result = try await sut.getCRL(for: url)

        #expect(result == .unavailable(.response))
    }

    // MARK: - Cancellation

    @Test("Cancellation propagates and does not fall back to the stored copy",
          arguments: [CancellationError() as any Error, URLError(.cancelled) as any Error])
    func cancellationPropagates(error: any Error) async throws {
        let stale = stale
        let fetcher = MockCRLFetcher { request in
            if request.cachePolicy == .returnCacheDataDontLoad { return stale }
            throw error
        }
        let sut = try makeProvider(fetcher: fetcher)

        await #expect(throws: (any Error).self) {
            _ = try await sut.getCRL(for: url)
        }
        #expect(fetcher.requests.count == 1)
    }

    // MARK: - Configuration and shared cache

    @Test("URLs passed to getCRL are not added to the configured prefetch URLs")
    func discoveredURLsAreNotAddedToPrefetchURLs() async throws {
        let configured = "http://root.verifier-root-ca.integration.account.gov.uk/crl/3689017a-d5f2-4762-b518-afb86983dd25.crl"
        let fetcher = MockCRLFetcher { [fresh] _ in fresh }
        let sut = try makeProvider(fetcher: fetcher, prefetchURLs: [configured])

        _ = try await sut.getCRL(for: url)

        #expect(sut.prefetchURLs.map(\.absoluteString) == [configured])
    }

    @Test("All providers use the same shared fetcher, and so the same cache")
    func providersShareTheSameFetcher() throws {
        let first = try makeProvider(fetcher: nil)
        let second = try makeProvider(fetcher: nil)

        #expect(first.fetcher as AnyObject === second.fetcher as AnyObject)
        #expect(first.fetcher as AnyObject === NetworkClientCRLFetcher.shared)
    }
}
