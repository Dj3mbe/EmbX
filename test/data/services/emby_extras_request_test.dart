import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_emby/server_emby.dart';

/// Answers as Emby does: extras live under the user, and any other address is
/// a 404.
class _Emby extends Interceptor {
  final asked = <String>[];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    asked.add(options.path);
    if (options.path == '/Users/user-1/Items/film/SpecialFeatures') {
      handler.resolve(
        Response(
          requestOptions: options,
          data: [
            {'Id': 'cut', 'Name': 'Deleted scene', 'Type': 'Video'},
          ],
        ),
      );
      return;
    }
    handler.reject(
      DioException(
        requestOptions: options,
        response: Response(requestOptions: options, statusCode: 404),
      ),
    );
  }
}

void main() {
  test('a title\'s extras are asked for under the user', () async {
    final emby = _Emby();
    final items = EmbyItemsApi(
      Dio()..interceptors.add(emby),
      () => 'user-1',
    );

    final extras = await items.getSpecialFeatures('film');
    expect(extras.single['Id'], 'cut');
    expect(emby.asked, ['/Users/user-1/Items/film/SpecialFeatures']);
  });

  test('a server that has none for it leaves the page without them', () async {
    final items = EmbyItemsApi(
      Dio()..interceptors.add(_Emby()),
      () => 'user-1',
    );

    expect(await items.getSpecialFeatures('other'), isEmpty);
  });
}
