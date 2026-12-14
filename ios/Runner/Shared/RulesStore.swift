import Foundation

/// Saves and loads the rules in the App Group.
///
/// KEY OWNERSHIP (one writer per key):
///   rules.v1: written by Runner ONLY. Read by Runner, SageMonitor, SageShieldConfig, SageShieldAction.
///
/// Stored data is treated as untrusted: another process, or an older app version, may have written it.
/// It is re-validated on every read.
struct RulesStore {
    static let key = "rules.v1"

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// The store backed by the real App Group.
    static func appGroup() throws -> RulesStore {
        RulesStore(defaults: try AppGroup.defaults())
    }

    /// Saves only valid rules. Invalid rules throw and change nothing.
    func save(_ rules: Rules) throws {
        try rules.validate()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data: Data
        do {
            data = try encoder.encode(rules)
        } catch {
            throw SharedStorageError.encodingFailed
        }
        guard data.count <= Rules.maxEncodedBytes else { throw RulesError.tooLarge }
        defaults.set(data, forKey: RulesStore.key)
    }

    /// Returns nil when nothing is stored, or when the stored value is corrupt, oversized,
    /// of the wrong type, or no longer valid.
    func load() -> Rules? {
        guard let data = defaults.data(forKey: RulesStore.key) else { return nil }
        return try? Rules.decodeValidated(from: data)
    }

    /// Removes the stored rules. Runner only.
    func clear() {
        defaults.removeObject(forKey: RulesStore.key)
    }
}
