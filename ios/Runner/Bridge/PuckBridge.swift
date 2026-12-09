import Flutter
import Foundation

/// Swift side of the channels sage/puck and sage/puck/events. STUB: only getState answers.
final class PuckBridge {
    private let methodChannel: FlutterMethodChannel
    private let eventChannel: FlutterEventChannel
    private let eventStream = BridgeEventStream(readyType: nil) // emits nothing yet, but listen and cancel work

    init(messenger: FlutterBinaryMessenger) {
        methodChannel = FlutterMethodChannel(name: BridgeContract.puckChannel, binaryMessenger: messenger)
        eventChannel = FlutterEventChannel(name: BridgeContract.puckEvents, binaryMessenger: messenger)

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
        case BridgeContract.PuckMethod.getState:
            guard BridgeValidation.hasNoArguments(call.arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            let state: [String: Any] = [
                "connected": false,
                "battery": NSNull(),
                "firmware": NSNull(),
                "mode": NSNull(),
                "docked": NSNull(),
            ]
            reply.success(state)

        case let name where BridgeContract.PuckMethod.planned.contains(name):
            reply.failure(.notImplemented, method: method)

        default:
            reply.methodNotImplemented()
        }
    }
}