#include "hdr_display.h"

#include <flutter/standard_method_codec.h>

#include <cwchar>
#include <optional>
#include <vector>

namespace {

// Windows 11 24H2 tells HDR apart from automatic color management, which the
// older call reports as the same thing. Not in every SDK's headers.
constexpr auto kGetColorInfo2 =
    static_cast<DISPLAYCONFIG_DEVICE_INFO_TYPE>(15);
constexpr auto kSetHdrState = static_cast<DISPLAYCONFIG_DEVICE_INFO_TYPE>(16);

struct ColorInfo2 {
  DISPLAYCONFIG_DEVICE_INFO_HEADER header;
  UINT32 flags;
  DISPLAYCONFIG_COLOR_ENCODING encoding;
  UINT32 bits_per_channel;
  UINT32 mode;
};
constexpr UINT32 kHdrSupported = 1u << 4;
constexpr UINT32 kModeHdr = 2;

struct HdrState {
  DISPLAYCONFIG_DEVICE_INFO_HEADER header;
  UINT32 enable;
};

struct Target {
  LUID adapter;
  UINT32 id;
};

struct State {
  bool supported;
  bool enabled;
};

template <typename T>
void Address(T* packet, DISPLAYCONFIG_DEVICE_INFO_TYPE type,
             const Target& target) {
  packet->header.type = type;
  packet->header.size = sizeof(T);
  packet->header.adapterId = target.adapter;
  packet->header.id = target.id;
}

std::optional<Target> FindTarget(HWND window) {
  MONITORINFOEXW monitor = {};
  monitor.cbSize = sizeof(monitor);
  if (!GetMonitorInfoW(MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST),
                       &monitor)) {
    return std::nullopt;
  }

  std::vector<DISPLAYCONFIG_PATH_INFO> paths;
  std::vector<DISPLAYCONFIG_MODE_INFO> modes;
  LONG result = ERROR_INSUFFICIENT_BUFFER;
  // A monitor plugged in between the two calls makes the buffers too small.
  for (int i = 0; i < 3 && result == ERROR_INSUFFICIENT_BUFFER; ++i) {
    UINT32 path_count = 0;
    UINT32 mode_count = 0;
    if (GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, &path_count,
                                    &mode_count) != ERROR_SUCCESS) {
      return std::nullopt;
    }
    paths.resize(path_count);
    modes.resize(mode_count);
    result = QueryDisplayConfig(QDC_ONLY_ACTIVE_PATHS, &path_count,
                                paths.data(), &mode_count, modes.data(),
                                nullptr);
    paths.resize(path_count);
  }
  if (result != ERROR_SUCCESS) {
    return std::nullopt;
  }

  for (const auto& path : paths) {
    DISPLAYCONFIG_SOURCE_DEVICE_NAME source = {};
    Address(&source, DISPLAYCONFIG_DEVICE_INFO_GET_SOURCE_NAME,
            {path.sourceInfo.adapterId, path.sourceInfo.id});
    if (DisplayConfigGetDeviceInfo(&source.header) == ERROR_SUCCESS &&
        wcscmp(source.viewGdiDeviceName, monitor.szDevice) == 0) {
      return Target{path.targetInfo.adapterId, path.targetInfo.id};
    }
  }
  return std::nullopt;
}

std::optional<State> ReadState(const Target& target) {
  ColorInfo2 current = {};
  Address(&current, kGetColorInfo2, target);
  if (DisplayConfigGetDeviceInfo(&current.header) == ERROR_SUCCESS) {
    return State{(current.flags & kHdrSupported) != 0,
                 current.mode == kModeHdr};
  }

  DISPLAYCONFIG_GET_ADVANCED_COLOR_INFO older = {};
  Address(&older, DISPLAYCONFIG_DEVICE_INFO_GET_ADVANCED_COLOR_INFO, target);
  if (DisplayConfigGetDeviceInfo(&older.header) != ERROR_SUCCESS) {
    return std::nullopt;
  }
  // Wide color enforced is color management on a normal screen, not HDR.
  return State{older.advancedColorSupported != 0,
               older.advancedColorEnabled != 0 &&
                   older.wideColorEnforced == 0};
}

bool WriteState(const Target& target, bool enable) {
  HdrState current = {};
  Address(&current, kSetHdrState, target);
  current.enable = enable ? 1 : 0;
  if (DisplayConfigSetDeviceInfo(&current.header) == ERROR_SUCCESS) {
    return true;
  }

  DISPLAYCONFIG_SET_ADVANCED_COLOR_STATE older = {};
  Address(&older, DISPLAYCONFIG_DEVICE_INFO_SET_ADVANCED_COLOR_STATE, target);
  older.enableAdvancedColor = enable ? 1 : 0;
  return DisplayConfigSetDeviceInfo(&older.header) == ERROR_SUCCESS;
}

}  // namespace

HdrDisplay::HdrDisplay(flutter::BinaryMessenger* messenger, HWND app_window)
    : app_window_(app_window) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "embx/hdr_display",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() == "getHdrState") {
      const auto target = FindTarget(app_window_);
      const auto state = target ? ReadState(*target) : std::nullopt;
      if (!state) {
        result->Error("unreadable", "could not read the display");
        return;
      }
      result->Success(flutter::EncodableValue(flutter::EncodableMap{
          {flutter::EncodableValue("supported"),
           flutter::EncodableValue(state->supported)},
          {flutter::EncodableValue("enabled"),
           flutter::EncodableValue(state->enabled)},
      }));
      return;
    }
    if (call.method_name() == "setHdrEnabled") {
      const auto* enable = std::get_if<bool>(call.arguments());
      const bool done =
          enable != nullptr && (*enable ? TurnOn() : TurnOff());
      result->Success(flutter::EncodableValue(done));
      return;
    }
    result->NotImplemented();
  });
}

HdrDisplay::~HdrDisplay() {
  channel_->SetMethodCallHandler(nullptr);
  TurnOff();
}

bool HdrDisplay::TurnOn() {
  const auto target = FindTarget(app_window_);
  if (!target || !WriteState(*target, true)) {
    return false;
  }
  turned_on_ = true;
  adapter_ = target->adapter;
  target_ = target->id;
  return true;
}

bool HdrDisplay::TurnOff() {
  if (!turned_on_) {
    return false;
  }
  turned_on_ = false;
  return WriteState({adapter_, target_}, false);
}
