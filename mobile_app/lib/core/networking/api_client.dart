import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/api_constants.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

/// Configures Dio with JWT Authorization header and automatic refresh on 401.
class ApiClient {
  ApiClient(this._tokenStorage, {this.onSessionExpired})
      : dio = Dio(
          BaseOptions(
            baseUrl: ApiConstants.baseUrl,
            connectTimeout: ApiConstants.connectTimeout,
            receiveTimeout: ApiConstants.receiveTimeout,
            headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
          ),
        ),
        _refreshDio = Dio(
          BaseOptions(
            baseUrl: ApiConstants.baseUrl,
            connectTimeout: ApiConstants.connectTimeout,
            receiveTimeout: ApiConstants.receiveTimeout,
            headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final access = await _tokenStorage.getAccessToken();
          if (access != null && access.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $access';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final statusCode = error.response?.statusCode;
          final requestOptions = error.requestOptions;
          final alreadyRetried = requestOptions.extra['_retried'] == true;
          final isAuthEndpoint = requestOptions.path.contains('/auth/login/') ||
              requestOptions.path.contains('/auth/token/refresh/');

          if (statusCode == 401 && !alreadyRetried && !isAuthEndpoint) {
            final refreshed = await _tryRefreshTokens();
            if (refreshed) {
              requestOptions.extra['_retried'] = true;
              final newAccess = await _tokenStorage.getAccessToken();
              requestOptions.headers['Authorization'] = 'Bearer $newAccess';
              try {
                final response = await dio.fetch(requestOptions);
                return handler.resolve(response);
              } on DioException catch (retryErr) {
                return handler.next(retryErr);
              }
            } else {
              await _tokenStorage.clearTokens();
              onSessionExpired?.call();
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio dio;
  final Dio _refreshDio;
  final TokenStorage _tokenStorage;
  final void Function()? onSessionExpired;

  Future<bool>? _refreshFuture;

  Future<bool> _tryRefreshTokens() async {
    _refreshFuture ??= _performRefresh().whenComplete(() {
      _refreshFuture = null;
    });
    return _refreshFuture!;
  }

  Future<bool> _performRefresh() async {
    final refreshToken = await _tokenStorage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      return false;
    }
    try {
      final resp = await _refreshDio.post(
        ApiConstants.tokenRefresh,
        data: {'refresh': refreshToken},
      );
      final data = resp.data?['data'] as Map<String, dynamic>?;
      final newAccess = data?['access'] as String?;
      final newRefresh = (data?['refresh'] as String?) ?? refreshToken;
      if (newAccess == null || newAccess.isEmpty) {
        return false;
      }
      await _tokenStorage.saveTokens(accessToken: newAccess, refreshToken: newRefresh);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Extract `data` field from GHARSEWA's standard response envelope or throw [ApiException].
  T unwrapData<T>(Response response) {
    final body = response.data;
    if (body is Map<String, dynamic> && body['success'] == true) {
      return body['data'] as T;
    }
    throw const ApiException(
      code: 'INVALID_RESPONSE',
      message: 'Unexpected response format from server.',
    );
  }
}

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  return ApiClient(storage);
});
