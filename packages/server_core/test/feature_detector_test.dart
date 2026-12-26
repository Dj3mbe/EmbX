import 'package:server_core/server_core.dart';
import 'package:test/test.dart';

void main() {
  const f = FeatureDetector(serverType: ServerType.emby, serverVersion: '4.9.5.0');

  test('Emby keeps its existing flags', () {
    expect(f.supportsTrickplay, isFalse);
    expect(f.supportsMediaSegments, isFalse);
    expect(f.supportsSkipSegments, isTrue);
    expect(f.supportsQuickConnect, isFalse);
    expect(f.supportsQuickConnectWebLink, isFalse);
    expect(f.supportsClientLog, isFalse);
    expect(f.supportsBifTrickplay, isTrue);
    expect(f.skipsDisabledAv1Encoding, isFalse);
  });

  test('Emby has the full feature set', () {
    expect(f.supportsLiveTv, isTrue);
    expect(f.supportsPlaylists, isTrue);
    expect(f.supportsInstantMix, isTrue);
    expect(f.supportsAdmin, isTrue);
    expect(f.supportsEmbxPlugin, isFalse);
    expect(f.supportsFullEmbxPlugin, isTrue);
    expect(f.supportsRemoteControl, isTrue);
    expect(f.supportsLatestItemsExcludes, isTrue);
  });

  group('flags that replaced server-type checks', () {
    final cases = <String, (bool Function(FeatureDetector), bool)>{
      'supportsPersonalRatings': ((f) => f.supportsPersonalRatings, true),
      'supportsFractionalRatings': ((f) => f.supportsFractionalRatings, true),
      'supportsPersonFavorites': ((f) => f.supportsPersonFavorites, true),
      'supportsRemoteTrailers': ((f) => f.supportsRemoteTrailers, true),
      'supportsTranscodedDownloads': ((f) => f.supportsTranscodedDownloads, true),
      'supportsUhdFilter': ((f) => f.supportsUhdFilter, false),
      'supportsExtraLibraryFilters': ((f) => f.supportsExtraLibraryFilters, true),
      'supportsUnreleasedSeriesFilter': (
        (f) => f.supportsUnreleasedSeriesFilter,
        false,
      ),
      'supportsGuideCategoryFilters': ((f) => f.supportsGuideCategoryFilters, true),
      'collectionsNeedPermission': ((f) => f.collectionsNeedPermission, false),
      'supportsPluginSettingsStream': ((f) => f.supportsPluginSettingsStream, false),
      'supportsPushNotifications': ((f) => f.supportsPushNotifications, true),
      'supportsMoonbaseInstall': ((f) => f.supportsMoonbaseInstall, false),
      'supportsHevcEncodingSetting': ((f) => f.supportsHevcEncodingSetting, false),
      'supportsBandwidthTest': ((f) => f.supportsBandwidthTest, true),
    };
    for (final MapEntry(key: name, value: (flag, expected)) in cases.entries) {
      test(name, () => expect(flag(f), expected));
    }
  });
}
