import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/data/services/socket_handler.dart';
import 'package:embx/l10n/app_localizations.dart';
import 'package:embx/ui/screens/admin/activity/admin_activity_screen.dart';
import 'package:embx/ui/screens/admin/admin_draft.dart';
import 'package:embx/ui/widgets/embx_spinner.dart';
import 'package:server_core/server_core.dart';

class _MockMediaServerClient extends Mock implements MediaServerClient {}

/// Serves 30 activity entries in pages of the requested size and records the
/// filters of every request.
class _FakeAdminSystemApi extends Fake implements AdminSystemApi {
  final calls = <Map<String, Object?>>[];

  @override
  Future<ActivityLogResult> getActivityLog({
    int? startIndex,
    int? limit,
    bool? hasUserId,
    DateTime? minDate,
    DateTime? maxDate,
    String? severity,
    String? username,
  }) async {
    calls.add({
      'startIndex': startIndex,
      'limit': limit,
      'hasUserId': hasUserId,
      'minDate': minDate,
      'maxDate': maxDate,
      'severity': severity,
      'username': username,
    });
    const total = 30;
    final start = startIndex ?? 0;
    final count = (total - start).clamp(0, limit ?? total);
    return ActivityLogResult(
      items: [
        for (var i = start; i < start + count; i++)
          ActivityLogEntry(
            id: '$i',
            name: 'Entry $i',
            type: 'SessionStarted',
            date: DateTime.now().subtract(Duration(minutes: i)),
            userId: 'u1',
            itemId: i == 0 ? 'item0' : null,
          ),
      ],
      totalRecordCount: total,
    );
  }
}

class _FakeUsersApi extends Fake implements AdminUsersApi {
  final lookedUp = <String>[];

  @override
  Future<ServerUser> getUserById(String userId) async {
    lookedUp.add(userId);
    return ServerUser(id: userId, name: 'Axl');
  }
}

void main() {
  late _FakeAdminSystemApi api;
  late _FakeUsersApi users;
  late AppLocalizations l10n;

  setUp(() async {
    api = _FakeAdminSystemApi();
    users = _FakeUsersApi();
    final client = _MockMediaServerClient();
    when(() => client.adminSystemApi).thenReturn(api);
    when(() => client.adminUsersApi).thenReturn(users);
    await GetIt.instance.reset();
    GetIt.instance
      ..registerSingleton<MediaServerClient>(client)
      ..registerSingleton<SocketHandler>(SocketHandler());
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  tearDown(() async {
    AdminDraft.active.value = null;
    await GetIt.instance.reset();
  });

  Future<void> pump(
    WidgetTester tester, {
    bool? userActivity,
    Size size = const Size(1000, 800),
  }) async {
    // Short enough that 25 rows scroll, so the next page can load.
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: AdminActivityScreen(userActivity: userActivity)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('loads 25 a page in the view it is opened with', (tester) async {
    await pump(tester, userActivity: false);

    expect(api.calls.single, containsPair('hasUserId', false));
    expect(api.calls.single, containsPair('limit', 25));
    expect(api.calls.single, containsPair('startIndex', 0));
    // The System view has no user filter.
    expect(find.text(l10n.adminActivityAllUsers), findsNothing);
  });

  testWidgets('filters Emby has no answer for are not offered', (tester) async {
    await pump(tester);

    expect(find.text(l10n.adminActivitySeverityAll), findsNothing);
    expect(api.calls.single, containsPair('severity', null));
  });

  testWidgets('paging keeps the picked view', (tester) async {
    await pump(tester);
    await tester.tap(find.text(l10n.userActivity));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    await tester.pumpAndSettle();

    expect(api.calls.last, containsPair('startIndex', 25));
    expect(api.calls.last, containsPair('hasUserId', true));
  });

  testWidgets('a user is looked up once and named on rows, with no filter', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('Axl'), findsWidgets);
    expect(users.lookedUp, ['u1']);
    expect(find.text(l10n.adminActivityAllUsers), findsNothing);
  });

  testWidgets('no date range is offered, as Emby takes no end date', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text(l10n.adminActivityDateRange), findsNothing);
    expect(api.calls.single, containsPair('maxDate', null));
  });

  // A window tall enough for the whole first page never scrolls, which left
  // the list stuck on its loader.
  testWidgets('a tall window still loads the next page', (tester) async {
    await pump(tester, size: const Size(1000, 4000));
    await tester.pumpAndSettle();

    expect(api.calls.map((c) => c['startIndex']), [0, 25]);
    expect(find.byType(EmbxSpinner), findsNothing);
  });

  testWidgets('an entry about an item offers its media details', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Entry 0'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.adminActivityMediaDetails), findsOneWidget);
    await tester.tap(find.text(l10n.close));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Entry 1'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.adminActivityMediaDetails), findsNothing);
  });
}
