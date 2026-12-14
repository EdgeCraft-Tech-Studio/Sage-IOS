import Foundation

/// Why a shield is showing. SageMonitor will write the raw value to the shared storage and
/// SageShieldConfig will read it to choose the text.
enum ShieldReason: String, CaseIterable, Equatable {
    case limit
    case bedtime
    case focus

    /// Safe parser for a value read from shared storage. Anything unknown becomes nil.
    init?(storedValue: String?) {
        guard let storedValue = storedValue, let reason = ShieldReason(rawValue: storedValue) else {
            return nil
        }
        self = reason
    }

    /// The matching ManagedSettingsStore name.
    var storeName: String {
        switch self {
        case .limit: return NamedStores.limits
        case .bedtime: return NamedStores.bedtime
        case .focus: return NamedStores.focus
        }
    }
}
