import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:server_core/server_core.dart';

class _MockClient extends Mock implements MediaServerClient {}

class _MockLiveTvApi extends Mock implements LiveTvApi {}

void main() {
  test('On Now stays empty and asks the server for nothing', () async {
    final liveTv = _MockLiveTvApi();
    final client = _MockClient();
    when(() => client.liveTvApi).thenReturn(liveTv);

    final row = await RowDataSource(client).loadOnNow('srv1');

    expect(row.items, isEmpty);
    verifyZeroInteractions(liveTv);
  });
}
