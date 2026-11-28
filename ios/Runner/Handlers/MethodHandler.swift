import Flutter
import Combine
import Libcore

public class MethodHandler: NSObject, FlutterPlugin {
    public static let name = "com.phantom.app/method"
    
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: Self.name, binaryMessenger: registrar.messenger())
        let instance = MethodHandler()
        registrar.addMethodCallDelegate(instance, channel: channel)
        instance.channel = channel
    }
    
    private var channel: FlutterMethodChannel?
    
    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        Task {
            await handleMethodCall(call, result: result)
        }
    }
    
    private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) async {
        switch call.method {
        case "setup":
            await handleSetup(result: result)
        case "start":
            await handleStart(call: call, result: result)
        case "restart":
            await handleRestart(call: call, result: result)
        case "stop":
            handleStop(result: result)
        case "reset":
            handleReset(result: result)
        case "url_test":
            await handleUrlTest(call: call, result: result)
        case "select_outbound":
            await handleSelectOutbound(call: call, result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }
    
    private func handleSetup(result: @escaping FlutterResult) async {
        do {
            try await VPNManager.shared.setup()
            await MainActor.run { result(true) }
        } catch {
            await MainActor.run {
                result(FlutterError(code: "SETUP", message: error.localizedDescription, details: nil))
            }
        }
    }
    
    private func handleStart(call: FlutterMethodCall, result: @escaping FlutterResult) async {
        guard let args = call.arguments as? [String: Any?],
              let config = args["config"] as? String else {
            await MainActor.run {
                result(FlutterError(code: "INVALID_ARGS", message: nil, details: nil))
            }
            return
        }
        
        let heartbeatUrl = args["heartbeat_url"] as? String
        let heartbeatToken = args["heartbeat_token"] as? String
        let heartbeatMachineId = args["heartbeat_machine_id"] as? String
        let heartbeatInterval = args["heartbeat_interval"] as? Int

        do {
            try await VPNManager.shared.setup()
            try await VPNManager.shared.connect(
                with: config,
                disableMemoryLimit: VPNConfig.shared.disableMemoryLimit,
                heartbeatUrl: heartbeatUrl,
                heartbeatToken: heartbeatToken,
                heartbeatMachineId: heartbeatMachineId,
                heartbeatInterval: heartbeatInterval
            )
            await MainActor.run { result(true) }
        } catch {
            await MainActor.run {
                result(FlutterError(code: "SETUP_CONNECTION", message: error.localizedDescription, details: nil))
            }
        }
    }
    
    private func handleRestart(call: FlutterMethodCall, result: @escaping FlutterResult) async {
        guard let args = call.arguments as? [String: Any?],
              let config = args["config"] as? String else {
            await MainActor.run {
                result(FlutterError(code: "INVALID_ARGS", message: nil, details: nil))
            }
            return
        }

        if VPNManager.shared.state == .connected {
            do {
                try await VPNManager.shared.sendProviderReload(config: config)
                await MainActor.run { result(true) }
                return
            } catch {
                // Fall back to full tunnel restart below if in-place reload fails.
            }
        }

        VPNManager.shared.disconnect()
        await waitForStop()
        
        let heartbeatUrl = args["heartbeat_url"] as? String
        let heartbeatToken = args["heartbeat_token"] as? String
        let heartbeatMachineId = args["heartbeat_machine_id"] as? String
        let heartbeatInterval = args["heartbeat_interval"] as? Int

        do {
            try await VPNManager.shared.setup()
            try await VPNManager.shared.connect(
                with: config,
                disableMemoryLimit: VPNConfig.shared.disableMemoryLimit,
                heartbeatUrl: heartbeatUrl,
                heartbeatToken: heartbeatToken,
                heartbeatMachineId: heartbeatMachineId,
                heartbeatInterval: heartbeatInterval
            )
            await MainActor.run { result(true) }
        } catch {
            await MainActor.run {
                result(FlutterError(code: "SETUP_CONNECTION", message: error.localizedDescription, details: nil))
            }
        }
    }
    
    private func handleStop(result: @escaping FlutterResult) {
        VPNManager.shared.disconnect()
        result(true)
    }
    
    private func handleReset(result: @escaping FlutterResult) {
        VPNManager.shared.reset()
        result(true)
    }
    
    private func handleUrlTest(call: FlutterMethodCall, result: @escaping FlutterResult) async {
        guard let args = call.arguments as? [String: Any?] else {
            await MainActor.run {
                result(FlutterError(code: "INVALID_ARGS", message: nil, details: nil))
            }
            return
        }
        
        let group = args["groupTag"] as? String
        FileManager.default.changeCurrentDirectoryPath(FilePath.sharedDirectory.path)
        
        do {
            try LibboxNewStandaloneCommandClient()?.urlTest(group)
            await MainActor.run { result(true) }
        } catch {
            await MainActor.run {
                result(FlutterError(code: "URL_TEST", message: error.localizedDescription, details: nil))
            }
        }
    }
    
    private func handleSelectOutbound(call: FlutterMethodCall, result: @escaping FlutterResult) async {
        guard let args = call.arguments as? [String: Any?],
              let group = args["groupTag"] as? String,
              let outbound = args["outboundTag"] as? String else {
            await MainActor.run {
                result(FlutterError(code: "INVALID_ARGS", message: nil, details: nil))
            }
            return
        }
        
        FileManager.default.changeCurrentDirectoryPath(FilePath.sharedDirectory.path)
        
        do {
            try LibboxNewStandaloneCommandClient()?.selectOutbound(group, outboundTag: outbound)
            await MainActor.run { result(true) }
        } catch {
            await MainActor.run {
                result(FlutterError(code: "SELECT_OUTBOUND", message: error.localizedDescription, details: nil))
            }
        }
    }
    
    private func waitForStop() async {
        await withCheckedContinuation { continuation in
            var cancellable: AnyCancellable?
            cancellable = VPNManager.shared.$state
                .filter { $0 == .disconnected }
                .first()
                .delay(for: 0.5, scheduler: DispatchQueue.main)
                .sink { _ in
                    withExtendedLifetime(cancellable) {
                        cancellable = nil
                        continuation.resume()
                    }
                }
        }
    }
}
