import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/services/background_service.dart';
import 'package:embx/data/services/media_server_client_factory.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/home/home_row_selection.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _Factory extends Mock implements MediaServerClientFactory {}

class _ImageApi extends Fake implements ImageApi {
  @override
  String getBackdropImageUrl(
    String itemId, {
    int? maxWidth,
    int? index,
    String? tag,
  }) => 'backdrop/$itemId';
}

AggregatedItem _film(String id) => AggregatedItem(
  id: id,
  serverId: 'server',
  rawData: {
    'Id': id,
    'Type': 'Movie',
    'BackdropImageTags': const ['a'],
  },
);

void main() {
  setUp(() async {
    await GetIt.instance.reset();
    final client = _Client();
    when(() => client.imageApi).thenReturn(_ImageApi());
    final factory = _Factory();
    when(() => factory.clientForServerOrActive(any())).thenReturn(client);
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    GetIt.instance
      ..registerSingleton<MediaServerClientFactory>(factory)
      ..registerSingleton<UserPreferences>(UserPreferences(store));
  });

  tearDown(() => GetIt.instance.reset());

  void run(
    void Function(
      FakeAsync async,
      HomeRowSelection home,
      void Function(String id) libraryShows,
    )
    body,
  ) => fakeAsync((async) {
    final backgrounds = BackgroundService();
    GetIt.instance.registerSingleton<BackgroundService>(backgrounds);
    final home = HomeRowSelection();
    home.select(_film('home'));
    async.elapse(const Duration(seconds: 1));
    expect(home.backdropUrl.value, 'backdrop/home');
    body(async, home, (id) {
      backgrounds.setBackground(_film(id), context: BlurContext.browsing);
      async.flushMicrotasks();
    });
    home.dispose();
    backgrounds.dispose();
  });

  test('a library over Home leaves the picture behind Home alone', () {
    run((async, home, libraryShows) {
      final seen = <String?>[];
      home.backdropUrl.addListener(() => seen.add(home.backdropUrl.value));

      home.cover();
      libraryShows('library');
      home.uncover();
      home.select(_film('home'));
      libraryShows('library-last');
      async.elapse(const Duration(seconds: 1));

      expect(seen, isEmpty);
      expect(home.backdropUrl.value, 'backdrop/home');
    });
  });

  test('a card left at once still gets its picture', () {
    run((async, home, libraryShows) {
      home.select(_film('next'));
      home.cover();
      async.elapse(const Duration(seconds: 1));
      libraryShows('library');

      expect(home.backdropUrl.value, 'backdrop/next');
    });
  });

  test('Home follows its own cards again after a return', () {
    run((async, home, libraryShows) {
      home.cover();
      libraryShows('library');
      home.uncover();
      home.select(_film('next'));
      async.elapse(const Duration(seconds: 1));

      expect(home.backdropUrl.value, 'backdrop/next');
    });
  });

  test('the media bar sets the picture as soon as Home is back', () {
    run((async, home, libraryShows) {
      home.cover();
      home.uncover();
      home.select(null, preserveBackground: true);
      GetIt.instance<BackgroundService>().setBackgroundUrl('media-bar');
      async.flushMicrotasks();

      expect(home.backdropUrl.value, 'media-bar');
    });
  });
}
