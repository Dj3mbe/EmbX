import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:server_core/server_core.dart';

class EmbyUsersApi implements UsersApi {
  final Dio _dio;
  final String Function() _getUserId;

  /// Called after a configuration write, so anything cached from the old
  /// configuration can be dropped.
  final void Function()? _onConfigurationUpdated;

  EmbyUsersApi(
    this._dio,
    this._getUserId, {
    void Function()? onConfigurationUpdated,
  }) : _onConfigurationUpdated = onConfigurationUpdated;

  /// The configuration in the last [getCurrentUser] answer. Start-up checks
  /// the user and reads the configuration moments apart, from the same
  /// address, so one answer serves both.
  ({String userId, DateTime at, Map<String, dynamic> configuration})? _recent;
  static const _recentFor = Duration(seconds: 5);

  @override
  Future<ServerUser> getCurrentUser() async {
    final userId = _getUserId();
    final response = await _dio.get('/Users/$userId');
    final data = response.data as Map<String, dynamic>;
    if (data['Configuration'] case final Map<String, dynamic> configuration) {
      _recent = (
        userId: userId,
        at: DateTime.now(),
        configuration: configuration,
      );
    }
    return ServerUser.fromJson(data);
  }

  @override
  Future<List<AccessSchedule>?> getAccessSchedules(String userId) async =>
      const [];

  @override
  Future<AccessWindow?> getAccessWindow() async => null;

  @override
  Future<UserConfiguration> getUserConfiguration() async {
    final userId = _getUserId();
    final recent = _recent;
    _recent = null;
    if (recent != null &&
        recent.userId == userId &&
        DateTime.now().difference(recent.at) < _recentFor) {
      return UserConfiguration.fromJson(recent.configuration);
    }
    final response = await _dio.get('/Users/$userId');
    final data = response.data as Map<String, dynamic>;
    final config = data['Configuration'] as Map<String, dynamic>? ?? const {};
    return UserConfiguration.fromJson(config);
  }

  @override
  Future<void> updateUserConfiguration(UserConfiguration config) async {
    final userId = _getUserId();
    _recent = null;
    await _dio.post('/Users/$userId/Configuration', data: config.toJson());
    _onConfigurationUpdated?.call();
  }

  @override
  Future<UserImageUpload?> userImageUpload(String userId) async =>
      UserImageUpload.forJellyfinUser((await _dio.get('/Users/$userId')).data);

  // Emby reads the body as base64.
  @override
  Future<void> uploadUserImage(
    String userId, {
    required List<int> bytes,
    required String contentType,
  }) async {
    await _dio.post(
      '/Users/$userId/Images/Primary',
      data: base64Encode(bytes),
      options: Options(contentType: contentType),
    );
  }

  @override
  Future<void> deleteUserImage(String userId) async {
    await _dio.delete('/Users/$userId/Images/Primary');
  }
}
