import Foundation

/// Names of the ManagedSettingsStore instances. Constants only for now: this file does not import
/// ManagedSettings. One store per reason; clearing a shield means clearing every store that covers the app.
enum NamedStores {
    static let limits = "limits"
    static let bedtime = "bedtime"
    static let focus = "focus"

    /// Every known store name, in a fixed order.
    static let all: [String] = [limits, bedtime, focus]

    static func isKnown(_ name: String) -> Bool {
        all.contains(name)
    }
}
