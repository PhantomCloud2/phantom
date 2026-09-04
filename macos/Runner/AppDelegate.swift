import Cocoa
import FlutterMacOS
import SystemConfiguration

@main
class AppDelegate: FlutterAppDelegate {
  /// 用于防止 willPowerOffNotification 与 applicationWillTerminate 同时触发时重复执行清理
  private var isCleaningUp = false
  private let cleanupLock = NSLock()

  override func applicationDidFinishLaunching(_ notification: Notification) {
    super.applicationDidFinishLaunching(notification)

    // Listen for system power off / shutdown / restart
    NSWorkspace.shared.notificationCenter.addObserver(
      self,
      selector: #selector(handleWillPowerOff(_:)),
      name: NSWorkspace.willPowerOffNotification,
      object: nil
    )
  }

  @objc private func handleWillPowerOff(_ notification: Notification) {
    clearSystemProxy()
  }

  override func applicationWillTerminate(_ notification: Notification) {
    clearSystemProxy()
    super.applicationWillTerminate(notification)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if !flag {
      for window in NSApp.windows {
        if !window.isVisible {
          window.setIsVisible(true)
        }
        window.makeKeyAndOrderFront(self)
        NSApp.activate(ignoringOtherApps: true)
      }
    }
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  /// 清除系统代理（保证最多执行一次，防止 willPowerOffNotification 与 applicationWillTerminate 双重触发）
  private func clearSystemProxy() {
    cleanupLock.lock()
    guard !isCleaningUp else {
      cleanupLock.unlock()
      return
    }
    isCleaningUp = true
    cleanupLock.unlock()

    guard let cfDict = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any] else {
      return
    }
    // kCFNetworkProxiesHTTPEnable 的字符串值即为 "HTTPEnable"，无需双重 fallback
    let httpEnable  = cfDict[kCFNetworkProxiesHTTPEnable  as String] as? Int ?? 0
    let httpsEnable = cfDict[kCFNetworkProxiesHTTPSEnable as String] as? Int ?? 0
    let socksEnable = cfDict[kCFNetworkProxiesSOCKSEnable as String] as? Int ?? 0

    // 若当前没有任何代理开启则立即返回（<1ms），避免不必要的子进程
    guard httpEnable == 1 || httpsEnable == 1 || socksEnable == 1 else {
      return
    }

    let pipe = Pipe()
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
    task.arguments = ["-listallnetworkservices"]
    task.standardOutput = pipe
    do {
      try task.run()
      task.waitUntilExit()
      let data = pipe.fileHandleForReading.readDataToEndOfFile()
      guard let output = String(data: data, encoding: .utf8) else { return }
      let services = output.components(separatedBy: .newlines)
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty && !$0.hasPrefix("*") && !$0.hasPrefix("An asterisk") }

      let group = DispatchGroup()
      let flags = ["-setwebproxystate", "-setsecurewebproxystate", "-setsocksfirewallproxystate"]

      for service in services {
        for flag in flags {
          group.enter()
          DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
            p.arguments = [flag, service, "off"]
            try? p.run()
            p.waitUntilExit()
            group.leave()
          }
        }
      }
      // 最长等待 3 秒，防止阻塞关机流程
      _ = group.wait(timeout: .now() + 3.0)
    } catch {
      NSLog("Failed to clear system proxy: %@", error.localizedDescription)
    }
  }
}
