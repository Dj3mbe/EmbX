import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';
import 'package:playback_core/playback_core.dart';

import '../playback/system_caption_style.dart';
import '../preference/user_preferences.dart';
import '../ui/navigation/app_router.dart';
import '../ui/widgets/user_menu_dialog.dart';
import 'repositories/session_repository.dart';
import 'store/authentication_preferences.dart';

/// Notes when EmbX goes to the background and, on the way back, opens the
/// profile picker when Profile Selection asks for it. A cold start is handled
/// by [AuthenticationPreferences.launchLoginBehavior].
///
/// Also rereads Android's caption style, which can change while away.
class ProfileLaunchObserver with WidgetsBindingObserver {
  ProfileLaunchObserver(this._prefs);

  final UserPreferences _prefs;
  bool _wasAway = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
        _wasAway = true;
        unawaited(
          _prefs.set(
            UserPreferences.profileLaunchBackgroundedAt,
            DateTime.now().millisecondsSinceEpoch,
          ),
        );
      case AppLifecycleState.resumed:
        unawaited(SystemCaptionStyle.refresh());
        if (!_wasAway) return;
        _wasAway = false;
        _showPickerIfDue();
      default:
        break;
    }
  }

  void _showPickerIfDue() {
    final due = GetIt.instance<AuthenticationPreferences>().profilePickerDue(
      DateTime.now(),
    );
    unawaited(_prefs.set(UserPreferences.profileLaunchBackgroundedAt, 0));
    if (!due) return;
    if (GetIt.instance<SessionRepository>().activeUserId == null) return;
    // Coming back to a paused video goes back to the video.
    if (GetIt.instance.isRegistered<PlaybackManager>() &&
        GetIt.instance<PlaybackManager>().queueService.currentItem != null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = appRouter.routerDelegate.navigatorKey.currentContext;
      if (context != null && context.mounted) showUserMenu(context);
    });
  }
}
