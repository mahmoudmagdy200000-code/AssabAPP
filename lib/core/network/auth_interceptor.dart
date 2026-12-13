import 'dart:async';
import 'dart:typed_data';

import 'package:assab/core/network/api_endpoints.dart';
import 'package:assab/core/network/idempotency_interceptor.dart';
import 'package:assab/core/services/auth_service.dart';
import 'package:assab/core/services/navigation/navigation_service.dart';
import 'package:assab/core/services/token_storage_service.dart';
import 'package:assab/core/utils/app_dialog.dart';
import 'package:assab/core/utils/app_logger.dart';
import 'package:dio/dio.dart';

import '../di/dependency_injection.dart';
import 'unauthorized_dialog.dart';

class SessionCredentialPair {
  final String accessToken;
  final String refreshToken;

  const SessionCredentialPair({
    required this.accessToken,
    required this.refreshToken,
  });
}

typedef SessionRefresh = Future<SessionCredentialPair> Function(
  String refreshToken,
);

class AuthInterceptor extends Interceptor {
  AuthInterceptor({Dio? client, SessionRefresh? refreshSession})
    : _client = client,
      _refreshSession = refreshSession;

  final Dio? _client;
  final SessionRefresh? _refreshSession;

  static final Map<String, Future<SessionCredentialPair>> _refreshesByToken =
      <String, Future<SessionCredentialPair>>{};
  static final Map<int, Map<String, SessionCredentialPair>>
      _rotationsBySessionAndRefreshToken =
      <int, Map<String, SessionCredentialPair>>{};
  static final Map<int, Map<String, String>> _rotatedAccessTokensBySession =
      <int, Map<String, String>>{};

