#include "flutter_window.h"

#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <windows.h>
#include <wincred.h>

#include <optional>
#include <stdexcept>
#include <string>
#include <variant>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

namespace {

std::wstring Utf8ToWide(const std::string& value) {
  if (value.empty()) {
    return L"";
  }
  int size = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, value.data(),
                                 static_cast<int>(value.size()), nullptr, 0);
  if (size <= 0) {
    throw std::runtime_error("Could not decode UTF-8 secret metadata.");
  }
  std::wstring result(size, L'\0');
  MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, value.data(),
                      static_cast<int>(value.size()), result.data(), size);
  return result;
}

std::string ErrorMessage(const std::string& action, DWORD error) {
  return action + " failed with Windows error " + std::to_string(error) + ".";
}

std::wstring CredentialTargetName(const std::string& service,
                                  const std::string& account) {
  return L"BenchVault/" + Utf8ToWide(service) + L"/" + Utf8ToWide(account);
}

std::optional<std::string> StringArgument(
    const flutter::EncodableMap& arguments,
    const char* key) {
  auto value = arguments.find(flutter::EncodableValue(std::string(key)));
  if (value == arguments.end()) {
    return std::nullopt;
  }
  if (const auto* text = std::get_if<std::string>(&value->second)) {
    return *text;
  }
  return std::nullopt;
}

std::optional<std::string> ReadSecret(const std::string& service,
                                      const std::string& account) {
  const std::wstring target = CredentialTargetName(service, account);
  PCREDENTIALW credential = nullptr;
  if (!CredReadW(target.c_str(), CRED_TYPE_GENERIC, 0, &credential)) {
    const DWORD error = GetLastError();
    if (error == ERROR_NOT_FOUND) {
      return std::nullopt;
    }
    throw std::runtime_error(ErrorMessage("Credential read", error));
  }
  std::string value;
  if (credential->CredentialBlob != nullptr &&
      credential->CredentialBlobSize > 0) {
    value.assign(reinterpret_cast<const char*>(credential->CredentialBlob),
                 credential->CredentialBlobSize);
  }
  CredFree(credential);
  return value;
}

void WriteSecret(const std::string& service,
                 const std::string& account,
                 const std::string& value) {
  const std::wstring target = CredentialTargetName(service, account);
  const std::wstring user_name = Utf8ToWide(account);
  std::vector<BYTE> blob(value.begin(), value.end());

  CREDENTIALW credential = {};
  credential.Type = CRED_TYPE_GENERIC;
  credential.TargetName = const_cast<LPWSTR>(target.c_str());
  credential.CredentialBlobSize = static_cast<DWORD>(blob.size());
  credential.CredentialBlob = blob.empty() ? nullptr : blob.data();
  credential.Persist = CRED_PERSIST_LOCAL_MACHINE;
  credential.UserName = const_cast<LPWSTR>(user_name.c_str());

  if (!CredWriteW(&credential, 0)) {
    throw std::runtime_error(ErrorMessage("Credential write", GetLastError()));
  }
}

void DeleteSecret(const std::string& service, const std::string& account) {
  const std::wstring target = CredentialTargetName(service, account);
  if (!CredDeleteW(target.c_str(), CRED_TYPE_GENERIC, 0)) {
    const DWORD error = GetLastError();
    if (error != ERROR_NOT_FOUND) {
      throw std::runtime_error(ErrorMessage("Credential delete", error));
    }
  }
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  ConfigureNativeSecrets();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::ConfigureNativeSecrets() {
  native_secret_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "benchvault/native_secrets",
          &flutter::StandardMethodCodec::GetInstance());
  native_secret_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        const flutter::EncodableValue* raw_arguments = call.arguments();
        const auto* arguments = raw_arguments == nullptr
                                    ? nullptr
                                    : std::get_if<flutter::EncodableMap>(
                                          raw_arguments);
        if (arguments == nullptr) {
          result->Error("bad_arguments",
                        "Missing Credential Manager service or account.");
          return;
        }
        const auto service = StringArgument(*arguments, "service");
        const auto account = StringArgument(*arguments, "account");
        if (!service.has_value() || !account.has_value()) {
          result->Error("bad_arguments",
                        "Missing Credential Manager service or account.");
          return;
        }

        try {
          if (call.method_name() == "read") {
            const auto value = ReadSecret(*service, *account);
            if (value.has_value()) {
              result->Success(flutter::EncodableValue(*value));
            } else {
              result->Success();
            }
            return;
          }
          if (call.method_name() == "write") {
            const auto value = StringArgument(*arguments, "value");
            if (!value.has_value()) {
              result->Error("bad_arguments",
                            "Missing Credential Manager value.");
              return;
            }
            WriteSecret(*service, *account, *value);
            result->Success();
            return;
          }
          if (call.method_name() == "delete") {
            DeleteSecret(*service, *account);
            result->Success();
            return;
          }
          result->NotImplemented();
        } catch (const std::exception& error) {
          result->Error("credential_error", error.what());
        }
      });
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
