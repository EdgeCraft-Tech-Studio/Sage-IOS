import Foundation

/// Every name shared with Dart lives here. Dart twin: lib/core/native/native_contract.dart.
/// Change a name in BOTH files, or the two sides stop understanding each other.
enum BridgeContract {
    static let bridgeVersion = 1

    static let screenTimeChannel = "sage/screentime"
    static let screenTimeEvents = "sage/screentime/events"
    static let puckChannel = "sage/puck"
    static let puckEvents = "sage/puck/events"
    static let reportViewType = "sage/report"

    /// Allowed range for report timestamps: 2000-01-01 to 2100-01-01 (UTC), in milliseconds.
    static let minTimestampMs: Int64 = 946_684_800_000
    static let maxTimestampMs: Int64 = 4_102_444_800_000

    enum ScreenTimeMethod {
        static let ping = "ping"
        static let getBridgeInfo = "getBridgeInfo"
        static let getAuthorizationStatus = "getAuthorizationStatus"
        static let requestAuthorization = "requestAuthorization"
        static let openSystemSettings = "openSystemSettings"

        /// Part of the contract but not built yet: must answer E_NOT_IMPLEMENTED.
        static let planned: Set<String> = [
            "presentActivityPicker", "getSelectionSummary", "clearSelection", "saveRules",
            "startMonitoring", "stopMonitoring", "applyShield", "clearShield",
            "requestNotificationPermission", "readEvents", "getRoughUsage", "reconcile",
        ]
    }

    enum PuckMethod {
        static let getState = "getState"

        /// Part of the contract but not built yet: must answer E_NOT_IMPLEMENTED.
        static let planned: Set<String> = [
            "presentPairingPicker", "connect", "disconnect", "forget",
            "sendCommand", "startBreath", "setConfig",
        ]
    }

    enum EventType {
        static let bridgeReady = "bridge_ready"
    }
}