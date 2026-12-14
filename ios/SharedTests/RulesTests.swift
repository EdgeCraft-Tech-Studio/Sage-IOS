import XCTest

final class RulesTests: XCTestCase {
    private func valid() -> Rules {
        Rules(
            schema: 1,
            dailyLimitMinutes: 120,
            warnPercent: 80,
            bedtime: Rules.Bedtime(enabled: true, start: "22:00", end: "06:00"),
            graceMinutes: [5, 2],
            timeZone: "UTC"
        )
    }

    private func expectError(_ rules: Rules, _ expected: RulesError, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try rules.validate(), file: file, line: line) { error in
            XCTAssertEqual(error as? RulesError, expected, file: file, line: line)
        }
    }

    func testValidRulesPass() {
        XCTAssertNoThrow(try valid().validate())
    }

    func testSchemaMustBeOne() {
        var r = valid()
        r.schema = 0
        expectError(r, .unsupportedSchema)
        r.schema = 2
        expectError(r, .unsupportedSchema)
        r.schema = 1
        XCTAssertNoThrow(try r.validate())
    }

    func testDailyLimitBoundaries() {
        var r = valid()
        r.dailyLimitMinutes = 14
        expectError(r, .dailyLimitOutOfRange)
        r.dailyLimitMinutes = 15
        XCTAssertNoThrow(try r.validate())
        r.dailyLimitMinutes = 720
        XCTAssertNoThrow(try r.validate())
        r.dailyLimitMinutes = 721
        expectError(r, .dailyLimitOutOfRange)
        r.dailyLimitMinutes = -1
        expectError(r, .dailyLimitOutOfRange)
    }

    func testWarnPercentBoundaries() {
        var r = valid()
        r.warnPercent = 49
        expectError(r, .warnPercentOutOfRange)
        r.warnPercent = 50
        XCTAssertNoThrow(try r.validate())
        r.warnPercent = 95
        XCTAssertNoThrow(try r.validate())
        r.warnPercent = 96
        expectError(r, .warnPercentOutOfRange)
    }

    func testGraceEntryCountBoundaries() {
        var r = valid()
        r.graceMinutes = []
        XCTAssertNoThrow(try r.validate())
        r.graceMinutes = [5, 2, 1]
        XCTAssertNoThrow(try r.validate())
        r.graceMinutes = [5, 2, 1, 1]
        expectError(r, .tooManyGraceEntries)
    }

    func testGraceValueBoundaries() {
        var r = valid()
        r.graceMinutes = [0]
        expectError(r, .graceMinutesOutOfRange)
        r.graceMinutes = [1]
        XCTAssertNoThrow(try r.validate())
        r.graceMinutes = [30]
        XCTAssertNoThrow(try r.validate())
        r.graceMinutes = [31]
        expectError(r, .graceMinutesOutOfRange)
        r.graceMinutes = [5, -2]
        expectError(r, .graceMinutesOutOfRange)
    }

    func testBedtimeParsingBoundaries() {
        XCTAssertEqual(Rules.minuteOfDay("00:00"), 0)
        XCTAssertEqual(Rules.minuteOfDay("23:59"), 23 * 60 + 59)
        XCTAssertEqual(Rules.minuteOfDay("06:05"), 6 * 60 + 5)
        for bad in ["24:00", "23:60", "9:00", "09:0", "0900", "09-00", "ab:cd", "", " 09:00", "09:00 ", "09:000", "٠٩:٠٠", "+9:00"] {
            XCTAssertNil(Rules.minuteOfDay(bad), bad)
        }
    }

    func testInvalidBedtimeTimeIsRejectedEvenWhenBedtimeIsDisabled() {
        var r = valid()
        r.bedtime = Rules.Bedtime(enabled: false, start: "25:00", end: "06:00")
        expectError(r, .invalidBedtimeTime)
        r.bedtime = Rules.Bedtime(enabled: false, start: "22:00", end: "6:00")
        expectError(r, .invalidBedtimeTime)
    }

    func testBedtimeStartAndEndMustDiffer() {
        var r = valid()
        r.bedtime = Rules.Bedtime(enabled: true, start: "22:00", end: "22:00")
        expectError(r, .bedtimeTimesEqual)
        r.bedtime = Rules.Bedtime(enabled: true, start: "00:00", end: "00:00")
        expectError(r, .bedtimeTimesEqual)
        r.bedtime = Rules.Bedtime(enabled: true, start: "22:00", end: "22:01")
        XCTAssertNoThrow(try r.validate())
    }

    func testTimeZoneValidation() {
        var r = valid()
        for good in ["UTC", "Africa/Addis_Ababa", "America/New_York"] {
            r.timeZone = good
            XCTAssertNoThrow(try r.validate(), good)
        }
        for bad in ["", "Mars/Phobos", "not a zone", String(repeating: "a", count: 65)] {
            r.timeZone = bad
            expectError(r, .invalidTimeZone)
        }
    }

    func testDecodeIgnoresUnknownFields() throws {
        let json = """
        {"schema":1,"dailyLimitMinutes":120,"warnPercent":80,
         "bedtime":{"enabled":true,"start":"22:00","end":"06:00","futureBedtimeField":5},
         "graceMinutes":[5,2],"timeZone":"UTC","futureField":{"x":[1,2,3]}}
        """
        let rules = try Rules.decodeValidated(from: Data(json.utf8))
        XCTAssertEqual(rules, valid())
    }

    func testDecodeRejectsMalformedAndMissingFields() {
        let cases = [
            "",
            "not json",
            "[]",
            "{}",
            #"{"schema":1,"dailyLimitMinutes":120}"#,
            #"{"schema":"1","dailyLimitMinutes":120,"warnPercent":80,"bedtime":{"enabled":true,"start":"22:00","end":"06:00"},"graceMinutes":[5],"timeZone":"UTC"}"#,
            #"{"schema":1,"dailyLimitMinutes":120.5,"warnPercent":80,"bedtime":{"enabled":true,"start":"22:00","end":"06:00"},"graceMinutes":[5],"timeZone":"UTC"}"#,
        ]
        for text in cases {
            XCTAssertThrowsError(try Rules.decodeValidated(from: Data(text.utf8)), text) {
                XCTAssertEqual($0 as? RulesError, .malformed, text)
            }
        }
    }

    func testDecodeValidatesValuesAfterParsing() {
        let json = #"{"schema":1,"dailyLimitMinutes":5,"warnPercent":80,"bedtime":{"enabled":true,"start":"22:00","end":"06:00"},"graceMinutes":[5],"timeZone":"UTC"}"#
        XCTAssertThrowsError(try Rules.decodeValidated(from: Data(json.utf8))) {
            XCTAssertEqual($0 as? RulesError, .dailyLimitOutOfRange)
        }
    }

    func testDecodeRejectsOversizedInputWithoutParsingIt() {
        let big = Data(repeating: 0x20, count: Rules.maxEncodedBytes + 1)
        XCTAssertThrowsError(try Rules.decodeValidated(from: big)) {
            XCTAssertEqual($0 as? RulesError, .tooLarge)
        }
    }
}
