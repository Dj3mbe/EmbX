import 'package:playback_core/playback_core.dart';
import 'package:playback_emby/playback_emby.dart';
import 'package:server_core/server_core.dart';

import '../data/models/aggregated_item.dart';

/// How long a title page rests before the server is asked how its title would
/// play, so passing through pages asks nothing.
const askAheadDelay = Duration(seconds: 1);

/// Whether asking how [item] would play costs the server nothing but the
/// answer. A file it hasn't read yet would be read for it, and one it has to
/// open first would be opened.
bool canAskAhead(AggregatedItem item, String? mediaSourceId) {
  if (!const {'Movie', 'Episode', 'Video'}.contains(item.type)) return false;
  final sources = item.mediaSources;
  if (sources.isEmpty) return false;
  final source = sources.firstWhere(
    (source) => source['Id']?.toString() == mediaSourceId,
    orElse: () => sources.first,
  );
  final streams = source['MediaStreams'];
  return streams is List &&
      streams.isNotEmpty &&
      source['RequiresOpening'] != true &&
      source['IsInfiniteStream'] != true;
}

/// Asks [client] how [item] would play with these picks. The answer waits for
/// a Play press that asks for exactly the same; a failure is Play's to find.
Future<void> askHowToPlay(
  PlaybackManager manager,
  MediaServerClient client,
  AggregatedItem item, {
  Duration startPosition = Duration.zero,
  int? audioStreamIndex,
  int? subtitleStreamIndex,
  String? mediaSourceId,
}) async {
  try {
    await manager.askAhead(
      item,
      EmbyMediaStreamResolver(client),
      startPosition: startPosition,
      audioStreamIndex: audioStreamIndex,
      subtitleStreamIndex: subtitleStreamIndex,
      mediaSourceId: mediaSourceId,
    );
  } catch (_) {}
}
