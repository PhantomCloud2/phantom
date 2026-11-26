import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private static let cleanupLock = NSLock()
  private static var signalSources: [DispatchSourceSignal] = []

  override init() {
    super.init()
    ProcessInfo.processInfo.disableSuddenTermination()
    AppDelegate.setupSignalHandlers()
    NSWorkspace.shared.notificationCenter.addObserver(
      self,
      selector: #selector(handleWillPowerOff(_:)),
      name: NSWorkspace.willPowerOffNotification,
      object: nil
    )
  }

  @objc private func handleWillPowerOff(_ notification: Notification) {
    AppDelegate.stopSingbox()
  }

  // 系统注销、关机、重启、Cmd+Q、Dock 退出时，macOS AppKit 优先调用此方法
  override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    AppDelegate.stopSingbox()
    return .terminateNow
  }

  override func applicationWillTerminate(_ notification: Notification) {
    // 注意：FlutterAppDelegate 未实现 applicationWillTerminate(_:)，不可调用 super，否则运行时会触发 unrecognized selector
    AppDelegate.stopSingbox()
  }

  private static func setupSignalHandlers() {
    cleanupLock.lock()
    defer { cleanupLock.unlock() }
    guard signalSources.isEmpty else { return }

    let queue = DispatchQueue(label: "com.phantom.signals", qos: .userInteractive)
    for sig in [SIGTERM, SIGHUP] {
      signal(sig, SIG_IGN)
      let source = DispatchSource.makeSignalSource(signal: sig, queue: queue)
      source.setEventHandler {
        // 持锁同步执行：若主线程正在清理，会等待其完成后再退出，避免提前终止进程
        AppDelegate.stopSingbox()
        exit(0)
      }
      source.resume()
      signalSources.append(source)
    }
  }

  /// 线程安全、幂等地通过 libcore C API 同步停止内核并恢复系统代理
  private static func stopSingbox() {
    cleanupLock.lock()
    defer { cleanupLock.unlock() }

    typealias StopFunc = @convention(c) () -> UnsafeMutablePointer<CChar>?
    typealias FreeStringFunc = @convention(c) (UnsafeMutablePointer<CChar>?) -> Void

    let handle: UnsafeMutableRawPointer? = {
      if let frameworksPath = Bundle.main.privateFrameworksPath {
        let dylibPath = (frameworksPath as NSString).appendingPathComponent("libcore.dylib")
        if let h = dlopen(dylibPath, RTLD_NOW | RTLD_NOLOAD) {
          return h
        }
      }
      return dlopen("libcore.dylib", RTLD_NOW | RTLD_NOLOAD)
    }()

    // 仅在进程已加载 libcore.dylib 时调用，避免未连接时在关机阶段临时加载动态库
    guard let libHandle = handle else { return }
    defer { dlclose(libHandle) }

    guard let stopSym = dlsym(libHandle, "stop") else { return }
    let stop = unsafeBitCast(stopSym, to: StopFunc.self)
    let errPtr = stop()

    if let errPtr = errPtr, let freeSym = dlsym(libHandle, "freeString") {
      let freeString = unsafeBitCast(freeSym, to: FreeStringFunc.self)
      freeString(errPtr)
    }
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
