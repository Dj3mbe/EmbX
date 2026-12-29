import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The BingeKings headshots, in the order the picker shows them. Each is a
/// 512 px WebP in assets/avatars/. A pick from an older set no longer in the
/// list reads as no pick.
final bkAvatars = [
  for (final i in const [
    29, 10, 42, 37, 28, 30, 33, 9,
    36, 8, 11, 46, 23, 27, 21, 44,
    12, 1, 26, 13, 5, 14, 39, 6,
    31, 19, 32, 7, 17, 22, 15, 38,
    40, 16, 45, 20, 43, 18, 34, 41,
    2, 24, 35, 25, 3, 4,
  ])
    'headshot-$i',
];

/// Shown until a picture is picked, where the account has none of its own.
const defaultAvatar = 'headshot-16';

String avatarAsset(String id) => 'assets/avatars/$id.webp';

/// The app's own profile picture for this device.
///
/// Kept in the device's local storage only: it is never sent to the Emby
/// server and never joins the synced settings, so two people sharing one
/// Emby login can each pick their own on their own TV.
class LocalAvatar {
  LocalAvatar._();

  static const _key = 'embx_local_avatar';

  /// The picked avatar's id, or null while none is picked (or before the
  /// stored value has been read, which is a few milliseconds after first use).
  static final ValueNotifier<String?> current = _read();

  static ValueNotifier<String?> _read() {
    final notifier = ValueNotifier<String?>(null);
    unawaited(
      SharedPreferences.getInstance().then((prefs) {
        final id = prefs.getString(_key);
        if (id != null && bkAvatars.contains(id)) notifier.value = id;
      }, onError: (Object _) {}),
    );
    return notifier;
  }

  static Future<void> save(String id) async {
    if (!bkAvatars.contains(id)) return;
    current.value = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, id);
  }
}
