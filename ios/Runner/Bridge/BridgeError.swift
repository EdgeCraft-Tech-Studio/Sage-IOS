import Flutter
import Foundation

/// Stable error codes sent to Dart as FlutterError.code. Messages are short and generic on purpose.
enum BridgeError: String {
    case notImplemented = "E_NOT_IMPLEMENTED"
    case invalidArgument = "E_INVALID_ARGUMENT"
    case unsupportedOS = "E_UNSUPPORTED_OS"
    case unsupportedEnvironment = "E_UNSUPPORTED_ENVIRONMENT"
    case notAuthorized = "E_NOT_AUTHORIZED"
    case internalError = "E_INTERNAL"

    var message: String {
        switch self {
        case .notImplemented: return "Not implemented."
        case .invalidArgument: return "Invalid argument."
        case .unsupportedOS: return "Unsupported iOS version."
        case .unsupportedEnvironment: return "Unsupported environment."
        case .notAuthorized: return "Not authorized."
        case .internalError: return "Internal error."
        }
    }

    var flutterError: FlutterError {
        FlutterError(code: rawValue, message: message, details: nil)
    }
}

/// Wraps Flutter's result callback so it is called exactly once, on the main thread,
/// no matter how many code paths try to answer.
final class BridgeResult {
    private let callback: FlutterResult
    private let lock = NSLock()
    private var finished = false

    init(_ callback: @escaping FlutterResult) {
        self.callback = callback
    }

    func success(_ value: Any?) {
        finish(value)
    }

    func failure(_ error: BridgeError, method: String? = nil) {
        if let method = method {
            BridgeLog.failure(method, code: error.rawValue)
        }
        finish(error.flutterError)
    }

    func methodNotImplemented() {
        finish(FlutterMethodNotImplemented)
    }

    private func finish(_ value: Any?) {
        lock.lock()
        let alreadyFinished = finished
        finished = true
        lock.unlock()
        guard !alreadyFinished else { return }

        let callback = self.callback
        if Thread.isMainThread {
            callback(value)
        } else {
            DispatchQueue.main.async { callback(value) }
        }
    }
}