import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Securely persists JWT access & refresh tokens with fast in-memory caching
/// and graceful fallback if platform keystore/WebCrypto stalls.
class TokenStorage {
  TokenStorage(this._storage);

  static const _accessKey = 'gharsewa_access_token';
  static const _refreshKey = 'gharsewa_refresh_token';
  static const _ioTimeout = Duration(seconds: 3);

  final FlutterSecureStorage _storage;
  String? _cachedAccess;
  String? _cachedRefresh;

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _cachedAccess = accessToken;
    _cachedRefresh = refreshToken;
    try {
      await Future.wait([
        _storage.write(key: _accessKey, value: accessToken),
        _storage.write(key: _refreshKey, value: refreshToken),
      ]).timeout(_ioTimeout);
    } catch (_) {
      // Keep in-memory tokens active if secure storage fails/times out on emulator/browser
    }
  }

  Future<String?> getAccessToken() async {
    if (_cachedAccess != null && _cachedAccess!.isNotEmpty) {
      return _cachedAccess;
    }
    try {
      _cachedAccess = await _storage.read(key: _accessKey).timeout(_ioTimeout);
    } catch (_) {
      return null;
    }
    return _cachedAccess;
  }

  Future<String?> getRefreshToken() async {
    if (_cachedRefresh != null && _cachedRefresh!.isNotEmpty) {
      return _cachedRefresh;
    }
    try {
      _cachedRefresh = await _storage.read(key: _refreshKey).timeout(_ioTimeout);
    } catch (_) {
      return null;
    }
    return _cachedRefresh;
  }

  Future<void> clearTokens() async {
    _cachedAccess = null;
    _cachedRefresh = null;
    try {
      await Future.wait([
        _storage.delete(key: _accessKey),
        _storage.delete(key: _refreshKey),
      ]).timeout(_ioTimeout);
    } catch (_) {
      // Ignore storage errors during logout cleanup
    }
  }
}

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage(const FlutterSecureStorage());
});
