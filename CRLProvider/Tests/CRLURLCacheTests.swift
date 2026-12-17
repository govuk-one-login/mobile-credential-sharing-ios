import Foundation
import Testing

@testable import CRLProvider

@Suite("CRLURLCache")
struct CRLURLCacheTests {
    private let url = URL(string: "http://crl.example.com/a.crl")!
    private let otherURL = URL(string: "http://crl.example.com/b.crl")!

    private var request: URLRequest { URLRequest(url: url) }

    // MARK: - Storing successful responses

    @Test("A successful response is stored")
    func storesSuccessfulResponse() throws {
        let cache = makeCache()

        cache.storeCachedResponse(try cachedResponse(status: 200, body: "good", url: url), for: request)

        #expect(cache.cachedResponse(for: request)?.data == Data("good".utf8))
    }

    @Test("A newer successful response replaces the stored one")
    func newerSuccessfulResponseReplacesStoredOne() throws {
        let cache = makeCache()
        cache.storeCachedResponse(try cachedResponse(status: 200, body: "old", url: url), for: request)

        cache.storeCachedResponse(try cachedResponse(status: 200, body: "new", url: url), for: request)

        #expect(cache.cachedResponse(for: request)?.data == Data("new".utf8))
    }

    // MARK: - Ignoring error responses

    @Test("Non-success responses are not stored", arguments: [404, 403, 500, 304])
    func ignoresNonSuccessResponses(status: Int) throws {
        let cache = makeCache()

        cache.storeCachedResponse(try cachedResponse(status: status, body: "bad", url: url), for: request)

        #expect(cache.cachedResponse(for: request) == nil)
    }

    @Test("An error response does not replace a stored CRL", arguments: [404, 403, 500])
    func errorResponseDoesNotReplaceStoredCRL(status: Int) throws {
        let cache = makeCache()
        cache.storeCachedResponse(try cachedResponse(status: 200, body: "good", url: url), for: request)

        cache.storeCachedResponse(try cachedResponse(status: status, body: "bad", url: url), for: request)

        #expect(cache.cachedResponse(for: request)?.data == Data("good".utf8))
    }

    @Test("A response that is not an HTTP response is not stored")
    func ignoresNonHTTPResponses() {
        let cache = makeCache()
        let response = URLResponse(url: url, mimeType: nil, expectedContentLength: 4, textEncodingName: nil)

        cache.storeCachedResponse(CachedURLResponse(response: response, data: Data("data".utf8)), for: request)

        #expect(cache.cachedResponse(for: request) == nil)
    }

    // MARK: - The data task variant, which is the one URLSession calls

    @Test("The data task variant stores successful responses and ignores error responses")
    func dataTaskVariantStoresOnlySuccessfulResponses() throws {
        let cache = makeCache()
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let okTask = session.dataTask(with: request)
        let errorTask = session.dataTask(with: URLRequest(url: otherURL))

        cache.storeCachedResponse(try cachedResponse(status: 200, body: "good", url: url), for: okTask)
        cache.storeCachedResponse(try cachedResponse(status: 404, body: "bad", url: otherURL), for: errorTask)

        #expect(cache.cachedResponse(for: request)?.data == Data("good".utf8))
        #expect(cache.cachedResponse(for: URLRequest(url: otherURL)) == nil)
    }

    @Test("The data task variant does not let an error response replace a stored CRL")
    func dataTaskVariantKeepsStoredCRL() throws {
        let cache = makeCache()
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let task = session.dataTask(with: request)
        cache.storeCachedResponse(try cachedResponse(status: 200, body: "good", url: url), for: task)

        cache.storeCachedResponse(try cachedResponse(status: 404, body: "bad", url: url), for: task)

        #expect(cache.cachedResponse(for: request)?.data == Data("good".utf8))
    }
}

// MARK: - Helpers

private func makeCache() -> CRLURLCache {
    CRLURLCache(memoryCapacity: 1_000_000, diskCapacity: 0, directory: nil)
}

/// A response that would be cacheable if stored, so a test fails only because of the status code.
private func cachedResponse(status: Int, body: String, url: URL) throws -> CachedURLResponse {
    let response = try #require(HTTPURLResponse(
        url: url,
        statusCode: status,
        httpVersion: nil,
        headerFields: ["Cache-Control": "max-age=60"]
    ))
    return CachedURLResponse(response: response, data: Data(body.utf8))
}
