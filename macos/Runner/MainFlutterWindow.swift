import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var nativeMenuChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    RegisterGeneratedPlugins(registry: flutterViewController)
    nativeMenuChannel = FlutterMethodChannel(
      name: "benchvault/native_menu",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    configureHelpMenu()

    let folderPickerChannel = FlutterMethodChannel(
      name: "benchvault/native_folder_picker",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    folderPickerChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "chooseDirectory" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let arguments = call.arguments as? [String: Any]
      let initialDirectory = arguments?["initialDirectory"] as? String ?? ""
      let prompt = arguments?["prompt"] as? String ?? "Choose backup folder"
      DispatchQueue.main.async {
        let panel = NSOpenPanel()
        panel.message = prompt
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        let initialURL = URL(fileURLWithPath: initialDirectory, isDirectory: true)
        if FileManager.default.fileExists(atPath: initialURL.path) {
          panel.directoryURL = initialURL
        }
        if let window = self {
          panel.beginSheetModal(for: window) { response in
            result(response == .OK ? panel.url?.path : nil)
          }
        } else {
          let response = panel.runModal()
          result(response == .OK ? panel.url?.path : nil)
        }
      }
    }

    super.awakeFromNib()
    applyDemoWindowFrameIfNeeded()
  }

  private func applyDemoWindowFrameIfNeeded() {
    guard ProcessInfo.processInfo.environment["BENCHVAULT_DEMO_WINDOW"] == "1" else {
      return
    }
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      let visibleFrame = self.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
      let width = min(1280, max(1120, visibleFrame.width - 80))
      let height = min(860, max(760, visibleFrame.height - 80))
      let x = visibleFrame.midX - width / 2
      let y = visibleFrame.midY - height / 2
      let demoFrame = NSRect(x: x, y: y, width: width, height: height)
      self.setFrame(demoFrame, display: true, animate: false)
    }
  }

  private func configureHelpMenu() {
    guard let helpMenu = NSApp.helpMenu else {
      return
    }
    helpMenu.removeAllItems()

    let helpItem = NSMenuItem(
      title: "BenchVault Help",
      action: #selector(openBenchVaultHelp(_:)),
      keyEquivalent: "?")
    helpItem.keyEquivalentModifierMask = [.command, .shift]
    helpItem.target = self
    helpMenu.addItem(helpItem)

    let docsItem = NSMenuItem(
      title: "Open Documentation",
      action: #selector(openBenchVaultDocumentation(_:)),
      keyEquivalent: "")
    docsItem.target = self
    helpMenu.addItem(docsItem)
  }

  @objc private func openBenchVaultHelp(_ sender: Any?) {
    nativeMenuChannel?.invokeMethod("openHelp", arguments: nil)
  }

  @objc private func openBenchVaultDocumentation(_ sender: Any?) {
    nativeMenuChannel?.invokeMethod("openDocumentation", arguments: nil)
  }
}
