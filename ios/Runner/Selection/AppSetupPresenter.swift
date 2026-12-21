import SwiftUI
import UIKit

/// Shows the app-setup sheet over the Flutter screen. Main thread only.
///
/// Guarantees:
/// - at most one sheet at a time (a second request while one is open fails instead of stacking sheets);
/// - the completion is called exactly once, after the sheet has finished closing;
/// - the sheet can't be swiped away (isModalInPresentation), so it only ends through Cancel or Save
///   and the caller always gets an answer.
@MainActor
final class AppSetupPresenter {
    static let shared = AppSetupPresenter()

    enum Outcome {
        case saved(SageSelection)
        case cancelled
        case failed(BridgeError)
    }

    private var host: UIViewController?

    private init() {}

    var isPresenting: Bool { host != nil }

    func present(
        previous: SageSelection?,
        knownNames: [String],
        fresh: Bool,
        theme: NativeTheme,
        mode: AppSetupMode,
        completion: @escaping (Outcome) -> Void
    ) {
        guard host == nil else {
            completion(.failed(.internalError))
            return
        }
        guard let top = AppSetupPresenter.topViewController() else {
            completion(.failed(.unsupportedEnvironment))
            return
        }

        let model = AppSetupModel(previous: previous, knownNames: knownNames, fresh: fresh)
        let once = Once()

        let finish: (Outcome) -> Void = { [weak self] outcome in
            guard once.claim() else { return }
            let controller = self?.host
            self?.host = nil
            if let controller {
                controller.dismiss(animated: true) { completion(outcome) }
            } else {
                completion(outcome)
            }
        }

        let view = AppSetupView(
            model: model,
            theme: theme,
            mode: mode,
            onCancel: { finish(.cancelled) },
            onDone: { selection in
                do {
                    try SageSelectionStore.save(selection)
                    finish(.saved(selection))
                    return true
                } catch is AppGroupError {
                    // The App Group itself is missing: retrying can't help, so close with an error.
                    finish(.failed(.unsupportedEnvironment))
                    return true
                } catch {
                    BridgeLog.failure("appSetupSave", code: BridgeError.internalError.rawValue)
                    return false // stay open; the sheet shows "Couldn't save"
                }
            })

        let controller = UIHostingController(rootView: view)
        controller.isModalInPresentation = true
        controller.modalPresentationStyle = .pageSheet
        controller.view.backgroundColor = UIColor(theme.bg)
        host = controller
        top.present(controller, animated: true)
    }

    /// The front-most view controller of the key window, or nil when there is none (for example while
    /// the app is still launching or in the background).
    private static func topViewController() -> UIViewController? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
        var top = window?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}

/// A flag that can be claimed exactly once. Used on the main thread only.
private final class Once {
    private var used = false

    func claim() -> Bool {
        guard !used else { return false }
        used = true
        return true
    }
}
