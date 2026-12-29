import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  static var backendProcess: Process?

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func applicationWillTerminate(_ notification: Notification) {
    if let proc = AppDelegate.backendProcess, proc.isRunning {
      proc.terminate()
    }
    AppDelegate.backendProcess = nil
  }
}
