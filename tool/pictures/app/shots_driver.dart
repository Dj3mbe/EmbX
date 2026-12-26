import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/models/server.dart';
import '../auth/models/user.dart';
import '../auth/store/authentication_preferences.dart';
import '../auth/store/authentication_store.dart';
import '../ui/navigation/app_router.dart';

/// Picture check only, never part of the app: signs in to the made-up server and
/// does what the CI script asks, one step at a time.
const _host = 'http://10.0.2.2:8096';

Future<Map<String, dynamic>> _call(String path, [Object? body]) async {
  final client = HttpClient();
  try {
    final uri = Uri.parse('$_host$path');
    final request = await (body == null ? client.getUrl(uri) : client.postUrl(uri));
    if (body != null) {
      final bytes = utf8.encode(jsonEncode(body));
      request.headers.contentLength = bytes.length;
      request.add(bytes);
    }
    final response = await request.close();
    final text = await response.transform(utf8.decoder).join();
    return jsonDecode(text) as Map<String, dynamic>;
  } finally {
    client.close();
  }
}

Map<String, dynamic> _config = const {};

Future<void> shotsSeed() async {
  _config = await _call('/shots/config');
  final prefs = await SharedPreferences.getInstance();
  for (final MapEntry(:key, :value) in ((_config['prefs'] as Map?) ?? const {}).entries) {
    switch (value) {
      case final bool v:
        await prefs.setBool('$key', v);
      case final int v:
        await prefs.setInt('$key', v);
      case final String v:
        await prefs.setString('$key', v);
    }
  }
}

Future<void> shotsSignIn() async {
  if (_config['signIn'] == false) return;
  final store = GetIt.instance<AuthenticationStore>();
  final auth = GetIt.instance<AuthenticationPreferences>();
  final now = DateTime.now();
  await store.putServer(
    Server(
      id: 'shotsserver',
      name: 'Sample Server',
      address: _host,
      version: '4.9.1.90',
      serverType: ServerType.emby,
      dateAdded: now,
    ),
  );
  await store.putUser(
    PrivateUser(
      id: 'shotsuser',
      name: 'Sam',
      serverId: 'shotsserver',
      accessToken: 'shots',
      lastUsed: now,
    ),
  );
  await auth.setLastServerId('shotsserver');
  await auth.setLastUserId('shotsuser');
}

void shotsListen() => unawaited(() async {
  while (true) {
    Map<String, dynamic> cmd;
    try {
      cmd = await _call('/shots/next');
    } catch (_) {
      await Future<void>.delayed(const Duration(seconds: 1));
      continue;
    }
    if (cmd.isEmpty) continue;
    final answer = <String, dynamic>{'n': cmd['n']};
    try {
      answer.addAll(await _run(cmd));
    } catch (e) {
      answer['error'] = '$e';
    }
    try {
      await _call('/shots/done', answer);
    } catch (e) {
      debugPrint('shots: could not answer: $e');
    }
  }
}());

Future<Map<String, dynamic>> _run(Map<String, dynamic> cmd) async {
  switch (cmd['do']) {
    case 'go':
      appRouter.go(cmd['route'] as String);
    case 'push':
      unawaited(appRouter.push(cmd['route'] as String));
    case 'back':
      await WidgetsBinding.instance.handlePopRoute();
    case 'settle':
      await _settle((cmd['seconds'] as num?)?.toDouble() ?? 12);
    case 'dump':
      return {'items': _visible(), 'route': '${appRouter.routerDelegate.currentConfiguration.uri}'};
  }
  return {'ok': true};
}

/// Waits for pictures to arrive and the screen to stop changing.
Future<void> _settle(double seconds) async {
  final end = DateTime.now().add(Duration(milliseconds: (seconds * 1000).round()));
  var quiet = 0;
  while (DateTime.now().isBefore(end) && quiet < 6) {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final busy = PaintingBinding.instance.imageCache.pendingImageCount > 0 ||
        SchedulerBinding.instance.hasScheduledFrame;
    quiet = busy ? 0 : quiet + 1;
  }
}

/// Every text, icon and tooltip on screen with its place in screen pixels.
List<Map<String, dynamic>> _visible() {
  final view = WidgetsBinding.instance.platformDispatcher.implicitView!;
  final screen = Offset.zero & view.physicalSize;
  final out = <Map<String, dynamic>>[];
  void add(Element element, String kind, String label) {
    final box = element.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return;
    final a = box.localToGlobal(Offset.zero) * view.devicePixelRatio;
    final b = box.localToGlobal(box.size.bottomRight(Offset.zero)) * view.devicePixelRatio;
    final rect = Rect.fromPoints(a, b);
    if (!screen.overlaps(rect)) return;
    out.add({
      'kind': kind,
      'label': label,
      'rect': [rect.left.round(), rect.top.round(), rect.right.round(), rect.bottom.round()],
    });
  }

  void visit(Element element) {
    final widget = element.widget;
    if (widget is Offstage && widget.offstage) return;
    if (widget is Text) {
      add(element, 'text', widget.data ?? widget.textSpan?.toPlainText() ?? '');
    } else if (widget is Icon && widget.icon != null) {
      add(element, 'icon', widget.icon!.codePoint.toRadixString(16));
    } else if (widget is Tooltip) {
      add(element, 'tip', widget.message ?? '');
    } else if (widget is Semantics && widget.properties.label != null) {
      add(element, 'label', widget.properties.label!);
    }
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
  return out;
}
