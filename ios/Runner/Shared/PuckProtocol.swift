import Foundation

// SHARED FILE (Foundation only). Everything here is a DRAFT until it is frozen together with the puck firmware.

/// Bluetooth identifiers.
/// TODO: these are PLACEHOLDERS, not real UUIDs. Replace them with the values frozen with the firmware.
enum PuckUUID {
    static let service = "TODO-SAGE-SERVICE-UUID"
    static let eventsCharacteristic = "TODO-SAGE-EVENTS-UUID"
    static let commandsCharacteristic = "TODO-SAGE-COMMANDS-UUID"
    static let configCharacteristic = "TODO-SAGE-CONFIG-UUID"
    static let statusCharacteristic = "TODO-SAGE-STATUS-UUID"
    static let otaControlCharacteristic = "TODO-SAGE-OTA-UUID"

    /// True only once every identifier is a real UUID.
    static var areFinal: Bool {
        [service, eventsCharacteristic, commandsCharacteristic, configCharacteristic,
         statusCharacteristic, otaControlCharacteristic]
            .allSatisfy { UUID(uuidString: $0) != nil }
    }
}

/// Phone to puck. DRAFT numeric values (TODO: freeze with the firmware).
enum PuckCommand: UInt8, CaseIterable {
    case buzz = 0x01
    case breathe = 0x02
    case setMode = 0x03
    case syncTime = 0x04
    case clearEvents = 0x05
}

/// Puck to phone. DRAFT numeric values (TODO: freeze with the firmware).
enum PuckEvent: UInt8, CaseIterable {
    case docked = 0x81
    case undocked = 0x82
    case button = 0x83
    case batteryLow = 0x84
    case breathDone = 0x85
}

enum PuckFrameError: Error, Equatable {
    case tooShort
    case wrongVersion
    case payloadTooLarge
    case lengthMismatch
    case trailingBytes
    case badChecksum
}

/// One message on the wire.
struct PuckFrame: Equatable {
    var version: UInt8
    var type: UInt8
    var seq: UInt16
    var payload: [UInt8]

    init(version: UInt8 = PuckFrameCodec.version, type: UInt8, seq: UInt16, payload: [UInt8] = []) {
        self.version = version
        self.type = type
        self.seq = seq
        self.payload = payload
    }
}

/// Wire format: [version u8][type u8][seq u16 LE][length u16 LE][payload][crc16 LE]
/// The CRC is CRC-16/CCITT-FALSE (polynomial 0x1021, initial value 0xFFFF, no reflection, no final xor)
/// over every byte that comes before it. Decoding is strict and never traps on any input.
enum PuckFrameCodec {
    static let version: UInt8 = 1
    static let headerSize = 6
    static let checksumSize = 2
    static let maxPayload = 180

    /// CRC-16/CCITT-FALSE over `bytes[0..<end]`. The check value for the ASCII text "123456789" is 0x29B1.
    static func crc16(_ bytes: [UInt8], upTo end: Int) -> UInt16 {
        var crc: UInt16 = 0xFFFF
        let limit = min(max(end, 0), bytes.count)
        var index = 0
        while index < limit {
            crc ^= UInt16(bytes[index]) << 8
            var bit = 0
            while bit < 8 {
                crc = (crc & 0x8000) != 0 ? ((crc << 1) ^ 0x1021) : (crc << 1)
                bit += 1
            }
            index += 1
        }
        return crc
    }

    static func encode(_ frame: PuckFrame) -> Result<[UInt8], PuckFrameError> {
        guard frame.version == version else { return .failure(.wrongVersion) }
        guard frame.payload.count <= maxPayload else { return .failure(.payloadTooLarge) }

        var out: [UInt8] = []
        out.reserveCapacity(headerSize + frame.payload.count + checksumSize)
        out.append(frame.version)
        out.append(frame.type)
        out.append(UInt8(truncatingIfNeeded: frame.seq))
        out.append(UInt8(truncatingIfNeeded: frame.seq >> 8))
        let length = UInt16(frame.payload.count)
        out.append(UInt8(truncatingIfNeeded: length))
        out.append(UInt8(truncatingIfNeeded: length >> 8))
        out.append(contentsOf: frame.payload)
        let crc = crc16(out, upTo: out.count)
        out.append(UInt8(truncatingIfNeeded: crc))
        out.append(UInt8(truncatingIfNeeded: crc >> 8))
        return .success(out)
    }

    /// Rejects: too short, wrong version, oversize payload, length mismatch (truncated), trailing bytes, bad CRC.
    static func decode(_ bytes: [UInt8]) -> Result<PuckFrame, PuckFrameError> {
        guard bytes.count >= headerSize + checksumSize else { return .failure(.tooShort) }
        guard bytes[0] == version else { return .failure(.wrongVersion) }

        let length = Int(bytes[4]) | (Int(bytes[5]) << 8)
        guard length <= maxPayload else { return .failure(.payloadTooLarge) }

        let expected = headerSize + length + checksumSize
        if bytes.count < expected { return .failure(.lengthMismatch) }
        if bytes.count > expected { return .failure(.trailingBytes) }

        let checksumOffset = headerSize + length
        let received = UInt16(bytes[checksumOffset]) | (UInt16(bytes[checksumOffset + 1]) << 8)
        guard crc16(bytes, upTo: checksumOffset) == received else { return .failure(.badChecksum) }

        let seq = UInt16(bytes[2]) | (UInt16(bytes[3]) << 8)
        let payload = Array(bytes[headerSize..<checksumOffset])
        return .success(PuckFrame(version: bytes[0], type: bytes[1], seq: seq, payload: payload))
    }
}
