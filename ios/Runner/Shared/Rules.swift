import Foundation

// SHARED FILE (Foundation only). Written by: Runner (through RulesStore).
// Read by: Runner, and later SageMonitor, SageShieldConfig, SageShieldAction.

/// Typed validation and decoding failures. No payloads.
enum RulesError: Error, Equatable {
    case unsupportedSchema
    case dailyLimitOutOfRange
    case warnPercentOutOfRange
    case tooManyGraceEntries
    case graceMinutesOutOfRange
    case invalidBedtimeTime
    case bedtimeTimesEqual
    case invalidTimeZone
    case malformed
    case tooLarge
}

/// The user's daily rules. Versioned (schema) and forward compatible: unknown JSON fields are ignored.
struct Rules: Codable, Equatable {
    static let currentSchema = 1
    static let dailyLimitRange = 15...720
    static let warnPercentRange = 50...95
    static let maxGraceEntries = 3
    static let graceMinutesRange = 1...30
    static let maxTimeZoneLength = 64
    /// Upper bound for the encoded size, so a corrupt or hostile value is never decoded.
    static let maxEncodedBytes = 4096

    struct Bedtime: Codable, Equatable {
        var enabled: Bool
        var start: String // "HH:mm", 24-hour
        var end: String // "HH:mm", 24-hour
    }

    var schema: Int
    var dailyLimitMinutes: Int
    var warnPercent: Int
    var bedtime: Bedtime
    var graceMinutes: [Int]
    var timeZone: String

    /// Checks every rule. The order is fixed, so the first problem is always reported the same way
    /// (the Dart side mirrors this order).
    func validate() throws {
        guard schema == Rules.currentSchema else { throw RulesError.unsupportedSchema }
        guard Rules.dailyLimitRange.contains(dailyLimitMinutes) else { throw RulesError.dailyLimitOutOfRange }
        guard Rules.warnPercentRange.contains(warnPercent) else { throw RulesError.warnPercentOutOfRange }
        guard graceMinutes.count <= Rules.maxGraceEntries else { throw RulesError.tooManyGraceEntries }
        for grace in graceMinutes {
            guard Rules.graceMinutesRange.contains(grace) else { throw RulesError.graceMinutesOutOfRange }
        }
        guard let start = Rules.minuteOfDay(bedtime.start), let end = Rules.minuteOfDay(bedtime.end) else {
            throw RulesError.invalidBedtimeTime
        }
        guard start != end else { throw RulesError.bedtimeTimesEqual }
        guard Rules.isKnownTimeZone(timeZone) else { throw RulesError.invalidTimeZone }
    }

    /// Strict "HH:mm" parser: exactly five characters, ASCII digits, hour 0...23, minute 0...59.
    /// Works on UTF-8 bytes (no formatter, no allocation beyond five bytes).
    static func minuteOfDay(_ text: String) -> Int? {
        let bytes = Array(text.utf8)
        guard bytes.count == 5, bytes[2] == 58 else { return nil } // 58 is ":"
        func digit(_ byte: UInt8) -> Int? {
            (byte >= 48 && byte <= 57) ? Int(byte) - 48 : nil
        }
        guard let h1 = digit(bytes[0]), let h2 = digit(bytes[1]),
              let m1 = digit(bytes[3]), let m2 = digit(bytes[4]) else { return nil }
        let hour = h1 * 10 + h2
        let minute = m1 * 10 + m2
        guard hour < 24, minute < 60 else { return nil }
        return hour * 60 + minute
    }

    static func isKnownTimeZone(_ identifier: String) -> Bool {
        guard !identifier.isEmpty, identifier.utf8.count <= maxTimeZoneLength else { return false }
        return TimeZone(identifier: identifier) != nil
    }

    /// Decodes and validates stored or received JSON. Never crashes.
    static func decodeValidated(from data: Data) throws -> Rules {
        guard data.count <= maxEncodedBytes else { throw RulesError.tooLarge }
        let rules: Rules
        do {
            rules = try JSONDecoder().decode(Rules.self, from: data)
        } catch {
            throw RulesError.malformed
        }
        try rules.validate()
        return rules
    }
}
