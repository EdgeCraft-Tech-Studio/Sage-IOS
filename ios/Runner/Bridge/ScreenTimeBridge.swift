import Flutter
import UIKit

/// The ONLY events the bridge may send to Dart. Each case defines its own payload schema.
/// Nothing else can be emitted: there is no way to forward a free-form dictionary.
/// To add an event later, add a case here with an explicit, minimal data map, and document it in
/// BridgeContract and in lib/core/native/native_contract.dart.
enum BridgeEvent {
    case bridgeReady

    var type: String {
        switch self {
        case .bridgeReady: return BridgeContract.EventType.bridgeReady
        }
    }

    /// The allowlisted payload. bridge_ready carries no data.
    var data: [String: Any] {
        switch self {
        case .bridgeReady: return [:]
        }
    }
}

/// Sends events to Dart. Used by both bridges (Screen Time and puck).
/// It owns the sink, so the channel and the bridge never reference each other (no retain cycle).
/// Every method below runs on the main thread (Flutter calls onListen and onCancel there).
final class BridgeEventStream: NSObject, FlutterStreamHandler {
    private var sink: FlutterEventSink?
    private var counter = 0

    /// Changes on every listen AND every cancel. A queued event remembers the value it was queued with
    /// and is dropped if the subscription changed in the meantime.
    private var subscription: UInt64 = 0

    private let announcesReady: Bool

    init(announcesReady: Bool) {
        self.announcesReady = announcesReady
        super.init()
    }

    /// Compatibility initializer for existing callers. Only bridge_ready is allowed; anything else means "none".
    convenience init(readyType: String?) {
        self.init(announcesReady: readyType == BridgeContract.EventType.bridgeReady)
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        subscription &+= 1
        let token = subscription
        sink = events
        counter = 0

        if announcesReady {
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.subscription == token else { return }
                self.deliver(.bridgeReady)
            }
        }
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        subscription &+= 1
        sink = nil
        return nil
    }

    /// Main thread only.
    private func deliver(_ event: BridgeEvent) {
        guard let sink = sink else { return }
        counter += 1
        let message: [String: Any] = [
            "id": counter,
            "ts": Int(Date().timeIntervalSince1970 * 1000),
            "type": event.type,
            "data": event.data,
        ]
        sink(message)
    }
}

/// Guarantees that at most ONE Apple authorization request is in flight.
/// Callers that arrive meanwhile (bounded) share the running request's outcome.
/// Every reply is answered exactly once, because BridgeResult ignores a second answer.
final class AuthorizationCoordinator {
    /// Upper bound on callers waiting for the one running request. Dart sends one at a time,
    /// so this is never reached in normal use.
    static let maxPendingReplies = 4

    // Touched on the main actor only (every method below is @MainActor).
    private var pending: [BridgeResult] = []
    private var running = false

    @MainActor
    func request(reply: BridgeResult, method: String) {
        if running {
            guard pending.count < AuthorizationCoordinator.maxPendingReplies else {
                reply.failure(.internalError, method: method)
                return
            }
            pending.append(reply)
            return
        }

        running = true
        pending = [reply]
        Task { @MainActor in
            let outcome = await AuthorizationService.requestAuthorization()
            self.complete(outcome, method: method)
        }
    }

    @MainActor
    private func complete(_ outcome: AuthorizationService.Outcome, method: String) {
        let replies = pending
        pending = []
        running = false

        for reply in replies {
            switch outcome {
            case .status(let status):
                reply.success(status.rawValue)
            case .failure(let error):
                reply.failure(error, method: method)
            }
        }
    }
}

/// Swift side of the channels sage/screentime and sage/screentime/events.
/// No business logic here: validate, call a service, answer exactly once.
final class ScreenTimeBridge {
    private let methodChannel: FlutterMethodChannel
    private let eventChannel: FlutterEventChannel
    private let eventStream = BridgeEventStream(announcesReady: true)
    private let authorization = AuthorizationCoordinator()

    init(messenger: FlutterBinaryMessenger) {
        methodChannel = FlutterMethodChannel(name: BridgeContract.screenTimeChannel, binaryMessenger: messenger)
        eventChannel = FlutterEventChannel(name: BridgeContract.screenTimeEvents, binaryMessenger: messenger)

        methodChannel.setMethodCallHandler { [weak self] call, result in
            let reply = BridgeResult(result)
            guard let self = self else {
                reply.failure(.internalError)
                return
            }
            self.handle(call, reply)
        }
        eventChannel.setStreamHandler(eventStream)
    }

    private func handle(_ call: FlutterMethodCall, _ reply: BridgeResult) {
        let method = call.method
        BridgeLog.call(method)

        switch method {
        case BridgeContract.ScreenTimeMethod.ping:
            guard BridgeValidation.hasNoArguments(call.arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            let answer: [String: Any] = ["ok": true, "bridgeVersion": BridgeContract.bridgeVersion]
            reply.success(answer)

        case BridgeContract.ScreenTimeMethod.getBridgeInfo:
            guard BridgeValidation.hasNoArguments(call.arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            Task { @MainActor in
                let info: [String: Any] = [
                    "bridgeVersion": BridgeContract.bridgeVersion,
                    "platform": "ios",
                    "osVersion": UIDevice.current.systemVersion,
                    "isSimulator": AuthorizationService.isSimulator,
                    "familyControlsAvailable": AuthorizationService.isFamilyControlsAvailable,
                ]
                reply.success(info)
            }

        case BridgeContract.ScreenTimeMethod.getAuthorizationStatus:
            guard BridgeValidation.hasNoArguments(call.arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            Task { @MainActor in
                switch AuthorizationService.currentStatus() {
                case .status(let status):
                    reply.success(status.rawValue)
                case .failure(let error):
                    reply.failure(error, method: method)
                }
            }

        case BridgeContract.ScreenTimeMethod.requestAuthorization:
            guard BridgeValidation.hasNoArguments(call.arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            // One Apple request at a time. Extra callers share its outcome (bounded).
            Task { @MainActor in
                self.authorization.request(reply: reply, method: method)
            }

        case BridgeContract.ScreenTimeMethod.openSystemSettings:
            guard BridgeValidation.hasNoArguments(call.arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            // The ONLY URL this layer ever opens.
            guard let url = URL(string: UIApplication.openSettingsURLString) else {
                reply.failure(.internalError, method: method)
                return
            }
            Task { @MainActor in
                UIApplication.shared.open(url, options: [:]) { opened in
                    reply.success(opened)
                }
            }

        // saveRules, getRules, readEvents, getRoughUsage: shared storage, handled off the main thread.
        case let name where StorageBridge.shared.handles(name):
            StorageBridge.shared.handle(method: name, arguments: call.arguments, reply: reply)

        // presentActivityPicker, getSelectionSummary, clearSelection: the apps the user picked.
        case let name where SelectionBridge.shared.handles(name):
            SelectionBridge.shared.handle(method: name, arguments: call.arguments, reply: reply)

        case let name where BridgeContract.ScreenTimeMethod.planned.contains(name):
            reply.failure(.notImplemented, method: method)

        default:
            reply.methodNotImplemented()
        }
    }
}
