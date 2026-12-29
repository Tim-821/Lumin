import AVFoundation
import Cocoa
import FlutterMacOS
import LocalAuthentication
import UniformTypeIdentifiers

class MainFlutterWindow: NSWindow {
  private let backendPort = 2290

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let targetFrame = NSRect(x: self.frame.origin.x, y: self.frame.origin.y, width: 1360, height: 880)
    self.contentViewController = flutterViewController
    self.setFrame(targetFrame, display: true)
    self.minSize = NSSize(width: 920, height: 620)
    self.center()

    // macOS Tahoe Liquid Glass full-size transparent titlebar
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.styleMask.insert(.fullSizeContentView)
    self.isMovableByWindowBackground = true
    self.backgroundColor = NSColor.windowBackgroundColor
    if #available(macOS 11.0, *) {
      self.toolbarStyle = .unifiedCompact
    }

    let channel = FlutterMethodChannel(
      name: "com.tim.lumin/native",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "WINDOW_GONE", message: nil, details: nil))
        return
      }
      self.handleNativeCall(call, result: result)
    }

    RegisterGeneratedPlugins(registry: flutterViewController)
    let videoRegistrar = flutterViewController.registrar(forPlugin: "LuminVideoViewPlugin")
    videoRegistrar.register(
      LuminVideoViewFactory(messenger: videoRegistrar.messenger),
      withId: "com.tim.lumin/video_player"
    )
    super.awakeFromNib()
  }

  private func handleNativeCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "ensureBackend":
      ensureBackend(result: result)

    case "pickFolder":
      DispatchQueue.main.async {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "选择"
        panel.beginSheetModal(for: self) { response in
          if response == .OK, let url = panel.url {
            result(url.path)
          } else {
            result(nil)
          }
        }
      }

    case "pickFiles":
      DispatchQueue.main.async {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image, .movie, .rawImage]
        panel.prompt = "导入"
        panel.beginSheetModal(for: self) { response in
          if response == .OK {
            result(panel.urls.map { $0.path })
          } else {
            result([])
          }
        }
      }

    case "authenticateBiometrics":
      let reason = (call.arguments as? [String: Any])?["reason"] as? String ?? "解锁隐藏相册"
      let context = LAContext()
      var authError: NSError?
      if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) {
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
          DispatchQueue.main.async {
            result(success)
          }
        }
      } else {
        result(false)
      }

    case "listExternalApps":
      result(detectExternalApps())

    case "openInExternalApp":
      guard let args = call.arguments as? [String: Any],
            let filePath = args["filePath"] as? String else {
        result(false)
        return
      }
      let fileURL = URL(fileURLWithPath: filePath)
      if let appPath = args["appPath"] as? String, !appPath.isEmpty {
        let appURL = URL(fileURLWithPath: appPath)
        NSWorkspace.shared.open([fileURL], withApplicationAt: appURL, configuration: NSWorkspace.OpenConfiguration()) { _, err in
          DispatchQueue.main.async {
            result(err == nil)
          }
        }
      } else {
        result(NSWorkspace.shared.open(fileURL))
      }

    case "revealInFinder":
      guard let args = call.arguments as? [String: Any],
            let filePath = args["filePath"] as? String else {
        result(false)
        return
      }
      NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: filePath)])
      result(true)

    case "openUrl":
      guard let args = call.arguments as? [String: Any],
            let raw = args["url"] as? String,
            let url = URL(string: raw) else {
        result(false)
        return
      }
      result(NSWorkspace.shared.open(url))

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func detectExternalApps() -> [[String: String]] {
    let candidates: [(String, String, String)] = [
      ("Adobe Photoshop", "/Applications/Adobe Photoshop 2025/Adobe Photoshop 2025.app", "修图"),
      ("Adobe Photoshop", "/Applications/Adobe Photoshop 2024/Adobe Photoshop 2024.app", "修图"),
      ("Lightroom Classic", "/Applications/Adobe Lightroom Classic/Adobe Lightroom Classic.app", "调色"),
      ("Lightroom", "/Applications/Adobe Lightroom.app", "调色"),
      ("Pixelmator Pro", "/Applications/Pixelmator Pro.app", "修图"),
      ("Affinity Photo 2", "/Applications/Affinity Photo 2.app", "修图"),
      ("Capture One", "/Applications/Capture One.app", "调色"),
      ("预览", "/System/Applications/Preview.app", "查看"),
      ("照片", "/System/Applications/Photos.app", "系统"),
    ]
    let fm = FileManager.default
    var seen = Set<String>()
    var found: [[String: String]] = []
    for (name, path, tag) in candidates {
      if fm.fileExists(atPath: path) && !seen.contains(name) {
        seen.insert(name)
        found.append(["name": name, "path": path, "tag": tag])
      }
    }
    if let apps = try? fm.contentsOfDirectory(atPath: "/Applications") {
      for entry in apps where entry.hasPrefix("Adobe Photoshop") && !seen.contains("Adobe Photoshop") {
        let full = "/Applications/\(entry)"
        if entry.hasSuffix(".app") {
          seen.insert("Adobe Photoshop")
          found.append(["name": "Adobe Photoshop", "path": full, "tag": "修图"])
        }
      }
    }
    return found
  }

  private func isBackendHealthy() -> Bool {
    guard let url = URL(string: "http://127.0.0.1:\(backendPort)/api/health") else {
      return false
    }
    var req = URLRequest(url: url, timeoutInterval: 0.4)
    req.httpMethod = "GET"
    let sem = DispatchSemaphore(value: 0)
    var ok = false
    URLSession.shared.dataTask(with: req) { _, resp, _ in
      if let http = resp as? HTTPURLResponse, http.statusCode == 200 {
        ok = true
      }
      sem.signal()
    }.resume()
    _ = sem.wait(timeout: .now() + 0.5)
    return ok
  }

  private func ensureBackend(result: @escaping FlutterResult) {
    DispatchQueue.global(qos: .userInitiated).async {
      if self.isBackendHealthy() {
        DispatchQueue.main.async { result(self.backendPort) }
        return
      }

      let fm = FileManager.default
      let candidates: [String] = [
        Bundle.main.resourcePath.map { "\($0)/lumin" } ?? "",
        "/Users/a0000/Desktop/Gemini/Infrastructure/lumin/target/release/lumin",
      ].filter { !$0.isEmpty && fm.isExecutableFile(atPath: $0) }

      if let binPath = candidates.first {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: binPath)
        var env = ProcessInfo.processInfo.environment
        env["LUMIN_PORT"] = String(self.backendPort)
        proc.environment = env
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do {
          try proc.run()
          AppDelegate.backendProcess = proc
        } catch {
          NSLog("Failed to launch lumin backend: \(error)")
        }
      }

      for _ in 0..<24 {
        if self.isBackendHealthy() {
          DispatchQueue.main.async { result(self.backendPort) }
          return
        }
        Thread.sleep(forTimeInterval: 0.2)
      }

      DispatchQueue.main.async { result(self.backendPort) }
    }
  }
}

