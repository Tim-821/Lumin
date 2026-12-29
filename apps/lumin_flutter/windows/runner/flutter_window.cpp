#include "flutter_window.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>
#include <windows.h>

#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"

namespace {

HANDLE g_backend_process = nullptr;

std::wstring Utf8ToWide(const std::string& s) {
  if (s.empty()) return L"";
  int len = ::MultiByteToWideChar(CP_UTF8, 0, s.c_str(), -1, nullptr, 0);
  if (len <= 0) return L"";
  std::wstring out(len - 1, L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, s.c_str(), -1, &out[0], len);
  return out;
}

void StartBackendIfNeeded() {
  if (g_backend_process != nullptr) {
    DWORD exit_code = 0;
    if (::GetExitCodeProcess(g_backend_process, &exit_code) &&
        exit_code == STILL_ACTIVE) {
      return;
    }
    ::CloseHandle(g_backend_process);
    g_backend_process = nullptr;
  }

  wchar_t exe_path[MAX_PATH] = {0};
  ::GetModuleFileNameW(nullptr, exe_path, MAX_PATH);
  std::wstring dir(exe_path);
  auto pos = dir.find_last_of(L"\\/");
  if (pos != std::wstring::npos) {
    dir = dir.substr(0, pos);
  }
  std::wstring backend_exe = dir + L"\\lumin.exe";
  if (::GetFileAttributesW(backend_exe.c_str()) == INVALID_FILE_ATTRIBUTES) {
    return;
  }

  STARTUPINFOW si{};
  si.cb = sizeof(si);
  si.dwFlags = STARTF_USESHOWWINDOW;
  si.wShowWindow = SW_HIDE;
  PROCESS_INFORMATION pi{};
  std::wstring cmd = L"\"" + backend_exe + L"\"";
  if (::CreateProcessW(nullptr, &cmd[0], nullptr, nullptr, FALSE,
                       CREATE_NO_WINDOW, nullptr, dir.c_str(), &si, &pi)) {
    ::CloseHandle(pi.hThread);
    g_backend_process = pi.hProcess;
  }
}

void StopBackend() {
  if (g_backend_process != nullptr) {
    ::TerminateProcess(g_backend_process, 0);
    ::CloseHandle(g_backend_process);
    g_backend_process = nullptr;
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

  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  auto channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "com.tim.lumin/native",
      &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        const auto& method = call.method_name();
        if (method == "ensureBackend") {
          StartBackendIfNeeded();
          result->Success(flutter::EncodableValue(2290));
        } else if (method == "openUrl") {
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          if (args) {
            auto it = args->find(flutter::EncodableValue("url"));
            if (it != args->end()) {
              if (const auto* url = std::get_if<std::string>(&it->second)) {
                ::ShellExecuteW(nullptr, L"open", Utf8ToWide(*url).c_str(),
                                nullptr, nullptr, SW_SHOWNORMAL);
              }
            }
          }
          result->Success();
        } else if (method == "revealInFinder") {
          const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
          if (args) {
            auto it = args->find(flutter::EncodableValue("filePath"));
            if (it != args->end()) {
              if (const auto* path = std::get_if<std::string>(&it->second)) {
                std::wstring arg = L"/select,\"" + Utf8ToWide(*path) + L"\"";
                ::ShellExecuteW(nullptr, L"open", L"explorer.exe",
                                arg.c_str(), nullptr, SW_SHOWNORMAL);
              }
            }
          }
          result->Success();
        } else if (method == "authenticateBiometrics") {
          result->Success(flutter::EncodableValue(true));
        } else {
          result->NotImplemented();
        }
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  StopBackend();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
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
