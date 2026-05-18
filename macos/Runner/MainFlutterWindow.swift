import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    if ProcessInfo.processInfo.environment["BENCHVAULT_DEMO_WINDOW"] == "1" {
      let demoFrame = NSRect(x: 220, y: 120, width: 1120, height: 820)
      self.setFrame(demoFrame, display: true)
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