  bool _isUnauthorizedHandled = false;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      final storage = getIt<TokenStorageService>();
      final retryGeneration = options.extra['authSessionGeneration'] as int?;
      final retryEpoch = options.extra['authSessionEpoch'] as int?;
      if (options.extra['authRefreshAttempted'] == true &&
          (retryGeneration != storage.sessionGeneration ||
              retryEpoch != IdempotencyScopeManager.sessionEpoch)) {
        handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.cancel,
            message: 'Session changed before the authenticated retry was sent.',
          ),
        );
        return;
      }

      if (options.extra['authRefreshAttempted'] == true) {
        _captureG01TransferBody(options);
        handler.next(options);
        return;
      }

      final token = await storage.getAccessToken();
      IdempotencyScopeManager.bindSession(token);
      options.extra['authSessionGeneration'] = storage.sessionGeneration;
      options.extra['authSessionEpoch'] = IdempotencyScopeManager.sessionEpoch;
      _captureG01TransferBody(options);

      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }

      handler.next(options);
    } catch (e, st) {
      AppLogger.log(
        'AuthInterceptor: failed to retrieve access token: $e\n$st',
      );
      handler.reject(
        DioException(
          requestOptions: options,
          error: e,
          type: DioExceptionType.unknown,
        ),
      );
    }
  }

  @override
  Future<void> onError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    if (!_isUnauthorized(error)) {
      handler.next(error);
      return;
    }

    final storage = getIt<TokenStorageService>();
    final sessionGeneration =
        error.requestOptions.extra['authSessionGeneration'] as int? ??
            storage.sessionGeneration;
    final sessionEpoch =
        error.requestOptions.extra['authSessionEpoch'] as int? ??
            IdempotencyScopeManager.sessionEpoch;
    if (sessionGeneration != storage.sessionGeneration ||
        sessionEpoch != IdempotencyScopeManager.sessionEpoch) {
      handler.next(error);
      return;
    }
    _retainOnlyCurrentSession(sessionEpoch);

    if (error.requestOptions.extra['authRefreshAttempted'] == true) {
      await _handleFinalUnauthorized(
        error,
        handler,
        sessionGeneration,
        sessionEpoch,
      );
      return;
    }

    final requestAccessToken = _bearerToken(error.requestOptions);
    final currentAccessToken = await storage.getAccessToken();

    if (requestAccessToken != null &&
        currentAccessToken != null &&
        requestAccessToken != currentAccessToken) {
      if (_rotatedAccessTokensBySession[sessionEpoch]?[requestAccessToken] ==
              currentAccessToken &&
          _canReplay(error.requestOptions)) {
        await _replay(
          error.requestOptions,
          currentAccessToken,
          sessionGeneration,
          sessionEpoch,
          handler,
        );
        return;
      }
      handler.next(error);
      return;
    }

    final refreshToken = await storage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty || _client == null) {
      await _handleFinalUnauthorized(
        error,
        handler,
        sessionGeneration,
        sessionEpoch,
      );
      return;
    }

    try {
      final credentials = await _refreshShared(
        sessionGeneration,
        sessionEpoch,
        refreshToken,
      );
      if (sessionGeneration != storage.sessionGeneration ||
          sessionEpoch != IdempotencyScopeManager.sessionEpoch) {
        handler.next(error);
        return;
      }

      final latestRefreshToken = await storage.getRefreshToken();
      if (latestRefreshToken != refreshToken) {
        final latestAccessToken = await storage.getAccessToken();
        final completedPair =
            _rotationsBySessionAndRefreshToken[sessionEpoch]?[refreshToken];
        if (completedPair != null &&
            latestRefreshToken == completedPair.refreshToken &&
            latestAccessToken == completedPair.accessToken &&
            requestAccessToken != null &&
            _canReplay(error.requestOptions) &&
            _bodyIsUnchanged(error.requestOptions)) {
          _rememberRotatedAccess(
            sessionEpoch,
            requestAccessToken,
            completedPair.accessToken,
          );
          await _replay(
            error.requestOptions,
            completedPair.accessToken,
            sessionGeneration,
            sessionEpoch,
            handler,
          );
          return;
        }
        if (requestAccessToken != null &&
            latestAccessToken != null &&
            _rotatedAccessTokensBySession[sessionEpoch]?[requestAccessToken] ==
                latestAccessToken &&
            _canReplay(error.requestOptions)) {
          await _replay(
            error.requestOptions,
            latestAccessToken,
            sessionGeneration,
            sessionEpoch,
            handler,
          );
          return;
        }
        handler.next(error);
        return;
      }

      await storage.saveRotatedSessionTokens(
        accessToken: credentials.accessToken,
        refreshToken: credentials.refreshToken,
        expectedSessionGeneration: sessionGeneration,
      );
      if (sessionGeneration != storage.sessionGeneration ||
          sessionEpoch != IdempotencyScopeManager.sessionEpoch) {
        handler.next(error);
        return;
      }
      final committedAccessToken = await storage.getAccessToken();
      final committedRefreshToken = await storage.getRefreshToken();
      if (committedAccessToken != credentials.accessToken ||
          committedRefreshToken != credentials.refreshToken) {
        handler.next(error);
        return;
      }
      if (requestAccessToken != null) {
        _rememberRotatedAccess(
          sessionEpoch,
          requestAccessToken,
          credentials.accessToken,
        );
      }

      if (_canReplay(error.requestOptions)) {
        await _replay(
          error.requestOptions,
          credentials.accessToken,
          sessionGeneration,
          sessionEpoch,
          handler,
        );
      } else {
        // Mutations with unknown server outcomes are never resent automatically.
        handler.next(error);
      }
    } on DioException catch (refreshError) {
      if (refreshError.response?.statusCode == 401 ||
          refreshError.response?.statusCode == 403) {
        if (sessionGeneration == storage.sessionGeneration &&
            sessionEpoch == IdempotencyScopeManager.sessionEpoch) {
          await _handleFinalUnauthorized(
            error,
            handler,
            sessionGeneration,
            sessionEpoch,
          );
        } else {
          handler.next(error);
        }
      } else {
        // A transient failure leaves the user's session and draft intact.
        handler.next(refreshError);
      }
    } catch (refreshError, stackTrace) {
      AppLogger.log(
        'AuthInterceptor: session refresh failed temporarily: $refreshError\n$stackTrace',
      );
      handler.next(error);
    }
  }

  bool _isUnauthorized(DioException error) {
    if (error.requestOptions.extra['skipAuthInterceptor'] == true) {
      return false;
    }
    if (error.response?.statusCode != 401) return false;
    final path = error.requestOptions.uri.path;
    if (path.contains('/auth') || path.endsWith('/logout')) return false;
    return true;
  }

  Future<SessionCredentialPair> _refreshShared(
    int sessionGeneration,
    int sessionEpoch,
    String refreshToken,
  ) async {
    final completed =
        _rotationsBySessionAndRefreshToken[sessionEpoch]?[refreshToken];
    if (completed != null) return completed;

    final key = '$sessionEpoch:$sessionGeneration:$refreshToken';
    final existing = _refreshesByToken[key];
    if (existing != null) return existing;

    final refresh = _refreshSession == null
        ? _refreshThroughApi(refreshToken)
        : _refreshSession(refreshToken);
    final cachedRefresh = refresh.then((credentials) {
      final storage = getIt<TokenStorageService>();
      if (sessionGeneration == storage.sessionGeneration &&
          sessionEpoch == IdempotencyScopeManager.sessionEpoch) {
        final rotations = _rotationsBySessionAndRefreshToken.putIfAbsent(
          sessionEpoch,
          () => <String, SessionCredentialPair>{},
        );
        rotations[refreshToken] = credentials;
        while (rotations.length > 8) {
          rotations.remove(rotations.keys.first);
        }
        while (_rotationsBySessionAndRefreshToken.length > 4) {
          _rotationsBySessionAndRefreshToken.remove(
            _rotationsBySessionAndRefreshToken.keys.first,
          );
        }
      }
      return credentials;
    });
    _refreshesByToken[key] = cachedRefresh;

    try {
      return await cachedRefresh;
    } finally {
      if (identical(_refreshesByToken[key], cachedRefresh)) {
        _refreshesByToken.remove(key);
      }
    }
  }

  Future<SessionCredentialPair> _refreshThroughApi(String refreshToken) async {
    final dio = Dio(
      BaseOptions(
        baseUrl: _client?.options.baseUrl ?? ApiEndpoint.validatedBaseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: const {'Accept': 'application/json'},
      ),
    );
    late Response<dynamic> response;
    try {
      response = await dio.post<dynamic>(
        ApiEndpoint.authRefresh,
        data: {'refreshToken': refreshToken},
      );
    } finally {
      dio.close(force: true);
    }

    final body = response.data;
    final data = body is Map<String, dynamic> && body['data'] is Map
        ? body['data'] as Map
        : body as Map;
    final accessToken = data['accessToken']?.toString() ?? '';
    final nextRefreshToken = data['refreshToken']?.toString() ?? '';
    if (accessToken.isEmpty || nextRefreshToken.isEmpty) {
      throw StateError('Refresh response did not contain a credential pair.');
    }
    return SessionCredentialPair(
      accessToken: accessToken,
      refreshToken: nextRefreshToken,
    );
  }

  String? _bearerToken(RequestOptions options) {
    final header = options.headers['Authorization']?.toString();
    if (header == null || !header.startsWith('Bearer ')) return null;
    return header.substring('Bearer '.length);
  }

  bool _canReplay(RequestOptions options) {
    final method = options.method.toUpperCase();
    if (method == 'GET' || method == 'HEAD' || method == 'OPTIONS') {
      return true;
    }

    final path = options.uri.path;
    final isIdempotentG01Transfer = method == 'POST' &&
        RegExp(
          r'/purchase/receiving/orders/[^/]+/receive-internal-transfer/?$',
          caseSensitive: false,
        ).hasMatch(path);
    final idempotencyKey = options.headers['Idempotency-Key']?.toString();
    final replayableBody = options.data == null ||
        options.data is Map ||
        options.data is List ||
        options.data is String ||
        options.data is List<int>;
    return isIdempotentG01Transfer &&
        idempotencyKey != null &&
        idempotencyKey.isNotEmpty &&
        replayableBody &&
        _bodyIsUnchanged(options);
  }

  static const String _g01BodySnapshotKey = 'authG01BodySnapshot';

  void _captureG01TransferBody(RequestOptions options) {
    if (options.method.toUpperCase() != 'POST' ||
        !RegExp(
          r'/purchase/receiving/orders/[^/]+/receive-internal-transfer/?$',
          caseSensitive: false,
        ).hasMatch(options.uri.path)) {
      return;
    }
    options.extra.putIfAbsent(
      _g01BodySnapshotKey,
      () => _copyReplayBody(options.data),
    );
  }

  bool _bodyIsUnchanged(RequestOptions options) {
    if (!options.extra.containsKey(_g01BodySnapshotKey)) return false;
    return _replayValuesEqual(
      options.data,
      options.extra[_g01BodySnapshotKey],
    );
  }

  dynamic _copyReplayBody(dynamic value) {
    if (value == null || value is String || value is num || value is bool) {
      return value;
    }
    if (value is Uint8List) return Uint8List.fromList(value);
    if (value is List<int>) return Uint8List.fromList(value);
    if (value is List) {
      final copy = <dynamic>[];
      for (final item in value) {
        final copiedItem = _copyReplayBody(item);
        if (copiedItem == null && item != null) return null;
        copy.add(copiedItem);
      }
      return copy;
    }
    if (value is Map) {
      final copy = <dynamic, dynamic>{};
      for (final entry in value.entries) {
        final copiedValue = _copyReplayBody(entry.value);
        if (copiedValue == null && entry.value != null) return null;
        copy[entry.key] = copiedValue;
      }
      return copy;
    }
    return null;
  }

  bool _replayValuesEqual(dynamic current, dynamic snapshot) {
    if (current is Uint8List && snapshot is Uint8List) {
      if (current.length != snapshot.length) return false;
      for (var index = 0; index < current.length; index++) {
        if (current[index] != snapshot[index]) return false;
      }
      return true;
    }
    if (current is Map && snapshot is Map) {
      if (current.length != snapshot.length) return false;
      for (final key in current.keys) {
        if (!snapshot.containsKey(key) ||
            !_replayValuesEqual(current[key], snapshot[key])) {
          return false;
        }
      }
      return true;
    }
    if (current is List && snapshot is List) {
      if (current.length != snapshot.length) return false;
      for (var index = 0; index < current.length; index++) {
        if (!_replayValuesEqual(current[index], snapshot[index])) return false;
      }
      return true;
    }
    return current == snapshot;
  }

  void _retainOnlyCurrentSession(int sessionEpoch) {
    _rotationsBySessionAndRefreshToken.removeWhere(
      (epoch, _) => epoch != sessionEpoch,
    );
    _rotatedAccessTokensBySession.removeWhere(
      (epoch, _) => epoch != sessionEpoch,
    );
  }

  void _rememberRotatedAccess(int sessionEpoch, String previous, String next) {
    final rotated = _rotatedAccessTokensBySession.putIfAbsent(
      sessionEpoch,
      () => <String, String>{},
    );
    rotated[previous] = next;
    while (rotated.length > 8) {
      rotated.remove(rotated.keys.first);
    }
  }

  Future<void> _replay(
    RequestOptions original,
    String accessToken,
    int sessionGeneration,
    int sessionEpoch,
    ErrorInterceptorHandler handler,
  ) async {
    try {
      final snapshot = original.extra[_g01BodySnapshotKey];
      final replay = original.copyWith(
        data: original.extra.containsKey(_g01BodySnapshotKey)
            ? _copyReplayBody(snapshot)
            : original.data,
        headers: {
          ...original.headers,
          'Authorization': 'Bearer $accessToken',
        },
        extra: {
          ...original.extra,
          'authRefreshAttempted': true,
          'authSessionGeneration': sessionGeneration,
          'authSessionEpoch': sessionEpoch,
        },
      );
      final response = await _client!.fetch<dynamic>(replay);
      handler.resolve(response);
    } on DioException catch (replayError) {
      handler.next(replayError);
    } catch (replayError) {
      handler.next(
        DioException(
          requestOptions: original,
          error: replayError,
          type: DioExceptionType.unknown,
        ),
      );
    }
  }

  Future<void> _handleFinalUnauthorized(
    DioException error,
    ErrorInterceptorHandler handler,
    int sessionGeneration,
    int sessionEpoch,
  ) async {
    final storage = getIt<TokenStorageService>();
    if (storage.sessionGeneration != sessionGeneration ||
        IdempotencyScopeManager.sessionEpoch != sessionEpoch) {
      handler.next(error);
      return;
    }
    if (_isUnauthorizedHandled) {
      handler.next(error);
      return;
    }
    _isUnauthorizedHandled = true;

    try {
      await AuthService.logout(
        revokeRemote: false,
        expectedSessionGeneration: sessionGeneration,
      );
      _retainOnlyCurrentSession(IdempotencyScopeManager.sessionEpoch);
    } catch (e) {
      AppLogger.log('AuthInterceptor: AuthService.logout() threw: $e');
    }

    final sessionWasEnded =
        storage.sessionGeneration == sessionGeneration + 1 &&
        IdempotencyScopeManager.sessionEpoch == sessionEpoch + 1;
    if (!sessionWasEnded) _isUnauthorizedHandled = false;

    final context = NavigationService.I.context;
    if (context == null || !context.mounted) {
      AppLogger.log(
        'AuthInterceptor: final 401 received but no mounted context found.',
      );
      _isUnauthorizedHandled = false;
      handler.next(error);
      return;
    }

    AppDialog.showCustomDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => UnauthorizedDialog(
        onDismiss: () => _isUnauthorizedHandled = false,
      ),
    );
    handler.next(error);
  }
}
