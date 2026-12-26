import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:embx/data/models/aggregated_item.dart';
import 'package:embx/data/models/home_row.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:server_core/server_core.dart';

class _MockClient extends Mock implements MediaServerClient {}

class _MockItemsApi extends Mock implements ItemsApi {}

void main() {
  HomeRow row(int loaded) => HomeRow(
    id: 'collections',
    title: 'Collections',
    rowType: HomeRowType.collections,
    items: [
      for (var i = 0; i < loaded; i++)
        AggregatedItem(id: '$i', serverId: 'srv', rawData: {'Id': '$i'}),
    ],
    totalCount: 3000,
  );

  test('the all collections row stops at 240', () async {
    final client = _MockClient();
    final items = _MockItemsApi();
    when(() => client.itemsApi).thenReturn(items);

    final (kept, total) = await RowDataSource(client)
        .loadMore(row: row(240), serverId: 'srv');

    expect(kept, hasLength(240));
    expect(total, 240);
    verifyZeroInteractions(items);
  });
}
