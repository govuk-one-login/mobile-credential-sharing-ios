import Foundation
import Networking

@testable import CRLProvider

/// Records the requests it receives and answers each with `handler`.
final class MockCRLFetcher: CRLDataFetching, @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [URLRequest] = []
    private let handler: @Sendable (URLRequest) throws -> Data

    var requests: [URLRequest] {
        lock.lock()
        defer { lock.unlock() }
        return recorded
    }

    init(handler: @escaping @Sendable (URLRequest) throws -> Data) {
        self.handler = handler
    }

    func data(for request: URLRequest) async throws -> Data {
        record(request)
        return try handler(request)
    }

    // Synchronous on purpose: `NSLock.lock()` is unavailable from asynchronous contexts.
    private func record(_ request: URLRequest) {
        lock.lock()
        defer { lock.unlock() }
        recorded.append(request)
    }
}

/// Builds a provider from a temporary configuration plist. A `fetcher` of `nil` uses the default.
func makeProvider(
    fetcher: (any CRLDataFetching)?,
    prefetchURLs: [String] = [],
    now: @escaping @Sendable () -> Date = { Date() }
) throws -> CRLProvider {
    let strings = prefetchURLs.map { "<string>\($0)</string>" }.joined()
    let plist = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict><key>prefetchURLs</key><array>\(strings)</array></dict>
    </plist>
    """
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).plist")
    try Data(plist.utf8).write(to: file)
    defer { try? FileManager.default.removeItem(at: file) }

    if let fetcher {
        return try CRLProvider(configurationURL: file, fetcher: fetcher, now: now)
    }
    return try CRLProvider(configurationURL: file, now: now)
}

/// Answers each network request from `responses`, in order, and keeps what it receives in a real
/// `CRLURLCache`, the way the shared fetcher's session does. A `.returnCacheDataDontLoad` request is
/// answered from that cache and never uses the network.
///
/// A non-success status throws, like `NetworkClient`. This runs the real storage rules of
/// `CRLURLCache` through `CRLProvider.getCRL`, which a mock that returns bytes directly cannot.
final class CacheBackedMockFetcher: CRLDataFetching, @unchecked Sendable {
    enum Response {
        case body(Data, status: Int = 200)
        case failure(any Error)
    }

    let cache = CRLURLCache(memoryCapacity: 1_000_000, diskCapacity: 0, directory: nil)
    private let lock = NSLock()
    private var queue: [Response]

    init(responses: [Response]) {
        queue = responses
    }

    func data(for request: URLRequest) async throws -> Data {
        if request.cachePolicy == .returnCacheDataDontLoad {
            guard let stored = cache.cachedResponse(for: request) else { throw URLError(.resourceUnavailable) }
            return stored.data
        }

        switch next() {
        case .failure(let error):
            throw error
        case .body(let body, let status):
            guard let url = request.url,
                  let response = HTTPURLResponse(
                    url: url,
                    statusCode: status,
                    httpVersion: nil,
                    headerFields: ["Cache-Control": "max-age=3600"]
                  ) else { throw URLError(.badURL) }
            cache.storeCachedResponse(CachedURLResponse(response: response, data: body), for: request)
            guard (200..<300).contains(status) else { throw ServerError(endpoint: "crl", errorCode: status) }
            return body
        }
    }

    // Synchronous on purpose: `NSLock.lock()` is unavailable from asynchronous contexts.
    private func next() -> Response {
        lock.lock()
        defer { lock.unlock() }
        return queue.isEmpty ? .failure(URLError(.notConnectedToInternet)) : queue.removeFirst()
    }
}
