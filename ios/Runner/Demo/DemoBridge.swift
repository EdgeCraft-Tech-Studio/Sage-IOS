import DeviceActivity
import FamilyControls
import Flutter
import Foundation
import UserNotifications

/// TEST-BUILD DEMO bridge, channel "sage/demo". Dart only shows the demo screen when showNativeDebug is
/// true (debug builds and SAGE_TEST_BUILD builds), so store users never reach these methods.
///
/// The demo: pick apps -> start a short daily limit -> leave SAGE -> when the limit is reached,
/// ActivityMonitorExtension writes DemoSignal -> the puck heartbeat wakes SAGE -> PuckCentral buzzes the puck.
final class DemoBridge {
    static let channelName = "sage/demo"

    enum Method {
        static let getStatus = "getStatus"
        static let requestNotifications = "requestNotifications"
        static let pickApps = "pickApps"
        static let startDemo = "startDemo"
        static let stopDemo = "stopDemo"
        static let connectPuck = "connectPuck"
        static let forgetPuck = "forgetPuck"
        static let testBuzz = "testBuzz"
        static let stopPuck = "stopPuck"
    }

    private let channel: FlutterMethodChannel
    private let activity = DeviceActivityName(DemoSignal.activityName)
    private let event = DeviceActivityEvent.Name(DemoSignal.eventName)

    init(messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(name: DemoBridge.channelName, binaryMessenger: messenger)
        channel.setMethodCallHandler { [weak self] call, result in
            let reply = BridgeResult(result)
            guard let self = self else {
                reply.failure(.internalError)
                return
            }
            Task { @MainActor in self.handle(call, reply) }
        }
    }

    @MainActor
    private func handle(_ call: FlutterMethodCall, _ reply: BridgeResult) {
        let method = call.method
        BridgeLog.call(method)

        switch method {
        case Method.getStatus:
            reply.success(status())

        case Method.requestNotifications:
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
                reply.success(granted)
            }

        case Method.pickApps:
            guard isAuthorized else { return reply.failure(.notAuthorized, method: method) }
            DemoPicker.present(current: loadSelection() ?? FamilyActivitySelection()) { [weak self] picked in
                guard let self = self else { return reply.failure(.internalError, method: method) }
                guard let picked = picked else { return reply.success(NSNull()) } // cancelled
                do {
                    // Same storage format as the real app setup; existing names and stars are kept.
                    let next = SageSelection.make(from: picked, keeping: try? SageSelectionStore.load())
                    if next.isEmpty {
                        try SageSelectionStore.clear() // nothing picked: an empty selection is never saved
                    } else {
                        try SageSelectionStore.save(next)
                    }
                    reply.success(self.counts(picked))
                } catch is AppGroupError {
                    reply.failure(.unsupportedEnvironment, method: method)
                } catch {
                    reply.failure(.internalError, method: method)
                }
            }

        case Method.startDemo:
            guard let args = call.arguments as? [String: Any], args.count == 1,
                  let minutes = BridgeValidation.int64(args["minutes"]).map({ Int($0) }),
                  DemoSignal.isValidMinutes(minutes) else {
                return reply.failure(.invalidArgument, method: method)
            }
            guard isAuthorized else { return reply.failure(.notAuthorized, method: method) }
            guard let selection = loadSelection(), hasAnything(selection) else {
                return reply.failure(.invalidArgument, method: method) // pick apps first
            }
            do {
                try startMonitoring(selection: selection, minutes: minutes)
                reply.success(true)
            } catch is AppGroupError {
                reply.failure(.unsupportedEnvironment, method: method)
            } catch {
                reply.failure(.internalError, method: method)
            }

        case Method.stopDemo:
            DeviceActivityCenter().stopMonitoring([activity])
            (try? DemoSignal.appGroup())?.reset()
            reply.success(true)

        case Method.connectPuck:
            PuckCentral.shared.connectNew()
            reply.success(true)

        case Method.forgetPuck:
            PuckCentral.shared.forget()
            reply.success(true)

        case Method.testBuzz:
            reply.success(PuckCentral.shared.buzzNow())

        case Method.stopPuck:
            reply.success(PuckCentral.shared.stopNow())

        default:
            reply.methodNotImplemented()
        }
    }

    // MARK: - Monitoring

    /// Monitors the WHOLE day (DeviceActivity needs a schedule of at least 15 minutes) and fires one event
    /// when the picked apps reach `minutes` of use. includesPastActivity: false = only use AFTER this tap
    /// counts, so the demo can be repeated on the same day (press Start again).
    @MainActor
    private func startMonitoring(selection: FamilyActivitySelection, minutes: Int) throws {
        let signal = try DemoSignal.appGroup()
        let center = DeviceActivityCenter()
        center.stopMonitoring([activity])
        signal.reset()
        signal.setMinutes(minutes)

        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59),
            repeats: true)
        let limit = DeviceActivityEvent(
            applications: selection.applicationTokens,
            categories: selection.categoryTokens,
            webDomains: selection.webDomainTokens,
            threshold: DateComponents(minute: minutes),
            includesPastActivity: false)
        try center.startMonitoring(activity, during: schedule, events: [event: limit])
    }

    // MARK: - Helpers

    private var isAuthorized: Bool {
        AuthorizationCenter.shared.authorizationStatus == .approved
    }

    private func loadSelection() -> FamilyActivitySelection? {
        (try? SageSelectionStore.load())?.selection
    }

    private func hasAnything(_ selection: FamilyActivitySelection) -> Bool {
        !selection.applicationTokens.isEmpty || !selection.categoryTokens.isEmpty || !selection.webDomainTokens.isEmpty
    }

    /// Counts only. App names are never available to SAGE.
    private func counts(_ selection: FamilyActivitySelection) -> [String: Any] {
        [
            "apps": selection.applicationTokens.count,
            "categories": selection.categoryTokens.count,
            "sites": selection.webDomainTokens.count,
        ]
    }

    @MainActor
    private func status() -> [String: Any] {
        let signal = try? DemoSignal.appGroup()
        let selection = loadSelection()
        func ms(_ date: Date?) -> Any {
            guard let date = date else { return NSNull() }
            return Int(date.timeIntervalSince1970 * 1000)
        }
        return [
            "authorized": isAuthorized,
            "appGroup": signal != nil,
            "picked": selection.map { counts($0) } ?? NSNull(),
            "monitoring": DeviceActivityCenter().activities.contains(activity),
            "minutes": signal?.minutes ?? NSNull(),
            "reachedAtMs": ms(signal?.reachedAt),
            "handledAtMs": ms(signal?.handledAt),
            "puck": PuckCentral.shared.status(),
        ]
    }
}
