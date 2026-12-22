import Flutter

/// Creates and RETAINS the bridges. Called from AppDelegate.didInitializeImplicitFlutterEngine,
/// once per Flutter engine.
enum BridgeRegistry {
    private static var screenTimeBridge: ScreenTimeBridge?
    private static var puckBridge: PuckBridge?
    /// TEST-BUILD DEMO (channel sage/demo). Dart only reaches it from the debug screen.
    private static var demoBridge: DemoBridge?

    static func register(with engineBridge: FlutterImplicitEngineBridge) {
        let messenger = engineBridge.applicationRegistrar.messenger()
        screenTimeBridge = ScreenTimeBridge(messenger: messenger)
        puckBridge = PuckBridge(messenger: messenger)
        demoBridge = DemoBridge(messenger: messenger)

        if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SageReportView") {
            registrar.register(ReportViewFactory(), withId: BridgeContract.reportViewType)
        } else {
            BridgeLog.failure("registerReportView", code: BridgeError.internalError.rawValue)
        }

        if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SagePickedAppsView") {
            registrar.register(PickedAppsViewFactory(), withId: BridgeContract.pickedAppsViewType)
        } else {
            BridgeLog.failure("registerPickedAppsView", code: BridgeError.internalError.rawValue)
        }
    }
}
