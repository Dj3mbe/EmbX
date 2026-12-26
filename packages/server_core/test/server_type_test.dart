import 'package:server_core/server_core.dart';
import 'package:test/test.dart';

void main() {
  test('every server is Emby', () {
    expect(ServerType.detect('Emby Server', '4.10.1.0'), ServerType.emby);
    expect(ServerType.detect(null, null), ServerType.emby);
  });

  test('Emby takes its token as api_key', () {
    expect(ServerType.emby.tokenQueryParam, 'api_key');
  });

  test('productName', () {
    expect(ServerType.emby.productName, 'Emby');
  });
}
