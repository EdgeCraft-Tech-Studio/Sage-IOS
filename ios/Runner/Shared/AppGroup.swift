import Foundation

// SHARED FILE: compiled into the app and, later, into every extension. Foundation only.
// It must never import UIKit, Flutter or SwiftUI, and never depend on Runner-only code.

/// Typed failures for everything that touches shared storage. No payloads, so nothing sensitive
/// can ever end up in a log or an error message.
enum SharedStorageError: Error, Equatable {
    case tooLarge
    case encodingFailed
    case invalidInput
    case counterExhausted
}

/// Typed failures while finding the App Group.
enum AppGroupError: Error, Equatable {
    /// Info.plist has no SageAppGroup key, or it is not a non-empty string.
    case missingIdentifier
    /// The xcconfig variable was not substituted at build time (the value still contains "$(").
    case unresolvedIdentifier
    /// The value is not a plausible App Group id.
    case invalidIdentifier
    /// The App Group container does not exist for this process (for example the entitlement is missing).
    case containerUnavailable
}

/// Finds the App Group id and opens its shared UserDefaults, but only after proving that the shared
/// container really exists for this process.
///
/// UserDefaults(suiteName:) alone proves nothing: it can return an object even when the process is not
/// a member of the group. Apple documents that on iOS FileManager.containerURL(forSecurityApplicationGroupIdentifier:)
/// returns nil when the group is invalid for the app, so that call is the check.
///
/// The id is NEVER hard-coded: it comes from the Info.plist key SageAppGroup, whose value is
/// $(SAGE_APP_GROUP_ID) from ios/Flutter/SageIdentity.xcconfig.
/// Each extension needs the same key in its own Info.plist.
enum AppGroup {
    static let infoPlistKey = "SageAppGroup"
    static let requiredPrefix = "group."
    static let maxIdentifierLength = 128

    /// Looks up the shared container folder of a group id. Replaceable in tests.
    typealias ContainerLookup = @Sendable (String) -> URL?

    /// The real lookup: FileManager.containerURL(forSecurityApplicationGroupIdentifier:).
    static let systemContainerLookup: ContainerLookup = { identifier in
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }

    /// Pure function, easy to test: validates the value found in an Info.plist dictionary.
    static func identifier(from info: [String: Any]?) throws -> String {
        guard let raw = info?[infoPlistKey] as? String else {
            throw AppGroupError.missingIdentifier
        }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { throw AppGroupError.missingIdentifier }
        guard !value.contains("$(") else { throw AppGroupError.unresolvedIdentifier }
        guard isValid(value) else { throw AppGroupError.invalidIdentifier }
        return value
    }

    /// The identifier of the process that is running (the app or an extension).
    static func identifier() throws -> String {
        try identifier(from: Bundle.main.infoDictionary)
    }

    /// The shared UserDefaults of the App Group. Throws containerUnavailable when the group's
    /// shared container is not available to this process, so no caller can report a successful save
    /// into storage that does not exist.
    ///
    /// A successful result is kept for the life of the process (an entitlement cannot appear or vanish
    /// while a process runs), so the container check costs nothing after the first call.
    /// A failure is never kept: the next call checks again.
    static func defaults() throws -> UserDefaults {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        if let cached = cachedDefaults { return cached }
        let suite = try defaults(identifier: try identifier(), containerLookup: systemContainerLookup)
        cachedDefaults = suite
        return suite
    }

    private static let cacheLock = NSLock()
    private nonisolated(unsafe) static var cachedDefaults: UserDefaults? // guarded by cacheLock

    static func defaults(identifier: String, containerLookup: ContainerLookup) throws -> UserDefaults {
        guard containerLookup(identifier) != nil else { throw AppGroupError.containerUnavailable }
        guard let suite = UserDefaults(suiteName: identifier) else { throw AppGroupError.containerUnavailable }
        return suite
    }

    /// "group." followed by letters, digits, dots and hyphens; no empty segment; at most 128 characters.
    static func isValid(_ value: String) -> Bool {
        let bytes = Array(value.utf8)
        let prefix = Array(requiredPrefix.utf8)
        guard bytes.count > prefix.count, bytes.count <= maxIdentifierLength else { return false }
        guard Array(bytes[0..<prefix.count]) == prefix else { return false }

        var previousWasDot = true // the prefix ends with a dot, so a second dot right after it is an empty segment
        for byte in bytes[prefix.count...] {
            let isLetter = (byte >= 65 && byte <= 90) || (byte >= 97 && byte <= 122)
            let isDigit = byte >= 48 && byte <= 57
            let isHyphen = byte == 45
            let isDot = byte == 46
            guard isLetter || isDigit || isHyphen || isDot else { return false }
            if isDot && previousWasDot { return false }
            previousWasDot = isDot
        }
        return !previousWasDot // must not end with a dot
    }
}
