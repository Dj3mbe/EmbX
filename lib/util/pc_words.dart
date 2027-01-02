import 'platform_detection.dart';

/// Settings text written for a TV and its remote, said for a PC in a window on
/// Windows and for a phone or tablet. On a TV [text] stays as it is.
String pcWords(String text) => PlatformDetection.isPc
    ? forPc(text)
    : PlatformDetection.useMobileUi
    ? forPhone(text)
    : text;

/// [text] with a phone's words in place of a TV's.
String forPhone(String text) => text
    .replaceAll('this TV', 'this device')
    .replaceAll('your TV', 'your screen')
    .replaceAll('Press OK to', 'Tap to')
    .replaceAll('OK tests again', 'Tap to test again')
    .replaceAll('Jellyfin or Emby', 'Emby')
    .replaceAll('Jellyfin', 'Emby');

/// [forPhone] on a phone or tablet, and [text] as it is everywhere else.
String phoneWords(String text) =>
    PlatformDetection.useMobileUi ? forPhone(text) : text;

/// [text] with a PC's words in place of a TV's.
String forPc(String text) => text
    .replaceAll('this TV', 'this PC')
    .replaceAll(' on your phone', ' in your browser')
    .replaceAll('Press OK to', 'Click to')
    .replaceAll('OK tests again', 'Click to test again')
    .replaceAll('Off on TV', 'Off')
    .replaceAll(' TV', ' screen');
