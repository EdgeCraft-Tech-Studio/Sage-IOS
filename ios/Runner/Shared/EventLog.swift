import Foundation

// SHARED FILE (Foundation only).
//
// KEY OWNERSHIP (one writer per key; a reader never writes):
//   events.monitor: written by SageMonitor ONLY (Task 4)
//   events.shield:  written by SageShieldAction ONLY (Task 4)
//   events.app:     written by Runner ONLY
//   All three are read by Runner. The type system enforces this: EventLogWriter can only touch its own
//   key, and EventLogReader has no write methods at all.
//
// PRIVACY: an event is a type from a closed list plus data that must match that type's own schema
// (EventSchema below). Free text, names, app names, Apple tokens and identifiers cannot be stored,
// because only the listed keys with the listed value shapes are kept. Everything read back is
// checked against the same schema, so nothing outside it can reach Flutter.

enum EventWriter: String, CaseIterable, Equatable {
    case monitor
    case shield
    case app

    /// Fixed order used when two events share the same timestamp.
    var order: Int {
        switch self {
        case .monitor: return 0
        case .shield: return 1
        case .app: return 2
        }
    }

    var storageKey: String { "events.\(rawValue)" }
}

/// The closed allow-list of event types.
enum EventType: String, CaseIterable, Equatable {
    case limitWarning = "limit_warning"
    case limitReached = "limit_reached"
    case bedtimeStarted = "bedtime_started"
    case bedtimeEnded = "bedtime_ended"
    case graceRequested = "grace_requested"
    case breathRequested = "breath_requested"
    case shieldButton = "shield_button"
    case authorizationChanged = "authorization_changed"
    case monitoringRepaired = "monitoring_repaired"
}

enum EventLimits {
    static let schema = 1
    static let maxEntries = 200
    /// With the schemas below an entry is about 150 bytes, so a full log is about 30 KB.
    /// Anything above this size is treated as corrupt.
    static let maxStoredBytes = 128 * 1024
    static let maxReadLimit = 600
}

/// What each event type may carry. Anything else is dropped, never stored and never returned.
/// The numeric ranges are deliberately wide: the real values (warning percent, breath length, grace
/// slots) are configurable and still pending client decisions, so they are not fixed here.
/// When the writers are built (Task 4), extend a type's schema here, in one place.
enum EventSchema {
    enum Rule {
        /// Digits only, for example "80".
        case intRange(ClosedRange<Int>)
        /// One of a fixed list of words.
        case oneOf([String])
    }

    static func rules(for type: EventType) -> [String: Rule] {
        switch type {
        case .limitWarning:
            return ["percent": .intRange(1...100)]
        case .limitReached, .bedtimeStarted, .bedtimeEnded:
            return [:]
        case .graceRequested:
            return ["slot": .intRange(1...3)]
        case .breathRequested:
            return ["seconds": .intRange(5...120)]
        case .shieldButton:
            return [
                "button": .oneOf(["primary", "secondary"]),
                "reason": .oneOf(ShieldReason.allCases.map { $0.rawValue }),
            ]
        case .authorizationChanged:
            return ["status": .oneOf(["notDetermined", "denied", "approved", "unsupported"])]
        case .monitoringRepaired:
            return ["count": .intRange(0...20)]
        }
    }

    /// Keeps only the pairs that the type's schema allows.
    static func sanitize(_ data: [String: String], for type: EventType) -> [String: String] {
        let allowed = rules(for: type)
        var result: [String: String] = [:]
        for (key, value) in data {
            if let rule = allowed[key], isValid(value, rule: rule) {
                result[key] = value
            }
        }
        return result
    }

    static func isValid(_ value: String, rule: Rule) -> Bool {
        switch rule {
        case .intRange(let range):
            guard let number = smallInt(value) else { return false }
            return range.contains(number)
        case .oneOf(let words):
            return words.contains(value)
        }
    }

    /// ASCII digits only, one to four of them.
    private static func smallInt(_ text: String) -> Int? {
        let bytes = Array(text.utf8)
        guard !bytes.isEmpty, bytes.count <= 4 else { return nil }
        var result = 0
        for byte in bytes {
            guard byte >= 48 && byte <= 57 else { return nil }
            result = result * 10 + Int(byte) - 48
        }
        return result
    }
}

/// One event as returned to a reader.
struct LoggedEvent: Equatable {
    let writer: EventWriter
    let id: UInt64
    let ts: Int64 // milliseconds since 1970
    let type: EventType
    let data: [String: String]
}

