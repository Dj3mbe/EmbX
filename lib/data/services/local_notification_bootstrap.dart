import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:server_core/server_core.dart' show MediaServerClient;

import '../../di/injection.dart';
import '../../l10n/current_app_localizations.dart';
import '../../playback/headless_session_bootstrap.dart';
import '../../ui/navigation/app_router.dart';
import '../../ui/navigation/deep_link_navigator.dart';
import '../../util/platform_detection.dart';
import 'kids_ask.dart';

/// iOS category tying the approve/decline buttons to Kids Mode asks.
const String requestCategoryId = 'seerr_request';

/// Android channel for plugin notifications with no channel of their own. The
/// manifest names the same id as the default FCM channel, so both have to stay
/// in sync.
const String generalNotificationChannelId = 'seerr_notifications';

/// The Android channel for a notification [category], the same one the
/// server names on the push, so each kind can be muted on its own.
String notificationChannelFor(String? category) {
  final channel = _channelFor(category);
  return PlatformDetection.useMobileUi && _notOnAPhone.contains(channel)
      ? generalNotificationChannelId
      : channel;
}

String _channelFor(String? category) => switch (category) {
  'request' ||
  'requestFailed' ||
  'requestAutoApproved' ||
  'kidsAsk' => 'moonfin_requests',
  'requestApproved' ||
  'requestDeclined' ||
  'requestAvailable' ||
  'stuckDownload' => 'moonfin_request_updates',
  final String c when c.startsWith('issue') => 'moonfin_issues',
  'newMedia' || 'newMediaSummary' => 'moonfin_new_media',
  'calendar' => 'moonfin_reminders',
  'message' => 'moonfin_messages',
  'recording' || 'recordingFailed' => 'moonfin_recordings',
  _ => generalNotificationChannelId,
};

Map<String, String> notificationChannelNames() {
  final l10n = currentAppLocalizations();
  return {
    generalNotificationChannelId: l10n.notificationChannelGeneral,
    'moonfin_requests': l10n.notificationChannelRequests,
    'moonfin_request_updates': l10n.notificationChannelRequestUpdates,
    'moonfin_issues': l10n.notificationChannelIssues,
    'moonfin_new_media': l10n.notificationChannelNewMedia,
    'moonfin_reminders': l10n.notificationChannelReminders,
    'moonfin_messages': l10n.notificationChannelMessages,
    'moonfin_recordings': l10n.notificationChannelRecordings,
  };
}

/// Channels for requests and recordings, which a phone has neither of.
const Set<String> _notOnAPhone = {
  'moonfin_requests',
  'moonfin_request_updates',
  'moonfin_issues',
  'moonfin_recordings',
};

/// Action ids shared with the plugin's push payloads.
const String approveActionId = 'approve';
const String declineActionId = 'decline';

/// Notification tapped or actioned while the app is backgrounded/terminated.
/// Runs in its own isolate, so it re-resolves everything it needs.
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse response) {
  _handleNotificationResponse(response);
}

/// Routes a notification response: an approve/decline action answers a Kids
/// Mode ask, anything else navigates to the payload's route.
void _handleNotificationResponse(NotificationResponse response) {
  final actionId = response.actionId;
  if (actionId == approveActionId || actionId == declineActionId) {
    final requestId = _requestIdFromPayload(response.payload);
    if (requestId != null && isKidsAskId(requestId)) {
      unawaited(_runKidsAskAction(
        approve: actionId == approveActionId,
        requestId: requestId,
        notificationId: response.id,
      ));
      return;
    }
  }
  _navigate(_routeFromPayload(response.payload));
}

/// Reads the route from a payload that may be a JSON map or a bare route
/// string. Non-request notifications keep sending the raw route.
String? _routeFromPayload(String? payload) {
  if (payload == null || payload.trim().isEmpty) return null;
  final raw = payload.trim();
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map && decoded['route'] is String) {
      return (decoded['route'] as String).trim();
    }
  } catch (_) {}
  return raw;
}

