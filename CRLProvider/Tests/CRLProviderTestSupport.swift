import Foundation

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
func makeProvider(fetcher: MockCRLFetcher?, prefetchURLs: [String] = []) throws -> CRLProvider {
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
        return try CRLProvider(configurationURL: file, fetcher: fetcher)
    }
    return try CRLProvider(configurationURL: file)
}
