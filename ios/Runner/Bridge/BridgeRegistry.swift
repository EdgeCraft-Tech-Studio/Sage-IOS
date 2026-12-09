import Flutter

/// Creates and RETAINS the bridges. Called from AppDelegate.didInitializeImplicitFlutterEngine,
/// once per Flutter engine.
enum BridgeRegistry {
    private static var screenTimeBridge: ScreenTimeBridge?
    private static var puckBridge: PuckBridge?

    static func register(with engineBridge: FlutterImplicitEngineBridge) {
        let messenger = engineBridge.applicationRegistrar.messenger()
        screenTimeBridge = ScreenTimeBridge(messenger: messenger)
        puckBridge = PuckBridge(messenger: messenger)

        if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SageReportView") {
            registrar.register(ReportViewFactory(), withId: BridgeContract.reportViewType)
        } else {
            BridgeLog.failure("registerReportView", code: BridgeError.internalError.rawValue)
        }
    }
}