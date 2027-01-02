import 'package:embx/preference/phone_fixed_settings.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:embx/ui/screens/home/home_row_card_image.dart';
import 'package:embx/ui/widgets/info_area.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:mocktail/mocktail.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Mock implements MediaServerClient {}

class _Items extends Mock implements ItemsApi {}

const _leftOut = {'DateCreated', 'DateLastMediaAdded', 'PrimaryImageAspectRatio'};

final _episode = <String, dynamic>{
  'Id': 'e1',
  'Name': 'Under and Alone',
  'Type': 'Episode',
  'SeriesId': 's1',
  'SeriesName': 'Lantern Bay',
  'SeriesPrimaryImageTag': 'poster',
  'IndexNumber': 8,
  'ParentIndexNumber': 1,
  'ProductionYear': 2026,
  'RunTimeTicks': 26400000000,
  'CommunityRating': 8.4,
  'CriticRating': 91,
  'OfficialRating': 'TV-14',
  'Genres': ['Drama'],
  'Overview': 'The harbour goes dark.',
  'ImageTags': {'Primary': 'still'},
  'ParentBackdropItemId': 's1',
  'ParentBackdropImageTags': ['backdrop'],
  'DateCreated': '2026-12-27T10:00:00Z',
  'PrimaryImageAspectRatio': 1.78,
};

final _show = <String, dynamic>{
  'Id': 's2',
  'Name': 'Glass Orchard',
  'Type': 'Series',
  'Status': 'Continuing',
  'ProductionYear': 2024,
  'Overview': 'A family keeps bees.',
  'ProviderIds': {'Tmdb': '42'},
  'UserData': {'UnplayedItemCount': 3},
  'ImageTags': {'Primary': 'poster2'},
  'DateCreated': '2024-02-01T00:00:00Z',
  'DateLastMediaAdded': '2026-12-26T00:00:00Z',
  'PrimaryImageAspectRatio': 0.67,
};

void main() {
  // The phone itself ignores these older looks.
  setUp(() => PhoneFixedSettings.enabled = false);
  tearDown(() => PhoneFixedSettings.enabled = true);

  late _Items items;
  late RowDataSource source;
  late UserPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = PreferenceStore();
    await store.init();
    prefs = UserPreferences(store);
    GetIt.instance.registerSingleton<UserPreferences>(prefs);
    items = _Items();
    // Answers as the server does: without a field nobody asked for.
    when(
      () => items.getLatestItems(
        parentId: any(named: 'parentId'),
        limit: any(named: 'limit'),
        fields: any(named: 'fields'),
        enableImageTypes: any(named: 'enableImageTypes'),
        imageTypeLimit: any(named: 'imageTypeLimit'),
      ),
    ).thenAnswer((call) async {
      final asked = (call.namedArguments[#fields] as String).split(',').toSet();
      return {
        'Items': [
          for (final item in [_episode, _show])
            {
              for (final MapEntry(:key, :value) in item.entries)
                if (!_leftOut.contains(key) || asked.contains(key)) key: value,
            },
        ],
      };
    });
    when(
      () => items.getItems(
        ids: any(named: 'ids'),
        fields: any(named: 'fields'),
      ),
    ).thenAnswer(
      (_) async => {
        'Items': [
          {
            'Id': 's1',
            'UserData': {'UnplayedItemCount': 7},
            'ProviderIds': {'Tmdb': '4242'},
          },
        ],
      },
    );
    final client = _Client();
    when(() => client.itemsApi).thenReturn(items);
    source = RowDataSource(client);
  });

  tearDown(() => GetIt.instance.reset());

  Future<Set<String>> askedFor(String type) async {
    await source.loadLatestMedia('lib', 'Library', 'srv', type);
    final asked = verify(
      () => items.getLatestItems(
        parentId: any(named: 'parentId'),
        limit: any(named: 'limit'),
        fields: captureAny(named: 'fields'),
        enableImageTypes: any(named: 'enableImageTypes'),
        imageTypeLimit: any(named: 'imageTypeLimit'),
      ),
    ).captured.single;
    return (asked as String).split(',').toSet();
  }

  test('new shows are asked for without what nothing reads', () async {
    final everything = await askedFor('movies');
    expect(everything, containsAll(_leftOut));
    expect(await askedFor('tvshows'), everything.difference(_leftOut));
  });

  test('rows merged by type keep the dates they sort by', () async {
    await prefs.set(UserPreferences.mergeRecentRowsByType, true);
    expect(await askedFor('tvshows'), containsAll(_leftOut));
  });

  test('the cards and the hero say the same as with every field', () async {
    final l10n = lookupAppLocalizations(const Locale('en'));
    List<Object?> shown(AggregatedItem show) => [
      show.id,
      heroTitle(show),
      heroFacts(show, l10n),
      heroOverview(show, prefs),
      homeRowModernMetadataLine(show),
      show.subtitle,
      show.officialRating,
      show.criticRating,
      show.status,
      show.unplayedItemCount,
      show.tmdbId,
      show.primaryImageTag,
      show.backdropImageTags,
    ];
    Future<List<List<Object?>>> cards() async => [
      for (final show
          in (await source.loadLatestMedia('lib', 'TV', 'srv', 'tvshows')).items)
        shown(show),
    ];

    final light = await cards();
    await prefs.set(UserPreferences.mergeRecentRowsByType, true);
    expect(light, await cards());
    expect(light.map((card) => card.first), ['s1', 's2']);
    expect(light.first, contains('The harbour goes dark.'));
  });
}
