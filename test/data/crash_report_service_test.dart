import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:embx/data/services/crash_report_service.dart';
import 'package:embx/preference/user_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Sender {
  final sent = <String>[];
  bool refuses = false;
  Completer<void>? gate;

  Future<bool> call(String signature, String text) async {
    if (refuses) return false;
    await gate?.future;
    sent.add(text);
    return true;
  }
}

Future<UserPreferences> _prefs({bool crashReports = true}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'pref_crash_reports_enabled': crashReports,
  });
  final store = PreferenceStore();
  await store.init();
  return UserPreferences(store);
}

Future<List<String>> _storedSignatures() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(CrashReportService.storageKey);
  if (raw == null) return [];
  return [
    for (final item in (jsonDecode(raw) as List).whereType<Map>())
      item['signature'] as String,
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shouldCapture allows a signature once and caps the run', () async {
    final service = CrashReportService(await _prefs(), _Sender().call);

    expect(service.shouldCapture('a'), isTrue);
    expect(service.shouldCapture('a'), isFalse);
    for (final s in ['b', 'c', 'd', 'e']) {
      expect(service.shouldCapture(s), isTrue);
    }
    expect(
      service.shouldCapture('f'),
      isFalse,
      reason: 'a sixth distinct signature is past the per run cap',
    );
  });

  test('record keeps one report per signature and three overall', () async {
    final service = CrashReportService(await _prefs(), _Sender().call);

    await service.record('same', 'first');
    await service.record('same', 'second');
    expect(await _storedSignatures(), ['same']);

    await service.record('two', 't');
    await service.record('three', 't');
    await service.record('four', 't');
    expect(
      await _storedSignatures(),
      ['two', 'three', 'four'],
      reason: 'the oldest report gives way once three are held',
    );
  });

  test('errors at the same moment each keep their report', () async {
    final service = CrashReportService(await _prefs(), _Sender().call);

    await Future.wait([
      service.record('one', 't'),
      service.record('two', 't'),
      service.record('three', 't'),
    ]);

    expect(await _storedSignatures(), ['one', 'two', 'three']);
  });

  test('an error while a report is being sent is kept', () async {
    final sender = _Sender()..gate = Completer<void>();
    final service = CrashReportService(await _prefs(), sender.call);
    await service.record('first', 'the first');

    final flush = service.flushPending();
    await pumpEventQueue();
    sender.refuses = true;
    final second = service.record('second', 'the second');
    sender.gate!.complete();
    await Future.wait([flush, second]);

    expect(sender.sent, ['the first']);
    expect(await _storedSignatures(), ['second']);
  });

  test('record truncates an oversize report', () async {
    final service = CrashReportService(await _prefs(), _Sender().call);

    await service.record('big', 'x' * (80 * 1024));
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(CrashReportService.storageKey)!;
    final text = ((jsonDecode(raw) as List).first as Map)['text'] as String;
    expect(text.length, 64 * 1024);
  });

  test('reports past the age limit are dropped on load', () async {
    final service = CrashReportService(await _prefs(), _Sender().call);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      CrashReportService.storageKey,
      jsonEncode([
        {
          'signature': 'old',
          'time': DateTime.now()
              .subtract(const Duration(days: 20))
              .toIso8601String(),
          'text': 'stale',
        },
      ]),
    );

    await service.record('fresh', 'new report');
    expect(await _storedSignatures(), ['fresh']);
  });

  test('flushPending sends then clears', () async {
    final sender = _Sender();
    final service = CrashReportService(await _prefs(), sender.call);
    await service.record('sig', 'the report');

    await service.flushPending();

    expect(sender.sent, ['the report']);
    expect(await _storedSignatures(), isEmpty);
  });

  test('a report that could not go stays pending', () async {
    final sender = _Sender()..refuses = true;
    final service = CrashReportService(await _prefs(), sender.call);
    await service.record('sig', 'the report');

    await service.flushPending();

    expect(await _storedSignatures(), ['sig']);
  });

  test('nothing is sent with reports turned off', () async {
    final sender = _Sender();
    final service = CrashReportService(
      await _prefs(crashReports: false),
      sender.call,
    );
    await service.record('sig', 'the report');

    await service.flushPending();

    expect(sender.sent, isEmpty);
  });

  test('report sends at once, and only once a run', () async {
    final sender = _Sender();
    final service = CrashReportService(await _prefs(), sender.call);

    await service.report('Playback stuck: avi', () => 'the log');
    await service.report('Playback stuck: avi', () => 'the log again');

    expect(sender.sent, ['the log']);
    expect(await _storedSignatures(), isEmpty);
  });

  test('a second flush waits rather than uploading twice', () async {
    final sender = _Sender()..gate = Completer<void>();
    final service = CrashReportService(await _prefs(), sender.call);
    await service.record('sig', 'the report');

    final first = service.flushPending();
    await service.flushPending();
    sender.gate!.complete();
    await first;

    expect(sender.sent, ['the report']);
  });

  test('turning the toggle off clears pending reports', () async {
    final prefs = await _prefs();
    final service = CrashReportService(prefs, _Sender().call);
    await service.record('sig', 'the report');
    expect(await _storedSignatures(), isNotEmpty);

    await prefs.set(UserPreferences.crashReportsEnabled, false);
    await Future<void>.delayed(Duration.zero);

    expect(await _storedSignatures(), isEmpty);
    service.dispose();
  });
}