String? _requestIdFromPayload(String? payload) {
  if (payload == null || payload.trim().isEmpty) return null;
  try {
    final decoded = jsonDecode(payload.trim());
    if (decoded is Map && decoded['requestId'] is String) {
      final id = (decoded['requestId'] as String).trim();
      return id.isNotEmpty ? id : null;
    }
  } catch (_) {}
  return null;
}

void _navigate(String? route) {
  if (route == null || route.trim().isEmpty) return;
  unawaited(openLinkedRoute(appRouter, route.trim()));
}

/// Answers a child's ask to leave Kids Mode, with the running app's session
/// or one restored from storage.
Future<void> _runKidsAskAction({
  required bool approve,
  required String requestId,
  required int? notificationId,
}) async {
  try {
    WidgetsFlutterBinding.ensureInitialized();
    final MediaServerClient client;
    if (getIt.isRegistered<MediaServerClient>()) {
      client = getIt<MediaServerClient>();
    } else {
      await configureBackgroundDependencies();
      client = await HeadlessSessionBootstrap()
          .restoreClientOrThrow(ignoreDisabledLoginBehavior: true);
    }
    if (deviceInKidsMode()) return;
    await KidsAskApi(client).answer(requestId, approve: approve);
    if (notificationId != null) {
      await LocalNotificationBootstrap.instance.plugin.cancel(
        id: notificationId,
      );
    }
  } catch (e) {
    await _showActionFailure(
      approve: approve,
      requestId: requestId,
      reason: e,
    );
  }
}

Future<void> _showActionFailure({
  required bool approve,
  required String requestId,
  required Object reason,
}) async {
  final detail = reason
      .toString()
      .replaceFirst(RegExp(r'^(Bad state|Exception|Error):\s*'), '')
      .trim();
  final body = detail.isEmpty
      ? 'Unknown error'
      : (detail.length > 140 ? '${detail.substring(0, 140)}...' : detail);
  try {
    await LocalNotificationBootstrap.instance.initialize();
    await LocalNotificationBootstrap.instance.plugin.show(
      id: requestId.hashCode ^ 0x5eec,
      title: approve ? "Couldn't approve" : "Couldn't deny",
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'moonfin_requests',
          notificationChannelNames()['moonfin_requests']!,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          autoCancel: true,
        ),
        iOS: const DarwinNotificationDetails(),
        macOS: const DarwinNotificationDetails(),
        linux: const LinuxNotificationDetails(),
      ),
    );
  } catch (_) {}
}

class LocalNotificationBootstrap {
  LocalNotificationBootstrap._();

  static final LocalNotificationBootstrap instance =
      LocalNotificationBootstrap._();

  final FlutterLocalNotificationsPlugin plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool get isInitialized => _initialized;

  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    // The request category adds Approve/Deny buttons. Leaving the action
    // options empty (no `foreground`) lets iOS run them without opening the app.
    final darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: [
        DarwinNotificationCategory(
          requestCategoryId,
          actions: [
            DarwinNotificationAction.plain(approveActionId, 'Approve'),
            DarwinNotificationAction.plain(declineActionId, 'Deny'),
          ],
          options: {
            DarwinNotificationCategoryOption.hiddenPreviewShowTitle,
          },
        ),
      ],
    );
    const linuxSettings =
        LinuxInitializationSettings(defaultActionName: 'Open');

    final initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      linux: linuxSettings,
    );

    await plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    // Create the channels up front rather than on the first local show, or a
    // push that arrives before any local notification lands in the generic
    // channel Android makes up on our behalf. Creating one again only renames
    // it, which keeps the names in the app's language.
    try {
      final android = plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      for (final MapEntry(key: id, value: name)
          in notificationChannelNames().entries) {
        if (PlatformDetection.useMobileUi && _notOnAPhone.contains(id)) {
          // Android lists a channel until it's taken away.
          await android?.deleteNotificationChannel(channelId: id);
          continue;
        }
        await android?.createNotificationChannel(
          AndroidNotificationChannel(id, name, importance: Importance.high),
        );
      }
    } catch (_) {}
    _initialized = true;
  }

  Future<String?> getLaunchRoute() async {
    final details = await plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return _routeFromPayload(details?.notificationResponse?.payload);
  }
}
