import Foundation
import os

// Structured logger. Cross-cutting concern — not injected; used via package-level calls.
// Subsystem matches the app bundle identifier. Fields are rendered deterministically
// (sorted keys) so log entries are comparable across runs.

enum Log {

    // MARK: - Private state

    private static let logger = os.Logger(
        subsystem: "com.artem.gallerycleaner",
        category: "app"
    )

    // MARK: - Public API

    /// Logs an informational event with optional structured key-value fields.
    /// `message` must be a constant description; values go in `fields`, never interpolated.
    static func info(_ message: String, _ fields: [String: Any] = [:]) {
        let payload = rendered(fields)
        if payload.isEmpty {
            logger.info("\(message, privacy: .public)")
        } else {
            logger.info("\(message, privacy: .public) \(payload, privacy: .public)")
        }
    }

    /// Logs an error event. The thrown error, if any, appears under the "error" key.
    /// Additional context goes in `fields`.
    static func error(_ message: String, error: Error? = nil, _ fields: [String: Any] = [:]) {
        var merged = fields
        if let error {
            merged["error"] = String(describing: error)
        }
        let payload = rendered(merged)
        if payload.isEmpty {
            logger.error("\(message, privacy: .public)")
        } else {
            logger.error("\(message, privacy: .public) \(payload, privacy: .public)")
        }
    }

    /// Logs a debug-only event with optional structured key-value fields.
    static func debug(_ message: String, _ fields: [String: Any] = [:]) {
        let payload = rendered(fields)
        if payload.isEmpty {
            logger.debug("\(message, privacy: .public)")
        } else {
            logger.debug("\(message, privacy: .public) \(payload, privacy: .public)")
        }
    }

    // MARK: - Private helpers

    /// Renders a field dictionary to a deterministic `key=value` string (sorted keys).
    private static func rendered(_ fields: [String: Any]) -> String {
        guard !fields.isEmpty else { return "" }
        return fields.keys
            .sorted()
            .map { key in "\(key)=\(fields[key]!)" }
            .joined(separator: " ")
    }
}
