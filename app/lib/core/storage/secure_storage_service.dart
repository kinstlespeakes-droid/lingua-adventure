import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction for secure credential persistence (mockable in tests).
abstract class TokenStorage {
  Future<void> saveSession({required String token, required int expiresAtEpoch});
  Future<String?> readToken();
  Future<bool> hasValidToken();
  Future<void> clearSession();
}

/// Persists JWT token and expiration timestamp in FlutterSecureStorage.
class SecureStorageService implements TokenStorage {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _keyToken = 'jwt_token';
  static const _keyExpiresAt = 'jwt_expires_at';

  final FlutterSecureStorage _storage;

  @override
  Future<void> saveSession({
    required String token,
    required int expiresAtEpoch,
  }) async {
    await _storage.write(key: _keyToken, value: token);
    await _storage.write(key: _keyExpiresAt, value: expiresAtEpoch.toString());
  }

  @override
  Future<String?> readToken() => _storage.read(key: _keyToken);

  @override
  Future<bool> hasValidToken() async {
    final token = await _storage.read(key: _keyToken);
    if (token == null || token.isEmpty) {
      return false;
    }

    final nowSeconds = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final rawExp = await _storage.read(key: _keyExpiresAt);
    final storedExp = int.tryParse(rawExp ?? '');
    if (storedExp != null) {
      return storedExp > nowSeconds;
    }

    final jwtExp = _decodeJwtExp(token);
    if (jwtExp != null) {
      return jwtExp > nowSeconds;
    }
    return false;
  }

  @override
  Future<void> clearSession() async {
    await _storage.delete(key: _keyToken);
    await _storage.delete(key: _keyExpiresAt);
  }

  int? _decodeJwtExp(String token) {
    final parts = token.split('.');
    if (parts.length != 3) {
      return null;
    }
    try {
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(decoded) as Map<String, dynamic>;
      final exp = payload['exp'];
      if (exp is int) {
        return exp;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return SecureStorageService();
});
