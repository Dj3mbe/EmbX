#include "flutter_window.h"

#include <optional>

#include "flutter/generated_plugin_registrant.h"

namespace {

// Posted after a nested WM_SIZE.
constexpr UINT kResyncViewMessage = WM_APP + 2;

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

// windowManager.destroy() only posts WM_QUIT, so OnDestroy hasn't run yet.
// Without it the controller is deleted while flutter_controller_ still points
// at it, and the messages the engine sends this window during teardown crash.
FlutterWindow::~FlutterWindow() { OnDestroy(); }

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

void FlutterWindow::SizeChildToClientArea() {
  if (IsIconic(GetHandle())) {
    return;
  }
  const RECT frame = GetClientArea();
  SizeChildContent(frame.right, frame.bottom);
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == kResyncViewMessage) {
    SizeChildToClientArea();
    return 0;
  }
  if (message != WM_SIZE) {
    return RouteMessage(hwnd, message, wparam, lparam);
  }

  // The engine pumps its task queue while answering a child resize, so a task
  // that resizes the window re-enters here. A nested resize leaves the engine
  // with a stale target (white, half-size or corner-drawn UI), so the child
  // is sized once, after both have unwound.
  ++size_depth_;
  LRESULT result = 0;
  if (size_depth_ == 1) {
    result = RouteMessage(hwnd, message, wparam, lparam);
  } else {
    nested_size_ = true;
    if (flutter_controller_) {
      result = flutter_controller_
                   ->HandleTopLevelWindowProc(hwnd, message, wparam, lparam)
                   .value_or(0);
    }
  }
  if (--size_depth_ == 0 && nested_size_) {
    nested_size_ = false;
    PostMessage(hwnd, kResyncViewMessage, 0, 0);
  }
  return result;
}

LRESULT
FlutterWindow::RouteMessage(HWND hwnd, UINT const message,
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
      if (flutter_controller_) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
