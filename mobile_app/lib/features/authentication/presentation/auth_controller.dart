import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/networking/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../../../shared/models/user_model.dart';
import '../data/auth_repository.dart';

enum AuthStatus { initial, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.pendingPhone,
    this.isLoading = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final UserModel? user;
  final String? pendingPhone;
  final bool isLoading;
  final String? errorMessage;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? pendingPhone,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      pendingPhone: pendingPhone ?? this.pendingPhone,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(restoreSession);
    return const AuthState();
  }

  Future<void> restoreSession() async {
    final token = await ref.read(tokenStorageProvider).getAccessToken();
    if (token == null || token.isEmpty) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }

    try {
      final user = await ref.read(authRepositoryProvider).fetchMe();
      state = AuthState(status: AuthStatus.authenticated, user: user);
    } catch (_) {
      await ref.read(tokenStorageProvider).clearTokens();
      state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<bool> register({
    required String phoneNumber,
    required String password,
    required String firstName,
    required String lastName,
    required String role,
    String? email,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await ref.read(authRepositoryProvider).register(
            phoneNumber: phoneNumber,
            password: password,
            firstName: firstName,
            lastName: lastName,
            role: role,
            email: email,
          );
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        pendingPhone: user.phoneNumber,
        isLoading: false,
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> verifyPhone({
    required String phoneNumber,
    required String otp,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await ref.read(authRepositoryProvider).verifyPhone(
            phoneNumber: phoneNumber,
            otp: otp,
          );
      state = AuthState(status: AuthStatus.authenticated, user: user);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    }
  }

  Future<bool> resendOtp({required String phoneNumber}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await ref.read(authRepositoryProvider).resendOtp(phoneNumber: phoneNumber);
      state = state.copyWith(isLoading: false);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return false;
    }
  }

  /// Returns `'authenticated'`, `'needs_verification'`, or `'error'`.
  Future<String> login({
    required String phoneNumber,
    required String password,
  }) async {
    if (state.isLoading) return 'error';
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await ref.read(authRepositoryProvider).login(
            phoneNumber: phoneNumber,
            password: password,
          );
      state = AuthState(status: AuthStatus.authenticated, user: user);
      return 'authenticated';
    } on ApiException catch (e) {
      if (e.code == 'PHONE_NOT_VERIFIED') {
        state = state.copyWith(
          isLoading: false,
          pendingPhone: phoneNumber,
          errorMessage: e.message,
        );
        return 'needs_verification';
      }
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return 'error';
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to complete sign in: $e',
      );
      return 'error';
    }
  }

  Future<UserModel> updateProfilePhoto({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final updated = await ref.read(authRepositoryProvider).uploadProfilePhoto(
          bytes: bytes,
          fileName: fileName,
        );
    state = state.copyWith(user: updated, clearError: true);
    return updated;
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);
