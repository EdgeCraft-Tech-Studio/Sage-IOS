import XCTest

/// A small deterministic random generator, so a failing fuzz run can be repeated exactly.
private struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

final class PuckProtocolTests: XCTestCase {
    private func encoded(_ frame: PuckFrame) throws -> [UInt8] {
        switch PuckFrameCodec.encode(frame) {
        case .success(let bytes): return bytes
        case .failure(let error):
            XCTFail("encode failed: \(error)")
            return []
        }
    }

    func testCRCCheckValue() {
        let bytes = Array("123456789".utf8)
        XCTAssertEqual(PuckFrameCodec.crc16(bytes, upTo: bytes.count), 0x29B1)
        XCTAssertEqual(PuckFrameCodec.crc16([], upTo: 0), 0xFFFF)
    }

    func testByteLayout() throws {
        let bytes = try encoded(PuckFrame(type: 0x02, seq: 0x0102, payload: [0xAA, 0xBB]))
        XCTAssertEqual(Array(bytes[0..<8]), [0x01, 0x02, 0x02, 0x01, 0x02, 0x00, 0xAA, 0xBB])
        XCTAssertEqual(bytes.count, 10)
        let crc = PuckFrameCodec.crc16(bytes, upTo: 8)
        XCTAssertEqual(bytes[8], UInt8(crc & 0xFF))
        XCTAssertEqual(bytes[9], UInt8(crc >> 8))
    }

    func testRoundTripForSizesAndSequenceNumbers() throws {
        for size in [0, 1, 2, 100, 179, 180] {
            for seq in [UInt16(0), 1, 255, 256, 65_535] {
                let payload = (0..<size).map { UInt8(truncatingIfNeeded: $0 &* 7 &+ 3) }
                let frame = PuckFrame(type: PuckCommand.buzz.rawValue, seq: seq, payload: payload)
                let bytes = try encoded(frame)
                XCTAssertEqual(bytes.count, 8 + size)
                XCTAssertEqual(PuckFrameCodec.decode(bytes), .success(frame), "size \(size) seq \(seq)")
            }
        }
    }

    func testEncodeRejectsOversizePayloadAndWrongVersion() {
        let tooBig = PuckFrame(type: 1, seq: 1, payload: [UInt8](repeating: 0, count: 181))
        XCTAssertEqual(PuckFrameCodec.encode(tooBig), .failure(.payloadTooLarge))
        let wrong = PuckFrame(version: 2, type: 1, seq: 1)
        XCTAssertEqual(PuckFrameCodec.encode(wrong), .failure(.wrongVersion))
    }

    func testDecodeRejectsTooShortInput() {
        for count in 0..<8 {
            XCTAssertEqual(PuckFrameCodec.decode([UInt8](repeating: 1, count: count)), .failure(.tooShort), "\(count)")
        }
    }

    func testDecodeRejectsWrongVersion() throws {
        var bytes = try encoded(PuckFrame(type: 1, seq: 1, payload: [1, 2, 3]))
        bytes[0] = 2
        XCTAssertEqual(PuckFrameCodec.decode(bytes), .failure(.wrongVersion))
        bytes[0] = 0
        XCTAssertEqual(PuckFrameCodec.decode(bytes), .failure(.wrongVersion))
    }

    func testDecodeRejectsLengthMismatchAndTrailingBytes() throws {
        let bytes = try encoded(PuckFrame(type: 1, seq: 1, payload: [1, 2, 3, 4]))
        XCTAssertEqual(PuckFrameCodec.decode(Array(bytes.dropLast())), .failure(.lengthMismatch))
        XCTAssertEqual(PuckFrameCodec.decode(bytes + [0]), .failure(.trailingBytes))
        XCTAssertEqual(PuckFrameCodec.decode(bytes + [0, 0, 0, 0]), .failure(.trailingBytes))
    }

    func testDecodeRejectsOversizeLengthField() {
        // The length field says 181, which is above the 180-byte maximum, even though enough bytes follow.
        let bytes: [UInt8] = [1, 0, 0, 0, 181, 0] + [UInt8](repeating: 0, count: 181 + 2)
        XCTAssertEqual(PuckFrameCodec.decode(bytes), .failure(.payloadTooLarge))
        let huge: [UInt8] = [1, 0, 0, 0, 0xFF, 0xFF, 0, 0]
        XCTAssertEqual(PuckFrameCodec.decode(huge), .failure(.payloadTooLarge))
    }

