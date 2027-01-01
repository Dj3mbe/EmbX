import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/services/background_service.dart';

/// The card a [HomeRowList] last settled on, shown in its info band and
/// behind its rows. The short waits keep a held D-pad from loading every card
/// it passes.
class HomeRowSelection {
  HomeRowSelection({this.onSelected}) {
    backdropUrl.value = _backgrounds.currentUrl;
    _backdropSub = _backgrounds.backgroundStream.listen((url) {
      // A page over this one shows its own art, and a details page's can be
      // the server's with an overlay. Taken here, it would flash up on the
      // way back.
      final theirs =
          _covered ||
          _returning ||
          _backgrounds.blurContext == BlurContext.details;
      if (theirs && _backgrounds.request != _ownRequest) return;
      backdropUrl.value = url;
    });
  }

  static const _selectionDelay = Duration(milliseconds: 150);
  static const _backdropDelay = Duration(milliseconds: 200);

  /// Runs with each card once it settles, before its backdrop loads.
  final ValueChanged<AggregatedItem?>? onSelected;

  final item = ValueNotifier<AggregatedItem?>(null);

  /// The backdrop behind the rows. Other screens set it too.
  final backdropUrl = ValueNotifier<String?>(null);

  final _backgrounds = GetIt.instance<BackgroundService>();
  StreamSubscription<String?>? _backdropSub;
  Timer? _selectionTimer;
  Timer? _backdropTimer;
  int? _ownRequest;
  bool _covered = false;

  /// Back on top, with this page's own backdrop not set again yet. The page
  /// that left can still be setting its last one.
  bool _returning = false;

  /// Another page went over this one.
  void cover() => _covered = _returning = true;

  /// This page is on top again. The next [select] brings its backdrop back.
  void uncover() => _covered = false;

  /// Settles on [card]. [preserveBackground] leaves the backdrop to whatever
  /// owns it, as the Aya media bar does.
  void select(AggregatedItem? card, {bool preserveBackground = false}) {
    if (preserveBackground) _returning = false;
    _selectionTimer?.cancel();
    _selectionTimer = Timer(_selectionDelay, () {
      item.value = card;
      onSelected?.call(card);
      _backdropTimer?.cancel();
      if (preserveBackground) return;
      _backdropTimer = Timer(_backdropDelay, () {
        _returning = false;
        _backgrounds.setBackground(card, context: BlurContext.browsing);
        _ownRequest = _backgrounds.request;
      });
    });
  }

  void dispose() {
    _selectionTimer?.cancel();
    _backdropTimer?.cancel();
    _backdropSub?.cancel();
    item.dispose();
    backdropUrl.dispose();
  }
}
