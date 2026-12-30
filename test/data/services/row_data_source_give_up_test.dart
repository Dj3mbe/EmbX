import 'dart:async';

import 'package:embx/data/models/home_row.dart';
import 'package:embx/data/services/row_data_source.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:server_core/server_core.dart';

class _Client extends Mock implements MediaServerClient {}

class _ItemsApi extends Mock implements ItemsApi {}

void main() {
  late _ItemsApi items;
  late RowDataSource rows;
  late List<Completer<Map<String, dynamic>>> asked;
  late List<RequestScope?> scopes;

  Future<Map<String, dynamic>> ask(Invocation _) {
    scopes.add(currentRequestScope);
    asked.add(Completer());
    return asked.last.future;
  }

  setUp(() {
    asked = [];
    scopes = [];
    items = _ItemsApi();
    final client = _Client();
    when(() => client.itemsApi).thenReturn(items);
    when(
      () => items.getResumeItems(
        parentId: any(named: 'parentId'),
        includeItemTypes: any(named: 'includeItemTypes'),
        mediaTypes: any(named: 'mediaTypes'),
        startIndex: any(named: 'startIndex'),
        limit: any(named: 'limit'),
        fields: any(named: 'fields'),
        enableImageTypes: any(named: 'enableImageTypes'),
        imageTypeLimit: any(named: 'imageTypeLimit'),
      ),
    ).thenAnswer(ask);
    rows = RowDataSource(client);
  });

  test('a slow row stops its first request and fills from the lighter one', () {
    fakeAsync((async) {
      HomeRow? row;
      rows.loadResume('srv').then((r) => row = r);
      async.elapse(const Duration(seconds: 7));
      expect(asked, hasLength(1));
      expect(scopes.single!.isClosed, isFalse);

      async.elapse(const Duration(seconds: 1));
      expect(asked, hasLength(2));
      expect(scopes.first!.isClosed, isTrue);
      expect(scopes.first!.stopsRunning, isTrue);
      expect(scopes.last!.isClosed, isFalse);

      async.elapse(const Duration(seconds: 5));
      asked.last.complete({
        'Items': [
          {'Id': 'film', 'Type': 'Movie', 'Name': 'Film'},
        ],
      });
      async.flushMicrotasks();
      expect(row?.items.map((i) => i.id), ['film']);
    });
  });

  test('the lighter request is stopped after its own limit', () {
    fakeAsync((async) {
      Object? failure;
      rows.loadResume('srv').then<void>(
        (_) {},
        onError: (Object e) {
          failure = e;
        },
      );
      async.elapse(const Duration(seconds: 14));
      expect(failure, isA<TimeoutException>());
      expect(asked, hasLength(2));
      expect(scopes.every((scope) => scope!.isClosed), isTrue);
    });
  });
}
