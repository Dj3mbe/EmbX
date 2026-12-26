enum ServerType {
  emby;

  /// The query parameter that carries the access token on media URLs.
  String get tokenQueryParam => 'api_key';

  /// Emby has no Drop subtitle method and rejects a stream request naming it.
  bool get supportsSubtitleDrop => false;

  /// Whether a user's avatar is at `/Users/{id}/Images/Primary` on this
  /// server.
  bool get hasJellyfinUserImagePath => true;

  String get productName => 'Emby';

  /// Classifies a server from its product name and version.
  static ServerType detect(String? productName, String? version) =>
      ServerType.emby;
}
