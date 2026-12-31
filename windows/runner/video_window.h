#ifndef RUNNER_VIDEO_WINDOW_H_
#define RUNNER_VIDEO_WINDOW_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <cstdint>
#include <functional>
#include <memory>

// The window mpv draws video into. On a texture inside the app, Flutter picks
// up frames on its own schedule and motion stutters. In its own window mpv
// paces them against the display.
//
// It sits directly behind the app's window, which turns see-through while a
// video plays, so Flutter still draws the controls over the picture. The app
// owns the window's life and place (lib/playback/hdr_video_window.dart), and
// mpv the swapchain it creates once it is given the handle.
class VideoWindow {
 public:
  // |on_window_changed| fires when the window appears or goes away, so the
  // position timer only runs in between.
  VideoWindow(flutter::BinaryMessenger* messenger, HWND app_window,
              std::function<void()> on_window_changed);
  ~VideoWindow();

  VideoWindow(const VideoWindow&) = delete;
  VideoWindow& operator=(const VideoWindow&) = delete;

  // Follows the app's window as it moves, resizes or changes order.
  void SyncPosition();

  // Windows changed a display's mode, its HDR switch included, which mpv
  // doesn't see for itself.
  void DisplayChanged();

  bool exists() const { return window_ != nullptr; }

 private:
  void HandleMethod(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  int64_t Create();
  void SetGeometry(const RECT& rect);
  void SetVisible(bool visible);
  void Destroy();
  void Place(bool show);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::function<void()> on_window_changed_;

  HWND app_window_ = nullptr;
  HWND window_ = nullptr;

  // The video's place in the app window's client area.
  RECT geometry_ = {};

  // Moved off the screen, where the position timer has to leave it.
  bool parked_ = false;

  bool see_through_ = false;

  // mpv settles on the display's colors when it creates the swapchain, so a
  // move to another monitor has to be passed on.
  HMONITOR last_monitor_ = nullptr;
};

#endif  // RUNNER_VIDEO_WINDOW_H_
