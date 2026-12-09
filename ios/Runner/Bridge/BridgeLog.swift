import Foundation
import os

/// The only place the bridge logs. Rules: no print(), never log tokens, selections, user text,
/// identifiers or full error descriptions. Values that come from Dart are logged as private.
enum BridgeLog {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "sage"

    @available(iOS 14.0, *)
    private static let logger = Logger(subsystem: subsystem, category: "bridge")

    static func call(_ method: String) {
        guard #available(iOS 14.0, *) else { return }
        logger.debug("call \(method, privacy: .private)")
    }

    static func failure(_ method: String, code: String) {
        guard #available(iOS 14.0, *) else { return }
        logger.error("fail \(method, privacy: .private) \(code, privacy: .public)")
    }

    /// Logs only the Swift TYPE of the error (for example "FamilyControlsError"), never its description.
    static func authorizationFailure(errorType: String) {
        guard #available(iOS 14.0, *) else { return }
        logger.error("authorization request failed: \(errorType, privacy: .public)")
    }
}