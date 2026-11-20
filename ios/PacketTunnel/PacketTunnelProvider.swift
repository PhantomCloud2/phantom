import NetworkExtension
import Foundation

class PacketTunnelProvider: ExtensionProvider {

    private var upload: Int64 = 0
    private var download: Int64 = 0
    private var heartbeatTimer: DispatchSourceTimer?
    private var heartbeatTask: Task<Void, Never>?
    private var heartbeatUrl: URL?
    private var heartbeatToken: String?
    private var heartbeatMachineId: String?

    override func startTunnel(options: [String : NSObject]?) async throws {
        try await super.startTunnel(options: options)
        setupHeartbeat(options: options)
    }

    override func stopTunnel(with reason: NEProviderStopReason) async {
        stopHeartbeat()
        await super.stopTunnel(with: reason)
        // 隧道关闭后走直连网络等待断开请求完成（最多 2 秒），避免代理节点失联时阻塞，且先于扩展回收完成
        await sendDisconnect()
    }

    private func setupHeartbeat(options: [String: NSObject]?) {
        guard let urlString = options?["HeartbeatUrl"] as? String,
              let url = URL(string: urlString),
              let machineId = options?["HeartbeatMachineId"] as? String else {
            return
        }
        self.heartbeatUrl = url
        self.heartbeatToken = options?["HeartbeatToken"] as? String
        self.heartbeatMachineId = machineId
        let interval = max(30, (options?["HeartbeatInterval"] as? NSNumber)?.intValue ?? 900)

        stopHeartbeat()
        let timer = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .utility))
        timer.schedule(deadline: .now() + .seconds(interval), repeating: .seconds(interval))
        timer.setEventHandler { [weak self] in
            self?.sendHeartbeat()
        }
        self.heartbeatTimer = timer
        timer.resume()
    }

    private func stopHeartbeat() {
        heartbeatTimer?.cancel()
        heartbeatTimer = nil
        heartbeatTask?.cancel()
        heartbeatTask = nil
    }

    private func sendHeartbeat() {
        heartbeatTask?.cancel()
        heartbeatTask = Task { [weak self] in
            await self?.performHeartbeatWithRetry(maxAttempts: 3)
        }
    }

    private func performHeartbeatWithRetry(maxAttempts: Int) async {
        guard let url = heartbeatUrl, let mid = heartbeatMachineId else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 8
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = heartbeatToken, !token.isEmpty {
            request.setValue(token, forHTTPHeaderField: "Authorization")
        }
        let json: [String: String] = ["m": mid]
        request.httpBody = try? JSONSerialization.data(withJSONObject: json)

        for attempt in 1...maxAttempts {
            guard !Task.isCancelled, heartbeatUrl != nil else { return }
            var shouldRetry = false
            do {
                let (_, response) = try await URLSession.shared.data(for: request)
                let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
                if statusCode >= 200 && statusCode < 300 {
                    return
                } else if statusCode == 401 || statusCode == 403 {
                    return
                } else {
                    shouldRetry = true
                }
            } catch {
                shouldRetry = true
            }

            guard !Task.isCancelled, heartbeatUrl != nil else { return }
            if shouldRetry && attempt < maxAttempts {
                try? await Task.sleep(nanoseconds: UInt64(attempt * 2) * 1_000_000_000)
            }
        }
    }

    private func sendDisconnect() async {
        guard let url = heartbeatUrl, let mid = heartbeatMachineId else { return }
        let token = heartbeatToken
        heartbeatUrl = nil
        heartbeatMachineId = nil
        heartbeatToken = nil
        let full = url.absoluteString
        guard full.hasSuffix("/heartbeat"),
              let disconnectUrl = URL(string: String(full.dropLast("/heartbeat".count)) + "/disconnect") else { return }
        var request = URLRequest(url: disconnectUrl)
        request.httpMethod = "POST"
        request.timeoutInterval = 2
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = token, !token.isEmpty {
            request.setValue(token, forHTTPHeaderField: "Authorization")
        }
        let json: [String: String] = ["machine_id": mid]
        request.httpBody = try? JSONSerialization.data(withJSONObject: json)
        _ = try? await URLSession.shared.data(for: request)
    }

    override func handleAppMessage(_ messageData: Data) async -> Data? {
        let message = String(data: messageData, encoding: .utf8)
        switch message {
        case "stats":
            return "\(upload),\(download)".data(using: .utf8)!
        default:
            return nil
        }
    }
}
