import UIKit
import Flutter
import Libcore

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    
    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        setupFileManager()
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }
    
    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
        registerHandlers(with: engineBridge.pluginRegistry)
    }
    
    func setupFileManager() {
        try? FileManager.default.createDirectory(at: FilePath.workingDirectory, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: FilePath.cacheDirectory, withIntermediateDirectories: true)
        FileManager.default.changeCurrentDirectoryPath(FilePath.sharedDirectory.path)

        let options = LibboxSetupOptions()
        options.basePath = FilePath.sharedDirectory.relativePath
        options.workingPath = FilePath.workingDirectory.relativePath
        options.tempPath = FilePath.cacheDirectory.relativePath
        options.crashReportSource = "App"
        var error: NSError?
        LibboxSetup(options, &error)
    }
    
    func registerHandlers(with registry: FlutterPluginRegistry) {
        MethodHandler.register(with: registry.registrar(forPlugin: MethodHandler.name)!)
        PlatformMethodHandler.register(with: registry.registrar(forPlugin: PlatformMethodHandler.name)!)
        StatusEventHandler.register(with: registry.registrar(forPlugin: StatusEventHandler.name)!)
        AlertsEventHandler.register(with: registry.registrar(forPlugin: AlertsEventHandler.name)!)
        LogsEventHandler.register(with: registry.registrar(forPlugin: LogsEventHandler.name)!)
        GroupsEventHandler.register(with: registry.registrar(forPlugin: GroupsEventHandler.name)!)
        ActiveGroupsEventHandler.register(with: registry.registrar(forPlugin: ActiveGroupsEventHandler.name)!)
        StatsEventHandler.register(with: registry.registrar(forPlugin: StatsEventHandler.name)!)
    }
}

