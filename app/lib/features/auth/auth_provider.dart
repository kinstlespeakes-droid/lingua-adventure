import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/secure_storage_service.dart';

enum AuthStatus {
  unknown,
  authenticated,
  unauthenticated,
}

class AuthState {
  const AuthState({
    required this.status,
    this.phone,
    this.nickname,
    this.isLoading = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final String? phone;
  final String? nickname;
  final bool isLoading;
  final String? errorMessage;

  AuthState copyWith({
    AuthStatus? status,
    String? phone,
    String? nickname,
    bool? isLoading,
    String? errorMessage,
  }) {
    return AuthState(
      status: status ?? this.status,
      phone: phone ?? this.phone,
      nickname: nickname ?? this.nickname,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

/// Manages authentication state and bridges updates to GoRouter's refreshListenable.
class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier({
    required ApiClient apiClient,
    required TokenStorage tokenStorage,
  })  : _apiClient = apiClient,
        _tokenStorage = tokenStorage,
        super(const AuthState(status: AuthStatus.unknown));

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;
  final ValueNotifier<int> routerRefreshNotifier = ValueNotifier<int>(0);

  void _notifyRouter() {
    routerRefreshNotifier.value++;
  }

  /// Ensures initial session status has been checked against SecureStorage.
  Future<bool> ensureInitialized() async {
    if (state.status != AuthStatus.unknown) {
      return state.status == AuthStatus.authenticated;
    }
    final valid = await _tokenStorage.hasValidToken();
    state = state.copyWith(
      status: valid ? AuthStatus.authenticated : AuthStatus.unauthenticated,
    );
    return valid;
  }

  Future<bool> login({
    required String phone,
    required String code,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final data = await _apiClient.login(phone: phone, code: code);
      final token = data['token'] as String? ?? '';
      final expiresAt = data['expires_at'] as int? ?? 0;
      final user = data['user'] as Map<String, dynamic>?;

      if (token.isEmpty || expiresAt <= 0) {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Invalid login response from server.',
        );
        return false;
      }

      await _tokenStorage.saveSession(
        token: token,
        expiresAtEpoch: expiresAt,
      );

      state = AuthState(
        status: AuthStatus.authenticated,
        phone: user?['phone'] as String? ?? phone,
        nickname: user?['nickname'] as String?,
        isLoading: false,
      );
      _notifyRouter();
      return true;
    } on DioException catch (e) {
      final serverError = e.response?.data is Map<String, dynamic>
          ? (e.response?.data as Map<String, dynamic>)['error']?.toString()
          : null;
      state = state.copyWith(
        isLoading: false,
        errorMessage: serverError ?? e.message ?? 'Network error during login',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  Future<void> logout() async {
    await _tokenStorage.clearSession();
    state = const AuthState(status: AuthStatus.unauthenticated);
    _notifyRouter();
  }

  @override
  void dispose() {
    routerRefreshNotifier.dispose();
    super.dispose();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final tokenStorage = ref.watch(tokenStorageProvider);
  return AuthNotifier(apiClient: apiClient, tokenStorage: tokenStorage);
});
