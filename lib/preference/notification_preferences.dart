import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';

import '../auth/repositories/session_repository.dart';

enum NewMediaScope { all, watching }

/// The signed-in user's choice of server plugin alerts. The keys keep the
/// `seerr_` prefix they were first saved under, so earlier choices carry over.
class NotificationPreferences {
  NotificationPreferences(this._store);

  final PreferenceStore _store;

  String _userKey(String key) {
    final uid = GetIt.instance.isRegistered<SessionRepository>()
        ? GetIt.instance<SessionRepository>().activeUserId ?? ''
        : '';
    return 'seerr_${key}_$uid';
  }

  // Off by default: library churn (upgrades, re-scans) is noisy.
  Preference<bool> get notifyOnNewMediaPref =>
      Preference(key: _userKey('notify_new_media'), defaultValue: false);
  Preference<bool> get notifyOnRecordingsPref =>
      Preference(key: _userKey('notify_recordings'), defaultValue: true);
  EnumPreference<NewMediaScope> get newMediaScopePref => EnumPreference(
    key: _userKey('new_media_scope'),
    defaultValue: NewMediaScope.all,
    values: NewMediaScope.values,
  );

  /// Comma separated library ids, empty for every library.
  Preference<String> get newMediaLibraryIdsPref =>
      Preference(key: _userKey('new_media_libraries'), defaultValue: '');
  Preference<bool> get quietHoursEnabledPref =>
      Preference(key: _userKey('quiet_hours_enabled'), defaultValue: false);
  Preference<String> get quietHoursStartPref =>
      Preference(key: _userKey('quiet_hours_start'), defaultValue: '22:00');
  Preference<String> get quietHoursEndPref =>
      Preference(key: _userKey('quiet_hours_end'), defaultValue: '07:00');

  /// Server keys of choices changed here that haven't reached the server yet.
  /// Only these go up, so an admin default keeps applying to every choice the
  /// user never touched.
  Set<String> get dirty => {
    ...(_store.getString(_userKey('notify_prefs_dirty')) ?? '')
        .split(',')
        .where((key) => key.isNotEmpty),
  };

  Future<void> setDirty(Set<String> keys) =>
      _store.setString(_userKey('notify_prefs_dirty'), keys.join(','));
}
