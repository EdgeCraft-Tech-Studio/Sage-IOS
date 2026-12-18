import AccessorySetupKit
import CoreBluetooth
import Foundation
import UIKit

/// Runner only. Keeps ONE puck connected, also while SAGE is in the background or the phone is locked.
///
/// Pairing uses Apple's AccessorySetupKit (iOS 18+): "Connect puck" shows Apple's own pairing card.
/// No Bluetooth permission prompt, and SAGE can only see the puck the user approved.
/// iOS 26+: because the puck was paired through AccessorySetupKit, iOS can relaunch SAGE for the puck's
/// Bluetooth events EVEN AFTER the user swiped SAGE away (Apple TN3115). iOS 18: not after a swipe.
///
/// How the background buzz works (no private API):
///   - Info.plist has UIBackgroundModes = bluetooth-central, so iOS keeps the connection while SAGE is
///     suspended and wakes SAGE for a few seconds whenever the puck sends a notification.
///   - The puck notifies the State characteristic every ~5 s (heartbeat). Each wake-up runs checkSignal():
///     if the DeviceActivity extension wrote "limit reached", SAGE writes Start alert (01 00 00).
///   - State restoration (restore identifier) lets iOS relaunch SAGE for Bluetooth events after iOS itself
///     ended it in the background (and, on iOS 26+ with AccessorySetupKit, after a swipe too).
///
/// Everything runs on the main queue (CoreBluetooth delegate queue = main), so no locks are needed.
/// Nothing here is logged except short state words; no identifiers leave the phone.
final class PuckCentral: NSObject {
    static let shared = PuckCentral()

    static let restoreIdentifier = "co.sageband.app.central"
    /// The paired puck's iOS identifier (a random per-phone UUID). Runner-only standard defaults.
    private static let savedKey = "puck.peripheral.v1"

    private let serviceUUID = CBUUID(string: PuckGatt.serviceUUID)
    private let commandUUID = CBUUID(string: PuckGatt.commandUUID)
    private let eventUUID = CBUUID(string: PuckGatt.eventUUID)
    private let stateUUID = CBUUID(string: PuckGatt.stateUUID)

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var command: CBCharacteristic?

    private let session = ASAccessorySession()
    private var sessionActive = false
    private var showPickerWhenActive = false
    private(set) var pairingWord = "not started"

    // Shown on the demo screen.
    private(set) var lastHeartbeat: Date?
    private(set) var lastState: PuckGatt.State?
    private(set) var lastEventCode: UInt8?
    private(set) var lastWriteOK: Date?
    private(set) var lastWriteFailed: Date?
    private(set) var buzzCount = 0

    /// The signal date being delivered right now (set while a write is in flight).
    private var inFlightSignal: Date?
    private var inFlightManual = false
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    private override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self, selector: #selector(appBecameActive),
            name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    static var hasSavedPuck: Bool {
        savedIdentifier != nil
    }

    private static var savedIdentifier: UUID? {
        guard let text = UserDefaults.standard.string(forKey: savedKey) else { return nil }
        return UUID(uuidString: text)
    }

    // MARK: - Public (main thread)

    /// Creates the Bluetooth central and the AccessorySetupKit session once. Called at launch when a puck
    /// was already paired (or iOS relaunched SAGE for Bluetooth), or when the user taps "Connect puck".
    func start() {
        activateSession()
        guard central == nil else { return }
        central = CBCentralManager(
            delegate: self, queue: .main,
            options: [
                CBCentralManagerOptionRestoreIdentifierKey: PuckCentral.restoreIdentifier,
                CBCentralManagerOptionShowPowerAlertKey: false,
            ])
    }

    /// Shows Apple's pairing card for a SAGE puck nearby. When the user taps it, accessoryAdded arrives.
    func connectNew() {
        start()
        if sessionActive {
            showPicker()
        } else {
            showPickerWhenActive = true
        }
    }

    /// Disconnects, removes the puck from AccessorySetupKit (it disappears from SAGE's accessories in
    /// iOS Settings) and forgets it.
    func forget() {
        if let peripheral = peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
        peripheral = nil
        command = nil
        UserDefaults.standard.removeObject(forKey: PuckCentral.savedKey)
        for accessory in session.accessories {
            session.removeAccessory(accessory) { _ in }
        }
        pairingWord = "forgotten"
    }

