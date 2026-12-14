import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'device_name.dart';
import 'session_http.dart';

abstract class ApiTarget {
  Dio get dio;
  String get apiOrigin;
  String resolveUrl(String url);
}

class ApiClient implements ApiTarget {
  ApiClient({required String baseUrl}) {
    _session = SessionHttp(
      _baseOptions(baseUrl),
      readStored: _readStored,
      writeStored: _writeStored,
      onExpired: () => sessionExpired.value = true,
      refreshDetails: () async => {'deviceName': await DeviceName.current()},
    );
    dio = _session.primary;
  }

  static const _accessTokenKey = 'citycalls_access_token';
  static const _refreshTokenKey = 'citycalls_refresh_token';
  final _storage = const FlutterSecureStorage();

  @override
  late final Dio dio;
  late final SessionHttp _session;

  final ValueNotifier<bool> sessionExpired = ValueNotifier(false);

  int get sessionGeneration => _session.generation;

  Future<SessionTokens?> _readStored() async {
    final access = await _storage.read(key: _accessTokenKey);
    final refresh = await _storage.read(key: _refreshTokenKey);
    if (access == null || refresh == null) return null;
    return (accessToken: access, refreshToken: refresh);
  }

  Future<void> _writeStored(SessionTokens? tokens) async {
    if (tokens == null) {
      await _storage.delete(key: _accessTokenKey);
      await _storage.delete(key: _refreshTokenKey);
    } else {
      await _storage.write(key: _accessTokenKey, value: tokens.accessToken);
      await _storage.write(key: _refreshTokenKey, value: tokens.refreshToken);
    }
  }

  Future<void> clearTokens() => _session.clear();
  Future<void> logout() => _session.logout();
  Future<String?> readAccessToken() async =>
      (await _session.readTokens())?.accessToken;
  Future<String?> readRefreshToken() async =>
      (await _session.readTokens())?.refreshToken;

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    bool? persist,
  }) => _session.save((
    accessToken: accessToken,
    refreshToken: refreshToken,
  ), persist: persist ?? true);

  @override
  String get apiOrigin => _origin(dio);

  @override
  String resolveUrl(String url) =>
      url.startsWith('http') ? url : '$apiOrigin$url';
}

class SecondaryApiClient implements ApiTarget {
  SecondaryApiClient({required String baseUrl, required ApiClient session})
    : dio = session._session.createClient(_baseOptions(baseUrl));

  @override
  final Dio dio;

  @override
  String get apiOrigin => _origin(dio);

  @override
  String resolveUrl(String url) =>
      url.startsWith('http') ? url : '$apiOrigin$url';
}

String _origin(Dio dio) =>
    dio.options.baseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');

BaseOptions _baseOptions(String baseUrl) => BaseOptions(
  baseUrl: baseUrl,
  headers: {'Content-Type': 'application/json'},
  connectTimeout: const Duration(seconds: 30),
  receiveTimeout: const Duration(seconds: 30),
);
