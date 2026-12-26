import 'media_server_client.dart';
import 'network/auth_header.dart';

/// Headers that authenticate a request to [client]'s server from outside its
/// own HTTP stack (bandwidth probes, artwork transports, players fetching
/// media): the Emby `Authorization` header the client already uses.
Map<String, String> serverAuthHeaders(MediaServerClient client) => {
  'Authorization': buildServerAuthorizationHeader(
    scheme: 'Emby',
    deviceInfo: client.deviceInfo,
    accessToken: client.accessToken,
  ),
};
