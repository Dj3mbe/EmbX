import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/preference/phone_fixed_settings.dart';
import 'package:embx/data/models/media_bar_state.dart';
import 'package:embx/data/repositories/media_bar_repository.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx_design/embx_design.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _ItemsApi extends Mock implements ItemsApi {}

class _ImageApi extends Mock implements ImageApi {}

class _UserViewsApi extends Mock implements UserViewsApi {}

void main() {
  // The phone itself ignores these older looks.
  setUp(() => PhoneFixedSettings.enabled = false);
  tearDown(() => PhoneFixedSettings.enabled = true);

  tearDown(() {
    ThemeRegistry.setActiveById(ThemeRegistry.embxId);
    return GetIt.instance.reset();
  });

  Future<List<String>> slideIds({required bool themed, String? look}) async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    final prefs = UserPreferences(store);
    await prefs.set(UserPreferences.pluginSyncEnabled, false);
    await prefs.set(
      UserPreferences.mediaBarMode,
      UserPreferences.mediaBarModeEmbx,
    );
    await prefs.set(
      UserPreferences.mediaBarSourceType,
      UserPreferences.mediaBarSourceRecentlyAdded,
    );
    await prefs.set(UserPreferences.themeScreenLayouts, themed);
    ThemeRegistry.setActiveSpec(
      ThemeSpec.fromJson({
        ...ThemeRegistry.resolveById(ThemeRegistry.embxId).toStoredJson(),
        'screens': {
          'mediaBar': {
            'global': {
              'type': 'overlay',
              'look': ?look,
              'children': ['backdrop', 'logo'],
            },
          },
        },
      }),
    );

    final views = _UserViewsApi();
    when(() => views.getUserViews()).thenAnswer(
      (_) async => {
        'Items': [
          {'Id': 'lib', 'Name': 'Movies', 'CollectionType': 'movies'},
        ],
      },
    );
    final items = _ItemsApi();
    when(
      () => items.getLatestItems(
        parentId: any(named: 'parentId'),
        includeItemTypes: any(named: 'includeItemTypes'),
        limit: any(named: 'limit'),
        fields: any(named: 'fields'),
        enableImageTypes: any(named: 'enableImageTypes'),
      ),
    ).thenAnswer(
      (_) async => {
        'Items': [
          {
            'Id': 'backdrop',
            'BackdropImageTags': ['b'],
          },
          {
            'Id': 'thumb',
            'ImageTags': {'Thumb': 't'},
          },
          {'Id': 'none'},
        ],
      },
    );
    final images = _ImageApi();
    when(
      () => images.getBackdropImageUrl(
        any(),
        tag: any(named: 'tag'),
        maxWidth: any(named: 'maxWidth'),
      ),
    ).thenReturn('backdrop');
    when(
      () => images.getThumbImageUrl(
        any(),
        tag: any(named: 'tag'),
        maxWidth: any(named: 'maxWidth'),
      ),
    ).thenReturn('thumb');
    when(
      () => images.getPrimaryImageUrl(
        any(),
        tag: any(named: 'tag'),
        maxWidth: any(named: 'maxWidth'),
      ),
    ).thenReturn('primary');
    final client = _Client();
    when(() => client.userViewsApi).thenReturn(views);
    when(() => client.itemsApi).thenReturn(items);
    when(() => client.imageApi).thenReturn(images);

    final repo = MediaBarRepository(client, prefs);
    GetIt.instance.registerSingleton<MediaBarRepository>(repo);
    final state = await repo.loadItems();
    return [for (final s in (state as MediaBarReady).items) s.itemId]..sort();
  }

  test('a title with only a thumb goes on a theme tree bar', () async {
    expect(await slideIds(themed: true), ['backdrop', 'thumb']);
  });

  test('the picked style keeps needing a backdrop', () async {
    expect(await slideIds(themed: false), ['backdrop']);
  });

  test('a look bar takes the same titles as its built-in bar', () async {
    expect(await slideIds(themed: true, look: 'makd'), ['backdrop']);
  });
}
