import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private static var isCleaned = false
  private static var signalSources: [DispatchSourceSignal] = []

  override init() {
    super.init()
    ProcessInfo.processInfo.disableSuddenTermination()
    AppDelegate.setupSignalHandlers()
  }

  // 核心拦截：系统退出登录、关机、重启、Cmd+Q、Dock 退出时，macOS AppKit 优先调用此方法
  override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    AppDelegate.performCleanup(reason: "applicationShouldTerminate")
    return .terminateNow
  }

  override func applicationWillTerminate(_ notification: Notification) {
    AppDelegate.performCleanup(reason: "applicationWillTerminate")
    super.applicationWillTerminate(notification)
  }

  /// 监听底层 UNIX 终止信号（针对注销或会话关闭时系统下发的 SIGTERM / SIGHUP）
  private static func setupSignalHandlers() {
    let signals = [SIGTERM, SIGHUP, SIGINT]
    let queue = DispatchQueue(label: "com.phantom.signals", qos: .userInteractive)
    for sig in signals {
      signal(sig, SIG_IGN) // 忽略系统默认杀死动作，交给 DispatchSource 处理
      let source = DispatchSource.makeSignalSource(signal: sig, queue: queue)
      source.setEventHandler {
        AppDelegate.performCleanup(reason: "Signal \(sig)")
        exit(0)
      }
      source.resume()
      signalSources.append(source)
    }
  }

  /// 同步清理：纯原生调用 libcore 的 stop 函数，完全不调用 networksetup，由 sing-box 核心自主复原代理
  static func performCleanup(reason: String) {
    guard !isCleaned else { return }
    isCleaned = true

    // 如果关机/注销被用户取消，5 秒后自动复位
    DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
      isCleaned = false
    }

    // 1. 纯原生调用 sing-box 内核的 stop 函数
    stopSingboxDirectly()

    // 2. 预留 0.5 秒极短缓冲时间，确保内核完成配置写入后再允许退出
    Thread.sleep(forTimeInterval: 0.5)
  }

  /// 纯原生调用 libcore 的 stop 函数
  private static func stopSingboxDirectly() {
    typealias StopFunc = @convention(c) () -> UnsafePointer<CChar>?
    var libHandle: UnsafeMutableRawPointer?

    if let frameworksPath = Bundle.main.privateFrameworksPath {
      let dylibPath = (frameworksPath as NSString).appendingPathComponent("libcore.dylib")
      libHandle = dlopen(dylibPath, RTLD_NOW | RTLD_NOLOAD) ?? dlopen(dylibPath, RTLD_NOW)
    } else {
      libHandle = dlopen("libcore.dylib", RTLD_NOW | RTLD_NOLOAD) ?? dlopen("libcore.dylib", RTLD_NOW)
    }

    guard let handle = libHandle, let sym = dlsym(handle, "stop") else {
      return
    }

    let stop = unsafeBitCast(sym, to: StopFunc.self)
    _ = stop()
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
}
