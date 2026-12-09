import Foundation
import FamilyControls

/// The only real Apple call in this step: read and request Screen Time permission.
/// This layer requests the plain Family Controls capability only. It never requests the separate
/// "app and website usage" entitlement, and it never exposes tokens or usage data.
/// The minimum deployment target is iOS 18.4, so there is no older-OS branch here.
enum AuthorizationService {
    enum Status: String {
        case notDetermined
        case denied
        case approved
        case unsupported
    }

    /// Either a permission state that Dart may show, or an error from the agreed error codes.
    enum Outcome {
        case status(Status)
        case failure(BridgeError)
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    /// True when this device can run the Screen Time APIs at all (not a Simulator).
    /// It does NOT mean the app has the entitlement or the user's permission.
    static var isFamilyControlsAvailable: Bool {
        !isSimulator
    }

    /// Reads the current state. A status this build does not recognise is never treated as approval:
    /// it is reported as E_INTERNAL.
    @MainActor
    static func currentStatus() -> Outcome {
        guard isFamilyControlsAvailable else { return .status(.unsupported) }

        let reported = AuthorizationCenter.shared.authorizationStatus
        if reported == .notDetermined { return .status(.notDetermined) }
        if reported == .denied { return .status(.denied) }
        if reported == .approved { return .status(.approved) }

        BridgeLog.authorizationFailure(errorType: "unrecognizedStatus")
        return .failure(.internalError)
    }

    /// Shows Apple's Screen Time sheet when needed.
    /// A cancellation or denial is a normal result. Unexpected failures use the agreed error codes.
    @MainActor
    static func requestAuthorization() async -> Outcome {
        guard isFamilyControlsAvailable else { return .status(.unsupported) }

        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
        } catch {
            return classify(error)
        }
        return currentStatus()
    }

    /// Maps the documented FamilyControlsError cases to outcomes. Only fixed labels are logged,
    /// never an error description.
    @MainActor
    private static func classify(_ error: Error) -> Outcome {
        guard let known = error as? FamilyControlsError else {
            BridgeLog.authorizationFailure(errorType: "unexpectedError")
            return .failure(.internalError)
        }

        switch known {
        case .authorizationCanceled:
            // Ordinary: the person cancelled or did not approve. Report what the system says.
            return currentStatus()

        case .restricted:
            BridgeLog.authorizationFailure(errorType: "restricted")
            return .failure(.notAuthorized)

        case .authorizationConflict:
            BridgeLog.authorizationFailure(errorType: "authorizationConflict")
            return .failure(.notAuthorized)

        case .invalidAccountType:
            BridgeLog.authorizationFailure(errorType: "invalidAccountType")
            return .failure(.unsupportedEnvironment)

        case .authenticationMethodUnavailable:
            BridgeLog.authorizationFailure(errorType: "authenticationMethodUnavailable")
            return .failure(.unsupportedEnvironment)

        case .networkError:
            BridgeLog.authorizationFailure(errorType: "networkError")
            return .failure(.internalError)

        case .unavailable:
            BridgeLog.authorizationFailure(errorType: "unavailable")
            return .failure(.internalError)

        case .invalidArgument:
            BridgeLog.authorizationFailure(errorType: "invalidArgument")
            return .failure(.internalError)

        @unknown default:
            BridgeLog.authorizationFailure(errorType: "unknownFamilyControlsError")
            return .failure(.internalError)
        }
    }
}