import XCTest

/// These tests call the Swift parser directly, with the kinds of values a buggy or hostile Dart side
/// could send. They never go through Dart validation.
final class StrictInputTests: XCTestCase {
    private func goodRules() -> [String: Any] {
        [
            "schema": 1,
            "dailyLimitMinutes": 120,
            "warnPercent": 80,
            "bedtime": ["enabled": true, "start": "22:00", "end": "06:30"] as [String: Any],
            "graceMinutes": [5, 2],
            "timeZone": "Africa/Addis_Ababa",
        ]
    }

    // MARK: - Numbers and booleans

    func testIntegersAreAcceptedAndOthersRejected() {
        XCTAssertEqual(StrictInput.int(NSNumber(value: 42)), 42)
        XCTAssertEqual(StrictInput.int64(NSNumber(value: Int64.max)), Int64.max)
        XCTAssertNil(StrictInput.int(NSNumber(value: true)), "a boolean is not a number")
        XCTAssertNil(StrictInput.int(NSNumber(value: 1.5)))
        XCTAssertNil(StrictInput.int(NSNumber(value: Float(2))))
        XCTAssertNil(StrictInput.int("12"))
        XCTAssertNil(StrictInput.int(nil))
        XCTAssertNil(StrictInput.int(NSNull()))
    }

    func testUnsignedAboveInt64MaxIsRejected() {
        XCTAssertNil(StrictInput.int64(NSNumber(value: UInt64.max)))
        XCTAssertNil(StrictInput.int64(NSNumber(value: UInt64(Int64.max) + 1)))
        XCTAssertEqual(StrictInput.int64(NSNumber(value: UInt64(5))), 5)
    }

    func testBooleansMustBeRealBooleans() {
        XCTAssertEqual(StrictInput.bool(NSNumber(value: true)), true)
        XCTAssertEqual(StrictInput.bool(NSNumber(value: false)), false)
        XCTAssertNil(StrictInput.bool(NSNumber(value: 1)))
        XCTAssertNil(StrictInput.bool(NSNumber(value: 0)))
        XCTAssertNil(StrictInput.bool("true"))
        XCTAssertNil(StrictInput.bool(nil))
    }

    func testTextLengthIsBounded() {
        XCTAssertEqual(StrictInput.text("abc"), "abc")
        XCTAssertNil(StrictInput.text(String(repeating: "a", count: 65)))
        XCTAssertNil(StrictInput.text(5))
    }

    // MARK: - Rules

    func testValidRulesParse() throws {
        let rules = try XCTUnwrap(StrictInput.rules(from: goodRules()))
        XCTAssertEqual(rules.dailyLimitMinutes, 120)
        XCTAssertEqual(rules.graceMinutes, [5, 2])
        XCTAssertNoThrow(try rules.validate())
    }

    func testMalformedRulesPayloadsAreRejected() {
        XCTAssertNil(StrictInput.rules(from: nil))
        XCTAssertNil(StrictInput.rules(from: NSNull()))
        XCTAssertNil(StrictInput.rules(from: "rules"))
        XCTAssertNil(StrictInput.rules(from: [1, 2, 3]))
        XCTAssertNil(StrictInput.rules(from: [String: Any]()))

        func broken(_ change: (inout [String: Any]) -> Void) -> Any {
            var map = goodRules()
            change(&map)
            return map
        }
        XCTAssertNil(StrictInput.rules(from: broken { $0["dailyLimitMinutes"] = "120" }))
        XCTAssertNil(StrictInput.rules(from: broken { $0["dailyLimitMinutes"] = 120.5 }))
        XCTAssertNil(StrictInput.rules(from: broken { $0["warnPercent"] = NSNull() }))
        XCTAssertNil(StrictInput.rules(from: broken { $0.removeValue(forKey: "timeZone") }))
        XCTAssertNil(StrictInput.rules(from: broken { $0["bedtime"] = "22:00" }))
        XCTAssertNil(StrictInput.rules(from: broken { $0["bedtime"] = ["enabled": 1, "start": "22:00", "end": "06:00"] as [String: Any] }))
        XCTAssertNil(StrictInput.rules(from: broken { $0["bedtime"] = ["enabled": true, "start": 2200, "end": "06:00"] as [String: Any] }))
        XCTAssertNil(StrictInput.rules(from: broken { $0["graceMinutes"] = [5, "2"] }))
        XCTAssertNil(StrictInput.rules(from: broken { $0["graceMinutes"] = "5" }))
        XCTAssertNil(StrictInput.rules(from: broken { $0["graceMinutes"] = Array(repeating: 5, count: 100) }))
        XCTAssertNil(StrictInput.rules(from: broken { $0["timeZone"] = String(repeating: "Z", count: 200) }))
        XCTAssertNil(StrictInput.rules(from: broken { map in
            for index in 0..<30 { map["extra\(index)"] = index }
        }), "too many entries")
    }

