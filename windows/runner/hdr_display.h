#ifndef RUNNER_HDR_DISPLAY_H_
#define RUNNER_HDR_DISPLAY_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>

// Windows' own HDR switch for the monitor the app is on
// (lib/util/auto_hdr_switcher.dart). mpv sends HDR only while it's on, since
// an HDR picture on a screen in its normal mode comes out washed out.
class HdrDisplay {
 public:
  HdrDisplay(flutter::BinaryMessenger* messenger, HWND app_window);
  ~HdrDisplay();

  HdrDisplay(const HdrDisplay&) = delete;
  HdrDisplay& operator=(const HdrDisplay&) = delete;

 private:
  bool TurnOn();
  bool TurnOff();

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  HWND app_window_ = nullptr;

  // The monitor EmbX turned HDR on for. It's put back even if the window has
  // moved to another one since, or the app closes with a film on.
  bool turned_on_ = false;
  LUID adapter_ = {};
  UINT32 target_ = 0;
};

#endif  // RUNNER_HDR_DISPLAY_H_
