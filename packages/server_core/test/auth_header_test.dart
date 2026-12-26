import 'package:server_core/server_core.dart';
import 'package:test/test.dart';

void main() {
  const device = DeviceInfo(
    id: 'a1b2c3d4-e5f6-7890-abcd-ef0123456789',
    name: 'Brady’s Apple TV',
    appName: 'EmbX for tvOS',
    appVersion: '2.7.0',
  );

  test('the header builder is unchanged', () {
    final header = buildServerAuthorizationHeader(
      scheme: 'MediaBrowser',
      deviceInfo: device,
      accessToken: 'tok',
    );
    expect(
      header,
      'MediaBrowser Client="EmbX for tvOS", Device="Brady s Apple TV", '
      'DeviceId="${device.id}", Version="2.7.0", Token="tok"',
    );
  });
}
