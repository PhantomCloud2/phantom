import Foundation
import Libcore
import NetworkExtension

open class ExtensionProvider: NEPacketTunnelProvider {
    private var commandServer: LibboxCommandServer!
    private var systemProxyAvailable = false
    private var systemProxyEnabled = false
    private var platformInterface: ExtensionPlatformInterface!
    private var config: String!
    
    override open func startTunnel(options: [String: NSObject]?) async throws {
        
        let disableMemoryLimit = (options?["DisableMemoryLimit"] as? NSString as? String ?? "NO") == "YES"
        
        guard let config = options?["Config"] as? NSString as? String else {
            writeFatalError("(packet-tunnel) error: config not provided")
            return
        }
        self.config = config

        do {
            try FileManager.default.createDirectory(at: FilePath.workingDirectory, withIntermediateDirectories: true)
        } catch {
            writeFatalError("(packet-tunnel) error: create working directory: \(error.localizedDescription)")
            return
        }
        
        
        let options = LibboxSetupOptions()
        options.basePath = FilePath.sharedDirectory.relativePath
        options.workingPath = FilePath.workingDirectory.relativePath
        options.tempPath = FilePath.cacheDirectory.relativePath
        options.crashReportSource = "Extension"
        options.oomKillerEnabled = !disableMemoryLimit
        var error: NSError?

        LibboxSetup(options, &error)
        if let error {
            writeFatalError("(packet-tunnel) error: setup service: \(error.localizedDescription)")
            return
        }

        if platformInterface == nil {
            platformInterface = ExtensionPlatformInterface(self)
        }
        var commandServerError: NSError?
        commandServer = LibboxNewCommandServer(platformInterface, platformInterface, &commandServerError)
        if let commandServerError {
            writeFatalError("(packet-tunnel) error: create command server: \(commandServerError.localizedDescription)")
            return
        }
        do {
            try commandServer.start()
        } catch {
            writeFatalError("(packet-tunnel): log server start error: \(error.localizedDescription)")
            return
        }
        writeMessage("(packet-tunnel) log server started")
        await startService()
    }

    func writeMessage(_ message: String) {
        if let commandServer {
            commandServer.writeMessage(1, message: message)
        } else {
            NSLog(message)
        }
    }

    public func writeFatalError(_ message: String) {
        #if DEBUG
            NSLog(message)
        #endif
        writeMessage(message)
        commandServer?.setError(message)
        cancelTunnelWithError(nil)
    }

    private func startService() async {
        do {
            try commandServer.startOrReloadService(config, options: LibboxOverrideOptions())
        } catch {
            writeFatalError("(packet-tunnel) error: start service: \(error.localizedDescription)")
        }
    }

    private func stopService() {
        do {
            try commandServer?.closeService()
        } catch {
            writeMessage("(packet-tunnel) error: stop service: \(error.localizedDescription)")
        }
        platformInterface?.reset()
    }

    func reloadService() async {
        writeMessage("(packet-tunnel) reloading service")
        reasserting = true
        defer {
            reasserting = false
        }
        await startService()
    }

    override open func stopTunnel(with reason: NEProviderStopReason) async {
        writeMessage("(packet-tunnel) stopping, reason: \(reason)")
        stopService()
        if let server = commandServer {
            try? await Task.sleep(nanoseconds: 100 * NSEC_PER_MSEC)
            server.close()
            commandServer = nil
        }
    }

    override open func handleAppMessage(_ messageData: Data) async -> Data? {
        if let payload = try? JSONSerialization.jsonObject(with: messageData) as? [String: Any],
           let action = payload["action"] as? String,
           action == "reload",
           let nextConfig = payload["config"] as? String,
           !nextConfig.isEmpty {
            self.config = nextConfig
            await reloadService()
            return Data("ok".utf8)
        }
        return messageData
    }

    override open func sleep() async {
        commandServer?.pause()
    }

    override open func wake() {
        commandServer?.wakeNow()
    }
}
