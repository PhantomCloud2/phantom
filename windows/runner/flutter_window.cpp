#include "flutter_window.h"

#include <optional>
#include <windows.h>
#include <wininet.h>

#include "flutter/generated_plugin_registrant.h"

namespace {

void ClearWindowsSystemProxy() {
  // 1. Direct registry reset (ProxyEnable = 0)
  HKEY hKey;
  if (RegOpenKeyExW(HKEY_CURRENT_USER,
                    L"Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings",
                    0, KEY_SET_VALUE, &hKey) == ERROR_SUCCESS) {
    DWORD proxyEnable = 0;
    RegSetValueExW(hKey, L"ProxyEnable", 0, REG_DWORD,
                   reinterpret_cast<const BYTE*>(&proxyEnable), sizeof(proxyEnable));
    RegCloseKey(hKey);
  }

  // 2. WinINet option notification
  INTERNET_PER_CONN_OPTION_LISTW list;
  INTERNET_PER_CONN_OPTIONW options[1];
  DWORD dwBufSize = sizeof(list);
  list.dwSize = sizeof(list);
  list.pszConnection = nullptr;
  list.dwOptionCount = 1;
  list.pOptions = options;
  options[0].dwOption = INTERNET_PER_CONN_FLAGS;
  options[0].Value.dwValue = PROXY_TYPE_DIRECT;

  InternetSetOptionW(nullptr, INTERNET_OPTION_PER_CONNECTION_OPTION, &list, dwBufSize);
  InternetSetOptionW(nullptr, INTERNET_OPTION_SETTINGS_CHANGED, nullptr, 0);
  InternetSetOptionW(nullptr, INTERNET_OPTION_REFRESH, nullptr, 0);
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
    case WM_QUERYENDSESSION:
      // Allow the operating system to shut down, restart, or log off.
      // Must return TRUE; otherwise the system shutdown is blocked.
      return TRUE;

    case WM_ENDSESSION:
      if (wparam == TRUE) {
        // System is shutting down or user is logging off.
        // Synchronously clear system proxy to ensure the browser has internet after reboot.
        ClearWindowsSystemProxy();
      }
      // Fall through to Win32Window::MessageHandler so PostQuitMessage(0) is called.
      return Win32Window::MessageHandler(hwnd, message, wparam, lparam);

    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}

