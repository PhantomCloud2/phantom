import Foundation
import Combine
import NetworkExtension

enum VPNManagerAlertType: String {
    case RequestVPNPermission
    case RequestNotificationPermission
    case EmptyConfiguration
    case StartCommandServer
    case CreateService
    case StartService
}

struct VPNManagerAlert {
    let alert: VPNManagerAlertType?
    let message: String?
}

class VPNManager: ObservableObject {
    // MARK: - Properties
    static let shared = VPNManager()
    
    private var cancelBag = Set<AnyCancellable>()
    private var observer: NSObjectProtocol?
    private var manager = NEVPNManager.shared()
    private var loaded = false
    
    @Published private(set) var state: NEVPNStatus = .invalid
    @Published private(set) var alert = VPNManagerAlert(alert: nil, message: nil)
    
    private var _connectTime: Date?
    private var connectTime: Date? {
        get {
            if let _connectTime { return _connectTime }
            guard let interval = UserDefaults(suiteName: FilePath.groupName)?.value(forKey: "SingBoxConnectTime") as? TimeInterval else {
                return nil
            }
            return Date(timeIntervalSince1970: interval)
        }
        set {
            UserDefaults(suiteName: FilePath.groupName)?.set(newValue?.timeIntervalSince1970, forKey: "SingBoxConnectTime")
            _connectTime = newValue
        }
    }
    
    // MARK: - Initialization
    private init() {
        setupObserver()
    }
    
    deinit {
        cleanup()
    }
    
    // MARK: - Public Methods
    func setup() async throws {
        loaded = true
        try await loadVPNPreference()
    }
    
    func reset() {
        loaded = false
        if state != .disconnected && state != .invalid {
            disconnect()
        }
        resetManager()
    }
    
    func connect(
        with config: String,
        disableMemoryLimit: Bool = false,
        heartbeatUrl: String? = nil,
        heartbeatToken: String? = nil,
        heartbeatMachineId: String? = nil,
        heartbeatInterval: Int? = nil
    ) async throws {
        guard state == .disconnected else { return }
        try await enableVPNManager()
        try startVPNTunnel(
            config: config,
            disableMemoryLimit: disableMemoryLimit,
            heartbeatUrl: heartbeatUrl,
            heartbeatToken: heartbeatToken,
            heartbeatMachineId: heartbeatMachineId,
            heartbeatInterval: heartbeatInterval
        )
        connectTime = .now
    }
    
    func disconnect() {
        guard state == .connected else { return }
        manager.connection.stopVPNTunnel()
    }

    func sendProviderReload(config: String) async throws {
        guard state == .connected,
              let session = manager.connection as? NETunnelProviderSession else {
            throw NSError(
                domain: "VPNManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "VPN session unavailable"]
            )
        }
        let payload = try JSONSerialization.data(withJSONObject: [
            "action": "reload",
            "config": config,
        ])
        let reply: Data? = try await withCheckedThrowingContinuation { continuation in
            do {
                try session.sendProviderMessage(payload) { response in
                    continuation.resume(returning: response)
                }
            } catch {
                continuation.resume(throwing: error)
            }
        }
        guard String(data: reply ?? Data(), encoding: .utf8) == "ok" else {
            throw NSError(
                domain: "VPNManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Provider in-place reload failed"]
            )
        }
    }
    
    // MARK: - Private Methods
    private func setupObserver() {
        observer = NotificationCenter.default.addObserver(forName: .NEVPNStatusDidChange, object: nil, queue: nil) { [weak self] notification in
            guard let connection = notification.object as? NEVPNConnection else { return }
            self?.state = connection.status
        }

        // 冷启动时主动加载已存在的 VPN 配置并同步真实状态。
        // 否则在用户点击连接触发 setup() 之前，state 会一直停留在 .invalid，
        // 导致 App 被划掉后重新进入时 UI 误判为"未连接"（隧道进程实际仍在运行）。
        Task { [weak self] in
            guard let self = self else { return }
            do {
                let managers = try await NETunnelProviderManager.loadAllFromPreferences()
                if let first = managers.first {
                    await MainActor.run {
                        self.manager = first
                        self.state = first.connection.status
                    }
                }
            } catch {
                NSLog("[VPNManager] initial load preferences failed: \(error)")
            }
        }
    }
    
    private func cleanup() {
        if let observer = observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    
    private func loadVPNPreference() async throws {
        let managers = try await NETunnelProviderManager.loadAllFromPreferences()
        if let manager = managers.first {
            self.manager = manager
            await MainActor.run { self.state = manager.connection.status }
        } else {
            try await createNewManager()
        }
    }
    
    private func createNewManager() async throws {
        let newManager = NETunnelProviderManager()
        let proto = NETunnelProviderProtocol()
        proto.providerBundleIdentifier = Bundle.main.baseBundleIdentifier + ".PacketTunnel"
        proto.serverAddress = "localhost"
        if #available(iOS 14.2, *) {
            proto.excludeLocalNetworks = true
        }
        newManager.protocolConfiguration = proto
        newManager.localizedDescription = "Phantom"
        try await newManager.saveToPreferences()
        try await newManager.loadFromPreferences()
        self.manager = newManager
        await MainActor.run { self.state = newManager.connection.status }
    }
    
    private func enableVPNManager() async throws {
        if #available(iOS 14.2, *), let proto = manager.protocolConfiguration {
            proto.excludeLocalNetworks = true
        }
        manager.isEnabled = true
        try await manager.saveToPreferences()
        try await manager.loadFromPreferences()
    }
    
    private func resetManager() {
        $state.filter { $0 == .disconnected || $0 == .invalid }
            .first()
            .sink { [weak self] _ in
                Task {
                    await self?.performManagerReset()
                }
            }
            .store(in: &cancelBag)
    }
    
    private func performManagerReset() async {
        self.manager = .shared()
        do {
            let managers = try await NETunnelProviderManager.loadAllFromPreferences()
            for manager in managers {
                try await manager.removeFromPreferences()
            }
            try await self.loadVPNPreference()
        } catch {
            print(error.localizedDescription)
        }
    }
    
    private func startVPNTunnel(
        config: String,
        disableMemoryLimit: Bool,
        heartbeatUrl: String? = nil,
        heartbeatToken: String? = nil,
        heartbeatMachineId: String? = nil,
        heartbeatInterval: Int? = nil
    ) throws {
        var options: [String: NSObject] = [
            "Config": config as NSString,
            "DisableMemoryLimit": (disableMemoryLimit ? "YES" : "NO") as NSString,
        ]
        if let heartbeatUrl = heartbeatUrl, !heartbeatUrl.isEmpty {
            options["HeartbeatUrl"] = heartbeatUrl as NSString
        }
        if let heartbeatToken = heartbeatToken, !heartbeatToken.isEmpty {
            options["HeartbeatToken"] = heartbeatToken as NSString
        }
        if let heartbeatMachineId = heartbeatMachineId, !heartbeatMachineId.isEmpty {
            options["HeartbeatMachineId"] = heartbeatMachineId as NSString
        }
        if let heartbeatInterval = heartbeatInterval {
            options["HeartbeatInterval"] = NSNumber(value: heartbeatInterval)
        }
        try manager.connection.startVPNTunnel(options: options)
    }
}
