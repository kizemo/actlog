#include "flutter_window.h"

#include <shellapi.h>

#include <cwchar>
#include <optional>
#include <string>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

namespace {

// Mirrored verbatim in apps/desktop/lib/src/reminders/plan_item_reminder.dart
// (kPcNotifyChannelName / kPcNotifyBubbleMethod). Both sides have to agree, or
// the reminder scheduler degrades to "PC channel unavailable".
constexpr char kPcNotifyChannelName[] = "com.fluxlog.app/pc_notify";
constexpr char kPcNotifyBubbleMethod[] = "bubble";

// Class of the hidden message-only window that owns the balloon cleanup timer.
constexpr wchar_t kPcNotifyWindowClass[] = L"fluxlog_pc_notify_sink";

// NOTIFYICONDATAW limits: szInfoTitle holds 64 wide chars including the
// terminator, szInfo holds 256. Longer payloads are truncated by CopyTruncated
// because the text ultimately comes from a user typed plan title.
constexpr size_t kMaxInfoTitleChars = 63;
constexpr size_t kMaxInfoBodyChars = 255;

// How long the temporary notification-area icon stays. The shell keeps the
// balloon on screen by itself; the icon only has to exist while it does.
constexpr UINT kPcNotifyCleanupDelayMs = 10000;
constexpr UINT_PTR kPcNotifyCleanupTimerId = 0x7C01;
constexpr UINT kPcNotifyIconId = 1;

// Widens the UTF-8 payload that Dart sends. Same shape as Utf8ToWide() in
// main.cpp; that one is file local, and hoisting it into a shared header would
// touch the runner entry point for a two line gain.
bool Utf8ToWide(const std::string& utf8, std::wstring* wide) {
  if (utf8.empty()) {
    return false;
  }
  const int length = ::MultiByteToWideChar(
      CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()), nullptr, 0);
  if (length <= 0) {
    return false;
  }
  std::wstring converted(static_cast<size_t>(length), L'\0');
  const int written =
      ::MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(),
                            static_cast<int>(utf8.size()), &converted[0], length);
  if (written != length) {
    return false;
  }
  *wide = converted;
  return true;
}

// Copies at most |max_chars| UTF-16 code units and always terminates. A
// truncation never splits a surrogate pair: half a pair would reach the shell
// as a replacement box.
void CopyTruncated(const std::wstring& source, size_t max_chars, wchar_t* dest,
                   size_t dest_capacity) {
  if (dest_capacity == 0) {
    return;
  }
  size_t count = source.size();
  if (count > max_chars) {
    count = max_chars;
  }
  if (count > dest_capacity - 1) {
    count = dest_capacity - 1;
  }
  if (count < source.size() && count > 0) {
    const wchar_t last = source[count - 1];
    if (last >= 0xD800 && last <= 0xDBFF) {
      --count;
    }
  }
  if (count > 0) {
    std::wmemcpy(dest, source.data(), count);
  }
  dest[count] = L'\0';
}

