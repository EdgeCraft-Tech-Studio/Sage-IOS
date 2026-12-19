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
///   - SAGE subscribes to State (9B040003). The puck notifies it every ~5 s while connected (heartbeat).
///     Each wake-up runs checkSignal(): if the DeviceActivity extension wrote "limit reached",
///     SAGE writes Start alert (01 00 00).
///   - The buzz is marked done ONLY when the puck confirms it: Event 0x01 (alert started) or
///     State mode = Alerting. A successful write alone is not proof (the puck may reject it, e.g. when busy).
///     No confirmation within 15 s -> the next heartbeat tries again.
///   - If the puck is busy (breathing, waiting to be put back, finding), SAGE waits and buzzes as soon as
///     a heartbeat shows Idle. If it is already alerting, that alert counts as the buzz.
///   - On every connection SAGE sends Sync time (07 + Unix seconds), as the GATT spec asks.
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

    /// How long SAGE waits for the puck to confirm a Start alert before trying again.
    private static let confirmTimeout: TimeInterval = 15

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

    /// What each Command write was, in the order they were sent (CoreBluetooth answers in order).
    private enum WriteKind {
        case timeSync
        case limitAlert
        case manualAlert
        case stop
    }
    private var writeQueue: [WriteKind] = []

    /// A limit alert that was written and is waiting for the puck's confirmation.
    private var pendingAlert: (signal: Date, deadline: Date)?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    // Shown on the demo screen.
    private(set) var lastHeartbeat: Date?
    private(set) var lastState: PuckGatt.State?
    private(set) var lastEventCode: UInt8?
    private(set) var lastAlertStarted: Date?
    private(set) var lastTimeSync: Date?
    private(set) var lastWriteFailed: Date?
    private(set) var alertsStarted = 0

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

    /// Disconnects, removes the puck from AccessorySetupKit and forgets it.
    func forget() {
        if let peripheral = peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
        resetConnectionState()
        peripheral = nil
        UserDefaults.standard.removeObject(forKey: PuckCentral.savedKey)
        for accessory in session.accessories {
            session.removeAccessory(accessory) { _ in }
        }
        pairingWord = "forgotten"
    }

    /// "Test buzz": sends Start alert now. Does not touch the limit signal.
    func buzzNow() -> String {
        guard write(PuckGatt.startAlert(), kind: .manualAlert) else { return "not connected" }
        return "sent (watch: last puck event = alert started)"
    }

    /// "Stop puck": sends Stop alert (02). The puck ends the alert or breathing and goes back to Idle.
    func stopNow() -> String {
        guard write(PuckGatt.stopAlert(), kind: .stop) else { return "not connected" }
        return "sent"
    }

    /// Short status for the demo screen. No identifiers.
    func status() -> [String: Any] {
        var map: [String: Any] = [
            "bluetooth": stateWord(central?.state),
            "saved": PuckCentral.hasSavedPuck,
            "pairing": pairingWord,
            "connected": peripheral?.state == .connected,
            "ready": isReady,
            "alertsStarted": alertsStarted,
            "waitingForConfirm": pendingAlert != nil,
        ]
        map["lastHeartbeatMs"] = ms(lastHeartbeat)
        map["lastAlertStartedMs"] = ms(lastAlertStarted)
        map["lastTimeSyncMs"] = ms(lastTimeSync)
        map["lastWriteFailedMs"] = ms(lastWriteFailed)
        if let state = lastState {
            map["mode"] = PuckGatt.modeName(state.ritualState)
            map["battery"] = Int(state.batteryPercent)
            map["onPhone"] = state.onPhone
            map["timeSynced"] = state.timeSynced
        }
        if let code = lastEventCode {
            map["lastEvent"] = PuckGatt.eventName(code)
        }
        return map
    }

    // MARK: - The background buzz

    /// Runs on every wake-up (heartbeat, event, connect, app becomes active).
    func checkSignal() {
        guard let store = try? DemoSignal.appGroup(), let reached = store.pending() else {
            if pendingAlert != nil {
                pendingAlert = nil
                endBackgroundTask()
            }
            return
        }

        if let pending = pendingAlert {
            if pending.signal == reached, Date() < pending.deadline { return } // still waiting for the puck
            pendingAlert = nil // no confirmation in time (or a newer signal): try again
        }

        guard isReady else { return } // not connected: tried again after reconnecting

        if let state = lastState, state.ritualState != PuckGatt.Mode.idle.rawValue {
            if state.ritualState == PuckGatt.Mode.alerting.rawValue {
                // The puck is already buzzing (for example from Test buzz): that is the buzz.
                store.markHandled(reached)
            }
            // Breathing, waiting to be put back or finding: the puck would reject 01 00 00.
            // Wait; the next heartbeat that shows Idle sends it.
            return
        }

        beginBackgroundTask()
        pendingAlert = (reached, Date().addingTimeInterval(PuckCentral.confirmTimeout))
        if !write(PuckGatt.startAlert(), kind: .limitAlert) {
            pendingAlert = nil
            endBackgroundTask()
        }
    }

    /// The puck confirmed an alert (Event 0x01 or State = Alerting).
    private func alertConfirmed() {
        if let pending = pendingAlert, let store = try? DemoSignal.appGroup() {
            store.markHandled(pending.signal)
        }
        pendingAlert = nil
        endBackgroundTask()
    }

    @objc private func appBecameActive() {
        if central == nil, PuckCentral.hasSavedPuck { start() }
        checkSignal()
    }

    // MARK: - Writing

    private var isReady: Bool {
        peripheral?.state == .connected && command != nil
    }

    /// Queues one Command write (with response). False when not connected.
    @discardableResult
    private func write(_ bytes: [UInt8], kind: WriteKind) -> Bool {
        guard let peripheral = peripheral, peripheral.state == .connected, let command = command else {
            return false
        }
        writeQueue.append(kind)
        peripheral.writeValue(Data(bytes), for: command, type: .withResponse)
        return true
    }

    private func sendTimeSync() {
        write(PuckGatt.syncTime(date: Date()), kind: .timeSync)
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
                resetConnectionState()
                peripheral = nil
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

    /// Adopts a peripheral and connects. A pending connect never times out, so iOS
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

    /// Forgets everything that belongs to one connection. The limit signal itself stays in the App Group,
    /// so a buzz that was not confirmed is sent again after reconnecting.
    private func resetConnectionState() {
        command = nil
        writeQueue.removeAll()
        pendingAlert = nil
        endBackgroundTask()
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
            resetConnectionState()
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
        resetConnectionState()
        if failed.identifier == PuckCentral.savedIdentifier {
            central.connect(failed, options: nil)
        }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral lost: CBPeripheral, error: Error?) {
        resetConnectionState()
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
                peripheral.setNotifyValue(true, for: characteristic) // the heartbeat starts after this
                peripheral.readValue(for: characteristic)
            case eventUUID:
                peripheral.setNotifyValue(true, for: characteristic)
            default:
                break
            }
        }
        if command != nil {
            sendTimeSync() // the spec: Sync time on every connection
        }
        checkSignal()
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let data = characteristic.value else { return }
        let bytes = [UInt8](data)
        if characteristic.uuid == stateUUID {
            lastHeartbeat = Date()
            if let state = PuckGatt.State(bytes: bytes) {
                lastState = state
                if state.ritualState == PuckGatt.Mode.alerting.rawValue, pendingAlert != nil {
                    alertConfirmed()
                }
            }
        } else if characteristic.uuid == eventUUID {
            if let event = PuckGatt.Event(bytes: bytes) {
                lastEventCode = event.code
                if event.code == PuckGatt.eventAlertStarted {
                    lastAlertStarted = Date()
                    alertsStarted += 1
                    alertConfirmed()
                }
            }
        }
        checkSignal()
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == commandUUID else { return }
        let kind = writeQueue.isEmpty ? nil : writeQueue.removeFirst()
        if error != nil {
            lastWriteFailed = Date()
            if case .limitAlert? = kind {
                pendingAlert = nil // not delivered: the next heartbeat (~5 s) tries again
                endBackgroundTask()
            }
            return
        }
        if case .timeSync? = kind {
            lastTimeSync = Date()
        }
        // .limitAlert: written, but NOT done yet. Done only when the puck confirms (Event 0x01 / Alerting).
        // The Event notification can even arrive before this write response; alertConfirmed() handles both.
    }
}
