import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:media_kit/media_kit.dart';
import 'package:embx/playback/media_kit_player_backend.dart';
import 'package:embx/playback/secondary_subtitle_position.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Native extends Fake implements NativePlayer {
  final properties = <String, String>{
    'track-list':
        '[{"id":1,"type":"sub","codec":"subrip"},'
        '{"id":2,"type":"sub","codec":"ass"},'
        '{"id":3,"type":"sub","codec":"hdmv_pgs_subtitle"},'
        '{"id":4,"type":"sub","codec":"subrip"}]',
    'secondary-sub-pos': '0',
    'sub-margin-y': '29',
    'sub-text/ass': 'One line',
    'secondary-sub-text': 'Another',
    'osd-width': '1280',
    'osd-height': '720',
  };
  final written = <String>[];

  @override
  Future<String> getProperty(
    String property, {
    bool waitForInitialization = true,
  }) async => properties[property] ?? (throw StateError(property));

  @override
  Future<void> setProperty(
    String property,
    String value, {
    bool waitForInitialization = true,
  }) async {
    properties[property] = value;
    written.add(property);
  }

  @override
  Future<void> observeProperty(
    String property,
    Future<void> Function(String) listener, {
    bool waitForInitialization = true,
  }) async {}
}

class _Streams extends Fake implements PlayerStream {
  final params = StreamController<VideoParams>.broadcast();
  @override
  Stream<Tracks> get tracks => const Stream.empty();
  @override
  Stream<VideoParams> get videoParams => params.stream;
  @override
  Stream<Duration> get position => const Stream.empty();
  @override
  Stream<bool> get buffering => const Stream.empty();
}

class _Player extends Fake implements Player {
  @override
  final PlatformPlayer platform = _Native();
  @override
  final _Streams stream = _Streams();
  @override
  PlayerState get state => const PlayerState();
  @override
  Future<void> setSubtitleTrack(SubtitleTrack track) async =>
      (platform as _Native).properties['sid'] = track.id;
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

const _screen = Size(1600, 900);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Player player;
  late UserPreferences prefs;
  late MediaKitPlayerBackend backend;

  Map<String, String> mpv() => (player.platform as _Native).properties;
  double place([String of = 'sub-pos']) => double.parse(mpv()[of] ?? '100');

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  Future<void> start({TargetPlatform on = TargetPlatform.windows}) async {
    debugDefaultTargetPlatformOverride = on;
    PlatformDetection.setTvMode(true);
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    player = _Player();
    backend = MediaKitPlayerBackend.forTesting(player, prefs);
    await settle();
    addTearDown(() {
      backend.dispose();
      prefs.dispose();
      PlatformDetection.setTvMode(false);
      debugDefaultTargetPlatformOverride = null;
    });
  }

  Future<void> controls(double covered, {BoxFit fit = BoxFit.contain}) =>
      backend.liftSubtitles(covered: covered, screen: _screen, fit: fit);

  Future<void> film(int width, int height) async {
    player.stream.params.add(
      VideoParams(dw: width, dh: height, gamma: 'bt.1886'),
    );
    await settle();
  }

  test('text rises to the controls and comes back down', () async {
    await start();
    await backend.configureSubtitleStyle(verticalOffset: 0.04);
    await backend.setSubtitleTrack(1, subtitleCodec: 'subrip');
    expect(mpv(), isNot(contains('sub-pos')));

    await controls(0.28);
    // mpv counts from the text's margin, so 24% of the screen is 25% of that.
    expect(place(), 75);
    await controls(0);
    expect(place(), 100);
  });

  test('styled and picture subtitles rise too', () async {
    await start();
    await backend.setSubtitleTrack(2, subtitleCodec: 'ass');
    expect(mpv()['sub-ass-override'], 'scale');
    await controls(0.28);
    expect(place(), 75);

    await backend.setSubtitleTrack(
      3,
      isBitmapSubtitle: true,
      subtitleCodec: 'pgssub',
    );
    expect(mpv()['sub-ass-override'], 'scale');
    expect(place(), 76);
    await controls(0);
    expect(place(), 100);
  });

  test('the controls never turn the styling over mid-line', () async {
    await start();
    await backend.setSubtitleTrack(2, subtitleCodec: 'ass');
    final native = player.platform as _Native..written.clear();
    await controls(0.28);
    await controls(0);
    expect(native.written, ['sub-pos', 'sub-pos']);
  });

  test("text the viewer keeps above the controls doesn't move", () async {
    await start();
    await backend.configureSubtitleStyle(verticalOffset: 0.3);
    await backend.setSubtitleTrack(1, subtitleCodec: 'subrip');
    await controls(0.28);
    expect(place(), 100);

    // Their position doesn't reach a styled subtitle, so that one still moves.
    await backend.setSubtitleTrack(2, subtitleCodec: 'ass');
    expect(place(), 75);
  });

  test('a style change and a new picture keep it where it belongs', () async {
    await start();
    await backend.configureSubtitleStyle(verticalOffset: 0.04);
    await backend.setSubtitleTrack(1, subtitleCodec: 'subrip');
    await controls(0.28);

    // As a new title does, before the style is written again.
    mpv()['sub-pos'] = '100';
    await backend.configureSubtitleStyle(textColor: 0xFFFFFFFF);
    expect(place(), 75);

    // The bars under a wide film already lift it.
    await film(1920, 804);
    expect(place(), greaterThan(75));
    await controls(0);
    expect(place(), 100);
    await backend.configureSubtitleStyle(textColor: 0xFFFFFF00);
    expect(place(), 100);
  });

  test('a second subtitle keeps its place over the first', () async {
    await start();
    await backend.configureSubtitleStyle(verticalOffset: 0.04);
    await backend.setSubtitleTrack(1, subtitleCodec: 'subrip');
    await backend.setSecondarySubtitle(embeddedTrackId: 4, codec: 'subrip');
    final before = place('secondary-sub-pos');
    await controls(0.28);
    expect(before - place('secondary-sub-pos'), closeTo(25, 1));

    await backend.disableSubtitleTrack();
    expect(place('secondary-sub-pos'), 75);
    await controls(0);
    expect(place('secondary-sub-pos'), 100);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.linux]) {
    test('nothing changes on ${platform.name}', () async {
      await start(on: platform);
      await backend.setSubtitleTrack(2, subtitleCodec: 'ass');
      await controls(0.28);
      expect(mpv(), isNot(contains('sub-pos')));
      expect(mpv()['sub-ass-override'], 'no');
    });
  }

  test('the frame is measured as the screen shows it', () {
    double height(double frame, BoxFit fit) =>
        shownFrameHeight(frameAspect: frame, screenAspect: 16 / 9, fit: fit);
    expect(height(16 / 9, BoxFit.contain), 1);
    expect(height(4 / 3, BoxFit.contain), 1);
    expect(height(32 / 9, BoxFit.contain), 0.5);
    expect(height(32 / 9, BoxFit.fill), 1);
    expect(height(8 / 9, BoxFit.cover), 2);

    double lift(double frame) =>
        subtitleLiftAbove(covered: 0.3, margin: 0.04, frameHeight: frame);
    expect(lift(1), closeTo(0.26, 1e-9));
    expect(lift(0.5), closeTo(0.06, 1e-9));
    expect(lift(0.3), 0);
  });
}
