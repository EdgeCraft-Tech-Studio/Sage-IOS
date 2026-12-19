import Foundation

// SHARED FILE: Foundation only. No CoreBluetooth here, so it can be unit-tested on macOS.
// Source: "SAGE Puck BLE GATT Spec V1" (the firmware document).
// Replaces the old PuckProtocol.swift (a made-up frame format that did not match the real puck).

/// Names and byte layouts of the puck's Bluetooth service.
enum PuckGatt {
    // UUIDs (spec V1). The puck advertises the service UUID; its name is SAGE-XXXX.
    static let serviceUUID = "9B040000-6B3E-4A95-9B1B-11C753AAA5FB"
    /// Write with response. Encrypted: the first write makes iOS show the pairing prompt (Just Works).
    static let commandUUID = "9B040001-6B3E-4A95-9B1B-11C753AAA5FB"
    /// Notify, 8 bytes: code, seq, time u32, param u16.
    static let eventUUID = "9B040002-6B3E-4A95-9B1B-11C753AAA5FB"
    /// Read and notify, 8 bytes. Also the heartbeat: the puck notifies it every ~5 s while connected,
    /// which is what wakes the suspended app.
    static let stateUUID = "9B040003-6B3E-4A95-9B1B-11C753AAA5FB"

    enum Opcode: UInt8 {
        case startAlert = 0x01
        case stopAlert = 0x02
        case startBreathing = 0x03
        case haptic = 0x04
        case ledPreview = 0x05
        case find = 0x06
        case syncTime = 0x07
        case defaults = 0x08
    }

    /// 0x01 Start alert: opcode, pattern, intensity. 0 means "use the puck's saved config".
    static func startAlert(pattern: UInt8 = 0, intensity: UInt8 = 0) -> [UInt8] {
        [Opcode.startAlert.rawValue, pattern, intensity]
    }

    /// 0x02 Stop alert: opcode only.
    static func stopAlert() -> [UInt8] {
        [Opcode.stopAlert.rawValue]
    }

    /// 0x07 Sync time: opcode + Unix seconds u32 little-endian. The app sends it on every connection.
    static func syncTime(unixSeconds: UInt32) -> [UInt8] {
        [Opcode.syncTime.rawValue,
         UInt8(truncatingIfNeeded: unixSeconds),
         UInt8(truncatingIfNeeded: unixSeconds >> 8),
         UInt8(truncatingIfNeeded: unixSeconds >> 16),
         UInt8(truncatingIfNeeded: unixSeconds >> 24)]
    }

    /// 0x07 for a Date. Dates before 1970 or after 2106 are clamped into the u32 range.
    static func syncTime(date: Date) -> [UInt8] {
        let seconds = date.timeIntervalSince1970
        let clamped = max(0, min(seconds, Double(UInt32.max)))
        return syncTime(unixSeconds: UInt32(clamped))
    }

    /// State byte 0 (ritual state).
    enum Mode: UInt8 {
        case idle = 0
        case alerting = 1
        case breathing = 2
        case waitingToBePutBack = 3
        case finding = 4
    }

    /// Event code 0x01: the puck confirms the alert started.
    static let eventAlertStarted: UInt8 = 0x01

    static func modeName(_ raw: UInt8) -> String {
        switch Mode(rawValue: raw) {
        case .idle: return "idle"
        case .alerting: return "alerting"
        case .breathing: return "breathing"
        case .waitingToBePutBack: return "waiting to be put back"
        case .finding: return "finding"
        case nil: return String(format: "0x%02X", raw)
        }
    }

    /// Event codes the demo shows by name. Unknown codes are shown as hex.
    static func eventName(_ code: UInt8) -> String {
        switch code {
        case 0x01: return "alert started"
        case 0x02: return "alert stopped"
        case 0x03: return "alert ignored"
        case 0x10: return "removed from phone"
        case 0x11: return "put back"
        case 0x20, 0x21, 0x22: return "breathing"
        case 0x30: return "double tap"
        case 0x40, 0x41, 0x42: return "charging"
        case 0x50, 0x51: return "battery"
        case 0xE0: return "error"
        default: return String(format: "0x%02X", code)
        }
    }

    /// The State characteristic. Layout (spec V1): ritual state, flags (bit0 = on phone), battery %,
    /// battery mV (u16), seconds left (u16), 1 spare byte. Little-endian is ASSUMED (UNVERIFIED).
    struct State: Equatable {
        let ritualState: UInt8
        let onPhone: Bool
        /// Flags bit 3: the puck has received Sync time (0x07) since it booted.
        let timeSynced: Bool
        let batteryPercent: UInt8
        let batteryMillivolts: UInt16
        let secondsLeft: UInt16

        /// Nil unless there are at least 7 bytes. Extra bytes are ignored (forward compatible).
        init?(bytes: [UInt8]) {
            guard bytes.count >= 7 else { return nil }
            ritualState = bytes[0]
            onPhone = (bytes[1] & 0x01) != 0
            timeSynced = (bytes[1] & 0x08) != 0
            batteryPercent = min(bytes[2], 100)
            batteryMillivolts = UInt16(bytes[3]) | (UInt16(bytes[4]) << 8)
            secondsLeft = UInt16(bytes[5]) | (UInt16(bytes[6]) << 8)
        }
    }

    /// The Event characteristic: code, seq, time (u32), param (u16). Little-endian ASSUMED (UNVERIFIED).
    struct Event: Equatable {
        let code: UInt8
        let seq: UInt8

        /// Only code and seq are used by the demo. Nil when empty.
        init?(bytes: [UInt8]) {
            guard bytes.count >= 2 else { return nil }
            code = bytes[0]
            seq = bytes[1]
        }
    }
}
