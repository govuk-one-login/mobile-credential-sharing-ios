import Foundation
import Testing

@testable import CRLProvider

@Suite("CRLProvider.refresh")
struct CRLProviderRefreshTests {
    private let first = "http://crl.example.com/first.crl"
    private let second = "http://crl.example.com/second.crl"
    private let third = "http://crl.example.com/third.crl"

    /// A moment before the `nextUpdate` of `CRLFixtures.revoked` and `.empty`.
    private let beforeNextUpdate = CRLFixtures.nextUpdate.addingTimeInterval(-86_400)

    // MARK: - AC1: nothing configured

    @Test("AC1: no configured URLs is ready, and makes no requests")
    func noConfiguredURLsIsReady() async throws {
        let fetcher = MockCRLFetcher { _ in throw URLError(.notConnectedToInternet) }
        let sut = try makeProvider(fetcher: fetcher, prefetchURLs: [])

        let result = try await sut.refresh()

        #expect(result == .ready)
        #expect(fetcher.requests.isEmpty)
    }

    // MARK: - AC2: everything available and current

    @Test("AC2: every CRL available and not expired is ready")
    func allCurrentIsReady() async throws {
        let fetcher = MockCRLFetcher { _ in CRLFixtures.revoked }
        let sut = try makeProvider(fetcher: fetcher, prefetchURLs: [first, second], now: { [beforeNextUpdate] in beforeNextUpdate })

        let result = try await sut.refresh()

        #expect(result == .ready)
        #expect(fetcher.requests.compactMap(\.url?.absoluteString) == [first, second])
    }

    @Test("Looks each CRL up with the default cache policy, so the cache decides whether to fetch")
    func usesDefaultCachePolicy() async throws {
        let fetcher = MockCRLFetcher { _ in CRLFixtures.revoked }
        let sut = try makeProvider(fetcher: fetcher, prefetchURLs: [first, second], now: { [beforeNextUpdate] in beforeNextUpdate })

        _ = try await sut.refresh()

        #expect(fetcher.requests.map(\.cachePolicy) == [.useProtocolCachePolicy, .useProtocolCachePolicy])
    }

    @Test("A CRL is current up to and including its nextUpdate")
    func nextUpdateItselfIsStillCurrent() async throws {
        let fetcher = MockCRLFetcher { _ in CRLFixtures.revoked }
        let sut = try makeProvider(fetcher: fetcher, prefetchURLs: [first], now: { CRLFixtures.nextUpdate })

        let result = try await sut.refresh()

        #expect(result == .ready)
    }

    // MARK: - AC3: unavailable

    @Test("AC3: an unavailable CRL is update required, and later URLs are not looked up")
    func unavailableCRLIsUpdateRequired() async throws {
        let fetcher = MockCRLFetcher { request in
            if request.url?.absoluteString == "http://crl.example.com/second.crl" { throw URLError(.notConnectedToInternet) }
            return CRLFixtures.revoked
        }
        let sut = try makeProvider(
            fetcher: fetcher,
            prefetchURLs: [first, second, third],
            now: { [beforeNextUpdate] in beforeNextUpdate }
        )

        let result = try await sut.refresh()

        #expect(result == .updateRequired)
        #expect(!fetcher.requests.compactMap(\.url?.absoluteString).contains(third))
    }

    // MARK: - AC4: expired

    @Test("AC4: a CRL past its nextUpdate is update required, however the HTTP cache regards it")
    func expiredCRLIsUpdateRequired() async throws {
        let fetcher = MockCRLFetcher { _ in CRLFixtures.revoked }
        let sut = try makeProvider(
            fetcher: fetcher,
            prefetchURLs: [first],
            now: { CRLFixtures.nextUpdate.addingTimeInterval(1) }
        )

        let result = try await sut.refresh()

        #expect(result == .updateRequired)
    }

    @Test("One expired CRL among current ones is update required, and later URLs are not looked up")
    func oneExpiredCRLIsUpdateRequired() async throws {
        let later = try CRLFixtures.make(nextUpdate: CRLFixtures.nextUpdate.addingTimeInterval(86_400 * 30))
        let fetcher = MockCRLFetcher { request in
            request.url?.absoluteString == "http://crl.example.com/first.crl" ? later : CRLFixtures.revoked
        }
        let sut = try makeProvider(
            fetcher: fetcher,
            prefetchURLs: [first, second, third],
            now: { CRLFixtures.nextUpdate.addingTimeInterval(1) }
        )

        let result = try await sut.refresh()

        #expect(result == .updateRequired)
        #expect(fetcher.requests.compactMap(\.url?.absoluteString) == [first, second])
    }

    // MARK: - CRLs that are not usable

    @Test("A malformed CRL with nothing stored is update required")
    func malformedCRLIsUpdateRequired() async throws {
        let fetcher = MockCRLFetcher { request in
            if request.cachePolicy == .returnCacheDataDontLoad { throw URLError(.resourceUnavailable) }
            return Data("<html>captive portal</html>".utf8)
        }
        let sut = try makeProvider(fetcher: fetcher, prefetchURLs: [first], now: { [beforeNextUpdate] in beforeNextUpdate })

        let result = try await sut.refresh()

        #expect(result == .updateRequired)
    }

    @Test("A CRL with no nextUpdate is update required")
    func missingNextUpdateIsUpdateRequired() async throws {
        let noNextUpdate = try CRLFixtures.make(nextUpdate: nil)
        let fetcher = MockCRLFetcher { _ in noNextUpdate }
        let sut = try makeProvider(fetcher: fetcher, prefetchURLs: [first], now: { [beforeNextUpdate] in beforeNextUpdate })

        let result = try await sut.refresh()

        #expect(result == .updateRequired)
    }

    // MARK: - AC5: only configured URLs

    @Test("AC5: URLs discovered through getCRL do not affect readiness and are not looked up")
    func discoveredURLsDoNotInfluenceReadiness() async throws {
        let discovered = URL(string: "http://crl.example.com/discovered.crl")!
        let fetcher = MockCRLFetcher { request in
            // The discovered CRL would make the result update required, if it counted.
            if request.url == discovered { throw URLError(.notConnectedToInternet) }
            return CRLFixtures.revoked
        }
        let sut = try makeProvider(fetcher: fetcher, prefetchURLs: [first], now: { [beforeNextUpdate] in beforeNextUpdate })
        let lookup = try await sut.getCRL(for: discovered)

        let result = try await sut.refresh()

        #expect(lookup == .unavailable(.network))
        #expect(result == .ready)
        #expect(sut.prefetchURLs.map(\.absoluteString) == [first])
        #expect(fetcher.requests.filter { $0.url == discovered }.count == 2) // Only the getCRL call: request and fallback
    }

    // MARK: - Cancellation

    @Test("Cancellation propagates")
    func cancellationPropagates() async throws {
        let fetcher = MockCRLFetcher { _ in throw CancellationError() }
        let sut = try makeProvider(fetcher: fetcher, prefetchURLs: [first])

        await #expect(throws: (any Error).self) {
            _ = try await sut.refresh()
        }
    }
}
