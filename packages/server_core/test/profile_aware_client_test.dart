import 'package:server_core/server_core.dart';
import 'package:test/test.dart';

const _device = DeviceInfo(
  id: 'd',
  name: 'Phone',
  appName: 'EmbX',
  appVersion: '1',
);

class _PlainClient implements MediaServerClient {
  @override
  ServerType get serverType => ServerType.emby;

  @override
  DeviceInfo get deviceInfo => _device;

  @override
  String? get accessToken => 'tok';

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  test('serverAuthHeaders sends the Emby header', () {
    final headers = serverAuthHeaders(_PlainClient());
    expect(headers['Authorization'], startsWith('Emby '));
    expect(headers['Authorization'], contains('Token="tok"'));
  });
}