// Reads one string member of the decoded MethodChannel arguments.
bool ReadStringArgument(const flutter::EncodableMap& arguments,
                        const char* key, std::string* out) {
  const auto it = arguments.find(flutter::EncodableValue(std::string(key)));
  if (it == arguments.end()) {
    return false;
  }
  const auto* value = std::get_if<std::string>(&it->second);
  if (value == nullptr) {
    return false;
  }
  *out = *value;
  return true;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {
  // OnCreate() can fail before OnDestroy() ever runs, so the bubble resources
  // are released here as well. Both paths are idempotent.
  DestroyBubbleInfrastructure();
}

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

  // PC reminder bubble. Registered here rather than in main.cpp because the
  // handler needs this instance for its hidden sink window.
  pc_notify_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          GetBinaryMessenger(), kPcNotifyChannelName,
          &flutter::StandardMethodCodec::GetInstance());
  pc_notify_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() != kPcNotifyBubbleMethod) {
          result->NotImplemented();
          return;
        }
        const auto* arguments =
            std::get_if<flutter::EncodableMap>(call.arguments());
        std::string title;
        std::string body;
        if (arguments == nullptr ||
            !ReadStringArgument(*arguments, "title", &title) ||
            !ReadStringArgument(*arguments, "body", &body) || title.empty() ||
            body.empty()) {
          // Never report success for a call that cannot be understood: Dart
          // only marks a reminder as fired on a literal "OK".
          result->Error("bad_args", "bubble needs a non-empty title and body");
          return;
        }
        // ShowBubble() reports failures as "ERR:<code>" strings rather than by
        // throwing. Turning them into `result->Success` made a failed bubble
        // indistinguishable from a delivered one on the Dart side (B79 defect).
        // Only a literal "OK" may be reported as success; everything else has
        // to cross the boundary as a platform error.
        const std::string status = ShowBubble(title, body);
        if (status == "OK") {
          result->Success(flutter::EncodableValue(status));
          return;
        }
        // Error codes are ASCII by contract (they ride the standard codec).
        std::string code =
            status.rfind("ERR:", 0) == 0 ? status.substr(4) : status;
        if (code.empty()) {
          code = "bubble_failed";
        }
        result->Error(code, "PC reminder bubble could not be delivered");
      });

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
  // Order matters: the method channel talks to the engine messenger while it
  // unregisters, so it has to go before the controller is released.
  DestroyBubbleInfrastructure();

  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::SetHideOnClose(bool hide_on_close) {
  hide_on_close_ = hide_on_close;
}

void FlutterWindow::ShowWindowFromDart() {
  HWND handle = GetHandle();
  if (handle == nullptr) {
    return;
  }
  ShowWindow(handle, SW_SHOW);
  SetForegroundWindow(handle);
}

