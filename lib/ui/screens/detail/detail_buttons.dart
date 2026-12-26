import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../../data/repositories/multi_server_repository.dart';
import '../../../data/services/incomplete_recordings_service.dart';
import '../../../data/services/recording_owners_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../../preference/button_layout.dart';
import '../../../preference/user_preferences.dart';
import '../../../util/platform_detection.dart';
import '../../../util/signed_in_server_features.dart';
import '../../widgets/live_tv/incomplete_recording.dart';

/// The details screen action buttons a user can arrange. Play is absent on
/// purpose, it always leads the row because it renders as the primary button
/// and anchors the focus the screen hands out.
///
/// Ids are what gets stored, so renaming one drops whatever the user had
/// arranged for it.
enum DetailButton {
  shuffle('shuffle'),
  restart('restart', canHide: false),
  audio('audio'),
  subtitles('subtitles'),
  version('version'),
  server('server'),
  cast('cast'),
  trailer('trailer'),
  watched('watched'),
  favorite('favorite'),
  personalRating('personalRating'),
  playlist('playlist'),
  download('download'),
  deleteFiles('deleteFiles'),
  goToSeries('goToSeries'),
  keepAsComplete('keepAsComplete'),
  addToMyRecordings('addToMyRecordings'),
  admin('admin');

  const DetailButton(this.id, {this.canHide = true});

  final String id;

  /// A button the row always keeps. It still moves, it just has no switch.
  final bool canHide;

  /// Whether this device can put the button on screen at all. A button that
  /// never gets drawn here isn't worth offering a switch for.
  bool get isOffered {
    if (_kidsModeOn && !_kidsModeAllowed.contains(this)) {
      return false;
    }
    return switch (this) {
      DetailButton.cast || DetailButton.admin => false,
      DetailButton.download ||
      DetailButton.deleteFiles => PlatformDetection.supportsOfflineDownloads,
      // Only merged libraries put several servers' copies of a title on one
      // card, so only they give the page another server to switch to.
      DetailButton.server => MultiServerRepository.mergesLibraries,
      DetailButton.keepAsComplete =>
        _incompleteRecordingsSupported && canManageLiveTv(),
      DetailButton.addToMyRecordings =>
        _recordingOwnersSupported && canManageLiveTv(),
      // Not when no signed-in server has playlists.
      DetailButton.playlist => playlistsOnAnySignedInServer(),
      _ => true,
    };
  }

  /// The only buttons Kids Mode offers, alongside Play.
  ///
  /// An allow list rather than a block list, so a button added later stays out
  /// until someone decides a child should have it. Keeping the row short is
  /// half the point: anything that doesn't fit folds into an overflow menu,
  /// which hands back everything the mode meant to put away.
  static const _kidsModeAllowed = <DetailButton>{
    DetailButton.restart,
    DetailButton.shuffle,
    DetailButton.favorite,
  };

  /// The order Kids Mode puts them in. The saved arrangement belongs to the
  /// parent and is one of the things the mode sets aside, so the allow list's
  /// own order is the order.
  static List<DetailButton> get kidsModeOrder => _kidsModeAllowed.toList();

  /// Defensive, because [isOffered] is reached from
  /// widgets that can build before the preferences are registered. No
  /// preferences means no Kids Mode to be in.
  static bool get _kidsModeOn {
    try {
      if (!GetIt.instance.isRegistered<UserPreferences>()) return false;
      return GetIt.instance<UserPreferences>().get(
        UserPreferences.kidsModeEnabled,
      );
    } catch (_) {
      return false;
    }
  }

  /// Only the server plugin's Jellyfin build can mark recordings incomplete.
  static bool get _incompleteRecordingsSupported {
    try {
      return GetIt.instance.isRegistered<IncompleteRecordingsService>() &&
          GetIt.instance<IncompleteRecordingsService>().supported;
    } catch (_) {
      return false;
    }
  }

  /// Only a server whose plugin keeps recording owners can add to them.
  static bool get _recordingOwnersSupported {
    try {
      return supportedRecordingOwners() != null;
    } catch (_) {
      return false;
    }
  }

  IconData get icon => switch (this) {
    DetailButton.shuffle => Icons.shuffle_rounded,
    DetailButton.restart => Icons.restart_alt,
    DetailButton.audio => Icons.audiotrack,
    DetailButton.subtitles => Icons.subtitles,
    DetailButton.version => Icons.video_file,
    DetailButton.server => Icons.dns_rounded,
    DetailButton.cast => Icons.cast,
    DetailButton.trailer => Icons.movie_outlined,
    DetailButton.watched => Icons.check_circle_outline,
    DetailButton.favorite => Icons.favorite_border,
    DetailButton.personalRating => Icons.star_outline,
    DetailButton.playlist => Icons.playlist_add,
    DetailButton.download => Icons.download_for_offline,
    DetailButton.deleteFiles => Icons.delete_outline,
    DetailButton.goToSeries => Icons.tv,
    DetailButton.keepAsComplete => Icons.task_alt,
    DetailButton.addToMyRecordings => Icons.bookmark_add_outlined,
    DetailButton.admin => Icons.settings,
  };

  String label(AppLocalizations l10n) => switch (this) {
    DetailButton.shuffle => l10n.shuffle,
    DetailButton.restart => l10n.restart,
    DetailButton.audio => l10n.audio,
    DetailButton.subtitles => l10n.subtitles,
    DetailButton.version => l10n.version,
    DetailButton.server => l10n.server,
    DetailButton.cast => l10n.cast,
    DetailButton.trailer => l10n.trailer,
    DetailButton.watched => l10n.watched,
    DetailButton.favorite => l10n.favorite,
    DetailButton.personalRating => l10n.rate,
    DetailButton.playlist => l10n.addToPlaylist,
    DetailButton.download => l10n.download,
    DetailButton.deleteFiles => l10n.deleteDownloadedFiles,
    DetailButton.goToSeries => l10n.goToSeries,
    DetailButton.keepAsComplete => l10n.keepAsComplete,
    DetailButton.addToMyRecordings => l10n.addToMyRecordings,
    DetailButton.admin => l10n.admin,
  };
}

final detailButtonLayout = ButtonLayout(
  hiddenTv: UserPreferences.hiddenDetailButtonsTv,
  hiddenMobile: UserPreferences.hiddenDetailButtonsMobile,
  hiddenDesktop: UserPreferences.hiddenDetailButtonsDesktop,
  orderTv: UserPreferences.detailButtonOrderTv,
  orderMobile: UserPreferences.detailButtonOrderMobile,
  orderDesktop: UserPreferences.detailButtonOrderDesktop,
);
