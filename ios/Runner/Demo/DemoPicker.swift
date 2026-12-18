import FamilyControls
import SwiftUI
import UIKit

/// TEST-BUILD DEMO. Apple's app picker (FamilyActivityPicker) in a sheet with Cancel and Done.
/// SAGE never sees app names: the selection holds opaque tokens, saved only in the App Group.
struct DemoPickerView: View {
    @State var selection: FamilyActivitySelection
    let onFinish: (FamilyActivitySelection?) -> Void

    var body: some View {
        NavigationStack {
            FamilyActivityPicker(selection: $selection)
                .navigationTitle("Pick apps")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { onFinish(nil) }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { onFinish(selection) }
                    }
                }
        }
    }
}

enum DemoPicker {
    /// Shows the picker over the Flutter screen. `completion` is called exactly once, on the main thread:
    /// with the new selection (Done), nil (Cancel), or nil when there is no screen to show it on.
    @MainActor
    static func present(current: FamilyActivitySelection, completion: @escaping (FamilyActivitySelection?) -> Void) {
        guard let top = topViewController() else {
            completion(nil)
            return
        }
        var host: UIHostingController<DemoPickerView>?
        let view = DemoPickerView(selection: current) { result in
            host?.dismiss(animated: true)
            host = nil
            completion(result)
        }
        let controller = UIHostingController(rootView: view)
        controller.isModalInPresentation = true // no swipe-to-dismiss: the user must press Cancel or Done
        host = controller
        top.present(controller, animated: true)
    }

    @MainActor
    private static func topViewController() -> UIViewController? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
        var top = window?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
