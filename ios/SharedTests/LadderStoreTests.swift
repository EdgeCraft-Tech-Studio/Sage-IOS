import XCTest

final class LadderStoreTests: XCTestCase {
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

    func testRecordAndReadSteps() throws {
        let store = LadderStore(defaults: try makeDefaults())
        XCTAssertEqual(store.reading(day: 100), .missing)
        try store.recordStep(1, day: 100, nowMs: 10)
        try store.recordStep(3, day: 100, nowMs: 20)
        try store.recordStep(3, day: 100, nowMs: 30)
        XCTAssertEqual(store.reading(day: 100), .recorded(steps: [1, 3], updatedMs: 30))
        XCTAssertEqual(store.reachedSteps(day: 100), [1, 3])
    }

    func testMissingIsDifferentFromRecordedButEmpty() throws {
        let store = LadderStore(defaults: try makeDefaults())
        XCTAssertEqual(store.reading(day: 7), .missing)
        XCTAssertTrue(try store.beginDay(7, nowMs: 50))
        XCTAssertEqual(store.reading(day: 7), .recorded(steps: [], updatedMs: 50))
    }

    func testBeginDayNeverRemovesStepsOfTheSameDay() throws {
        let store = LadderStore(defaults: try makeDefaults())
        try store.recordStep(2, day: 7, nowMs: 10)
        try store.beginDay(7, nowMs: 20)
        XCTAssertEqual(store.reading(day: 7), .recorded(steps: [2], updatedMs: 20))
    }

    func testANewDayStartsAFreshLadderAndOtherDaysReadMissing() throws {
        let store = LadderStore(defaults: try makeDefaults())
        try store.recordStep(2, day: 100, nowMs: 10)
        try store.recordStep(1, day: 101, nowMs: 20)
        XCTAssertEqual(store.reading(day: 101), .recorded(steps: [1], updatedMs: 20))
        XCTAssertEqual(store.reading(day: 100), .missing)
        XCTAssertEqual(store.reading(day: 102), .missing)
    }

    // Regression: a delayed callback from yesterday must not erase today.
    func testDelayedCallbackFromAnEarlierDayIsIgnored() throws {
        let store = LadderStore(defaults: try makeDefaults())
        try store.recordStep(4, day: 101, nowMs: 100)
        XCTAssertFalse(try store.recordStep(9, day: 100, nowMs: 200))
        XCTAssertFalse(try store.beginDay(100, nowMs: 300))
        XCTAssertEqual(store.reading(day: 101), .recorded(steps: [4], updatedMs: 100))
        XCTAssertEqual(store.reading(day: 100), .missing)
    }

    // Regression: overlapping callbacks must not lose steps.
    func testConcurrentStepsAreAllKept() throws {
        let store = LadderStore(defaults: try makeDefaults())
        let group = DispatchGroup()
        for index in 1...40 {
            group.enter()
            DispatchQueue.global().async {
                _ = try? store.recordStep(index, day: 5, nowMs: Int64(index))
                group.leave()
            }
        }
        XCTAssertEqual(group.wait(timeout: .now() + 10), .success)
        XCTAssertEqual(store.reachedSteps(day: 5), Set(1...40))
    }

    func testInvalidIndexesAreRefused() throws {
        let store = LadderStore(defaults: try makeDefaults())
        for bad in [0, -1, LadderStore.maxStepIndex + 1] {
            XCTAssertThrowsError(try store.recordStep(bad, day: 1, nowMs: 1)) {
                XCTAssertEqual($0 as? SharedStorageError, .invalidInput)
            }
        }
        XCTAssertThrowsError(try store.recordStep(1, day: 1, nowMs: -1))
        XCTAssertEqual(store.reading(day: 1), .missing)
    }

    func testCorruptOrWrongTypeStoredValueReadsMissing() throws {
        let defaults = try makeDefaults()
        let store = LadderStore(defaults: defaults)
        defaults.set(Data([9, 9, 9]), forKey: LadderStore.key)
        XCTAssertEqual(store.reading(day: 1), .missing)
        defaults.set("text", forKey: LadderStore.key)
        XCTAssertEqual(store.reading(day: 1), .missing)
        defaults.set(Data(repeating: 0x20, count: 9000), forKey: LadderStore.key)
        XCTAssertEqual(store.reading(day: 1), .missing)
        let outOfRange = #"{"schema":1,"day":1,"steps":[0,-4,5,999999],"updatedMs":3}"#
        defaults.set(Data(outOfRange.utf8), forKey: LadderStore.key)
        XCTAssertEqual(store.reading(day: 1), .recorded(steps: [5], updatedMs: 3))
        let noTime = #"{"schema":1,"day":1,"steps":[1]}"#
        defaults.set(Data(noTime.utf8), forKey: LadderStore.key)
        XCTAssertEqual(store.reading(day: 1), .missing)
    }

    func testCorruptRecordIsReplacedByTheNextWrite() throws {
        let defaults = try makeDefaults()
        let store = LadderStore(defaults: defaults)
        defaults.set(Data([1, 2]), forKey: LadderStore.key)
        XCTAssertTrue(try store.recordStep(2, day: 3, nowMs: 5))
        XCTAssertEqual(store.reading(day: 3), .recorded(steps: [2], updatedMs: 5))
    }

    func testStepSizeIsTheRoughUsageDefault() {
        XCTAssertEqual(LadderStore.stepMinutes, 15)
        XCTAssertGreaterThanOrEqual(LadderStore.maxStepIndex, 1440 / LadderStore.stepMinutes)
    }

    func testDayNumberInUTC() throws {
        let utc = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        XCTAssertEqual(LadderStore.dayNumber(forMs: 0, timeZone: utc), 0)
        XCTAssertEqual(LadderStore.dayNumber(forMs: 86_399_999, timeZone: utc), 0)
        XCTAssertEqual(LadderStore.dayNumber(forMs: 86_400_000, timeZone: utc), 1)
    }

    func testDayNumberFollowsTheTimeZone() throws {
        let plusThree = try XCTUnwrap(TimeZone(secondsFromGMT: 3 * 3600))
        XCTAssertEqual(LadderStore.dayNumber(forMs: 21 * 3600 * 1000, timeZone: plusThree), 1)
        XCTAssertEqual(LadderStore.dayNumber(forMs: 20 * 3600 * 1000, timeZone: plusThree), 0)
        let minusFive = try XCTUnwrap(TimeZone(secondsFromGMT: -5 * 3600))
        XCTAssertEqual(LadderStore.dayNumber(forMs: 0, timeZone: minusFive), -1)
    }
}
