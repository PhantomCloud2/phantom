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
    private var timer: Timer?
    private var readingWS = false
    
    @Published private(set) var state: NEVPNStatus = .invalid
    @Published private(set) var alert = VPNManagerAlert(alert: nil, message: nil)
    @Published private(set) var upload: Int64 = 0
    @Published private(set) var download: Int64 = 0
    @Published private(set) var elapsedTime: TimeInterval = 0
    @Published var isConnectedToAnyVPN = false
    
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
        setupTimer()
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
        await resetStats()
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
    
    private func setupTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.updateStats()
            self.elapsedTime = -1 * (self.connectTime?.timeIntervalSinceNow ?? 0)
        }
    }
    
    private func cleanup() {
        if let observer = observer {
            NotificationCenter.default.removeObserver(observer)
        }
        timer?.invalidate()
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
        newManager.protocolConfiguration = proto
        newManager.localizedDescription = "Phantom"
        try await newManager.saveToPreferences()
        try await newManager.loadFromPreferences()
        self.manager = newManager
        await MainActor.run { self.state = newManager.connection.status }
    }
    
    private func enableVPNManager() async throws {
        manager.isEnabled = true
        try await manager.saveToPreferences()
        try await manager.loadFromPreferences()
    }
    
    @MainActor private func resetStats() {
        upload = 0
        download = 0
    }
    
    private func updateStats() {
        let isAnyVPNConnected = checkAnyVPNConnected()
        if isConnectedToAnyVPN != isAnyVPNConnected {
            isConnectedToAnyVPN = isAnyVPNConnected
        }
        guard state == .connected, let connection = manager.connection as? NETunnelProviderSession else { return }
        fetchStats(from: connection)
    }
    
    private func checkAnyVPNConnected() -> Bool {
        guard let cfDict = CFNetworkCopySystemProxySettings() else { return false }
        let nsDict = cfDict.takeRetainedValue() as NSDictionary
        guard let keys = nsDict["__SCOPED__"] as? NSDictionary else { return false }
        return keys.allKeys.contains { key in
            guard let key = key as? String else { return false }
            return key == "tap" || key == "tun" || key == "ppp" || key == "ipsec" || key == "ipsec0" || key.starts(with: "utun")
        }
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
    
    private func fetchStats(from connection: NETunnelProviderSession) {
        do {
            try connection.sendProviderMessage("stats".data(using: .utf8)!) { [weak self] response in
                guard let response = response,
                      let responseString = String(data: response, encoding: .utf8),
                      let self = self else { return }
                
                let components = responseString.components(separatedBy: ",")
                guard components.count == 2,
                      let upload = Int64(components[0]),
                      let download = Int64(components[1]) else { return }
                
                Task { @MainActor in
                    self.upload = upload
                    self.download = download
                }
            }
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