    /// Sends Start alert now (the "Test buzz" button). The first write also creates the Bluetooth bond:
    /// iOS shows the pairing prompt. Do this once with the app open, before the background test.
    func buzzNow() -> String {
        guard let peripheral = peripheral, peripheral.state == .connected, let command = command else {
            return "not connected"
        }
        inFlightManual = true
        peripheral.writeValue(Data(PuckGatt.startAlert()), for: command, type: .withResponse)
        return "sent"
    }

    /// Short status for the demo screen. No identifiers.
    func status() -> [String: Any] {
        var map: [String: Any] = [
            "bluetooth": stateWord(central?.state),
            "saved": PuckCentral.hasSavedPuck,
            "pairing": pairingWord,
            "connected": peripheral?.state == .connected,
            "ready": command != nil && peripheral?.state == .connected,
            "buzzCount": buzzCount,
        ]
        map["lastHeartbeatMs"] = ms(lastHeartbeat)
        map["lastWriteOkMs"] = ms(lastWriteOK)
        map["lastWriteFailedMs"] = ms(lastWriteFailed)
        if let state = lastState {
            map["battery"] = Int(state.batteryPercent)
            map["onPhone"] = state.onPhone
        }
        if let code = lastEventCode {
            map["lastEvent"] = PuckGatt.eventName(code)
        }
        return map
    }

    // MARK: - The background buzz

    /// Runs on every wake-up (heartbeat, event, connect, app becomes active).
    func checkSignal() {
        guard inFlightSignal == nil,
              let signal = try? DemoSignal.appGroup(),
              let reached = signal.pending() else { return }
        guard let peripheral = peripheral, peripheral.state == .connected, let command = command else {
            return // not connected: the next heartbeat after reconnecting tries again
        }
        beginBackgroundTask()
        inFlightSignal = reached
        peripheral.writeValue(Data(PuckGatt.startAlert()), for: command, type: .withResponse)
    }

    @objc private func appBecameActive() {
        if central == nil, PuckCentral.hasSavedPuck { start() }
        checkSignal()
    }

    // MARK: - AccessorySetupKit

    private func activateSession() {
        guard !sessionActive, pairingWord != "starting" else { return }
        pairingWord = "starting"
        session.activate(on: .main) { [weak self] event in
            self?.handle(event)
        }
    }

    private func showPicker() {
        let descriptor = ASDiscoveryDescriptor()
        descriptor.bluetoothServiceUUID = serviceUUID
        let image = UIImage(systemName: "circle.circle.fill") ?? UIImage()
        let item = ASPickerDisplayItem(name: "SAGE Puck", productImage: image, descriptor: descriptor)
        pairingWord = "picker open"
        session.showPicker(for: [item]) { [weak self] error in
            if error != nil { self?.pairingWord = "picker failed" }
        }
    }

    private func handle(_ event: ASAccessoryEvent) {
        switch event.eventType {
        case .activated:
            sessionActive = true
            pairingWord = session.accessories.isEmpty ? "no puck paired" : "paired"
            // Paired earlier (for example SAGE reinstalled): adopt it.
            if PuckCentral.savedIdentifier == nil, let id = session.accessories.first?.bluetoothIdentifier {
                UserDefaults.standard.set(id.uuidString, forKey: PuckCentral.savedKey)
            }
            reconnectSaved()
            if showPickerWhenActive {
                showPickerWhenActive = false
                showPicker()
            }
        case .accessoryAdded:
            pairingWord = "paired"
            if let id = event.accessory?.bluetoothIdentifier {
                UserDefaults.standard.set(id.uuidString, forKey: PuckCentral.savedKey)
                peripheral = nil
                reconnectSaved()
            }
        case .accessoryRemoved:
            pairingWord = "removed"
            if event.accessory?.bluetoothIdentifier == PuckCentral.savedIdentifier {
                if let peripheral = peripheral { central?.cancelPeripheralConnection(peripheral) }
                peripheral = nil
                command = nil
                UserDefaults.standard.removeObject(forKey: PuckCentral.savedKey)
            }
        case .pickerDidDismiss:
            if pairingWord == "picker open" { pairingWord = session.accessories.isEmpty ? "cancelled" : "paired" }
        case .invalidated:
            sessionActive = false
            pairingWord = "session ended"
        default:
            break
        }
    }

