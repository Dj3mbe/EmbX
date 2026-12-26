import 'package:server_core/server_core.dart';

/// The headers a seek-preview sheet or frame of [client]'s server is loaded
/// with.
///
/// Emby guards its trickplay images, so they get the server's own
/// authorization. [withUserAgent] adds the app's image User-Agent, which the
/// Flutter image loaders send.
Map<String, String> trickplayImageHeaders(
  MediaServerClient client, {
  bool withUserAgent = true,
}) => {
  if (withUserAgent) ...serverImageHeaders,
  ...serverAuthHeaders(client),
};
