import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private static let cleanupLock = NSLock()
  private static var didCleanup = false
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

  /// 线程安全、幂等地通过 libcore C API 同步停止内核并恢复系统代理（含 Helper TUN）
  private static func stopSingbox() {
    cleanupLock.lock()
    defer { cleanupLock.unlock() }
    guard !didCleanup else { return }
    didCleanup = true

    stopHelperIfRunning()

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

    guard let stopSym = dlsym(libHandle, "stop") else {
      dlclose(libHandle)
      return
    }
    let stop = unsafeBitCast(stopSym, to: StopFunc.self)
    let freeSym = dlsym(libHandle, "freeString")
    let semaphore = DispatchSemaphore(value: 0)

    DispatchQueue.global(qos: .userInitiated).async {
      let errPtr = stop()
      if let errPtr = errPtr, let freeSym = freeSym {
        let freeString = unsafeBitCast(freeSym, to: FreeStringFunc.self)
        freeString(errPtr)
      }
      semaphore.signal()
    }

    if semaphore.wait(timeout: .now() + .seconds(3)) == .success {
      dlclose(libHandle)
    }
  }

  /// 若存在运行中的特权 Helper，则通过 Unix Domain Socket 同步下发停止指令以清理 TUN 与路由
  private static func stopHelperIfRunning() {
    let bundleId = Bundle.main.bundleIdentifier ?? "com.phantom"
    let socketPath = "/var/run/\(bundleId).helper.sock"
    guard access(socketPath, F_OK) == 0 else { return }

    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { return }
    defer { close(fd) }

    var timeout = timeval(tv_sec: 1, tv_usec: 500_000)
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))

    var addr = sockaddr_un()
    addr.sun_family = sa_family_t(AF_UNIX)
    let maxLen = MemoryLayout.size(ofValue: addr.sun_path)
    guard socketPath.utf8.count < maxLen else { return }
    _ = socketPath.withCString { cStr in
      withUnsafeMutablePointer(to: &addr.sun_path) { ptr in
        ptr.withMemoryRebound(to: CChar.self, capacity: maxLen) { dst in
          strncpy(dst, cStr, maxLen - 1)
        }
      }
    }

    let addrLen = socklen_t(MemoryLayout<sockaddr_un>.size)
    let connectResult = withUnsafePointer(to: &addr) { ptr in
      ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
        Darwin.connect(fd, sockPtr, addrLen)
      }
    }
    guard connectResult == 0 else { return }

    let cmd = "{\"id\":\"app_exit\",\"cmd\":\"stop\"}\n"
    _ = cmd.withCString { cStr in
      write(fd, cStr, strlen(cStr))
    }

    var buf = [UInt8](repeating: 0, count: 512)
    _ = read(fd, &buf, buf.count)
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
