import Flutter
import SwiftUI
import UIKit

/// Placeholder shown until the real usage report exists.
struct ReportPlaceholderView: View {
    var body: some View {
        Text("Usage report not built yet")
            .font(.footnote)
            .foregroundColor(.gray)
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Platform view factory for `sage/report`.
final class ReportViewFactory: NSObject, FlutterPlatformViewFactory {
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        // Invalid parameters never crash: they are logged and the same placeholder is shown.
        let request = BridgeValidation.reportRequest(args)
        if request == nil {
            BridgeLog.failure("report", code: BridgeError.invalidArgument.rawValue)
        }
        return ReportPlatformView(frame: frame)
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        FlutterStandardMessageCodec.sharedInstance()
    }
}

final class ReportPlatformView: NSObject, FlutterPlatformView {
    // Kept as a property so the hosting controller is not freed while the view is on screen.
    private let host: UIHostingController<ReportPlaceholderView>

    init(frame: CGRect) {
        host = UIHostingController(rootView: ReportPlaceholderView())
        super.init()
        host.view.frame = frame
        host.view.backgroundColor = .clear
    }

    func view() -> UIView {
        host.view
    }
}