final class LuminVideoViewFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    super.init()
  }

  func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? {
    return FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    return LuminPlayerContainerView(viewId: viewId, messenger: messenger, args: args)
  }
}

final class LuminPlayerContainerView: NSView {
  private let player = AVPlayer()
  private let playerLayer = AVPlayerLayer()
  private var channel: FlutterMethodChannel?
  private var playbackRate: Float = 1.0
  private var shouldLoop = false
  private var endObserver: NSObjectProtocol?

  init(viewId: Int64, messenger: FlutterBinaryMessenger, args: Any?) {
    super.init(frame: .zero)
    wantsLayer = true
    layer?.backgroundColor = NSColor.clear.cgColor
    playerLayer.player = player
    playerLayer.videoGravity = .resizeAspect
    layer?.addSublayer(playerLayer)

    let ch = FlutterMethodChannel(
      name: "com.tim.lumin/video_player_\(viewId)",
      binaryMessenger: messenger
    )
    self.channel = ch
    ch.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }

    if let dict = args as? [String: Any],
       let rawUrl = dict["url"] as? String,
       !rawUrl.isEmpty {
      let autoPlay = dict["autoPlay"] as? Bool ?? false
      let muted = dict["muted"] as? Bool ?? false
      let loop = dict["loop"] as? Bool ?? false
      let rate = (dict["rate"] as? NSNumber)?.floatValue ?? 1.0
      loadVideo(urlString: rawUrl, autoPlay: autoPlay, muted: muted, loop: loop, rate: rate)
    }
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  deinit {
    cleanup()
  }

