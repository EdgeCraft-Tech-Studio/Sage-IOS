import XCTest

final class RoughUsageTests: XCTestCase {
    func testEmptyInputMeansLessThanOneStep() {
        let e = RoughUsage.estimate(reachedSteps: [])
        XCTAssertEqual(e, RoughUsageEstimate(minutesAtLeast: 0, minutesBelow: 15, resolution: 15))
    }

    func testSingleStep() {
        let e = RoughUsage.estimate(reachedSteps: [1])
        XCTAssertEqual(e, RoughUsageEstimate(minutesAtLeast: 15, minutesBelow: 30, resolution: 15))
    }

    func testContiguousSteps() {
        let e = RoughUsage.estimate(reachedSteps: [1, 2, 3])
        XCTAssertEqual(e.minutesAtLeast, 45)
        XCTAssertEqual(e.minutesBelow, 60)
    }

    func testGapsDoNotLowerTheEstimate() {
        // Step 3 was missed (for example a late or lost callback), but step 4 was reached.
        let e = RoughUsage.estimate(reachedSteps: [1, 2, 4])
        XCTAssertEqual(e.minutesAtLeast, 60)
        XCTAssertEqual(e.minutesBelow, 75)
        let lonely = RoughUsage.estimate(reachedSteps: [6])
        XCTAssertEqual(lonely.minutesAtLeast, 90)
    }

    func testInvalidIndexesAreIgnored() {
        let e = RoughUsage.estimate(reachedSteps: [0, -3, 2, 97, 1000])
        XCTAssertEqual(e.minutesAtLeast, 30)
        XCTAssertEqual(RoughUsage.estimate(reachedSteps: [0, -1, 97]).minutesAtLeast, 0)
    }

    func testTheLastStepOfTheDay() {
        let e = RoughUsage.estimate(reachedSteps: [96])
        XCTAssertEqual(e.minutesAtLeast, 1440)
        XCTAssertEqual(e.minutesBelow, 1441)
        XCTAssertEqual(RoughUsage.estimate(reachedSteps: [97]).minutesAtLeast, 0)
    }

    func testCustomStepSize() {
        let e = RoughUsage.estimate(reachedSteps: [1, 2], stepMinutes: 10)
        XCTAssertEqual(e, RoughUsageEstimate(minutesAtLeast: 20, minutesBelow: 30, resolution: 10))
    }

    func testInvalidStepSizeFallsBackToTheDefault() {
        for bad in [0, -5, 4, 121, 100_000] {
            XCTAssertEqual(RoughUsage.estimate(reachedSteps: [2], stepMinutes: bad).resolution, 15, "\(bad)")
        }
        XCTAssertEqual(RoughUsage.estimate(reachedSteps: [2], stepMinutes: 5).resolution, 5)
        XCTAssertEqual(RoughUsage.estimate(reachedSteps: [2], stepMinutes: 120).resolution, 120)
    }

    func testTheEstimateIsAlwaysARangeNeverASinglePoint() {
        for steps in [Set<Int>(), [1], [5], [96]] {
            let e = RoughUsage.estimate(reachedSteps: steps)
            XCTAssertLessThan(e.minutesAtLeast, e.minutesBelow)
            XCTAssertGreaterThan(e.resolution, 0)
        }
    }

    // MARK: - Availability (regression: "no data" must never look like "0 to 15 minutes")

    func testMissingReadingIsNoDataWithNoEstimate() {
        let report = RoughUsage.report(reading: .missing)
        XCTAssertEqual(report.status, .noData)
        XCTAssertNil(report.estimate)
        XCTAssertNil(report.updatedMs)
    }

    func testRecordedButEmptyIsAvailableAndMeansAtLeastZero() {
        let report = RoughUsage.report(reading: .recorded(steps: [], updatedMs: 5))
        XCTAssertEqual(report.status, .available)
        XCTAssertEqual(report.estimate, RoughUsageEstimate(minutesAtLeast: 0, minutesBelow: 15, resolution: 15))
        XCTAssertEqual(report.updatedMs, 5)
    }

    func testRecordedStepsGiveALowerBound() {
        let report = RoughUsage.report(reading: .recorded(steps: [1, 2, 4], updatedMs: 9))
        XCTAssertEqual(report.estimate?.minutesAtLeast, 60)
        XCTAssertEqual(report.estimate?.minutesBelow, 75)
    }
}
