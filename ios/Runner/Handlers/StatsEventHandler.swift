import Foundation
import Flutter
import Combine
import Libcore

public class StatsEventHandler: NSObject, FlutterPlugin, FlutterStreamHandler {
    
    static let name = "\(Bundle.main.serviceIdentifier)/stats"
    
    private var commandClient: CommandClient?
    private var channel: FlutterEventChannel?
    private var eventSink: FlutterEventSink?
    private var cancellable: AnyCancellable?
    
    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = StatsEventHandler()
        instance.channel = FlutterEventChannel(name: Self.name,
                                               binaryMessenger: registrar.messenger(),
                                               codec: FlutterJSONMethodCodec.sharedInstance())
        instance.channel?.setStreamHandler(instance)
    }
    
    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        FileManager.default.changeCurrentDirectoryPath(FilePath.sharedDirectory.path)
        self.eventSink = events
        commandClient = CommandClient(.status)
        commandClient?.connect()
        cancellable = commandClient?.$status
            .compactMap { [weak self] in self?.createStatusData($0) }
            .sink { [weak self] in self?.eventSink?($0) }
        return nil
    }
    
    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        cleanUp()
        return nil
    }
    
    private func cleanUp() {
        commandClient?.disconnect()
        cancellable?.cancel()
        eventSink = nil
    }
    
    private func createStatusData(_ message: LibboxStatusMessage?) -> [String: Any]? {
        guard let message = message else { return nil }
        
        return [
            "connections-in": message.connectionsIn,
            "connections-out": message.connectionsOut,
            "uplink": message.uplink,
            "downlink": message.downlink,
            "uplink-total": message.uplinkTotal,
            "downlink-total": message.downlinkTotal
        ]
    }
}
