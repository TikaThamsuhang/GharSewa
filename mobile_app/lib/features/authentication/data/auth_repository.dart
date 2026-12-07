import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/networking/api_client.dart';
import '../../../core/networking/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../../../shared/models/user_model.dart';

class AuthRepository {
  AuthRepository(this._client, this._tokenStorage);

  final ApiClient _client;
  final TokenStorage _tokenStorage;

  Future<UserModel> register({
    required String phoneNumber,
    required String password,
    required String firstName,
    required String lastName,
    required String role,
    String? email,
  }) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.register,
        data: {
          'phone_number': phoneNumber,
          'password': password,
          'first_name': firstName,
          'last_name': lastName,
          'role': role,
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        },
      );
      final data = _client.unwrapData<Map<String, dynamic>>(response);
      return UserModel.fromJson(data['user'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<UserModel> verifyPhone({
    required String phoneNumber,
    required String otp,
  }) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.verifyPhone,
        data: {'phone_number': phoneNumber, 'otp': otp},
      );
      final data = _client.unwrapData<Map<String, dynamic>>(response);
      final tokens = data['tokens'] as Map<String, dynamic>;
      await _tokenStorage.saveTokens(
        accessToken: tokens['access'] as String,
        refreshToken: tokens['refresh'] as String,
      );
      return UserModel.fromJson(data['user'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> resendOtp({required String phoneNumber}) async {
    try {
      await _client.dio.post(
        ApiConstants.resendOtp,
        data: {'phone_number': phoneNumber},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<UserModel> login({
    required String phoneNumber,
    required String password,
  }) async {
    try {
      final response = await _client.dio.post(
        ApiConstants.login,
        data: {'phone_number': phoneNumber, 'password': password},
      );
      final data = _client.unwrapData<Map<String, dynamic>>(response);
      final tokens = data['tokens'] as Map<String, dynamic>;
      await _tokenStorage.saveTokens(
        accessToken: tokens['access'] as String,
        refreshToken: tokens['refresh'] as String,
      );
      return UserModel.fromJson(data['user'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<UserModel> fetchMe() async {
    try {
      final response = await _client.dio.get(ApiConstants.me);
      final data = _client.unwrapData<Map<String, dynamic>>(response);
      return UserModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<UserModel> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileName,
  }) async {
    try {
      final formData = FormData.fromMap({
        'profile_photo': MultipartFile.fromBytes(bytes, filename: fileName),
      });
      final response = await _client.dio.patch(
        ApiConstants.me,
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
      final data = _client.unwrapData<Map<String, dynamic>>(response);
      return UserModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> logout() async {
    final refresh = await _tokenStorage.getRefreshToken();
    try {
      if (refresh != null && refresh.isNotEmpty) {
        await _client.dio.post(ApiConstants.logout, data: {'refresh': refresh});
      }
    } catch (_) {
      // Clear local tokens even if server logout fails/offline
    } finally {
      await _tokenStorage.clearTokens();
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
  );
});