    func testDecodeRejectsABadChecksum() throws {
        var bytes = try encoded(PuckFrame(type: 1, seq: 9, payload: [10, 20, 30]))
        bytes[6] ^= 0x01 // a payload byte
        XCTAssertEqual(PuckFrameCodec.decode(bytes), .failure(.badChecksum))
    }

    func testEverySingleBitFlipIsRejected() throws {
        let original = try encoded(PuckFrame(type: PuckEvent.button.rawValue, seq: 0x1234, payload: Array(1...10)))
        XCTAssertEqual(PuckFrameCodec.decode(original), .success(PuckFrame(type: PuckEvent.button.rawValue, seq: 0x1234, payload: Array(1...10))))
        for byteIndex in 0..<original.count {
            for bit in 0..<8 {
                var damaged = original
                damaged[byteIndex] ^= UInt8(1 << bit)
                if case .success = PuckFrameCodec.decode(damaged) {
                    XCTFail("a flipped bit was accepted: byte \(byteIndex) bit \(bit)")
                }
            }
        }
    }

    func testFuzzRandomBytesNeverCrashAndAcceptedFramesReEncodeIdentically() {
        var rng = SplitMix64(seed: 0x5A6E)
        for _ in 0..<2500 {
            let length = Int.random(in: 0...300, using: &rng)
            var bytes = (0..<length).map { _ in UInt8.random(in: 0...255, using: &rng) }
            // Half of the inputs get a valid version and a consistent length field,
            // so the decoder is pushed past the first checks.
            if length >= 8, Bool.random(using: &rng) {
                bytes[0] = PuckFrameCodec.version
                let payloadLength = length - 8
                bytes[4] = UInt8(truncatingIfNeeded: payloadLength)
                bytes[5] = UInt8(truncatingIfNeeded: payloadLength >> 8)
            }
            if case .success(let frame) = PuckFrameCodec.decode(bytes) {
                XCTAssertEqual(PuckFrameCodec.encode(frame), .success(bytes))
            }
        }
    }

    func testFuzzSingleByteChangesOfValidFramesAreAlwaysRejected() throws {
        var rng = SplitMix64(seed: 0xC0FFEE)
        for _ in 0..<1000 {
            let size = Int.random(in: 0...PuckFrameCodec.maxPayload, using: &rng)
            let payload = (0..<size).map { _ in UInt8.random(in: 0...255, using: &rng) }
            let seq = UInt16.random(in: 0...UInt16.max, using: &rng)
            let frame = PuckFrame(type: UInt8.random(in: 0...255, using: &rng), seq: seq, payload: payload)
            var bytes = try encoded(frame)
            XCTAssertEqual(PuckFrameCodec.decode(bytes), .success(frame))

            let index = Int.random(in: 0..<bytes.count, using: &rng)
            let change = UInt8.random(in: 1...255, using: &rng)
            bytes[index] ^= change
            if case .success = PuckFrameCodec.decode(bytes) {
                XCTFail("a changed byte was accepted (index \(index))")
            }
        }
    }

    func testCommandAndEventCodesAreUnique() {
        let commands = PuckCommand.allCases.map { $0.rawValue }
        let events = PuckEvent.allCases.map { $0.rawValue }
        XCTAssertEqual(Set(commands).count, commands.count)
        XCTAssertEqual(Set(events).count, events.count)
        XCTAssertTrue(Set(commands).isDisjoint(with: Set(events)))
    }

    func testUUIDsAreStillPlaceholdersUntilTheFirmwareIsFrozen() {
        let all = [PuckUUID.service, PuckUUID.eventsCharacteristic, PuckUUID.commandsCharacteristic,
                   PuckUUID.configCharacteristic, PuckUUID.statusCharacteristic, PuckUUID.otaControlCharacteristic]
        XCTAssertEqual(PuckUUID.areFinal, all.allSatisfy { UUID(uuidString: $0) != nil })
        XCTAssertEqual(Set(all).count, all.count)
        XCTAssertFalse(all.contains(""))
    }
}
