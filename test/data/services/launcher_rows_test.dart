import 'package:embx/data/services/launcher_rows.dart';
import 'package:embx/data/services/watch_next_service.dart';
import 'package:embx/util/platform_detection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:server_core/server_core.dart' show MediaServerClient;
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('com.bingekings.embx.androidtv/watch_next');

class _Client extends Fake implements MediaServerClient {
  @override
  String get baseUrl => 'http://server';
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  var tvAnswers = true;
  String? openedWith;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    PlatformDetection.setInterfaceLayout(InterfaceLayout.tv);
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'EmbX',
      packageName: 'com.bingekings.embx',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    GetIt.instance.registerSingleton<MediaServerClient>(_Client());
    calls.clear();
    tvAnswers = true;
    openedWith = null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      calls.add(call);
      if (!tvAnswers) throw PlatformException(code: 'unavailable');
      return call.method == 'getInitialDeepLink' ? openedWith : null;
    });
  });

  tearDown(() async {
    LauncherRows.enabled = false;
    await GetIt.instance.reset();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null);
    PlatformDetection.setInterfaceLayout(InterfaceLayout.automatic);
    debugDefaultTargetPlatformOverride = null;
  });

  List<String> methods() => [for (final call in calls) call.method];

  test('the rows and their refresh are taken away once per install', () async {
    await LauncherRows.removeOnce();

    expect(methods(), ['cancelPeriodic', 'clear', 'publishChannels']);
    expect((calls.last.arguments as Map)['channels'], isEmpty);

    calls.clear();
    await LauncherRows.removeOnce();
    expect(calls, isEmpty);
  });

  test('a TV that could not do it is asked again at the next start', () async {
    tvAnswers = false;
    await LauncherRows.removeOnce();

    tvAnswers = true;
    calls.clear();
    await LauncherRows.removeOnce();
    expect(methods(), ['cancelPeriodic', 'clear', 'publishChannels']);
  });

  test('a phone has no such rows to take away', () async {
    PlatformDetection.setInterfaceLayout(InterfaceLayout.phone);
    await LauncherRows.removeOnce();
    expect(calls, isEmpty);
  });

  Future<List<String>> publishedByHome(WidgetTester tester) async {
    calls.clear();
    WatchNextService()
      ..update(const [])
      ..schedulePeriodicRefresh();
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    return methods();
  }

  testWidgets('Home and sign in no longer fill the row', (tester) async {
    expect(await publishedByHome(tester), isEmpty);

    // The same calls reach the TV when the rows are on.
    LauncherRows.enabled = true;
    expect(await publishedByHome(tester), ['schedulePeriodic', 'clear']);

    LauncherRows.enabled = false;
    // A widget test must not end on a changed platform.
    debugDefaultTargetPlatformOverride = null;
  });

  test('a link that opened the app still opens its title', () async {
    openedWith = 'embx://item?id=film&serverId=server';
    final routes = <String>[];
    WatchNextService().startDeepLinkListener(routes.add);
    await pumpEventQueue();

    expect(methods(), ['getInitialDeepLink']);
    expect(routes, ['/item/film?serverId=server']);
  });
}
