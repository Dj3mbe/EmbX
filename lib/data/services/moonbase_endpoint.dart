import 'package:dio/dio.dart';
import 'package:server_core/server_core.dart';

/// Where a server's Moonbase routes start, and the headers that sign a
/// request to them. Append the plugin's path to [base].
typedef MoonbaseEndpoint = ({String base, Map<String, String> headers});

/// The Moonbase endpoint for [client], or null when there is none to call.
///
/// Emby serves Moonbase at the server root and takes the MediaBrowser token.
Future<MoonbaseEndpoint?> moonbaseEndpoint(
  MediaServerClient client,
  Dio dio,
) async {
  final token = client.accessToken;
  if (token == null || token.isEmpty) return null;
  return (
    base: client.baseUrl,
    headers: {
      'Authorization': buildServerAuthorizationHeader(
        scheme: 'MediaBrowser',
        deviceInfo: client.deviceInfo,
        accessToken: token,
      ),
    },
  );
}
