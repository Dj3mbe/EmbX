import '../media_server_client.dart';
import '../models/server_type.dart';

/// What EmbX can do with a given server.
class FeatureDetector {
  final ServerType serverType;
  final String serverVersion;

  const FeatureDetector({
    required this.serverType,
    required this.serverVersion,
  });

  /// Sprite-sheet seek previews (Jellyfin's `Trickplay`). Emby uses BIF
  /// files instead, see [supportsBifTrickplay].
  bool get supportsTrickplay => false;

  /// Jellyfin's MediaSegments API.
  bool get supportsMediaSegments => false;

  /// Intro and credits segments for skip overlays, read from Emby's chapter
  /// markers.
  bool get supportsSkipSegments => true;

  /// Signing in with a code and approving another device's code.
  bool get supportsQuickConnect => false;

  /// Whether the web client opens its Quick Connect page from a link with the
  /// code already filled in.
  bool get supportsQuickConnectWebLink => false;

  bool get supportsClientLog => false;

  bool get supportsBifTrickplay => true;

  /// Live TV, DVR and the guide.
  bool get supportsLiveTv => true;

  /// Playlists.
  bool get supportsPlaylists => true;

  /// Instant mix.
  bool get supportsInstantMix => true;

  /// EmbX's admin panel, which speaks the Emby admin API.
  bool get supportsAdmin => true;

  /// The EmbX server plugin, Moonbase. EmbX's server doesn't have it, so
  /// it is never asked for.
  bool get supportsEmbxPlugin => false;

  /// The rest of the server plugin's routes (at the server
  /// root: bookmarks, personal ratings...).
  bool get supportsFullEmbxPlugin => true;

  /// Remote control: listing the account's other sessions and sending them
  /// play, pause and navigation commands (the Emby Sessions API).
  bool get supportsRemoteControl => true;

  /// Hiding a library from the Latest rows (`UserConfiguration`'s
  /// `LatestItemsExcludes`, "Show in Latest Media" in the library settings).
  bool get supportsLatestItemsExcludes => true;

  /// Personal likes and dislikes.
  bool get supportsPersonalRatings => true;

  /// Personal ratings finer than one point out of ten.
  bool get supportsFractionalRatings => true;

  /// Favoriting people.
  bool get supportsPersonFavorites => true;

  /// Trailer links on items.
  bool get supportsRemoteTrailers => true;

  /// Downloading a transcoded copy.
  bool get supportsTranscodedDownloads => true;

  /// Whether a transcode can list AV1 first and still get another codec when
  /// the admin hasn't enabled AV1 encoding. Emby only tries the first codec
  /// and fails the request.
  bool get skipsDisabledAv1Encoding => false;

  /// The 4K filter in the library picker. Emby's items query takes no 4K
  /// flag.
  bool get supportsUhdFilter => false;

  /// The series status, likes, 3D, extras and disc source filters in the
  /// library picker.
  bool get supportsExtraLibraryFilters => true;

  /// The unreleased series filter in the library picker. Emby's series
  /// status holds only continuing and ended.
  bool get supportsUnreleasedSeriesFilter => false;

  /// The guide's sports, news and kids filters.
  bool get supportsGuideCategoryFilters => true;

  /// Whether adding to or removing from a collection needs the user's
  /// collection permission (or admin).
  bool get collectionsNeedPermission => false;

  /// Moonbase's server-sent settings stream. Emby sends plugin events over
  /// the session websocket instead.
  bool get supportsPluginSettingsStream => false;

  /// Phone pushes from Moonbase.
  bool get supportsPushNotifications => true;

  /// Installing Moonbase from the app, through the admin plugins API.
  bool get supportsMoonbaseInstall => false;

  /// Reading whether the server may encode HEVC.
  bool get supportsHevcEncodingSetting => false;

  /// Measuring bandwidth against the server for auto bitrate.
  bool get supportsBandwidthTest => true;
}

extension ServerTypeFeatures on ServerType {
  /// What EmbX can do with a server of this type.
  FeatureDetector get features =>
      FeatureDetector(serverType: this, serverVersion: '');
}

extension MediaServerClientFeatures on MediaServerClient {
  /// [ServerTypeFeatures.features] for this client's server.
  FeatureDetector get features => serverType.features;
}
