import AppKit
import Foundation
import UniformTypeIdentifiers
import WebKit

@main
final class LuminDesktopApp: NSObject, NSApplicationDelegate, WKUIDelegate, WKNavigationDelegate {
    private var window: NSWindow!
    private var webView: WKWebView!
    private var engineProcess: Process?
    private let port = 2290

    static func main() {
        let app = NSApplication.shared
        let delegate = LuminDesktopApp()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenu()
        setupWindow()
        startEngineAndLoad()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let proc = engineProcess, proc.isRunning {
            proc.terminate()
            proc.waitUntilExit()
        }
    }

    private func setupMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "退出流明", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        NSApplication.shared.mainMenu = mainMenu
    }

    private func setupWindow() {
        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")
        config.allowsAirPlayForMediaPlayback = true

        webView = WKWebView(frame: .zero, configuration: config)
        webView.uiDelegate = self
        webView.navigationDelegate = self
        webView.setValue(false, forKey: "drawsBackground")

        let frame = NSRect(x: 0, y: 0, width: 1220, height: 800)
        window = NSWindow(
            contentRect: frame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "流明 · LUMIN"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.minSize = NSSize(width: 900, height: 620)
        window.isReleasedWhenClosed = false
        window.backgroundColor = NSColor(calibratedWhite: 0.05, alpha: 1.0)
        window.contentView = webView
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    private func startEngineAndLoad() {
        let targetURL = URL(string: "http://127.0.0.1:\(port)")!
        if checkHealth() {
            webView.load(URLRequest(url: targetURL))
            return
        }

        if let resPath = Bundle.main.resourcePath {
            let binURL = URL(fileURLWithPath: resPath).appendingPathComponent("lumin")
            let uiURL = URL(fileURLWithPath: resPath).appendingPathComponent("ui")
            if FileManager.default.isExecutableFile(atPath: binURL.path) {
                let proc = Process()
                proc.executableURL = binURL
                var env = ProcessInfo.processInfo.environment
                env["LUMIN_PORT"] = String(port)
                env["LUMIN_UI_DIR"] = uiURL.path
                proc.environment = env
                proc.standardOutput = FileHandle.nullDevice
                proc.standardError = FileHandle.nullDevice
                do {
                    try proc.run()
                    engineProcess = proc
                } catch {
                    showError("无法启动流明本地引擎：\(error.localizedDescription)")
                    return
                }
            }
        }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            var ready = false
            for _ in 0..<30 {
                if self.checkHealth() {
                    ready = true
                    break
                }
                Thread.sleep(forTimeInterval: 0.12)
            }
            DispatchQueue.main.async {
                if ready {
                    self.webView.load(URLRequest(url: targetURL))
                } else {
                    self.showError("流明本地引擎启动超时，请重试。")
                }
            }
        }
    }

    private func checkHealth() -> Bool {
        guard let url = URL(string: "http://127.0.0.1:\(port)/api/health") else { return false }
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

    private func showError(_ message: String) {
        let html = """
        <!doctype html><html><body style="background:#0b0b0d;color:#f5f5f7;font-family:-apple-system;display:flex;align-items:center;justify-content:center;height:100vh;margin:0">
        <div style="text-align:center"><h2>流明 · LUMIN</h2><p style="opacity:.7">\(message)</p></div></body></html>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }

    // Native macOS file open panel for <input type="file">
    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping ([URL]?) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.image, .movie]
        panel.beginSheetModal(for: window) { response in
            completionHandler(response == .OK ? panel.urls : nil)
        }
    }
}
