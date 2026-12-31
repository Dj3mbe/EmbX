import 'package:embx/playback/media_kit_player_backend.dart';
import 'package:embx/preference/preference_constants.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<UserPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues({});
  final store = PreferenceStore();
  await store.init();
  return UserPreferences(store);
}

/// Sound on a Windows PC.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;

  tearDownAll(() => debugDefaultTargetPlatformOverride = null);

  test('nothing is passed through until the viewer asks for it', () async {
    final prefs = await _prefs();
    expect(
      prefs.get(UserPreferences.audioPassthroughMode),
      AudioPassthroughMode.disabled,
    );
    expect(MediaKitPlayerBackend.passthroughCodecsFor(prefs), isEmpty);
  });

  test('Manual starts with every format off', () async {
    final prefs = await _prefs();
    await prefs.setAudioPassthroughMode(AudioPassthroughMode.manual);
    expect(MediaKitPlayerBackend.passthroughCodecsFor(prefs), isEmpty);
    await prefs.set(UserPreferences.ac3PassthroughEnabled, true);
    expect(MediaKitPlayerBackend.passthroughCodecsFor(prefs), {
      PassthroughCodec.ac3,
    });
  });

  test('a format the receiver refuses can fall back on shared sound', () {
    final properties = MediaKitPlayerBackend.passthroughMpvPropertiesFromSet(
      {PassthroughCodec.ac3},
      downmixToStereo: false,
      includeAudioExclusive: true,
      keepSharedOutput: true,
    );
    expect(properties, {'audio-spdif': 'ac3', 'audio-exclusive': 'no'});
  });

  test('downmix and the channel limit decide the speakers', () async {
    final prefs = await _prefs();
    expect(MediaKitPlayerBackend.audioChannelsFor(prefs), 'auto');
    await prefs.set(UserPreferences.maxAudioChannels, 6);
    expect(MediaKitPlayerBackend.audioChannelsFor(prefs), '5.1');
    await prefs.set(UserPreferences.downmixToStereo, true);
    expect(MediaKitPlayerBackend.audioChannelsFor(prefs), 'stereo');
  });
}