    // MARK: - Helpers

    private func reconnectSaved() {
        guard let central = central, central.state == .poweredOn, peripheral == nil,
              let id = PuckCentral.savedIdentifier,
              let known = central.retrievePeripherals(withIdentifiers: [id]).first else { return }
        use(known)
    }

    /// Adopts a peripheral, saves it, and connects. A pending connect never times out, so iOS
    /// reconnects by itself whenever the puck comes back in range, even in the background.
    private func use(_ found: CBPeripheral) {
        peripheral = found
        found.delegate = self
        UserDefaults.standard.set(found.identifier.uuidString, forKey: PuckCentral.savedKey)
        switch found.state {
        case .connected:
            found.discoverServices([serviceUUID])
        case .connecting:
            break
        default:
            central?.connect(found, options: nil)
        }
    }

    private func beginBackgroundTask() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "sage.puck.buzz") { [weak self] in
            self?.endBackgroundTask()
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private func ms(_ date: Date?) -> Any {
        guard let date = date else { return NSNull() }
        return Int(date.timeIntervalSince1970 * 1000)
    }

    private func stateWord(_ state: CBManagerState?) -> String {
        guard let state = state else { return "not started" }
        switch state {
        case .poweredOn: return "on"
        case .poweredOff: return "off"
        case .unauthorized: return "not allowed"
        case .unsupported: return "unsupported"
        case .resetting: return "resetting"
        case .unknown: return "starting"
        @unknown default: return "unknown"
        }
    }
}

// MARK: - CBCentralManagerDelegate

extension PuckCentral: CBCentralManagerDelegate {
    func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        // iOS relaunched SAGE in the background for a Bluetooth event. Take back our puck.
        guard let restored = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral] else { return }
        let saved = PuckCentral.savedIdentifier
        if let match = restored.first(where: { $0.identifier == saved }) ?? restored.first {
            peripheral = match
            match.delegate = self
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central.state == .poweredOn else {
            command = nil
            return
        }
        if let peripheral = peripheral {
            use(peripheral) // restored or remembered: make sure it is connected and discovered
        } else {
            reconnectSaved()
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect connected: CBPeripheral) {
        connected.discoverServices([serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect failed: CBPeripheral, error: Error?) {
        command = nil
        if failed.identifier == PuckCentral.savedIdentifier {
            central.connect(failed, options: nil)
        }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral lost: CBPeripheral, error: Error?) {
        command = nil
        inFlightSignal = nil
        inFlightManual = false
        endBackgroundTask()
        // Still our puck (not forgotten): wait for it to come back. No timeout, works in the background.
        if lost.identifier == PuckCentral.savedIdentifier {
            central.connect(lost, options: nil)
        }
    }
}

// MARK: - CBPeripheralDelegate

extension PuckCentral: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == serviceUUID }) else { return }
        peripheral.discoverCharacteristics([commandUUID, eventUUID, stateUUID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard error == nil else { return }
        for characteristic in service.characteristics ?? [] {
            switch characteristic.uuid {
            case commandUUID:
                command = characteristic
            case stateUUID:
                peripheral.setNotifyValue(true, for: characteristic) // the heartbeat
                peripheral.readValue(for: characteristic)
            case eventUUID:
                peripheral.setNotifyValue(true, for: characteristic)
            default:
                break
            }
        }
        checkSignal()
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let data = characteristic.value else { return }
        let bytes = [UInt8](data)
        if characteristic.uuid == stateUUID {
            lastHeartbeat = Date()
            if let state = PuckGatt.State(bytes: bytes) { lastState = state }
        } else if characteristic.uuid == eventUUID {
            if let event = PuckGatt.Event(bytes: bytes) { lastEventCode = event.code }
        }
        checkSignal()
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == commandUUID else { return }
        let signal = inFlightSignal
        inFlightSignal = nil
        inFlightManual = false
        if error == nil {
            lastWriteOK = Date()
            buzzCount += 1
            if let signal = signal, let store = try? DemoSignal.appGroup() {
                store.markHandled(signal)
            }
        } else {
            lastWriteFailed = Date() // not marked handled: the next heartbeat (~5 s) tries again
        }
        endBackgroundTask()
    }
}
