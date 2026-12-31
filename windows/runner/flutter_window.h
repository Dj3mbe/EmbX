#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>

#include "hdr_display.h"
#include "video_window.h"
#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  LRESULT RouteMessage(HWND window, UINT const message, WPARAM const wparam,
                       LPARAM const lparam) noexcept;

  void SizeChildToClientArea();

  // Runs the position timer while there is a video window to keep in place.
  void UpdateVideoTimer();

  // WM_SIZE re-entrancy, see MessageHandler.
  int size_depth_ = 0;
  bool nested_size_ = false;

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  std::unique_ptr<VideoWindow> video_window_;
  std::unique_ptr<HdrDisplay> hdr_display_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
