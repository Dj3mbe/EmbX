import 'package:package_info_plus/package_info_plus.dart';

/// True when the app was updated over an older install rather than freshly
/// installed.
Future<bool> isUpdatedInstall() async {
  try {
    final info = await PackageInfo.fromPlatform();
    final installed = info.installTime;
    final updated = info.updateTime;
    return installed != null && updated != null && updated.isAfter(installed);
  } catch (_) {
    return false;
  }
}
