import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<PreferenceStore> _store(Map<String, Object> initial) async {
  SharedPreferences.setMockInitialValues(initial);
  final store = PreferenceStore();
  await store.init();
  return store;
}

void main() {
  for (final removed in ['moonPhases', 'moonfinPhases', 'neonfinPhases']) {
    test('a saved $removed falls back to the spinner', () async {
      final store = await _store({'loading_animation_image': removed});
      expect(
        store.get(UserPreferences.loadingAnimationImage),
        LoadingAnimationImage.spinner,
      );
    });
  }

  test('the other saved choices are read as before', () async {
    for (final kept in LoadingAnimationImage.values) {
      final store = await _store({'loading_animation_image': kept.name});
      expect(store.get(UserPreferences.loadingAnimationImage), kept);
    }
  });
}
