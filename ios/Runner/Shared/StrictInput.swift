import Foundation

/// A validated request for readEvents.
struct ReadEventsRequest: Equatable {
    let cursor: EventCursor
    let limit: Int
}

/// Strict parsing of the values that arrive from Flutter (untrusted: Dart may be bypassed or buggy).
/// Foundation only, so it can be unit-tested without the app. It checks TYPES and SIZES only; the
/// values themselves are checked by Rules.validate() (inside RulesStore.save) and by the ranges below.
enum StrictInput {
    static let maxEntries = 16
    static let maxTextLength = 64
    static let maxGraceItems = 8

    /// An integer, or nil. Booleans, floating-point numbers and unsigned values above Int64.max are rejected.
    static func int64(_ value: Any?) -> Int64? {
        guard let number = value as? NSNumber else { return nil }
        switch String(cString: number.objCType) {
        case "c", "B", "d", "f":
            return nil // boolean or floating point
        case "Q", "L":
            return number.uint64Value <= UInt64(Int64.max) ? Int64(number.uint64Value) : nil
        default:
            return number.int64Value
        }
    }

    static func int(_ value: Any?) -> Int? {
        guard let wide = int64(value) else { return nil }
        return Int(exactly: wide)
    }

    /// Only a real boolean: not 0, not 1, not a string.
    static func bool(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber else { return nil }
        let type = String(cString: number.objCType)
        guard type == "c" || type == "B" else { return nil }
        return number.boolValue
    }

    static func text(_ value: Any?, maxLength: Int = maxTextLength) -> String? {
        guard let string = value as? String, string.utf8.count <= maxLength else { return nil }
        return string
    }

    /// Builds Rules from the map Dart sends. Shape only: an unsupported schema or an out-of-range value
    /// still produces a Rules value here, and is then refused by Rules.validate().
    static func rules(from arguments: Any?) -> Rules? {
        guard let map = arguments as? [String: Any], map.count <= maxEntries else { return nil }
        guard let schema = int(map["schema"]),
              let limit = int(map["dailyLimitMinutes"]),
              let warn = int(map["warnPercent"]),
              let bedtimeMap = map["bedtime"] as? [String: Any], bedtimeMap.count <= maxEntries,
              let enabled = bool(bedtimeMap["enabled"]),
              let start = text(bedtimeMap["start"]),
              let end = text(bedtimeMap["end"]),
              let graceRaw = map["graceMinutes"] as? [Any], graceRaw.count <= maxGraceItems,
              let zone = text(map["timeZone"]) else { return nil }

        var grace: [Int] = []
        for item in graceRaw {
            guard let value = int(item) else { return nil }
            grace.append(value)
        }
        return Rules(
            schema: schema,
            dailyLimitMinutes: limit,
            warnPercent: warn,
            bedtime: Rules.Bedtime(enabled: enabled, start: start, end: end),
            graceMinutes: grace,
            timeZone: zone
        )
    }

    /// {afterCursor: {monitor, shield, app} or null, limit: 1...maxLimit or null}. No arguments at all
    /// means "from the start, default limit".
    static func readEventsRequest(from arguments: Any?, defaultLimit: Int, maxLimit: Int) -> ReadEventsRequest? {
        var cursor = EventCursor.start
        var limit = defaultLimit

        if let arguments = arguments, !(arguments is NSNull) {
            guard let map = arguments as? [String: Any], map.count <= maxEntries else { return nil }

            if let rawCursor = map["afterCursor"], !(rawCursor is NSNull) {
                guard let cursorMap = rawCursor as? [String: Any], cursorMap.count == 3,
                      let monitor = eventId(cursorMap["monitor"]),
                      let shield = eventId(cursorMap["shield"]),
                      let app = eventId(cursorMap["app"]) else { return nil }
                cursor = EventCursor(monitor: monitor, shield: shield, app: app)
            }
            if let rawLimit = map["limit"], !(rawLimit is NSNull) {
                guard let value = int(rawLimit), value >= 1, value <= maxLimit else { return nil }
                limit = value
            }
        }
        return ReadEventsRequest(cursor: cursor, limit: limit)
    }

    /// {dayMs: integer within [min, max]}
    static func dayMs(from arguments: Any?, min: Int64, max: Int64) -> Int64? {
        guard let map = arguments as? [String: Any], map.count <= maxEntries,
              let value = int64(map["dayMs"]), value >= min, value <= max else { return nil }
        return value
    }

    private static func eventId(_ value: Any?) -> UInt64? {
        guard let wide = int64(value), wide >= 0 else { return nil }
        return UInt64(wide)
    }
}
