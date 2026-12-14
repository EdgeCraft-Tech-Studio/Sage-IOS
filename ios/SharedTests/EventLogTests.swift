import XCTest

final class EventLogTests: XCTestCase {
    private var suite = ""

    override func setUp() {
        super.setUp()
        suite = "sage.tests.\(UUID().uuidString)"
    }

    override func tearDown() {
        UserDefaults.standard.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func makeDefaults() throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    /// A log whose ids start at a known number (a valid stored log, as another process would write it).
    private func storeLog(_ d: UserDefaults, _ writer: EventWriter, ids: [UInt64], type: String = "limit_reached") {
        let entries = ids.map { #"{"id":\#($0),"ts":\#($0),"type":"\#(type)","data":{}}"# }.joined(separator: ",")
        let json = #"{"schema":1,"nextId":\#((ids.max() ?? 0) + 1),"entries":[\#(entries)]}"#
        d.set(Data(json.utf8), forKey: writer.storageKey)
    }

    func testEventTypeAllowListIsExactlyTheAgreedNine() {
        let expected: Set<String> = [
            "limit_warning", "limit_reached", "bedtime_started", "bedtime_ended", "grace_requested",
            "breath_requested", "shield_button", "authorization_changed", "monitoring_repaired",
        ]
        XCTAssertEqual(Set(EventType.allCases.map { $0.rawValue }), expected)
        XCTAssertNil(EventType(rawValue: "bridge_ready"))
    }

    func testEveryEventTypeHasASchema() {
        for type in EventType.allCases {
            _ = EventSchema.rules(for: type) // exhaustive switch: a new type without a schema does not compile
        }
    }

    // MARK: - Ids

    func testIdsGoUpByOnePerWriterAndWritersAreIndependent() throws {
        let d = try makeDefaults()
        let monitor = EventLogWriter(writer: .monitor, defaults: d)
        let shield = EventLogWriter(writer: .shield, defaults: d)
        let first = try monitor.append(.limitWarning, nowMs: 1000)
        XCTAssertEqual(first, 1000) // the first id of a new log is the time, never below a reader's cursor
        XCTAssertEqual(try monitor.append(.limitReached, nowMs: 1001), first + 1)
        XCTAssertEqual(try shield.append(.shieldButton, nowMs: 1002), 1002)
        XCTAssertEqual(try monitor.append(.bedtimeStarted, nowMs: 1003), first + 2)
    }

    func testRingBufferKeepsTheNewest200() throws {
        let d = try makeDefaults()
        let writer = EventLogWriter(writer: .app, defaults: d)
        for i in 1...250 {
            try writer.append(.authorizationChanged, nowMs: Int64(1000 + i))
        }
        let events = EventLogReader(defaults: d).readAll(limit: 600).events
        XCTAssertEqual(events.count, EventLimits.maxEntries)
        XCTAssertEqual(events.first?.id, 1051)
        XCTAssertEqual(events.last?.id, 1250)
    }

    func testMergeOrderIsTimestampThenWriterThenId() throws {
        let d = try makeDefaults()
        let monitor = EventLogWriter(writer: .monitor, defaults: d)
        let shield = EventLogWriter(writer: .shield, defaults: d)
        let app = EventLogWriter(writer: .app, defaults: d)
        try monitor.append(.limitWarning, nowMs: 100)
        try shield.append(.shieldButton, nowMs: 100)
        try app.append(.authorizationChanged, nowMs: 50)
        try monitor.append(.limitReached, nowMs: 200)

        let events = EventLogReader(defaults: d).readAll().events
        XCTAssertEqual(events.map { $0.writer }, [.app, .monitor, .shield, .monitor])
        XCTAssertEqual(events.map { $0.ts }, [50, 100, 100, 200])
    }

    func testWritersNeverTouchEachOthersKeysAndReaderNeverWrites() throws {
        let d = try makeDefaults()
        try EventLogWriter(writer: .monitor, defaults: d).append(.limitWarning, nowMs: 1)
        XCTAssertNil(d.object(forKey: "events.shield"))
        XCTAssertNil(d.object(forKey: "events.app"))
        let before = d.data(forKey: "events.monitor")
        try EventLogWriter(writer: .shield, defaults: d).append(.shieldButton, nowMs: 2)
        XCTAssertEqual(d.data(forKey: "events.monitor"), before)

        let keys = ["events.monitor", "events.shield", "events.app"]
        let snapshot = keys.map { d.data(forKey: $0) }
        _ = EventLogReader(defaults: d).readAll()
        _ = EventLogReader(defaults: d).readAll(afterCursor: EventCursor(monitor: 5, shield: 5, app: 5), limit: 5)
        XCTAssertEqual(keys.map { d.data(forKey: $0) }, snapshot)
    }

    // MARK: - Cursor and limits

    func testCursorReturnsOnlyNewEventsWithoutFalseAlarm() throws {
        let d = try makeDefaults()
        let monitor = EventLogWriter(writer: .monitor, defaults: d)
        try monitor.append(.limitWarning, data: ["percent": "80"], nowMs: 10)
        let reader = EventLogReader(defaults: d)

        let first = reader.readAll()
        XCTAssertEqual(first.events.count, 1)
        XCTAssertFalse(first.eventsMissed)

        let again = reader.readAll(afterCursor: first.cursor)
        XCTAssertTrue(again.events.isEmpty)
        XCTAssertFalse(again.eventsMissed)

        try monitor.append(.limitReached, nowMs: 30)
        let second = reader.readAll(afterCursor: first.cursor)
        XCTAssertEqual(second.events.map { $0.type }, [.limitReached])
        XCTAssertFalse(second.eventsMissed)
    }

    func testLimitReturnsAPrefixAndTheCursorNeverSkipsAnEvent() throws {
        let d = try makeDefaults()
        let monitor = EventLogWriter(writer: .monitor, defaults: d)
        for i in 1...5 { try monitor.append(.limitWarning, nowMs: Int64(i * 10)) }
        let reader = EventLogReader(defaults: d)
        let page1 = reader.readAll(limit: 3)
        XCTAssertEqual(page1.events.count, 3)
        let page2 = reader.readAll(afterCursor: page1.cursor, limit: 3)
        XCTAssertEqual(page2.events.count, 2)
        XCTAssertFalse(page2.eventsMissed)
        XCTAssertEqual(Set(page1.events.map { $0.id }).union(page2.events.map { $0.id }).count, 5)
    }

    func testLimitIsClamped() throws {
        let d = try makeDefaults()
        try EventLogWriter(writer: .app, defaults: d).append(.authorizationChanged, nowMs: 1)
        let reader = EventLogReader(defaults: d)
        XCTAssertEqual(reader.readAll(limit: 0).events.count, 1)
        XCTAssertEqual(reader.readAll(limit: -5).events.count, 1)
        XCTAssertEqual(reader.readAll(limit: 1_000_000).events.count, 1)
    }

    // MARK: - Privacy (regression: only the per-type schema may be stored or returned)

    func testSchemaKeepsOnlyAllowedKeysAndValues() throws {
        let d = try makeDefaults()
        let writer = EventLogWriter(writer: .monitor, defaults: d)
        let reader = EventLogReader(defaults: d)

        try writer.append(.limitWarning, data: ["percent": "80", "appName": "Instagram", "token": "AAEC", "note": "Sam"], nowMs: 1)
        XCTAssertEqual(reader.readAll().events[0].data, ["percent": "80"])
    }

    func testOutOfRangeAndMalformedValuesAreDropped() throws {
        let d = try makeDefaults()
        let writer = EventLogWriter(writer: .monitor, defaults: d)
        let reader = EventLogReader(defaults: d)
        try writer.append(.limitWarning, data: ["percent": "0"], nowMs: 1)
        try writer.append(.limitWarning, data: ["percent": "101"], nowMs: 2)
        try writer.append(.limitWarning, data: ["percent": "8 0"], nowMs: 3)
        try writer.append(.limitWarning, data: ["percent": "-5"], nowMs: 4)
        try writer.append(.limitWarning, data: ["percent": "99999"], nowMs: 5)
        try writer.append(.limitWarning, data: ["percent": ""], nowMs: 6)
        try writer.append(.limitWarning, data: ["percent": "٨٠"], nowMs: 7) // non-ASCII digits
        XCTAssertTrue(reader.readAll().events.allSatisfy { $0.data.isEmpty })
    }

    func testTypesWithoutDataNeverCarryData() throws {
        let d = try makeDefaults()
        try EventLogWriter(writer: .monitor, defaults: d).append(.limitReached, data: ["percent": "80", "x": "y"], nowMs: 1)
        XCTAssertTrue(EventLogReader(defaults: d).readAll().events[0].data.isEmpty)
    }

    func testWordListValuesAreChecked() throws {
        let d = try makeDefaults()
        let writer = EventLogWriter(writer: .shield, defaults: d)
        let reader = EventLogReader(defaults: d)
        try writer.append(.shieldButton, data: ["button": "primary", "reason": "limit"], nowMs: 1)
        try writer.append(.shieldButton, data: ["button": "https://evil.example", "reason": "limit"], nowMs: 2)
        let events = reader.readAll().events
        XCTAssertEqual(events[0].data, ["button": "primary", "reason": "limit"])
        XCTAssertEqual(events[1].data, ["reason": "limit"])
    }

    func testStoredEntriesAreSanitizedAgainOnRead() throws {
        let d = try makeDefaults()
        let json = #"{"schema":1,"nextId":2,"entries":[{"id":1,"ts":10,"type":"limit_reached","data":{"note":"hello world, my name is Sam"}},{"id":2,"ts":11,"type":"limit_warning","data":{"percent":"80","token":"AAECAw"}}]}"#
        d.set(Data(json.utf8), forKey: "events.app")
        let events = EventLogReader(defaults: d).readAll().events
        XCTAssertEqual(events.count, 2)
        XCTAssertTrue(events[0].data.isEmpty)
        XCTAssertEqual(events[1].data, ["percent": "80"])
    }

    // MARK: - Recovery (regression: unread events must never be skipped silently)

    func testMissingLogAfterTheReaderSawEventsIsReported() throws {
        let d = try makeDefaults()
        let reader = EventLogReader(defaults: d)
        let result = reader.readAll(afterCursor: EventCursor(monitor: 40, shield: 0, app: 0))
        XCTAssertTrue(result.eventsMissed)
        XCTAssertTrue(result.events.isEmpty)
        XCTAssertEqual(result.cursor.monitor, 40, "the cursor must not move backwards")
    }

    func testFreshReaderWithNoLogsIsNotAnAlarm() throws {
        let result = EventLogReader(defaults: try makeDefaults()).readAll()
        XCTAssertFalse(result.eventsMissed)
    }

    func testCorruptLogIsReportedAndThenRecoveredByTheWriter() throws {
        let d = try makeDefaults()
        d.set(Data([1, 2, 3]), forKey: "events.monitor")
        let reader = EventLogReader(defaults: d)
        XCTAssertTrue(reader.readAll(afterCursor: EventCursor(monitor: 7, shield: 0, app: 0)).eventsMissed)

        let id = try EventLogWriter(writer: .monitor, defaults: d).append(.limitWarning, nowMs: 1_700_000_000_000)
        XCTAssertEqual(id, 1_700_000_000_000)
        let after = reader.readAll(afterCursor: EventCursor(monitor: 7, shield: 0, app: 0))
        XCTAssertEqual(after.events.count, 1, "an event written after a reset must still be delivered")
        XCTAssertTrue(after.eventsMissed, "the jump in ids tells the reader that earlier events may be lost")
    }

    func testResetLogNeverHidesNewEventsBelowTheCursor() throws {
        let d = try makeDefaults()
        let writer = EventLogWriter(writer: .app, defaults: d)
        // the reader has seen events up to a time-based id; the log is then wiped and written again
        let seen = try writer.append(.authorizationChanged, nowMs: 5_000)
        d.removeObject(forKey: "events.app")
        let newId = try writer.append(.authorizationChanged, nowMs: 6_000)
        XCTAssertGreaterThan(newId, seen)
        let result = EventLogReader(defaults: d).readAll(afterCursor: EventCursor(monitor: 0, shield: 0, app: seen))
        XCTAssertEqual(result.events.count, 1)
        XCTAssertTrue(result.eventsMissed)
    }

    // Regression: a log restarted below the cursor (wiped + clock moved back) must be delivered, not hidden.
    func testLogRestartedBelowTheCursorIsRedeliveredAndReported() throws {
        let d = try makeDefaults()
        storeLog(d, .monitor, ids: [8, 9]) // the monitor log is healthy and fully read (cursor 9)
        storeLog(d, .shield, ids: [1, 2]) // the shield log restarted below the cursor (50)
        let reader = EventLogReader(defaults: d)
        let result = reader.readAll(afterCursor: EventCursor(monitor: 9, shield: 50, app: 0))
        XCTAssertTrue(result.eventsMissed)
        XCTAssertEqual(result.events.map { $0.id }, [1, 2])
        XCTAssertEqual(result.cursor, EventCursor(monitor: 9, shield: 2, app: 0))

        let next = reader.readAll(afterCursor: result.cursor)
        XCTAssertTrue(next.events.isEmpty)
        XCTAssertFalse(next.eventsMissed, "after the recovery the reader is back in step")
    }

    func testClockMovedBackAfterAWipeStillDeliversTheNewEvent() throws {
        let d = try makeDefaults()
        let writer = EventLogWriter(writer: .app, defaults: d)
        let seen = try writer.append(.authorizationChanged, nowMs: 1_800_000_000_000)
        d.removeObject(forKey: "events.app")
        let newId = try writer.append(.authorizationChanged, nowMs: 1_700_000_000_000) // clock one year back
        XCTAssertLessThan(newId, seen)
        let result = EventLogReader(defaults: d).readAll(afterCursor: EventCursor(monitor: 0, shield: 0, app: seen))
        XCTAssertEqual(result.events.map { $0.id }, [newId])
        XCTAssertTrue(result.eventsMissed)
        XCTAssertEqual(result.cursor.app, newId)
    }

    func testCapacityWrapWhileTheReaderWasAwayIsReported() throws {
        let d = try makeDefaults()
        let writer = EventLogWriter(writer: .monitor, defaults: d)
        var firstId: UInt64 = 0
        for i in 0..<300 {
            let id = try writer.append(.limitReached, nowMs: Int64(1000 + i))
            if i == 0 { firstId = id }
        }
        // the reader last saw the first event; 100 events have since been overwritten
        let result = EventLogReader(defaults: d).readAll(afterCursor: EventCursor(monitor: firstId, shield: 0, app: 0), limit: 600)
        XCTAssertEqual(result.events.count, 200)
        XCTAssertTrue(result.eventsMissed)
    }

    func testReaderThatKeepsUpAfterAWrapIsNotAlarmed() throws {
        let d = try makeDefaults()
        let writer = EventLogWriter(writer: .monitor, defaults: d)
        let reader = EventLogReader(defaults: d)
        var cursor = EventCursor.start
        for i in 0..<250 {
            try writer.append(.limitReached, nowMs: Int64(1000 + i))
            let result = reader.readAll(afterCursor: cursor)
            XCTAssertFalse(result.eventsMissed)
            cursor = result.cursor
        }
    }

    func testUnknownNewerEventTypeDoesNotCauseAFalseAlarm() throws {
        let d = try makeDefaults()
        let json = #"{"schema":1,"nextId":4,"entries":[{"id":1,"ts":10,"type":"limit_reached","data":{}},{"id":2,"ts":20,"type":"mystery_from_the_future","data":{}},{"id":3,"ts":30,"type":"limit_reached","data":{},"extraField":true}]}"#
        d.set(Data(json.utf8), forKey: "events.shield")
        let result = EventLogReader(defaults: d).readAll(afterCursor: EventCursor(monitor: 0, shield: 1, app: 0))
        XCTAssertEqual(result.events.map { $0.id }, [3])
        XCTAssertFalse(result.eventsMissed)
        XCTAssertEqual(result.cursor.shield, 3)
    }

    func testWrongTypeOrOversizedStoredLogIsIgnoredAndRecovered() throws {
        let d = try makeDefaults()
        let reader = EventLogReader(defaults: d)
        d.set("not data", forKey: "events.monitor")
        XCTAssertTrue(reader.readAll().events.isEmpty)
        d.set(Data(repeating: 0x20, count: EventLimits.maxStoredBytes + 1), forKey: "events.monitor")
        XCTAssertTrue(reader.readAll().events.isEmpty)
        XCTAssertNoThrow(try EventLogWriter(writer: .monitor, defaults: d).append(.limitWarning, nowMs: 5))
        XCTAssertEqual(reader.readAll().events.count, 1)
    }

    func testTooManyStoredEntriesIsCorrupt() throws {
        let d = try makeDefaults()
        storeLog(d, .app, ids: Array(1...201))
        let result = EventLogReader(defaults: d).readAll(afterCursor: EventCursor(monitor: 0, shield: 0, app: 3))
        XCTAssertTrue(result.events.isEmpty)
        XCTAssertTrue(result.eventsMissed)
    }

    // MARK: - Concurrency (regression: overlapping appends must not lose or duplicate ids)

    func testConcurrentAppendsGetUniqueContiguousIds() throws {
        let d = try makeDefaults()
        let writer = EventLogWriter(writer: .app, defaults: d)
        let lock = NSLock()
        var ids: [UInt64] = []
        let group = DispatchGroup()
        for i in 0..<50 {
            group.enter()
            DispatchQueue.global().async {
                if let id = try? writer.append(.authorizationChanged, nowMs: Int64(1000 + i)) {
                    lock.lock(); ids.append(id); lock.unlock()
                }
                group.leave()
            }
        }
        XCTAssertEqual(group.wait(timeout: .now() + 10), .success)
        XCTAssertEqual(ids.count, 50)
        XCTAssertEqual(Set(ids).count, 50)
        let sorted = ids.sorted()
        XCTAssertEqual(sorted.last! - sorted.first!, 49)
        XCTAssertEqual(EventLogReader(defaults: d).readAll(limit: 600).events.count, 50)
    }

    func testNegativeTimestampIsRejected() throws {
        let d = try makeDefaults()
        XCTAssertThrowsError(try EventLogWriter(writer: .app, defaults: d).append(.authorizationChanged, nowMs: -1)) {
            XCTAssertEqual($0 as? SharedStorageError, .invalidInput)
        }
        XCTAssertNil(d.object(forKey: "events.app"))
    }
}