/// "Last id I have seen" for each writer. Ids are only comparable within one writer.
struct EventCursor: Equatable {
    var monitor: UInt64
    var shield: UInt64
    var app: UInt64

    static let start = EventCursor(monitor: 0, shield: 0, app: 0)

    func lastId(for writer: EventWriter) -> UInt64 {
        switch writer {
        case .monitor: return monitor
        case .shield: return shield
        case .app: return app
        }
    }

    /// Used only when a writer's log restarted below this cursor (log wiped and the clock moved back):
    /// the reader starts that writer again from the beginning instead of skipping its events.
    mutating func reset(_ writer: EventWriter) {
        switch writer {
        case .monitor: monitor = 0
        case .shield: shield = 0
        case .app: app = 0
        }
    }

    mutating func advance(_ writer: EventWriter, to id: UInt64) {
        guard id > lastId(for: writer) else { return }
        switch writer {
        case .monitor: monitor = id
        case .shield: shield = id
        case .app: app = id
        }
    }
}

/// The answer to a read.
struct EventReadResult: Equatable {
    let events: [LoggedEvent]
    let cursor: EventCursor
    /// True when events may have been lost before this read: the log was reset, wiped, corrupt, or it
    /// wrapped around (200 entries) while the reader was away. The events returned are still correct;
    /// the caller should treat anything it derived from earlier events as possibly incomplete.
    /// When it is true, some events may also be delivered a second time, so handle events idempotently
    /// (by writer + id). Delivering twice is preferred to skipping.
    let eventsMissed: Bool
}

// MARK: - Storage format (private to this file)

fileprivate struct EventEntry: Codable {
    var id: UInt64
    var ts: Int64
    var type: String // stored as text so an unknown type from a newer version cannot break decoding
    var data: [String: String]
}

fileprivate struct EventEnvelope: Codable {
    var schema: Int
    var nextId: UInt64
    var entries: [EventEntry]
}

fileprivate enum LoadedLog {
    case missing
    case corrupt
    case ok(EventEnvelope)
}

fileprivate func loadLog(_ defaults: UserDefaults, _ writer: EventWriter) -> LoadedLog {
    guard let object = defaults.object(forKey: writer.storageKey) else { return .missing }
    guard let data = object as? Data, data.count <= EventLimits.maxStoredBytes else { return .corrupt }
    guard let envelope = try? JSONDecoder().decode(EventEnvelope.self, from: data),
          envelope.schema == EventLimits.schema,
          envelope.entries.count <= EventLimits.maxEntries else { return .corrupt }
    return .ok(envelope)
}

// MARK: - Writer

/// Appends to ONE writer's ring buffer (200 entries). It can only ever touch its own key.
struct EventLogWriter {
    let writer: EventWriter
    private let defaults: UserDefaults

    /// One lock for the whole process: an extension may receive overlapping callbacks, and an append
    /// reads, changes and writes the whole log.
    private static let lock = NSLock()

    init(writer: EventWriter, defaults: UserDefaults) {
        self.writer = writer
        self.defaults = defaults
    }

    static func appGroup(writer: EventWriter) throws -> EventLogWriter {
        EventLogWriter(writer: writer, defaults: try AppGroup.defaults())
    }

    static func currentMs() -> Int64 {
        Int64(Date().timeIntervalSince1970 * 1000)
    }

    /// Returns the id of the new entry. Ids go up by one for every entry of a writer.
    /// When there is no usable log (first event ever, or the log was wiped or corrupt), the id restarts
    /// from the current time in milliseconds, which is larger than any id a counter could have reached.
    /// So a reader's cursor never sits above new ids, and the jump itself is how a reader notices a reset.
    @discardableResult
    func append(_ type: EventType, data: [String: String] = [:], nowMs: Int64? = nil) throws -> UInt64 {
        EventLogWriter.lock.lock()
        defer { EventLogWriter.lock.unlock() }

        let ts = nowMs ?? EventLogWriter.currentMs()
        guard ts >= 0 else { throw SharedStorageError.invalidInput }

        var entries: [EventEntry] = []
        var nextId: UInt64
        switch loadLog(defaults, writer) {
        case .missing, .corrupt:
            nextId = UInt64(max(ts, 1))
        case .ok(let envelope):
            entries = envelope.entries
            let lastId = entries.map { $0.id }.max() ?? 0
            let (afterLast, overflow) = lastId.addingReportingOverflow(1)
            guard !overflow else { throw SharedStorageError.counterExhausted }
            nextId = max(envelope.nextId, afterLast)
        }
        // Keep ids inside the range every reader (including Dart) can represent.
        guard nextId < UInt64(Int64.max) else { throw SharedStorageError.counterExhausted }

        entries.append(EventEntry(id: nextId, ts: ts, type: type.rawValue, data: EventSchema.sanitize(data, for: type)))
        if entries.count > EventLimits.maxEntries {
            entries.removeFirst(entries.count - EventLimits.maxEntries)
        }

        let envelope = EventEnvelope(schema: EventLimits.schema, nextId: nextId + 1, entries: entries)
        let encoded: Data
        do {
            encoded = try JSONEncoder().encode(envelope)
        } catch {
            throw SharedStorageError.encodingFailed
        }
        guard encoded.count <= EventLimits.maxStoredBytes else { throw SharedStorageError.tooLarge }
        defaults.set(encoded, forKey: writer.storageKey)
        return nextId
    }
}

