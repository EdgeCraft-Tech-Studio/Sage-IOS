import Foundation

/// A store for ONE opaque blob. In Task 3 the blob will be the encoded app selection.
/// This file does not know what is inside it and must never import FamilyControls.
///
/// KEY OWNERSHIP (one writer per key):
///   selection.v1: written by Runner ONLY. Read by Runner, SageMonitor, SageShieldAction.
///
/// The blob is never uploaded, logged or sent to Dart.
struct SelectionStore {
    static let key = "selection.v1"
    /// 512 KB. Bigger values are refused on write and ignored on read.
    static let maxBytes = 512 * 1024

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    static func appGroup() throws -> SelectionStore {
        SelectionStore(defaults: try AppGroup.defaults())
    }

    func saveBlob(_ data: Data) throws {
        guard !data.isEmpty else { throw SharedStorageError.invalidInput }
        guard data.count <= SelectionStore.maxBytes else { throw SharedStorageError.tooLarge }
        defaults.set(data, forKey: SelectionStore.key)
    }

    /// Returns nil when nothing is stored, or when the stored value is empty, oversized or not Data.
    func loadBlob() -> Data? {
        guard let data = defaults.data(forKey: SelectionStore.key),
              !data.isEmpty,
              data.count <= SelectionStore.maxBytes else { return nil }
        return data
    }

    func clear() {
        defaults.removeObject(forKey: SelectionStore.key)
    }
}
