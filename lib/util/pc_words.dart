import 'platform_detection.dart';

/// Settings text written for a TV and its remote, said for a PC in a window on
/// Windows. Everywhere else [text] stays as it is.
String pcWords(String text) => PlatformDetection.isPc ? forPc(text) : text;

/// [text] with a PC's words in place of a TV's.
String forPc(String text) => text
    .replaceAll('this TV', 'this PC')
    .replaceAll(' on your phone', ' in your browser')
    .replaceAll('Press OK to', 'Click to')
    .replaceAll('OK tests again', 'Click to test again')
    .replaceAll('Off on TV', 'Off')
    .replaceAll(' TV', ' screen');
