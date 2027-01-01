import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:embx/auth/models/server.dart';
import 'package:embx/data/services/pin_guard.dart';
import 'package:embx/data/services/server_pin_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellyfin_preference/jellyfin_preference.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A server that takes a request and never answers it.
class _SilentServer implements HttpClientAdapter {
  var requests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests++;
    return Future.any([]);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late PreferenceStore store;
  late _SilentServer server;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = PreferenceStore();
    await store.init();
    server = _SilentServer();
  });

  PinGuard guard() => PinGuard.forAccount(
    store: store,
    service: ServerPinService(
      deviceInfo: const DeviceInfo(
        id: 'device',
        name: 'TV',
        appName: 'EmbX',
        appVersion: '1.0',
      ),
      dio: Dio()..httpClientAdapter = server,
    ),
    userId: 'user',
    server: Server(
      id: 'server',
      name: 'Server',
      address: 'http://server.test',
      version: '4.9',
      serverType: ServerType.emby,
      dateAdded: DateTime(2026),
    ),
    accessToken: 'token',
  );

  test('a profile without a PIN opens without asking the server', () async {
    final account = guard();

    await account.refresh().timeout(const Duration(seconds: 1));

    expect(account.pin.isPinEnabled, isFalse);
    expect(server.requests, 0);
  });

  test('a PIN set on the device still guards the profile', () async {
    final account = guard();
    await account.pin.setPin('1234');

    await account.refresh().timeout(const Duration(seconds: 1));

    expect(account.pin.isPinEnabled, isTrue);
    expect(await account.verify('0000'), isA<PinRejected>());
    expect(await account.verify('1234'), isA<PinAccepted>());
    expect(server.requests, 0);
  });

  test('a forgotten PIN is cleared on the device', () async {
    final account = guard();
    await account.pin.setPin('1234');

    expect(await account.resetForgotten('user'), isTrue);
    expect(account.pin.isPinEnabled, isFalse);
    expect(server.requests, 0);
  });
}
