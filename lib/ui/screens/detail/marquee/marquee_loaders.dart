import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../../../../data/services/media_server_client_factory.dart';

/// The client for [serverId], the active one when it has none.
MediaServerClient marqueeClientFor(String? serverId) =>
    GetIt.instance<MediaServerClientFactory>().clientForServerOrActive(serverId);
