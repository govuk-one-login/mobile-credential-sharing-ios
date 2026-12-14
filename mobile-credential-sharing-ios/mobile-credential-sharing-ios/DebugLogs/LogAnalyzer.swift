import Foundation

/// Spike: derives step timings from the captured log entries.
///
/// Each `Metric` is an ordered list of anchors (log lines). The first anchor
/// starts a run; each later anchor must appear after the previous one.
/// A new first anchor discards the previous run for that metric, so only the
/// latest run is shown. Anchors are matched on message text, so rewording a
/// log line breaks its metric. All patterns live in `LogAnalyzer.metrics`.
enum LogAnalyzer {
    struct Anchor {
        let label: String
        let matches: (String) -> Bool
    }

    struct Metric {
        let role: String
        let title: String
        let anchors: [Anchor]
        /// A log line meaning the session is over; used to flag runs that never finished.
        let sessionEnded: (String) -> Bool
    }

    struct Row {
        let title: String
        let value: String
        let isHeadline: Bool
    }

    struct Section {
        let heading: String
        let rows: [Row]
    }

    private static let screenPrefix = "Analytics screen: "

    /// Resolution and error screens end the holder journey.
    private static func isFinalHolderScreen(_ message: String) -> Bool {
        message.hasPrefix(screenPrefix) && (message.hasSuffix("[RESOLUTION]") || message.hasSuffix("[ERROR]"))
    }

    // MARK: - Anchor definitions (edit here if a log message changes)

    static let metrics: [Metric] = [
        Metric(
            role: "Verifier",
            title: "QR scanned → connected",
            anchors: [
                Anchor(label: "QR scanned") { $0.contains("State transitioned to: processingEngagement") },
                Anchor(label: "BLE scan started") { $0.contains("Scanning started for service UUID") },
                Anchor(label: "Peripheral discovered") { $0.contains("Discovered peripheral advertising service UUID") },
                Anchor(label: "Connected") { $0.contains("Successfully connected to peripheral") }
            ],
            sessionEnded: { $0.contains("Verifier session ended") }
        ),
        Metric(
            role: "Verifier",
            title: "Data received → parsed",
            anchors: [
                Anchor(label: "Message received") { $0.contains("Full message received") },
                Anchor(label: "Decrypted") { $0.hasPrefix("DeviceResponse decrypted successfully") },
                Anchor(label: "Parsed") { $0.hasPrefix("DeviceResponse parsed successfully") }
            ],
            sessionEnded: { $0.contains("Verifier session ended") }
        ),
        Metric(
            role: "Holder",
            title: "Connected → consent shown",
            anchors: [
                Anchor(label: "Verifier connected") { $0.contains("Central did subscribe to characteristic") },
                Anchor(label: "Reader auth started") {
                    $0.contains("running Reader Authentication") || $0.contains("admitting request synthetically")
                },
                Anchor(label: "Consent shown") { $0.hasPrefix("Analytics screen: consentTitle ") }
            ],
            sessionEnded: { $0.contains("Holder Presentation Session ended") }
        ),
        Metric(
            role: "Holder",
            title: "Agree tapped → final screen",
            anchors: [
                Anchor(label: "Agree tapped") { $0 == "Analytics event: consentAgreeButton" },
                Anchor(label: "Response sent") { $0.contains("Final payload of data with 0x00 header sent") },
                Anchor(label: "Final screen", matches: isFinalHolderScreen)
            ],
            sessionEnded: { $0.contains("Holder Presentation Session ended") }
        )
    ]

    // MARK: - Analysis

    static func analyze(_ entries: [LogEntry]) -> [Section] {
        metrics.map { section(for: $0, entries: entries) }
    }

    private static func section(for metric: Metric, entries: [LogEntry]) -> Section {
        var times = [Date?](repeating: nil, count: metric.anchors.count)
        var ended = false
        var finalDetail: String?

        for entry in entries {
            if metric.anchors[0].matches(entry.message) {
                times = [Date?](repeating: nil, count: metric.anchors.count)
                times[0] = entry.date
                ended = false
                finalDetail = nil
            } else if times[0] != nil {
                if let next = times.firstIndex(where: { $0 == nil }), metric.anchors[next].matches(entry.message) {
                    times[next] = entry.date
                    if next == metric.anchors.count - 1 { finalDetail = entry.message }
                } else if metric.sessionEnded(entry.message) {
                    ended = true
                }
            }
        }

        return Section(heading: "\(metric.role): \(metric.title)", rows: rows(for: metric, times: times, ended: ended, finalDetail: finalDetail))
    }

    private static func rows(for metric: Metric, times: [Date?], ended: Bool, finalDetail: String?) -> [Row] {
        let pending = ended ? "Did not complete" : "In progress"
        var rows: [Row] = []

        if let first = times.first ?? nil {
            if let last = times.last ?? nil {
                var detail = format(last.timeIntervalSince(first))
                // Name which resolution screen ended the run (success or an error screen).
                if let finalDetail, isFinalHolderScreen(finalDetail) {
                    let key = finalDetail.dropFirst(screenPrefix.count).prefix { $0 != " " }
                    detail += "  (\(key))"
                }
                rows.append(Row(title: "Total", value: detail, isHeadline: true))
            } else {
                rows.append(Row(title: "Total", value: pending, isHeadline: true))
            }
        } else {
            rows.append(Row(title: "Total", value: "–", isHeadline: true))
        }

        for index in 1..<metric.anchors.count {
            let title = "\(metric.anchors[index - 1].label) → \(metric.anchors[index].label)"
            let value: String
            switch (times[index - 1], times[index]) {
            case let (start?, end?): value = format(end.timeIntervalSince(start))
            case (_?, nil): value = pending
            default: value = "–"
            }
            rows.append(Row(title: title, value: value, isHeadline: false))
        }
        return rows
    }

    private static func format(_ interval: TimeInterval) -> String {
        interval < 1 ? "\(Int((interval * 1000).rounded())) ms" : String(format: "%.2f s", interval)
    }
}
