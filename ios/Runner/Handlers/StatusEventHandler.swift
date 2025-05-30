import Foundation
import Flutter
import Combine

public class StatusEventHandler: NSObject, FlutterPlugin, FlutterStreamHandler {
    static let name = "\(Bundle.main.serviceIdentifier)/service.status"
    
    private var channel: FlutterEventChannel?
    private var cancellable: AnyCancellable?
    
    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = StatusEventHandler()
        instance.channel = FlutterEventChannel(name: Self.name,
                                               binaryMessenger: registrar.messenger(),
                                               codec: FlutterJSONMethodCodec.sharedInstance())
        instance.channel?.setStreamHandler(instance)
    }
    
    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        cancellable = VPNManager.shared.$state
            .map { status -> [String: String] in
                let statusString: String
                switch status {
                case .reasserting, .connecting:
                    statusString = "Starting"
                case .connected:
                    statusString = "Started"
                case .disconnecting:
                    statusString = "Stopping"
                case .disconnected, .invalid:
                    statusString = "Stopped"
                @unknown default:
                    statusString = "Stopped"
                }
                return ["status": statusString]
            }
            .sink { events($0) }
        return nil
    }
    
    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        cancellable?.cancel()
        cancellable = nil
        return nil
    }
}
