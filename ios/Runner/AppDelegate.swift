import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Bluetooth: if iOS relaunched SAGE for a puck event, or a puck was paired before, create the
    // Bluetooth central NOW (before Flutter), so iOS can hand back the restored connection.
    // Never on a first launch without a puck, so no Bluetooth prompt appears until "Connect puck".
    if launchOptions?[.bluetoothCentrals] != nil || PuckCentral.hasSavedPuck {
      PuckCentral.shared.start()
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    BridgeRegistry.register(with: engineBridge)
  }
}
