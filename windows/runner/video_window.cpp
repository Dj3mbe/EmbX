#include "video_window.h"

#include <flutter/standard_method_codec.h>

#include <string>
#include <utility>

namespace {

constexpr const wchar_t kClassName[] = L"EMBX_VIDEO";

// Hiding a window with a live swapchain stalls mpv's presentation, and the
// sound with it, so a hidden video is moved off the screen instead.
constexpr int kParkedOrigin = -32000;

int GetInt(const flutter::EncodableMap& map, const char* key) {
  const auto it = map.find(flutter::EncodableValue(std::string(key)));
  if (it == map.end()) {
    return 0;
  }
  if (const auto* value = std::get_if<int32_t>(&it->second)) {
    return *value;
  }
  if (const auto* value = std::get_if<int64_t>(&it->second)) {
    return static_cast<int>(*value);
  }
  return 0;
}

bool GetBool(const flutter::EncodableMap& map, const char* key) {
  const auto it = map.find(flutter::EncodableValue(std::string(key)));
  const auto* value =
      it == map.end() ? nullptr : std::get_if<bool>(&it->second);
  return value != nullptr && *value;
}

// Clicks and focus belong to the app's window in front.
LRESULT CALLBACK VideoWndProc(HWND window, UINT message, WPARAM wparam,
                              LPARAM lparam) noexcept {
  switch (message) {
    case WM_NCHITTEST:
      return HTTRANSPARENT;
    case WM_MOUSEACTIVATE:
      return MA_NOACTIVATE;
  }
  return DefWindowProc(window, message, wparam, lparam);
}

bool RegisterVideoClass() {
  static const bool registered = [] {
    WNDCLASS window_class = {};
    window_class.lpfnWndProc = VideoWndProc;
    window_class.hInstance = GetModuleHandle(nullptr);
    window_class.lpszClassName = kClassName;
    window_class.hCursor = LoadCursor(nullptr, IDC_ARROW);
    // Black wherever mpv has nothing to show, rather than the desktop.
    window_class.hbrBackground =
        static_cast<HBRUSH>(GetStockObject(BLACK_BRUSH));
    return RegisterClass(&window_class) != 0;
  }();
  return registered;
}

// SetWindowCompositionAttribute isn't in the SDK headers.
struct AccentPolicy {
  int state;
  int flags;
  unsigned int color;
  int animation;
};

struct CompositionAttributeData {
  int attribute;
  void* data;
  size_t size;
};

using SetWindowCompositionAttributeFn =
    BOOL(WINAPI*)(HWND, CompositionAttributeData*);

// Lets what is behind |window| show wherever Flutter drew nothing.
bool SetSeeThrough(HWND window, bool see_through) {
  const HMODULE user32 = GetModuleHandleW(L"user32.dll");
  if (user32 == nullptr) {
    return false;
  }
  const auto set_attribute = reinterpret_cast<SetWindowCompositionAttributeFn>(
      GetProcAddress(user32, "SetWindowCompositionAttribute"));
  if (set_attribute == nullptr) {
    return false;
  }
  constexpr int kAccentPolicy = 19;
  constexpr int kTransparentGradient = 2;
  AccentPolicy policy = {see_through ? kTransparentGradient : 0, 2, 0, 0};
  CompositionAttributeData data = {kAccentPolicy, &policy, sizeof(policy)};
  return set_attribute(window, &data) != FALSE;
}

}  // namespace

VideoWindow::VideoWindow(flutter::BinaryMessenger* messenger, HWND app_window,
                         std::function<void()> on_window_changed)
    : on_window_changed_(std::move(on_window_changed)),
      app_window_(app_window) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "embx/hdr_video",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    HandleMethod(call, std::move(result));
  });
}

VideoWindow::~VideoWindow() {
  channel_->SetMethodCallHandler(nullptr);
  Destroy();
}

