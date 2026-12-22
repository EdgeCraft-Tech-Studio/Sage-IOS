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
    /// The picked apps with Apple's real icons (display only). See PickedAppsViewFactory.
    static let pickedAppsViewType = "sage/pickedApps"

    /// Allowed range for timestamps: 2000-01-01 to 2100-01-01 (UTC), in milliseconds.
    static let minTimestampMs: Int64 = 946_684_800_000
    static let maxTimestampMs: Int64 = 4_102_444_800_000

    enum ScreenTimeMethod {
        static let ping = "ping"
        static let getBridgeInfo = "getBridgeInfo"
        static let getAuthorizationStatus = "getAuthorizationStatus"
        static let requestAuthorization = "requestAuthorization"
        static let openSystemSettings = "openSystemSettings"
        static let saveRules = "saveRules"
        static let getRules = "getRules"
        static let readEvents = "readEvents"
        static let getRoughUsage = "getRoughUsage"
        // Step 3: app selection (SelectionBridge). Dart receives labels and counts, never tokens.
        static let presentActivityPicker = "presentActivityPicker"
        static let getSelectionSummary = "getSelectionSummary"
        static let clearSelection = "clearSelection"

        /// Part of the contract but not built yet: must answer E_NOT_IMPLEMENTED.
        static let planned: Set<String> = [
            "startMonitoring", "stopMonitoring", "applyShield", "clearShield",
            "requestNotificationPermission", "reconcile",
        ]
    }

    enum ReadEvents {
        static let defaultLimit = 100
        static let maxLimit = 200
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
