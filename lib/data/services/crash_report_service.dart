import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../preference/user_preferences.dart';

/// Sends one report. True once it needs no second try.
typedef ErrorReportSender = Future<bool> Function(
  String signature,
  String text,
);

/// Holds error reports captured by the global error handlers until they are
/// sent, then removes them.
///
/// Reports go to SharedPreferences rather than a file so the same code runs
/// on web, and they are written at capture time so a later hard kill loses
/// nothing. Capture is always local. Whether anything leaves the device is
/// gated on [UserPreferences.crashReportsEnabled].
class CrashReportService {
  CrashReportService(this._prefs, this._send) {
    _lastSeenUploadEnabled = _uploadEnabled;
    _prefs.addListener(_onPrefsChanged);
  }

  static const String storageKey = 'pending_crash_reports';
  static const int _maxStoredReports = 3;
  static const int _maxReportChars = 64 * 1024;
  static const int _maxSignaturesPerRun = 5;
  static const Duration _maxReportAge = Duration(days: 14);

  final UserPreferences _prefs;
  final ErrorReportSender _send;

  final Set<String> _capturedThisRun = <String>{};
  bool _lastSeenUploadEnabled = true;
  bool _flushing = false;
  Future<void> _lastChange = Future<void>.value();

  bool get _uploadEnabled => _prefs.get(UserPreferences.crashReportsEnabled);

  void _onPrefsChanged() {
    final enabled = _uploadEnabled;
    if (enabled == _lastSeenUploadEnabled) return;
    _lastSeenUploadEnabled = enabled;
    if (!enabled) {
      // Consent was withdrawn, so what is already captured should not go
      // either.
      clearPending();
    }
  }

  /// Whether a crash with this [signature] is worth capturing this run. A
  /// persistent build error fires the framework handler every frame, so the
  /// first sighting wins and the rest are dropped before any work happens.
  bool shouldCapture(String signature) {
    if (_capturedThisRun.contains(signature)) return false;
    if (_capturedThisRun.length >= _maxSignaturesPerRun) return false;
    _capturedThisRun.add(signature);
    return true;
  }

  /// Persists [reportText] for [signature], replacing any pending report with
  /// the same signature so a crash that happens every launch keeps one report
  /// rather than filling every slot with copies.
  Future<void> record(String signature, String reportText) async {
    final text = reportText.length > _maxReportChars
        ? reportText.substring(0, _maxReportChars)
        : reportText;
    final report = _PendingReport(
      signature: signature,
      time: DateTime.now(),
      text: text,
    );
    await _change((reports) {
      reports.removeWhere((r) => r.signature == signature);
      reports.add(report);
      while (reports.length > _maxStoredReports) {
        reports.removeAt(0);
      }
    });
  }

  /// Files a problem that isn't a crash, once a run, and sends it now.
  Future<void> report(String signature, String Function() text) async {
    if (!shouldCapture(signature)) return;
    await record(signature, text());
    await flushPending();
  }

  /// Sends every pending report, removing each one only once it has gone.
  /// What can't go now waits for the next launch.
  Future<void> flushPending() async {
    if (!_uploadEnabled || _flushing) return;
    _flushing = true;
    try {
      while (_uploadEnabled) {
        final report = (await _load()).firstOrNull;
        if (report == null) break;
        try {
          if (!await _send(report.signature, report.text)) break;
        } catch (_) {
          break;
        }
        await _change(
          (reports) => reports.removeWhere(
            (r) => r.signature == report.signature && r.time == report.time,
          ),
        );
      }
    } finally {
      _flushing = false;
    }
  }

  Future<void> clearPending() => _change((reports) => reports.clear());

  /// Applies [edit] to the stored reports once the change before it is saved,
  /// so errors at the same moment can't overwrite each other's report.
  Future<void> _change(void Function(List<_PendingReport> reports) edit) {
    final change = _lastChange.then((_) async {
      final reports = await _load();
      edit(reports);
      await _save(reports);
    });
    _lastChange = change.catchError((Object _) {});
    return change;
  }

  Future<List<_PendingReport>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final cutoff = DateTime.now().subtract(_maxReportAge);
      final reports = <_PendingReport>[];
      for (final item in decoded.whereType<Map>()) {
        final report = _PendingReport.fromJson(item.cast<String, dynamic>());
        if (report != null && report.time.isAfter(cutoff)) {
          reports.add(report);
        }
      }
      return reports;
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(List<_PendingReport> reports) async {
    final prefs = await SharedPreferences.getInstance();
    if (reports.isEmpty) {
      await prefs.remove(storageKey);
      return;
    }
    await prefs.setString(
      storageKey,
      jsonEncode([for (final r in reports) r.toJson()]),
    );
  }

  void dispose() {
    _prefs.removeListener(_onPrefsChanged);
  }
}

class _PendingReport {
  final String signature;
  final DateTime time;
  final String text;

  const _PendingReport({
    required this.signature,
    required this.time,
    required this.text,
  });

  static _PendingReport? fromJson(Map<String, dynamic> json) {
    final signature = json['signature'];
    final time = DateTime.tryParse(json['time'] as String? ?? '');
    final text = json['text'];
    if (signature is! String || time == null || text is! String) return null;
    return _PendingReport(signature: signature, time: time, text: text);
  }

  Map<String, dynamic> toJson() => {
    'signature': signature,
    'time': time.toIso8601String(),
    'text': text,
  };
}
