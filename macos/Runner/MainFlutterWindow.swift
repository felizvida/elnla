import Cocoa
import FlutterMacOS
import Security

class MainFlutterWindow: NSWindow {
  private var nativeMenuChannel: FlutterMethodChannel?
  private var nativeSecretChannel: FlutterMethodChannel?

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
    configureNativeSecrets(binaryMessenger: flutterViewController.engine.binaryMessenger)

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

  private func configureNativeSecrets(binaryMessenger: FlutterBinaryMessenger) {
    nativeSecretChannel = FlutterMethodChannel(
      name: "benchvault/native_secrets",
      binaryMessenger: binaryMessenger)
    nativeSecretChannel?.setMethodCallHandler { call, result in
      guard let arguments = call.arguments as? [String: Any],
            let service = arguments["service"] as? String,
            let account = arguments["account"] as? String else {
        result(FlutterError(
          code: "bad_arguments",
          message: "Missing Keychain service or account.",
          details: nil))
        return
      }

      switch call.method {
      case "read":
        result(self.readSecret(service: service, account: account))
      case "write":
        guard let value = arguments["value"] as? String else {
          result(FlutterError(
            code: "bad_arguments",
            message: "Missing Keychain value.",
            details: nil))
          return
        }
        self.writeSecret(service: service, account: account, value: value, result: result)
      case "delete":
        self.deleteSecret(service: service, account: account, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func keychainQuery(service: String, account: String) -> [String: Any] {
    return [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account
    ]
  }

  private func readSecret(service: String, account: String) -> String? {
    var query = keychainQuery(service: service, account: account)
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne

    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound {
      return nil
    }
    guard status == errSecSuccess,
          let data = item as? Data,
          let value = String(data: data, encoding: .utf8) else {
      return nil
    }
    return value
  }

  private func writeSecret(
    service: String,
    account: String,
    value: String,
    result: @escaping FlutterResult
  ) {
    guard let data = value.data(using: .utf8) else {
      result(FlutterError(code: "encoding_error", message: "Secret is not UTF-8.", details: nil))
      return
    }
    let query = keychainQuery(service: service, account: account)
    var attributes = query
    attributes[kSecValueData as String] = data
    attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

    let addStatus = SecItemAdd(attributes as CFDictionary, nil)
    if addStatus == errSecSuccess {
      result(nil)
      return
    }
    if addStatus == errSecDuplicateItem {
      let updateStatus = SecItemUpdate(
        query as CFDictionary,
        [kSecValueData as String: data] as CFDictionary)
      if updateStatus == errSecSuccess {
        result(nil)
        return
      }
      result(FlutterError(
        code: "keychain_update_failed",
        message: "Could not update Keychain item.",
        details: updateStatus))
      return
    }
    result(FlutterError(
      code: "keychain_write_failed",
      message: "Could not write Keychain item.",
      details: addStatus))
  }

  private func deleteSecret(
    service: String,
    account: String,
    result: @escaping FlutterResult
  ) {
    let status = SecItemDelete(keychainQuery(service: service, account: account) as CFDictionary)
    if status == errSecSuccess || status == errSecItemNotFound {
      result(nil)
      return
    }
    result(FlutterError(
      code: "keychain_delete_failed",
      message: "Could not delete Keychain item.",
      details: status))
  }
}
