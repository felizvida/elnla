import Flutter
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var nativeSecretChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    configureNativeSecrets(binaryMessenger: engineBridge.applicationRegistrar.messenger())
  }

  private func configureNativeSecrets(binaryMessenger: FlutterBinaryMessenger) {
    nativeSecretChannel = FlutterMethodChannel(
      name: "benchvault/native_secrets",
      binaryMessenger: binaryMessenger)
    nativeSecretChannel?.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "not_ready", message: "Secret storage is not ready.", details: nil))
        return
      }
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
          result(FlutterError(code: "bad_arguments", message: "Missing Keychain value.", details: nil))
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
    // Pin synchronizable=false so credentials never sync to iCloud Keychain.
    return [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecAttrSynchronizable as String: false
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
