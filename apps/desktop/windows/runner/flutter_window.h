#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <string>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

  // Tray mode: when armed, a close request (the window's X button, or a
  // WM_CLOSE from anywhere) hides the window instead of destroying it, so the
  // process keeps running with only a tray icon.
  void SetHideOnClose(bool hide_on_close);

  // Shows and focuses the window again (called from Dart when the user picks
  // "show window" in the tray menu).
  void ShowWindowFromDart();

  // The messenger of the hosted engine, used to set up method channels.
  flutter::BinaryMessenger* GetBinaryMessenger();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Whether WM_CLOSE should hide the window instead of destroying it.
  bool hide_on_close_ = false;

  // PC reminder bubble, driven by the `com.fluxlog.app/pc_notify` channel.
  //
  // The shell only shows a balloon for an icon that lives in the notification
  // area, so one bubble is: NIM_ADD an icon, hand it an NIF_INFO payload, then
  // NIM_DELETE it again from a one-shot timer. Nothing stays resident - no tray
  // icon survives and no window becomes visible.
  //
  // The cleanup timer is hosted by its own message-only window instead of by
  // the Flutter window, so a window hidden to the tray still receives WM_TIMER
  // and the timer id cannot collide with the view's own timers.

  // Creates the message-only sink window on first use.
  bool EnsureBubbleWindow();

  // Raises one balloon. Returns "OK", or an "ERR:<reason>" string that Dart
  // reports as a failed (and therefore not marked as fired) reminder.
  std::string ShowBubble(const std::string& title_utf8,
                         const std::string& body_utf8);

  // Drops the temporary notification-area icon. Safe when none exists.
  void RemoveBubbleIcon();

  // Kills the timer, drops the icon, destroys the sink window, unregisters the
  // window class and releases the method channel. Idempotent; called from
  // OnDestroy() and from the destructor.
  void DestroyBubbleInfrastructure();

  // Window procedure of the message-only sink: owns the cleanup timer.
  static LRESULT CALLBACK BubbleWndProc(HWND window, UINT message,
                                        WPARAM wparam, LPARAM lparam) noexcept;

  // Method channel driven from Dart
  // (apps/desktop/lib/src/reminders/plan_item_reminder.dart).
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      pc_notify_channel_;

  // Message-only window that receives the balloon cleanup timer.
  HWND bubble_window_ = nullptr;

  // Whether the notification-area icon is currently added.
  bool bubble_icon_added_ = false;

  // Whether this object registered the sink window class (and must drop it).
  bool bubble_class_registered_ = false;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_