  override func layout() {
    super.layout()
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    playerLayer.frame = bounds
    CATransaction.commit()
  }

  override func hitTest(_ point: NSPoint) -> NSView? {
    return nil
  }

  private func cleanup() {
    if let obs = endObserver {
      NotificationCenter.default.removeObserver(obs)
      endObserver = nil
    }
    player.pause()
    player.replaceCurrentItem(with: nil)
    channel?.setMethodCallHandler(nil)
    channel = nil
  }

  private func loadVideo(
    urlString: String,
    autoPlay: Bool,
    muted: Bool,
    loop: Bool,
    rate: Float
  ) {
    if let obs = endObserver {
      NotificationCenter.default.removeObserver(obs)
      endObserver = nil
    }
    guard let url = URL(string: urlString) else {
      player.replaceCurrentItem(with: nil)
      return
    }
    shouldLoop = loop
    playbackRate = rate > 0 ? rate : 1.0
    player.isMuted = muted

    let item = AVPlayerItem(url: url)
    endObserver = NotificationCenter.default.addObserver(
      forName: .AVPlayerItemDidPlayToEndTime,
      object: item,
      queue: .main
    ) { [weak self] _ in
      guard let self = self else { return }
      if self.shouldLoop {
        self.player.seek(to: .zero) { _ in
          self.player.play()
          if self.playbackRate != 1.0 {
            self.player.rate = self.playbackRate
          }
        }
      }
    }

    player.replaceCurrentItem(with: item)
    if autoPlay {
      player.play()
      if playbackRate != 1.0 {
        player.rate = playbackRate
      }
    }
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "loadUrl":
      let dict = call.arguments as? [String: Any] ?? [:]
      let rawUrl = dict["url"] as? String ?? ""
      let autoPlay = dict["autoPlay"] as? Bool ?? false
      let muted = dict["muted"] as? Bool ?? player.isMuted
      let loop = dict["loop"] as? Bool ?? shouldLoop
      let rate = (dict["rate"] as? NSNumber)?.floatValue ?? playbackRate
      loadVideo(urlString: rawUrl, autoPlay: autoPlay, muted: muted, loop: loop, rate: rate)
      result(true)

    case "play":
      if let item = player.currentItem {
        let current = CMTimeGetSeconds(player.currentTime())
        let total = CMTimeGetSeconds(item.duration)
        if total.isFinite && total > 0 && current >= total - 0.05 {
          player.seek(to: .zero)
        }
      }
      player.play()
      if playbackRate != 1.0 {
        player.rate = playbackRate
      }
      result(true)

    case "pause":
      player.pause()
      result(true)

    case "seek":
      let dict = call.arguments as? [String: Any]
      let posMs = (dict?["positionMs"] as? NSNumber)?.int64Value ?? 0
      let target = CMTime(value: max(0, posMs), timescale: 1000)
      player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { _ in
        DispatchQueue.main.async {
          result(true)
        }
      }

    case "setRate":
      let dict = call.arguments as? [String: Any]
      let r = (dict?["rate"] as? NSNumber)?.floatValue ?? 1.0
      playbackRate = r > 0 ? r : 1.0
      if player.timeControlStatus == .playing || player.rate != 0 {
        player.rate = playbackRate
      }
      result(true)

    case "setMuted":
      let dict = call.arguments as? [String: Any]
      player.isMuted = dict?["muted"] as? Bool ?? false
      result(true)

    case "setLoop":
      let dict = call.arguments as? [String: Any]
      shouldLoop = dict?["loop"] as? Bool ?? false
      result(true)

    case "getState":
      let curSec = CMTimeGetSeconds(player.currentTime())
      let durSec = player.currentItem.map { CMTimeGetSeconds($0.duration) } ?? 0
      let posMs = curSec.isFinite && curSec > 0 ? Int(curSec * 1000.0) : 0
      let durMs = durSec.isFinite && durSec > 0 ? Int(durSec * 1000.0) : 0
      let isPlaying = player.timeControlStatus == .playing || player.rate > 0
      result([
        "positionMs": posMs,
        "durationMs": durMs,
        "playing": isPlaying,
        "rate": Double(playbackRate),
        "muted": player.isMuted,
      ])

    case "dispose":
      cleanup()
      result(true)

    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
