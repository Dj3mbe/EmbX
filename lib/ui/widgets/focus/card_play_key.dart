import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/aggregated_item.dart';
import '../../navigation/destinations.dart';
import '../merged_copy_picker.dart';

bool isPlayKey(LogicalKeyboardKey key) =>
    key == LogicalKeyboardKey.play ||
    key == LogicalKeyboardKey.mediaPlay ||
    key == LogicalKeyboardKey.mediaPlayPause;

/// A series, box set or collection has nothing single to start.
const _playableTypes = {'Movie', 'Episode', 'Video'};

/// Starts the focused card's title on the remote's Play button, where it was
/// left. Anything else is left for whoever is next in line.
KeyEventResult onCardPlayKey(
  BuildContext context,
  AggregatedItem item,
  KeyEvent event, {
  VoidCallback? beforePlay,
}) {
  if (!isPlayKey(event.logicalKey) || !_playableTypes.contains(item.type)) {
    return KeyEventResult.ignored;
  }
  // A held button repeats, and must start the title once.
  if (event is KeyDownEvent) {
    beforePlay?.call();
    openPickedCopy(
      context,
      item,
      (copy) => context.push(
        Destinations.item(copy.id, serverId: copy.serverId, autoPlay: true),
      ),
    );
  }
  return KeyEventResult.handled;
}
