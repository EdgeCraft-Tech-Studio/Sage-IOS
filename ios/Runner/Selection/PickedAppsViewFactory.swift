import FamilyControls
import Flutter
import ManagedSettings
import SwiftUI
import UIKit

// Platform view `sage/pickedApps`: the apps the user picked, each with Apple's real app icon,
// the name the user gave it and the star.
//
// Why a native view: Apple only lets SwiftUI draw an app's icon from its token (`Label(token)`).
// The icon is drawn by iOS itself; SAGE's code (Swift or Flutter) never receives the icon or the real
// app name. So the list is drawn here and Flutter only reserves the space (rows × rowHeight).
// The view is display-only: it never sends anything back to Flutter.

/// Creation parameters: { "theme": { bg, card, line, text, sub, gold, ink: ARGB int, dark: bool },
///                        "rowHeight": number 40...80 }
struct PickedAppsRequest {
    let theme: NativeTheme
    let rowHeight: CGFloat

    static let defaultRowHeight: CGFloat = 52

    /// Never fails: anything invalid falls back to the SAGE theme and the default row height.
    static func parse(_ arguments: Any?) -> PickedAppsRequest {
        let map = arguments as? [String: Any]
        let theme = NativeTheme.parse(map?["theme"]) ?? NativeTheme.fallback
        var height = defaultRowHeight
        if let number = map?["rowHeight"] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
            let value = CGFloat(number.doubleValue)
            if value.isFinite, value >= 40, value <= 80 { height = value }
        }
        return PickedAppsRequest(theme: theme, rowHeight: height)
    }
}

final class PickedAppsViewFactory: NSObject, FlutterPlatformViewFactory {
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
        let request = PickedAppsRequest.parse(args)
        // Small read from the App Group. A missing App Group or no saved picks shows an empty list.
        let items = (try? SageSelectionStore.load())?.items ?? []
        return PickedAppsPlatformView(frame: frame, items: items, request: request)
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        FlutterStandardMessageCodec.sharedInstance()
    }
}

final class PickedAppsPlatformView: NSObject, FlutterPlatformView {
    // Kept as a property so the hosting controller is not freed while the view is on screen.
    private let host: UIHostingController<PickedAppsList>

    init(frame: CGRect, items: [SageSelection.Item], request: PickedAppsRequest) {
        host = UIHostingController(rootView: PickedAppsList(
            items: Array(items.prefix(AppLabelRules.maxItems)),
            theme: request.theme,
            rowHeight: request.rowHeight))
        super.init()
        host.view.frame = frame
        host.view.backgroundColor = .clear
        host.view.isUserInteractionEnabled = false // display only; Flutter keeps scrolling
    }

    func view() -> UIView {
        host.view
    }
}

/// One row per picked item: icon · user's name · star. Rows have a fixed height so Flutter can size
/// the view exactly (items × rowHeight).
struct PickedAppsList: View {
    let items: [SageSelection.Item]
    let theme: NativeTheme
    let rowHeight: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(spacing: 12) {
                    PickedIcon(item: item, theme: theme)
                        .frame(width: 30, height: 30)
                    Text(item.label.isEmpty ? "Needs a name" : item.label)
                        .font(.system(size: 15, weight: item.label.isEmpty ? .regular : .semibold))
                        .italic(item.label.isEmpty)
                        .foregroundColor(item.label.isEmpty ? theme.sub : theme.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 8)
                    if item.starred {
                        Image(systemName: "star.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(theme.gold)
                            .accessibilityLabel("Starred")
                    }
                }
                .frame(height: rowHeight)
                .overlay(alignment: .bottom) {
                    if index < items.count - 1 {
                        Rectangle().fill(theme.line).frame(height: 1)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.clear)
        .preferredColorScheme(theme.dark ? .dark : .light)
    }
}

/// Apple's icon for the token (drawn by iOS), or a neutral symbol when there is no token.
private struct PickedIcon: View {
    let item: SageSelection.Item
    let theme: NativeTheme

    var body: some View {
        Group {
            switch item.kind {
            case .app:
                if let token = item.app { Label(token).labelStyle(.iconOnly) } else { fallback("app.fill") }
            case .category:
                if let token = item.category { Label(token).labelStyle(.iconOnly) } else { fallback("square.grid.2x2.fill") }
            case .site:
                if let token = item.site { Label(token).labelStyle(.iconOnly) } else { fallback("globe") }
            }
        }
        .font(.system(size: 24))
    }

    private func fallback(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 18, weight: .semibold))
            .foregroundColor(theme.sub)
    }
}
