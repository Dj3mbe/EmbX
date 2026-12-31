import 'dart:ffi' hide Size;
import 'dart:io';
import 'dart:ui';

import 'package:ffi/ffi.dart';

typedef _FindWindowNative = IntPtr Function(Pointer<Utf16>, Pointer<Utf16>);
typedef _FindWindow = int Function(Pointer<Utf16>, Pointer<Utf16>);
typedef _MonitorFromWindowNative = IntPtr Function(IntPtr, Uint32);
typedef _MonitorFromWindow = int Function(int, int);
typedef _GetMonitorInfoNative = Int32 Function(IntPtr, Pointer<Int32>);
typedef _GetMonitorInfo = int Function(int, Pointer<Int32>);

// The window class in windows/runner/win32_window.cpp.
const _windowClass = 'FLUTTER_RUNNER_WIN32_WINDOW';
const _nearestMonitor = 2;

// MONITORINFO: its own size, the monitor's rectangle, the part the taskbar
// leaves, and flags.
const _monitorInfoInts = 10;

/// The picture the monitor under the app's window shows, in pixels, or null
/// when Windows doesn't say. The app is per-monitor DPI aware, so the size
/// isn't scaled.
Size? pcMonitorSize() {
  if (!Platform.isWindows) return null;
  try {
    return _measure();
  } catch (_) {
    return null;
  }
}

Size? _measure() {
  final user32 = DynamicLibrary.open('user32.dll');
  final findWindow = user32.lookupFunction<_FindWindowNative, _FindWindow>(
    'FindWindowW',
  );
  final monitorFromWindow = user32
      .lookupFunction<_MonitorFromWindowNative, _MonitorFromWindow>(
        'MonitorFromWindow',
      );
  final getMonitorInfo = user32
      .lookupFunction<_GetMonitorInfoNative, _GetMonitorInfo>(
        'GetMonitorInfoW',
      );
  return using((arena) {
    final window = findWindow(
      _windowClass.toNativeUtf16(allocator: arena),
      nullptr,
    );
    if (window == 0) return null;
    final info = arena<Int32>(_monitorInfoInts);
    info[0] = _monitorInfoInts * sizeOf<Int32>();
    if (getMonitorInfo(monitorFromWindow(window, _nearestMonitor), info) == 0) {
      return null;
    }
    final [left, top, right, bottom] = [for (var i = 1; i < 5; i++) info[i]];
    return Size((right - left).toDouble(), (bottom - top).toDouble());
  });
}
