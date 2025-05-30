import Foundation
import Combine
import Libcore

public class ActiveGroupsEventHandler: NSObject, FlutterPlugin, FlutterStreamHandler {
    
    static let name = "\(Bundle.main.serviceIdentifier)/active-groups"
    private var commandClient: CommandClient?
    private var channel: FlutterEventChannel?
    private var events: FlutterEventSink?
    private var cancellable: AnyCancellable?
    
    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = ActiveGroupsEventHandler()
        instance.channel = FlutterEventChannel(name: Self.name,
                                               binaryMessenger: registrar.messenger())
        instance.channel?.setStreamHandler(instance)
    }
    
    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        FileManager.default.changeCurrentDirectoryPath(FilePath.sharedDirectory.path)
        self.events = events
        commandClient = CommandClient(.groupsInfoOnly)
        commandClient?.connect()
        cancellable = commandClient?.$groups.sink { [weak self] sbGroups in
            self?.writeGroups(sbGroups)
        }
        return nil
    }
    
    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        commandClient?.disconnect()
        cancellable?.cancel()
        events = nil
        return nil
    }
    
    private func writeGroups(_ sbGroups: [SBGroup]?) {
        guard let sbGroups = sbGroups else { return }
        
        DispatchQueue.global().async { [weak self] in
            if let groupsData = try? JSONEncoder().encode(sbGroups),
               let groupsString = String(data: groupsData, encoding: .utf8) {
                DispatchQueue.main.async {
                    self?.events?(groupsString)
                }
            }
        }
    }
}
