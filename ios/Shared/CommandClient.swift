import Foundation
import Libcore

public class CommandClient: ObservableObject {
    public enum ConnectionType {
        case status
        case groups
        case log
        case groupsInfoOnly
    }
    
    // MARK: - Properties
    private let connectionType: ConnectionType
    private let logMaxLines: Int
    private var commandClient: LibboxCommandClient?
    private var connectTask: Task<Void, Error>?
    
    @Published public var isConnected: Bool
    @Published public var status: LibboxStatusMessage?
    @Published public var groups: [SBGroup]?
    @Published public var logList: [String]
    
    // MARK: - Initialization
    public init(_ connectionType: ConnectionType, logMaxLines: Int = 300) {
        self.connectionType = connectionType
        self.logMaxLines = logMaxLines
        self.logList = []
        self.isConnected = false
    }
    
    // MARK: - Public Methods
    public func connect() {
        guard !isConnected else { return }
        connectTask?.cancel()
        connectTask = Task { await connect0() }
    }
    
    public func disconnect() {
        connectTask?.cancel()
        connectTask = nil
        do {
            try commandClient?.disconnect()
        } catch {
            print("Error disconnecting: \(error)")
        }
        commandClient = nil
    }
    
    // MARK: - Private Methods
    private nonisolated func connect0() async {
        let clientOptions = configureClientOptions()
        let client = LibboxNewCommandClient(clientHandler(self), clientOptions)!
        
        do {
            try await withTaskCancellationHandler {
                try await attemptConnection(client)
            } onCancel: {
                try? client.disconnect()
            }
        } catch {
            try? client.disconnect()
        }
    }
    
    private nonisolated func configureClientOptions() -> LibboxCommandClientOptions {
        let options = LibboxCommandClientOptions()
        options.addCommand(commandForConnectionType())
        options.statusInterval = Int64(2 * NSEC_PER_SEC)
        return options
    }
    
    private nonisolated func commandForConnectionType() -> Int32 {
        switch connectionType {
        case .status: return LibboxCommandStatus
        case .groups: return LibboxCommandGroup
        case .log: return LibboxCommandLog
        case .groupsInfoOnly: return LibboxCommandGroup
        }
    }
    
    private nonisolated func attemptConnection(_ client: LibboxCommandClient) async throws {
        // v1.14.4 LibboxCommandClient.connect() internally handles retry dial attempts.
        try Task.checkCancellation()
        try client.connect()
        try await MainActor.run {
            guard !Task.isCancelled else {
                throw CancellationError()
            }
            commandClient = client
        }
    }
}

// MARK: - ClientHandler
extension CommandClient {
    private class clientHandler: NSObject, LibboxCommandClientHandlerProtocol {
        private weak var commandClient: CommandClient?
        
        init(_ commandClient: CommandClient) {
            self.commandClient = commandClient
        }
        
        func connected() {
            DispatchQueue.main.async { [weak self] in
                guard let client = self?.commandClient else { return }
                if client.connectionType == .log {
                    client.logList = []
                }
                client.isConnected = true
            }
        }
        
        func disconnected(_: String?) {
            DispatchQueue.main.async { [weak self] in
                self?.commandClient?.isConnected = false
            }
        }
        
        func clearLogs() {
            DispatchQueue.main.async { [weak self] in
                self?.commandClient?.logList.removeAll()
            }
        }
        
        func writeLogs(_ messageList: (any LibboxLogIteratorProtocol)?) {
            guard let messageList else {
                return
            }
            DispatchQueue.main.async { [weak self] in
                guard let client = self?.commandClient else { return }
                var newLogList = client.logList
                while messageList.hasNext() {
                    if let entry = messageList.next() {
                        newLogList.append(entry.message)
                    }
                }
                if newLogList.count >= client.logMaxLines {
                    newLogList.removeSubrange(0 ... newLogList.count - client.logMaxLines)
                }
                client.logList = newLogList
            }
        }
        
        func writeStatus(_ message: LibboxStatusMessage?) {
            DispatchQueue.main.async { [weak self] in
                self?.commandClient?.status = message
            }
        }
        
        func writeGroups(_ groups: LibboxOutboundGroupIteratorProtocol?) {
            guard let groups = groups else { return }
            let sbGroups = processGroups(groups)
            DispatchQueue.main.async { [weak self] in
                self?.commandClient?.groups = sbGroups
            }
        }
        
        private func processGroups(_ groups: LibboxOutboundGroupIteratorProtocol) -> [SBGroup] {
            var sbGroups = [SBGroup]()
            while groups.hasNext() {
                guard let group = groups.next() else { continue }
                sbGroups.append(SBGroup(tag: group.tag,
                                        type: group.type,
                                        selected: group.selected,
                                        items: processGroupItems(group.getItems())))
            }
            return sbGroups
        }
        
        private func processGroupItems(_ groupItems: LibboxOutboundGroupItemIteratorProtocol?) -> [SBItem] {
            var items = [SBItem]()
            while groupItems?.hasNext() ?? false {
                guard let item = groupItems?.next() else { continue }
                items.append(SBItem(tag: item.tag,
                                    type: item.type,
                                    urlTestDelay: Int(item.urlTestDelay)))
            }
            return items
        }
        
        func initializeClashMode(_ modeList: LibboxStringIteratorProtocol?, currentMode: String?) {}
        
        func updateClashMode(_ newMode: String?) {}
        
        func setDefaultLogLevel(_ level: Int32) {}
        
        func writeOutbounds(_ message: (any LibboxOutboundGroupItemIteratorProtocol)?) {}
        
        func write(_ events: LibboxConnectionEvents?) {}
    }
}