    // Parsing passes these on purpose: the values are refused by Rules.validate() inside RulesStore.save().
    func testOutOfRangeValuesParseButAreRefusedByValidation() throws {
        var map = goodRules()
        map["schema"] = 2
        XCTAssertThrowsError(try XCTUnwrap(StrictInput.rules(from: map)).validate()) {
            XCTAssertEqual($0 as? RulesError, .unsupportedSchema)
        }
        map = goodRules(); map["dailyLimitMinutes"] = 5
        XCTAssertThrowsError(try XCTUnwrap(StrictInput.rules(from: map)).validate()) {
            XCTAssertEqual($0 as? RulesError, .dailyLimitOutOfRange)
        }
        map = goodRules(); map["warnPercent"] = 100
        XCTAssertThrowsError(try XCTUnwrap(StrictInput.rules(from: map)).validate())
        map = goodRules(); map["graceMinutes"] = [1, 2, 3, 4]
        XCTAssertThrowsError(try XCTUnwrap(StrictInput.rules(from: map)).validate()) {
            XCTAssertEqual($0 as? RulesError, .tooManyGraceEntries)
        }
        map = goodRules(); map["timeZone"] = "Mars/Olympus"
        XCTAssertThrowsError(try XCTUnwrap(StrictInput.rules(from: map)).validate()) {
            XCTAssertEqual($0 as? RulesError, .invalidTimeZone)
        }
    }

    func testInvalidRulesNeverReachStorage() throws {
        let suite = "sage.tests.\(UUID().uuidString)"
        defer { UserDefaults.standard.removePersistentDomain(forName: suite) }
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let store = RulesStore(defaults: defaults)

        var map = goodRules()
        map["dailyLimitMinutes"] = 100_000
        let rules = try XCTUnwrap(StrictInput.rules(from: map))
        XCTAssertThrowsError(try store.save(rules))
        XCTAssertNil(defaults.object(forKey: RulesStore.key))
        XCTAssertNil(store.load())
    }

    // MARK: - readEvents

    func testReadEventsDefaultsAndValidShapes() throws {
        let none = try XCTUnwrap(StrictInput.readEventsRequest(from: nil, defaultLimit: 100, maxLimit: 200))
        XCTAssertEqual(none.cursor, .start)
        XCTAssertEqual(none.limit, 100)
        XCTAssertNotNil(StrictInput.readEventsRequest(from: NSNull(), defaultLimit: 100, maxLimit: 200))

        let full: [String: Any] = ["afterCursor": ["monitor": 5, "shield": 0, "app": 9] as [String: Any], "limit": 50]
        let request = try XCTUnwrap(StrictInput.readEventsRequest(from: full, defaultLimit: 100, maxLimit: 200))
        XCTAssertEqual(request.cursor, EventCursor(monitor: 5, shield: 0, app: 9))
        XCTAssertEqual(request.limit, 50)
    }

    func testReadEventsRejectsMalformedRequests() {
        func rejected(_ arguments: Any?, line: UInt = #line) {
            XCTAssertNil(StrictInput.readEventsRequest(from: arguments, defaultLimit: 100, maxLimit: 200), line: line)
        }
        rejected("text")
        rejected([1, 2])
        rejected(["limit": 0])
        rejected(["limit": -1])
        rejected(["limit": 201])
        rejected(["limit": "50"])
        rejected(["limit": 1.5])
        rejected(["limit": true])
        rejected(["afterCursor": "5"])
        rejected(["afterCursor": ["monitor": 1, "shield": 2] as [String: Any]]) // missing key
        rejected(["afterCursor": ["monitor": 1, "shield": 2, "app": 3, "extra": 4] as [String: Any]])
        rejected(["afterCursor": ["monitor": -1, "shield": 0, "app": 0] as [String: Any]])
        rejected(["afterCursor": ["monitor": "1", "shield": 0, "app": 0] as [String: Any]])
        rejected(["afterCursor": ["monitor": 1.5, "shield": 0, "app": 0] as [String: Any]])
        rejected(["afterCursor": ["monitor": NSNumber(value: UInt64.max), "shield": 0, "app": 0] as [String: Any]])
    }

    // MARK: - getRoughUsage

    func testDayMsRange() {
        let low: Int64 = 946_684_800_000
        let high: Int64 = 4_102_444_800_000
        XCTAssertEqual(StrictInput.dayMs(from: ["dayMs": low], min: low, max: high), low)
        XCTAssertEqual(StrictInput.dayMs(from: ["dayMs": high], min: low, max: high), high)
        XCTAssertNil(StrictInput.dayMs(from: ["dayMs": low - 1], min: low, max: high))
        XCTAssertNil(StrictInput.dayMs(from: ["dayMs": high + 1], min: low, max: high))
        XCTAssertNil(StrictInput.dayMs(from: ["dayMs": "1"], min: low, max: high))
        XCTAssertNil(StrictInput.dayMs(from: ["dayMs": 1.5], min: low, max: high))
        XCTAssertNil(StrictInput.dayMs(from: [String: Any](), min: low, max: high))
        XCTAssertNil(StrictInput.dayMs(from: nil, min: low, max: high))
    }
}
