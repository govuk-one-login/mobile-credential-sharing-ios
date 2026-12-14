import Foundation
import SharingLogging

/// A single captured log entry.
struct LogEntry {
    enum Level: Int {
        case debug, info, notice, error, fault

        var label: String {
            switch self {
            case .debug: return "DEBUG"
            case .info: return "INFO"
            case .notice: return "DEFAULT"
            case .error: return "ERROR"
            case .fault: return "FAULT"
            }
        }

        init(_ level: Logger.Level) {
            switch level {
            case .debug: self = .debug
            case .info: self = .info
            case .default: self = .notice
            case .error: self = .error
            case .fault: self = .fault
            }
        }
    }

    let date: Date
    let level: Level
    let message: String
}

/// Spike: in-memory buffer of everything the SDK passes to `Logger.log`.
///
/// Fed by the DEBUG-only `Logger.setDebugSink` hook rather than `OSLogStore`,
/// because unified logging discards `.debug` messages when no debugger is
/// attached. Messages arrive unredacted, including `.private` ones.
final class OnDeviceLogStore {
    static let shared = OnDeviceLogStore()

    /// Called on the main thread whenever `entries` changes.
    var onChange: (() -> Void)?
    private(set) var entries: [LogEntry] = []

    private let maxEntries = 5000

    private init() {}

    func start() {
        #if DEBUG
        Logger.setDebugSink { [weak self] level, message in
            let entry = LogEntry(date: Date(), level: .init(level), message: message)
            DispatchQueue.main.async {
                self?.append(entry)
            }
        }
        #endif
    }

    func clear() {
        entries.removeAll()
        onChange?()
    }

    private func append(_ entry: LogEntry) {
        entries.append(entry)
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
        onChange?()
    }
}
