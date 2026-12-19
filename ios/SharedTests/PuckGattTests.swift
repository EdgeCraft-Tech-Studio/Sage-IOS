import XCTest

final class PuckGattTests: XCTestCase {
    func testUUIDsShareTheServiceBase() {
        let base = "-6B3E-4A95-9B1B-11C753AAA5FB"
        XCTAssertEqual(PuckGatt.serviceUUID, "9B040000" + base)
        XCTAssertEqual(PuckGatt.commandUUID, "9B040001" + base)
        XCTAssertEqual(PuckGatt.eventUUID, "9B040002" + base)
        XCTAssertEqual(PuckGatt.stateUUID, "9B040003" + base)
        for uuid in [PuckGatt.serviceUUID, PuckGatt.commandUUID, PuckGatt.eventUUID, PuckGatt.stateUUID] {
            XCTAssertNotNil(UUID(uuidString: uuid), uuid)
        }
    }

    func testStartAlertIsExactlyThreeBytes() {
        XCTAssertEqual(PuckGatt.startAlert(), [0x01, 0x00, 0x00])
        XCTAssertEqual(PuckGatt.startAlert(pattern: 2, intensity: 80), [0x01, 0x02, 0x50])
        XCTAssertEqual(PuckGatt.stopAlert(), [0x02])
    }

    func testSyncTimeIsOpcodePlusLittleEndianSeconds() {
        // 1700000000 = 0x6553F100 -> 00 F1 53 65 (the simulator README example)
        XCTAssertEqual(PuckGatt.syncTime(unixSeconds: 1_700_000_000), [0x07, 0x00, 0xF1, 0x53, 0x65])
        XCTAssertEqual(PuckGatt.syncTime(date: Date(timeIntervalSince1970: 1_700_000_000)),
                       [0x07, 0x00, 0xF1, 0x53, 0x65])
        XCTAssertEqual(PuckGatt.syncTime(date: Date(timeIntervalSince1970: -5)), [0x07, 0, 0, 0, 0])
    }

    func testModeNames() {
        XCTAssertEqual(PuckGatt.modeName(0), "idle")
        XCTAssertEqual(PuckGatt.modeName(1), "alerting")
        XCTAssertEqual(PuckGatt.modeName(3), "waiting to be put back")
        XCTAssertEqual(PuckGatt.modeName(9), "0x09")
        XCTAssertEqual(PuckGatt.eventAlertStarted, 0x01)
    }

    func testStateDecodes() throws {
        // ritual 1, on phone, 87 %, 3900 mV (0x0F3C), 30 s left, spare byte
        let state = try XCTUnwrap(PuckGatt.State(bytes: [1, 0x01, 87, 0x3C, 0x0F, 30, 0, 0]))
        XCTAssertEqual(state.ritualState, 1)
        XCTAssertTrue(state.onPhone)
        XCTAssertFalse(state.timeSynced)
        XCTAssertEqual(state.batteryPercent, 87)
        XCTAssertEqual(state.batteryMillivolts, 3900)
        XCTAssertEqual(state.secondsLeft, 30)
    }

    func testStateRejectsShortAndClampsBattery() throws {
        XCTAssertNil(PuckGatt.State(bytes: []))
        XCTAssertNil(PuckGatt.State(bytes: [0, 0, 0, 0, 0, 0]))
        let state = try XCTUnwrap(PuckGatt.State(bytes: [0, 0x02, 250, 0, 0, 0, 0]))
        XCTAssertFalse(state.onPhone)
        XCTAssertEqual(state.batteryPercent, 100)
        let synced = try XCTUnwrap(PuckGatt.State(bytes: [0, 0x09, 50, 0, 0, 0, 0, 0]))
        XCTAssertTrue(synced.onPhone)
        XCTAssertTrue(synced.timeSynced)
    }

    func testEventDecodesAndNames() throws {
        let event = try XCTUnwrap(PuckGatt.Event(bytes: [0x01, 7, 0, 0, 0, 0, 0, 0]))
        XCTAssertEqual(event.code, 0x01)
        XCTAssertEqual(event.seq, 7)
        XCTAssertNil(PuckGatt.Event(bytes: [0x01]))
        XCTAssertEqual(PuckGatt.eventName(0x01), "alert started")
        XCTAssertEqual(PuckGatt.eventName(0x7F), "0x7F")
    }
}