flutter::BinaryMessenger* FlutterWindow::GetBinaryMessenger() {
  if (!flutter_controller_ || !flutter_controller_->engine()) {
    return nullptr;
  }
  // NOTE: the FlutterEngine accessor is messenger(), not binary_messenger().
  return flutter_controller_->engine()->messenger();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Tray mode is handled here, on purpose, BEFORE the plugin hook and before
  // DefWindowProc:
  //   * DefWindowProc on WM_CLOSE destroys the window, which ends the Flutter
  //     message loop and quits the process - the app would disappear from the
  //     taskbar and from the tray at the same time;
  //   * a plugin level "prevent close" only covers the closes that the plugin
  //     itself raises, not the WM_CLOSE that Windows sends when the user
  //     clicks the X button.
  // So the X button is turned into "hide to tray" right here.
  if (message == WM_CLOSE && hide_on_close_) {
    ShowWindow(hwnd, SW_HIDE);
    return 0;
  }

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

bool FlutterWindow::EnsureBubbleWindow() {
  if (bubble_window_ != nullptr) {
    return true;
  }
  if (!bubble_class_registered_) {
    WNDCLASSEXW window_class = {};
    window_class.cbSize = sizeof(WNDCLASSEXW);
    window_class.lpfnWndProc = FlutterWindow::BubbleWndProc;
    window_class.hInstance = ::GetModuleHandleW(nullptr);
    window_class.lpszClassName = kPcNotifyWindowClass;
    if (::RegisterClassExW(&window_class) == 0) {
      if (::GetLastError() != ERROR_CLASS_ALREADY_EXISTS) {
        return false;
      }
      // Somebody else in this process owns the class, so leave it registered
      // on teardown.
    } else {
      bubble_class_registered_ = true;
    }
  }
  bubble_window_ = ::CreateWindowExW(
      0, kPcNotifyWindowClass, L"", 0, 0, 0, 0, 0, HWND_MESSAGE, nullptr,
      ::GetModuleHandleW(nullptr), this);
  return bubble_window_ != nullptr;
}

LRESULT CALLBACK FlutterWindow::BubbleWndProc(HWND window, UINT const message,
                                              WPARAM const wparam,
                                              LPARAM const lparam) noexcept {
  if (message == WM_NCCREATE) {
    const auto* create = reinterpret_cast<const CREATESTRUCTW*>(lparam);
    ::SetWindowLongPtrW(window, GWLP_USERDATA,
                        reinterpret_cast<LONG_PTR>(create->lpCreateParams));
  }
  auto* self = reinterpret_cast<FlutterWindow*>(
      ::GetWindowLongPtrW(window, GWLP_USERDATA));
  if (message == WM_TIMER && wparam == kPcNotifyCleanupTimerId) {
    // The balloon has been up long enough; drop the icon so the app never
    // leaves a permanent notification-area entry behind.
    ::KillTimer(window, kPcNotifyCleanupTimerId);
    if (self != nullptr) {
      self->RemoveBubbleIcon();
    }
    return 0;
  }
  return ::DefWindowProcW(window, message, wparam, lparam);
}

void FlutterWindow::RemoveBubbleIcon() {
  if (!bubble_icon_added_) {
    return;
  }
  NOTIFYICONDATAW icon = {};
  icon.cbSize = sizeof(NOTIFYICONDATAW);
  icon.hWnd = bubble_window_;
  icon.uID = kPcNotifyIconId;
  // NIM_DELETE needs nothing but the identity of the icon.
  ::Shell_NotifyIconW(NIM_DELETE, &icon);
  bubble_icon_added_ = false;
}

std::string FlutterWindow::ShowBubble(const std::string& title_utf8,
                                      const std::string& body_utf8) {
  std::wstring title;
  std::wstring body;
  if (!Utf8ToWide(title_utf8, &title) || !Utf8ToWide(body_utf8, &body)) {
    return "ERR:bad_utf8";
  }
  if (!EnsureBubbleWindow()) {
    return "ERR:create_window";
  }

  NOTIFYICONDATAW icon = {};
  icon.cbSize = sizeof(NOTIFYICONDATAW);
  icon.hWnd = bubble_window_;
  icon.uID = kPcNotifyIconId;
  icon.hIcon = ::LoadIconW(::GetModuleHandleW(nullptr),
                           MAKEINTRESOURCEW(IDI_APP_ICON));
  if (icon.hIcon == nullptr) {
    icon.hIcon = ::LoadIconW(nullptr, IDI_APPLICATION);
  }
  icon.uFlags = NIF_INFO | NIF_ICON | NIF_TIP;
  // No NIIF_NOSOUND: a reminder is supposed to interrupt.
  icon.dwInfoFlags = NIIF_INFO;
  CopyTruncated(title, kMaxInfoTitleChars, icon.szInfoTitle,
                ARRAYSIZE(icon.szInfoTitle));
  CopyTruncated(body, kMaxInfoBodyChars, icon.szInfo,
                ARRAYSIZE(icon.szInfo));
  // The tooltip is what the icon shows while the balloon is up; keep it equal
  // to the balloon title so hovering never reveals a stale plan name.
  CopyTruncated(title, ARRAYSIZE(icon.szTip) - 1, icon.szTip,
                ARRAYSIZE(icon.szTip));

  bool shown =
      ::Shell_NotifyIconW(bubble_icon_added_ ? NIM_MODIFY : NIM_ADD, &icon);
  if (!shown && bubble_icon_added_) {
    // An Explorer restart drops every icon, after which NIM_MODIFY fails;
    // re-adding is the documented way back.
    shown = ::Shell_NotifyIconW(NIM_ADD, &icon);
  }
  if (!shown) {
    RemoveBubbleIcon();
    return "ERR:shell_notify_icon";
  }
  bubble_icon_added_ = true;

  if (::SetTimer(bubble_window_, kPcNotifyCleanupTimerId,
                 kPcNotifyCleanupDelayMs, nullptr) == 0) {
    RemoveBubbleIcon();
    return "ERR:set_timer";
  }
  return "OK";
}

void FlutterWindow::DestroyBubbleInfrastructure() {
  if (bubble_window_ != nullptr) {
    ::KillTimer(bubble_window_, kPcNotifyCleanupTimerId);
  }
  RemoveBubbleIcon();
  if (bubble_window_ != nullptr) {
    ::DestroyWindow(bubble_window_);
    bubble_window_ = nullptr;
  }
  if (bubble_class_registered_) {
    // Only unregister a class this object created: registering again while it
    // is still in use would silence every later bubble.
    ::UnregisterClassW(kPcNotifyWindowClass, ::GetModuleHandleW(nullptr));
    bubble_class_registered_ = false;
  }
  pc_notify_channel_.reset();
}