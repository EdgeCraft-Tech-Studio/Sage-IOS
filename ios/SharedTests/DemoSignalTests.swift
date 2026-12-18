import XCTest

final class DemoSignalTests: XCTestCase {
    private var suite = ""

    override func setUp() {
        super.setUp()
        suite = "sage.tests.\(UUID().uuidString)"
    }

    override func tearDown() {
        UserDefaults.standard.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func makeSignal() throws -> DemoSignal {
        DemoSignal(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
    }

    func testNothingPendingAtStart() throws {
        let signal = try makeSignal()
        XCTAssertNil(signal.reachedAt)
        XCTAssertNil(signal.pending())
    }

    func testReachedIsPendingUntilHandled() throws {
        let signal = try makeSignal()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        signal.markReached(at: now)
        XCTAssertEqual(signal.pending(now: now.addingTimeInterval(5)), now)
        signal.markHandled(now)
        XCTAssertNil(signal.pending(now: now.addingTimeInterval(5)))

        // A NEW signal after the handled one is pending again.
        let later = now.addingTimeInterval(120)
        signal.markReached(at: later)
        XCTAssertEqual(signal.pending(now: later.addingTimeInterval(1)), later)
    }

    func testOldOrFutureSignalsAreIgnored() throws {
        let signal = try makeSignal()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        signal.markReached(at: now)
        XCTAssertNil(signal.pending(now: now.addingTimeInterval(DemoSignal.maxAge + 1)))
        XCTAssertNil(signal.pending(now: now.addingTimeInterval(-120)))
        XCTAssertNotNil(signal.pending(now: now.addingTimeInterval(DemoSignal.maxAge)))
    }

    func testResetClearsSignals() throws {
        let signal = try makeSignal()
        let now = Date()
        signal.markReached(at: now)
        signal.markHandled(now)
        signal.reset()
        XCTAssertNil(signal.reachedAt)
        XCTAssertNil(signal.handledAt)
    }

    func testMinutesRange() throws {
        let signal = try makeSignal()
        XCTAssertNil(signal.minutes)
        signal.setMinutes(1)
        XCTAssertEqual(signal.minutes, 1)
        signal.setMinutes(0)
        XCTAssertNil(signal.minutes)
        XCTAssertFalse(DemoSignal.isValidMinutes(0))
        XCTAssertTrue(DemoSignal.isValidMinutes(60))
        XCTAssertFalse(DemoSignal.isValidMinutes(61))
    }
}
