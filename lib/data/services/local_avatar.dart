import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The BingeKings headshots, in the order the picker shows them. Each is a
/// 512 px WebP in assets/avatars/. A pick from an older set no longer in the
/// list reads as no pick.
final bkAvatars = [
  for (final i in const [
    3, 41, 32, 39, 1, 24, 7, 6,
    28, 36, 15, 9, 34, 47, 17, 38,
    45, 46, 30, 11, 5, 12, 22, 16,
    44, 8, 40, 10, 21, 25, 14, 48,
    20, 18, 23, 27, 26, 43, 29, 4,
    42, 35, 31, 33, 2, 19, 37, 13,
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
