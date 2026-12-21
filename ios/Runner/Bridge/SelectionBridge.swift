import Foundation

/// Runner-only. Handles the three app-selection methods of the channel sage/screentime:
/// presentActivityPicker, getSelectionSummary, clearSelection.
///
/// ScreenTimeBridge forwards these methods here (same pattern as StorageBridge).
/// Rules: every argument is validated; every call is answered exactly once with a generic BridgeError;
/// Dart receives labels, stars and counts only (SageSelection.summary()), never tokens.
final class SelectionBridge {
    static let shared = SelectionBridge()

    private static let methods: Set<String> = [
        BridgeContract.ScreenTimeMethod.presentActivityPicker,
        BridgeContract.ScreenTimeMethod.getSelectionSummary,
        BridgeContract.ScreenTimeMethod.clearSelection,
    ]

    /// Reading and clearing run off the main thread. Presenting must run on the main thread.
    private let queue = DispatchQueue(label: "app.sage.bridge.selection", qos: .userInitiated)

    private init() {}

    func handles(_ method: String) -> Bool {
        SelectionBridge.methods.contains(method)
    }

    func handle(method: String, arguments: Any?, reply: BridgeResult) {
        switch method {
        case BridgeContract.ScreenTimeMethod.presentActivityPicker:
            guard let request = BridgeValidation.appSetupRequest(arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            Task { @MainActor in
                SelectionBridge.present(request, method: method, reply: reply)
            }

        case BridgeContract.ScreenTimeMethod.getSelectionSummary:
            guard BridgeValidation.hasNoArguments(arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            queue.async {
                do {
                    if let saved = try SageSelectionStore.load() {
                        reply.success(saved.summary())
                    } else {
                        reply.success(NSNull()) // nothing picked yet, or the saved data was unusable
                    }
                } catch is AppGroupError {
                    reply.failure(.unsupportedEnvironment, method: method)
                } catch {
                    reply.failure(.internalError, method: method)
                }
            }

        case BridgeContract.ScreenTimeMethod.clearSelection:
            guard BridgeValidation.hasNoArguments(arguments) else {
                reply.failure(.invalidArgument, method: method)
                return
            }
            queue.async {
                do {
                    try SageSelectionStore.clear()
                    reply.success(true)
                } catch is AppGroupError {
                    reply.failure(.unsupportedEnvironment, method: method)
                } catch {
                    reply.failure(.internalError, method: method)
                }
            }

        default:
            reply.failure(.internalError, method: method)
        }
    }

    @MainActor
    private static func present(_ request: AppSetupRequest, method: String, reply: BridgeResult) {
        guard AuthorizationService.isFamilyControlsAvailable else {
            reply.failure(.unsupportedEnvironment, method: method) // Simulator
            return
        }
        switch AuthorizationService.currentStatus() {
        case .status(.approved):
            break
        case .status:
            reply.failure(.notAuthorized, method: method) // ask for Screen Time access first
            return
        case .failure(let error):
            reply.failure(error, method: method)
            return
        }

        let previous: SageSelection?
        do {
            previous = try SageSelectionStore.load()
        } catch {
            reply.failure(.unsupportedEnvironment, method: method)
            return
        }

        AppSetupPresenter.shared.present(
            previous: previous,
            knownNames: request.knownNames,
            fresh: request.fresh,
            theme: request.theme,
            mode: request.mode
        ) { outcome in
            switch outcome {
            case .saved(let selection):
                reply.success(selection.summary())
            case .cancelled:
                reply.success(NSNull())
            case .failed(let error):
                reply.failure(error, method: method)
            }
        }
    }
}

/// A validated presentActivityPicker request.
struct AppSetupRequest {
    let theme: NativeTheme
    let mode: AppSetupMode
    /// Names used before (cleaned, valid, no duplicates). Shown as quick-fill chips.
    let knownNames: [String]
    /// Start with an empty picker (after Screen Time access was off, the old tokens are void).
    let fresh: Bool
}

extension BridgeValidation {
    /// { "mode": "onboarding" | "settings" | "repick",
    ///   "theme": { bg, card, line, text, sub, gold, ink: ARGB int, dark: bool },
    ///   "knownNames": [String] (optional, ≤ 200 sent, each ≤ 120 characters before cleaning),
    ///   "fresh": Bool (optional, default false) }
    /// An invalid theme is replaced by the default SAGE theme (cosmetic only). Invalid names are dropped.
    /// A wrong mode, wrong types or oversized input are refused.
    static func appSetupRequest(_ arguments: Any?) -> AppSetupRequest? {
        guard let map = arguments as? [String: Any], map.count <= maxEntries,
              let modeRaw = map["mode"] as? String, modeRaw.count <= maxStringLength,
              let mode = AppSetupMode(rawValue: modeRaw) else { return nil }
        let theme = NativeTheme.parse(map["theme"]) ?? NativeTheme.fallback

        var known: [String] = []
        if let raw = map["knownNames"], !(raw is NSNull) {
            guard let list = raw as? [Any], list.count <= 200 else { return nil }
            for value in list {
                guard let name = value as? String, name.count <= 120 else { return nil }
                known.append(name)
            }
        }

        var fresh = false
        if let raw = map["fresh"], !(raw is NSNull) {
            // A Flutter bool arrives as NSNumber; reject numbers that are not real booleans.
            guard let number = raw as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
            fresh = number.boolValue
        }

        return AppSetupRequest(theme: theme, mode: mode, knownNames: AppLabelRules.cleanList(known), fresh: fresh)
    }
}
