import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  // F-17: the menu bar's own items (MainMenu.xib). The app's shell does what
  // they ask (lib/app/shared/widgets/shell_body.dart); until setup ends, nothing.
  @IBAction func showSettings(_ sender: Any?) { MainFlutterWindow.menu?.invokeMethod("settings", arguments: nil) }
  @IBAction func newBottle(_ sender: Any?) { MainFlutterWindow.menu?.invokeMethod("newBottle", arguments: nil) }
  // Not showHelp: NSApplication answers it first, with "Help isn't available".
  @IBAction func openHelp(_ sender: Any?) { MainFlutterWindow.menu?.invokeMethod("help", arguments: nil) }
}