// MARK: - Reader

/// Reads all three logs. It has NO write methods, so a reader can never change another writer's key.
struct EventLogReader {
    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    static func appGroup() throws -> EventLogReader {
        EventLogReader(defaults: try AppGroup.defaults())
    }

    /// Merges the three logs by (timestamp, writer, id) and returns at most `limit` events newer than the cursor.
    /// Each writer's events are returned in id order, so the returned cursor can never skip an event
    /// (even if a clock was changed and timestamps are not monotonic).
    /// A gap in the ids, or a missing, corrupt or restarted log, sets eventsMissed instead of passing silently.
    func readAll(afterCursor cursor: EventCursor = .start, limit: Int = 100) -> EventReadResult {
        let cap = min(max(limit, 1), EventLimits.maxReadLimit)

        var queues: [[LoggedEvent]] = []
        var missed = false
        var newCursor = cursor
        for writer in EventWriter.allCases {
            let lastSeen = cursor.lastId(for: writer)
            let collected = collect(writer, after: lastSeen)
            queues.append(collected.events)
            // A reader that has seen nothing yet (lastSeen == 0) has nothing it could have missed.
            if lastSeen > 0 && collected.gapSuspected { missed = true }
            if collected.restartedBelowCursor { newCursor.reset(writer) }
        }

        var heads = [Int](repeating: 0, count: queues.count)
        var result: [LoggedEvent] = []

        while result.count < cap {
            var best: Int?
            for index in queues.indices where heads[index] < queues[index].count {
                if let current = best {
                    if EventLogReader.isBefore(queues[index][heads[index]], queues[current][heads[current]]) {
                        best = index
                    }
                } else {
                    best = index
                }
            }
            guard let pick = best else { break }
            let event = queues[pick][heads[pick]]
            heads[pick] += 1
            result.append(event)
            newCursor.advance(event.writer, to: event.id)
        }
        return EventReadResult(events: result, cursor: newCursor, eventsMissed: missed)
    }

    private static func isBefore(_ a: LoggedEvent, _ b: LoggedEvent) -> Bool {
        if a.ts != b.ts { return a.ts < b.ts }
        if a.writer.order != b.writer.order { return a.writer.order < b.writer.order }
        return a.id < b.id
    }

    /// Everything read from storage is re-checked: unknown types, bad timestamps and data outside the
    /// type's schema are dropped. The gap check uses the raw ids, so an entry of an unknown (newer) type
    /// does not look like a loss.
    ///
    /// If every stored id is below the reader's position, the log was restarted underneath it (wiped while
    /// the device clock had been moved back). Then the whole log is returned and that writer's cursor is
    /// reset, so those events are delivered instead of being hidden until the ids catch up.
    private func collect(
        _ writer: EventWriter,
        after lastId: UInt64
    ) -> (events: [LoggedEvent], gapSuspected: Bool, restartedBelowCursor: Bool) {
        switch loadLog(defaults, writer) {
        case .missing, .corrupt:
            return ([], true, false)
        case .ok(let envelope):
            let sorted = envelope.entries.sorted { $0.id < $1.id }
            var newer = sorted.filter { $0.id > lastId }

            var gap = false
            var restarted = false
            if let first = newer.first {
                gap = first.id != lastId &+ 1
            } else if let last = sorted.last, last.id < lastId {
                gap = true
                restarted = true
                newer = sorted
            }

            var events: [LoggedEvent] = []
            for entry in newer {
                guard entry.ts >= 0, let type = EventType(rawValue: entry.type) else { continue }
                events.append(LoggedEvent(
                    writer: writer,
                    id: entry.id,
                    ts: entry.ts,
                    type: type,
                    data: EventSchema.sanitize(entry.data, for: type)
                ))
            }
            return (events, gap, restarted)
        }
    }
}
