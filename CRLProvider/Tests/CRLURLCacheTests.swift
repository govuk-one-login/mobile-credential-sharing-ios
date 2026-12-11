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

        cache.storeCachedResponse(try cachedResponse(status: 200, body: CRLFixtures.empty, url: url), for: request)

        #expect(cache.cachedResponse(for: request)?.data == CRLFixtures.empty)
    }

    @Test("A newer successful response replaces the stored one")
    func newerSuccessfulResponseReplacesStoredOne() throws {
        let cache = makeCache()
        cache.storeCachedResponse(try cachedResponse(status: 200, body: CRLFixtures.empty, url: url), for: request)

        cache.storeCachedResponse(try cachedResponse(status: 200, body: CRLFixtures.revoked, url: url), for: request)

        #expect(cache.cachedResponse(for: request)?.data == CRLFixtures.revoked)
    }

    // MARK: - Ignoring bodies that are not a CRL

    @Test("A successful response whose body is not a CRL is not stored", arguments: [
        Data(),
        Data("<html>captive portal</html>".utf8),
        Data([0x30, 0x03, 0x01])
    ])
    func ignoresUndecodableBodies(body: Data) throws {
        let cache = makeCache()

        cache.storeCachedResponse(try cachedResponse(status: 200, body: body, url: url), for: request)

        #expect(cache.cachedResponse(for: request) == nil)
    }

    @Test("A body that is not a CRL does not replace a stored CRL")
    func undecodableBodyDoesNotReplaceStoredCRL() throws {
        let cache = makeCache()
        cache.storeCachedResponse(try cachedResponse(status: 200, body: CRLFixtures.empty, url: url), for: request)

        cache.storeCachedResponse(
            try cachedResponse(status: 200, body: Data("<html>captive portal</html>".utf8), url: url),
            for: request
        )

        #expect(cache.cachedResponse(for: request)?.data == CRLFixtures.empty)
    }

    @Test("The data task variant does not let a body that is not a CRL replace a stored CRL")
    func dataTaskVariantKeepsStoredCRLOverUndecodableBody() throws {
        let cache = makeCache()
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let task = session.dataTask(with: request)
        cache.storeCachedResponse(try cachedResponse(status: 200, body: CRLFixtures.empty, url: url), for: task)

        cache.storeCachedResponse(try cachedResponse(status: 200, body: Data("not a crl".utf8), url: url), for: task)

        #expect(cache.cachedResponse(for: request)?.data == CRLFixtures.empty)
    }

    // MARK: - Revalidating responses without max-age

    @Test("A response with max-age is stored as the server sent it")
    func keepsResponsesWithMaxAge() throws {
        let cache = makeCache()

        cache.storeCachedResponse(
            try cachedResponse(status: 200, body: CRLFixtures.empty, url: url, headers: ["Cache-Control": "public, max-age=3600"]),
            for: request
        )

        let stored = try #require(cache.cachedResponse(for: request)?.response as? HTTPURLResponse)
        #expect(stored.value(forHTTPHeaderField: "Cache-Control") == "public, max-age=3600")
    }

    @Test("s-maxage does not count as a max-age, because this is a private cache")
    func sharedMaxAgeStillRevalidates() throws {
        let cache = makeCache()

        cache.storeCachedResponse(
            try cachedResponse(status: 200, body: CRLFixtures.empty, url: url, headers: ["Cache-Control": "s-maxage=60"]),
            for: request
        )

        let stored = try #require(cache.cachedResponse(for: request)?.response as? HTTPURLResponse)
        #expect(stored.value(forHTTPHeaderField: "Cache-Control") == "s-maxage=60, max-age=0")
    }

    @Test("A response without max-age is stored to revalidate, keeping its headers", arguments: [
        ["ETag": "\"v1\"", "Last-Modified": "Wed, 21 Oct 2026 07:28:00 GMT"],
        ["Cache-Control": "public", "ETag": "\"v1\""],
        ["Cache-Control": "must-revalidate"],
        ["Cache-Control": "public, must-revalidate", "Expires": "Wed, 21 Oct 2099 07:28:00 GMT", "ETag": "\"v1\""]
    ])
    func revalidatesResponsesWithoutMaxAge(headers: [String: String]) throws {
        let cache = makeCache()
        let expectedCacheControl = headers["Cache-Control"].map { "\($0), max-age=0" } ?? "max-age=0"

        cache.storeCachedResponse(
            try cachedResponse(status: 200, body: CRLFixtures.empty, url: url, headers: headers),
            for: request
        )

        let stored = try #require(cache.cachedResponse(for: request))
        let response = try #require(stored.response as? HTTPURLResponse)
        #expect(stored.data == CRLFixtures.empty)
        #expect(response.value(forHTTPHeaderField: "Cache-Control") == expectedCacheControl)
        for name in ["Expires", "ETag", "Last-Modified"] {
            #expect(response.value(forHTTPHeaderField: name) == headers[name])
        }
    }

    @Test("The data task variant also stores a response without max-age to revalidate")
    func dataTaskVariantRevalidatesResponsesWithoutMaxAge() throws {
        let cache = makeCache()
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let task = session.dataTask(with: request)

        cache.storeCachedResponse(
            try cachedResponse(status: 200, body: CRLFixtures.empty, url: url, headers: ["ETag": "\"v1\""]),
            for: task
        )

        let response = try #require(cache.cachedResponse(for: request)?.response as? HTTPURLResponse)
        #expect(response.value(forHTTPHeaderField: "Cache-Control") == "max-age=0")
    }

    // MARK: - Ignoring error responses

    @Test("Non-success responses are not stored", arguments: [404, 403, 500, 304])
    func ignoresNonSuccessResponses(status: Int) throws {
        let cache = makeCache()

        cache.storeCachedResponse(try cachedResponse(status: status, body: CRLFixtures.revoked, url: url), for: request)

        #expect(cache.cachedResponse(for: request) == nil)
    }

    @Test("An error response does not replace a stored CRL", arguments: [404, 403, 500])
    func errorResponseDoesNotReplaceStoredCRL(status: Int) throws {
        let cache = makeCache()
        cache.storeCachedResponse(try cachedResponse(status: 200, body: CRLFixtures.empty, url: url), for: request)

        cache.storeCachedResponse(try cachedResponse(status: status, body: CRLFixtures.revoked, url: url), for: request)

        #expect(cache.cachedResponse(for: request)?.data == CRLFixtures.empty)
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

        cache.storeCachedResponse(try cachedResponse(status: 200, body: CRLFixtures.empty, url: url), for: okTask)
        cache.storeCachedResponse(try cachedResponse(status: 404, body: CRLFixtures.revoked, url: otherURL), for: errorTask)

        #expect(cache.cachedResponse(for: request)?.data == CRLFixtures.empty)
        #expect(cache.cachedResponse(for: URLRequest(url: otherURL)) == nil)
    }

    @Test("The data task variant does not let an error response replace a stored CRL")
    func dataTaskVariantKeepsStoredCRL() throws {
        let cache = makeCache()
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let task = session.dataTask(with: request)
        cache.storeCachedResponse(try cachedResponse(status: 200, body: CRLFixtures.empty, url: url), for: task)

        cache.storeCachedResponse(try cachedResponse(status: 404, body: CRLFixtures.revoked, url: url), for: task)

        #expect(cache.cachedResponse(for: request)?.data == CRLFixtures.empty)
    }
}

// MARK: - Helpers

private func makeCache() -> CRLURLCache {
    CRLURLCache(memoryCapacity: 1_000_000, diskCapacity: 0, directory: nil)
}

/// A response that would be cacheable if stored, so a test fails only because of the status code.
private func cachedResponse(
    status: Int,
    body: Data,
    url: URL,
    headers: [String: String] = ["Cache-Control": "max-age=60"]
) throws -> CachedURLResponse {
    let response = try #require(HTTPURLResponse(
        url: url,
        statusCode: status,
        httpVersion: nil,
        headerFields: headers
    ))
    return CachedURLResponse(response: response, data: body)
}
