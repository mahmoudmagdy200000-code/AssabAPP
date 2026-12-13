import 'package:assab/core/network/idempotency_interceptor.dart';
import 'package:assab/core/utils/app_logger.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

@LazySingleton()
class TokenStorageService {
  final FlutterSecureStorage flutterSecureStorage;
  Future<void> _credentialWriteTail = Future<void>.value();
  int _sessionGeneration = 0;

  TokenStorageService(this.flutterSecureStorage);

  int get sessionGeneration => _sessionGeneration;

  Future<T> _serializeCredentialWrite<T>(Future<T> Function() operation) {
    final result = _credentialWriteTail.then((_) => operation());
    _credentialWriteTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return result;
  }

  static const String _accessTokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';

  static const _secureAndroidOptions = AndroidOptions(
    encryptedSharedPreferences: true,
  );

  static const _secureIOSOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock,
  );

  Future<void> saveAccessToken(String token) async {
    await _serializeCredentialWrite(() => _writeToken(_accessTokenKey, token));
  }

  /// Persist a successful login and establish its logical identity boundary.
  /// [principalId] and [principalType] must come from the trusted login response
  /// and selected authentication strategy, never from a decoded token claim.
  Future<void> startAuthenticatedSession({
    required String token,
    String? refreshToken,
    required String principalType,
    required String principalId,
  }) async {
    final generation = ++_sessionGeneration;
    IdempotencyScopeManager.startSession(
      principalType: principalType,
      principalId: principalId,
    );
    await _serializeCredentialWrite(() async {
      if (generation != _sessionGeneration) return;
      await _writeToken(_accessTokenKey, token);
      if (generation != _sessionGeneration) return;
      if (refreshToken == null || refreshToken.isEmpty) {
        await _deleteToken(_refreshTokenKey);
      } else {
        await _writeToken(_refreshTokenKey, refreshToken);
      }
    });
  }

  /// Persist a rotated credential pair without opening a new logical session.
  /// Refresh first so an interruption cannot leave only an already-consumed
  /// refresh token in secure storage.
  Future<void> saveRotatedSessionTokens({
    required String accessToken,
    required String refreshToken,
    required int expectedSessionGeneration,
  }) async {
    await _serializeCredentialWrite(() async {
      if (expectedSessionGeneration != _sessionGeneration) return;
      await _writeToken(_refreshTokenKey, refreshToken);
      if (expectedSessionGeneration != _sessionGeneration) return;
      await _writeToken(_accessTokenKey, accessToken);
    });
  }

  Future<void> saveRefreshToken(String token) async {
    await _serializeCredentialWrite(() => _writeToken(_refreshTokenKey, token));
  }

  Future<String?> getAccessToken() async {
    await _credentialWriteTail;
    return await flutterSecureStorage.read(
      key: _accessTokenKey,
      aOptions: _secureAndroidOptions,
      iOptions: _secureIOSOptions,
    );
  }

  Future<String?> getRefreshToken() async {
    await _credentialWriteTail;
    return await flutterSecureStorage.read(
      key: _refreshTokenKey,
      aOptions: _secureAndroidOptions,
      iOptions: _secureIOSOptions,
    );
  }

  Future<void> clearTokens() async {
    final generation = ++_sessionGeneration;
    IdempotencyScopeManager.resetAll();
    await _serializeCredentialWrite(() async {
      if (generation != _sessionGeneration) return;
      await _deleteToken(_accessTokenKey);
      if (generation != _sessionGeneration) return;
      await _deleteToken(_refreshTokenKey);
    });

    AppLogger.log('Tokens cleared from secure storage');
  }

  Future<void> deleteAll() async {
    final generation = ++_sessionGeneration;
    IdempotencyScopeManager.resetAll();
    await _serializeCredentialWrite(() async {
      if (generation != _sessionGeneration) return;
      await flutterSecureStorage.deleteAll(
        aOptions: _secureAndroidOptions,
        iOptions: _secureIOSOptions,
      );
    });
  }

  Future<bool> clearTokensIfSessionGeneration(int expectedGeneration) async {
    if (expectedGeneration != _sessionGeneration) return false;
    final generation = ++_sessionGeneration;
    IdempotencyScopeManager.resetAll();
    final deleted = await _serializeCredentialWrite(() async {
      if (generation != _sessionGeneration) return false;
      await _deleteToken(_accessTokenKey);
      if (generation != _sessionGeneration) return false;
      await _deleteToken(_refreshTokenKey);
      return generation == _sessionGeneration;
    });
    if (deleted) AppLogger.log('Tokens cleared from secure storage');
    return deleted;
  }

  Future<void> _writeToken(String key, String token) =>
      flutterSecureStorage.write(
        key: key,
        value: token,
        aOptions: _secureAndroidOptions,
        iOptions: _secureIOSOptions,
      );

  Future<void> _deleteToken(String key) => flutterSecureStorage.delete(
        key: key,
        aOptions: _secureAndroidOptions,
        iOptions: _secureIOSOptions,
      );
}
