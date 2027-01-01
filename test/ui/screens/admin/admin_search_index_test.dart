import 'package:flutter_test/flutter_test.dart';
import 'package:embx/ui/screens/admin/admin_search_index.dart';
import 'package:server_core/server_core.dart';

void main() {
  test('a page's rows are the ones Emby has', () {
    const jellyfinRows = {
      'branding.SplashscreenEnabled',
      'settings.QuickConnectAvailable',
      'settings.SlowResponseThresholdMs',
      'metadata.DummyChapterDuration',
      'live-tv.SaveRecordingNFO',
    };
    const embyRows = {
      'settings.IsInMaintenanceMode',
      'settings.EnableAutomaticRestart',
      'settings.BannerText',
      'metadata.UseFileCreationTimeForDateAdded',
      'live-tv.WakeServer',
    };

    final emby = {
      for (final entry in adminSearchEntries(ServerType.emby)) entry.anchor,
    };
    expect(emby, containsAll(embyRows));
    expect(emby.intersection(jellyfinRows), isEmpty);
    expect(emby, containsAll(['branding.CustomCss', 'settings.ServerName']));
  });
}