void VideoWindow::HandleMethod(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
  const flutter::EncodableMap map =
      args != nullptr ? *args : flutter::EncodableMap();
  const std::string& method = call.method_name();

  if (method == "create") {
    // Mode 0 asks for a window in front of the app's, which isn't built. The
    // error keeps the video on the texture.
    const int64_t handle = GetInt(map, "dwmMode") != 0 ? Create() : 0;
    if (handle == 0) {
      result->Error("create_failed", "could not create the video window");
      return;
    }
    on_window_changed_();
    result->Success(flutter::EncodableValue(handle));
    return;
  }
  if (method == "setGeometry") {
    const int x = GetInt(map, "x");
    const int y = GetInt(map, "y");
    SetGeometry({x, y, x + GetInt(map, "width"), y + GetInt(map, "height")});
    result->Success();
    return;
  }
  if (method == "setVisible") {
    SetVisible(GetBool(map, "visible"));
    result->Success();
    return;
  }
  if (method == "destroy") {
    Destroy();
    result->Success();
    return;
  }
  result->NotImplemented();
}

int64_t VideoWindow::Create() {
  if (window_ != nullptr) {
    return reinterpret_cast<int64_t>(window_);
  }
  if (app_window_ == nullptr || !RegisterVideoClass()) {
    return 0;
  }

  // The player screen isn't laid out yet, and mpv can't make a swapchain for
  // an empty window.
  if (IsRectEmpty(&geometry_)) {
    GetClientRect(app_window_, &geometry_);
  }

  // Kept out of the taskbar and alt-tab, and never focused.
  window_ = CreateWindowEx(WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW, kClassName, L"",
                           WS_POPUP | WS_CLIPCHILDREN, 0, 0, 1, 1, nullptr,
                           nullptr, GetModuleHandle(nullptr), nullptr);
  if (window_ == nullptr) {
    return 0;
  }
  // On the screen from the start, so mpv sees the right display. The app's
  // window covers it until the player screen asks for it.
  parked_ = false;
  Place(true);
  return reinterpret_cast<int64_t>(window_);
}

void VideoWindow::SetGeometry(const RECT& rect) {
  geometry_ = rect;
  if (window_ != nullptr && !parked_ && !IsRectEmpty(&rect)) {
    Place(false);
  }
}

void VideoWindow::SetVisible(bool visible) {
  if (window_ == nullptr) {
    return;
  }
  parked_ = !visible;
  if (!visible) {
    SetWindowPos(window_, nullptr, kParkedOrigin, kParkedOrigin, 0, 0,
                 SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
    return;
  }
  if (!see_through_) {
    see_through_ = SetSeeThrough(app_window_, true);
  }
  Place(true);
}

void VideoWindow::Place(bool show) {
  if (IsIconic(app_window_)) {
    SetWindowPos(window_, nullptr, kParkedOrigin, kParkedOrigin, 0, 0,
                 SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
    return;
  }
  POINT origin = {geometry_.left, geometry_.top};
  ClientToScreen(app_window_, &origin);
  SetWindowPos(window_, app_window_, origin.x, origin.y,
               geometry_.right - geometry_.left,
               geometry_.bottom - geometry_.top,
               SWP_NOACTIVATE | (show ? SWP_SHOWWINDOW : 0));
}

void VideoWindow::SyncPosition() {
  if (window_ == nullptr) {
    return;
  }
  const HMONITOR monitor =
      MonitorFromWindow(app_window_, MONITOR_DEFAULTTONEAREST);
  if (last_monitor_ != nullptr && monitor != last_monitor_) {
    channel_->InvokeMethod("monitorChanged", nullptr);
  }
  last_monitor_ = monitor;
  if (!parked_) {
    Place(false);
  }
}

void VideoWindow::DisplayChanged() {
  if (window_ != nullptr) {
    channel_->InvokeMethod("monitorChanged", nullptr);
  }
}

void VideoWindow::Destroy() {
  if (window_ == nullptr) {
    return;
  }
  if (see_through_) {
    SetSeeThrough(app_window_, false);
    see_through_ = false;
  }
  DestroyWindow(window_);
  window_ = nullptr;
  last_monitor_ = nullptr;
  on_window_changed_();
}
