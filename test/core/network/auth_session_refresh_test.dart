import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/core/network/auth_interceptor.dart';
import 'package:assab/core/services/token_storage_service.dart';
import 'package:assab/shared/models/login_model/login_response_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> values = <String, String>{};

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values[key];

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    values.remove(key);
  }

  @override
  Future<void> deleteAll({
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    values.clear();
  }
}

class _MemoryAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) respond;
  final List<RequestOptions> seen = <RequestOptions>[];

  _MemoryAdapter(this.respond);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    seen.add(options);
    if (requestStream != null) await requestStream.drain<void>();
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Map<String, Object?> body) =>
    ResponseBody.fromString(jsonEncode(body), status);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MemorySecureStorage secureStorage;
  late TokenStorageService tokenStorage;

  setUp(() async {
    secureStorage = _MemorySecureStorage();
    tokenStorage = TokenStorageService(secureStorage);
    if (getIt.isRegistered<TokenStorageService>()) {
      getIt.unregister<TokenStorageService>();
    }
    getIt.registerSingleton<TokenStorageService>(tokenStorage);
  });

  tearDown(() async {
    if (getIt.isRegistered<TokenStorageService>()) {
      getIt.unregister<TokenStorageService>();
    }
  });

  test('login contract accepts accessToken and retains the refresh token', () async {
    final response = LoginResponseModel.fromJson({
      'data': {
        'accessToken': 'access-a',
        'refreshToken': 'refresh-a',
        'user': {
          'id': 'user-a',
          'name': 'Test User',
          'email': 'test@example.invalid',
          'phone': null,
          'image': null,
          'created_at': '2026-01-01T00:00:00Z',
        },
      },
    });

    expect(response.data.token, 'access-a');
    expect(response.data.refreshToken, 'refresh-a');
  });

  test('concurrent 401 requests share one refresh and retry with rotated token',
      () async {
    await tokenStorage.startAuthenticatedSession(
      token: 'access-a',
      refreshToken: 'refresh-a',
      principalType: 'branch_manager',
      principalId: 'user-a',
    );

    var refreshCount = 0;
    final refreshGate = Completer<SessionCredentialPair>();
    final adapter = _MemoryAdapter((options) async {
      if (options.headers['Authorization'] == 'Bearer access-a') {
        return _json(401, {'message': 'expired'});
      }
      return _json(200, {'ok': true});
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid/api/v1/'));
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        client: dio,
        refreshSession: (refreshToken) {
          expect(refreshToken, 'refresh-a');
          refreshCount++;
          return refreshGate.future;
        },
      ),
    );

    final first = dio.get<dynamic>('resource/a');
    final second = dio.get<dynamic>('resource/b');
    await Future<void>.delayed(Duration.zero);
    refreshGate.complete(
      const SessionCredentialPair(
        accessToken: 'access-a2',
        refreshToken: 'refresh-a2',
      ),
    );
    final responses = await Future.wait([first, second]);

    expect(refreshCount, 1);
    expect(responses, hasLength(2));
    expect(
      adapter.seen.where((options) =>
          options.headers['Authorization'] == 'Bearer access-a2'),
      hasLength(2),
    );
    expect(await tokenStorage.getAccessToken(), 'access-a2');
    expect(await tokenStorage.getRefreshToken(), 'refresh-a2');
  });

  test('G01 internal transfer retry retains its idempotency key', () async {
    await tokenStorage.startAuthenticatedSession(
      token: 'access-g01',
      refreshToken: 'refresh-g01',
      principalType: 'branch_manager',
      principalId: 'user-g01',
    );

    final adapter = _MemoryAdapter((options) async =>
        options.headers['Authorization'] == 'Bearer access-g01'
            ? _json(401, {'message': 'expired'})
            : _json(200, {'ok': true}));
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid/api/v1/'));
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        client: dio,
        refreshSession: (refreshToken) async =>
            const SessionCredentialPair(
              accessToken: 'access-g01-2',
              refreshToken: 'refresh-g01-2',
            ),
      ),
    );

    final response = await dio.post<dynamic>(
      'purchase/receiving/orders/order-1/receive-internal-transfer',
      data: {'items': [{'item_id': 'item-1', 'received_quantity': 2}]},
      options: Options(headers: {'Idempotency-Key': 'intent-g01-1'}),
    );

    expect(response.statusCode, 200);
    final transferAttempts = adapter.seen.where((options) =>
        options.uri.path.endsWith('/receive-internal-transfer')).toList();
    expect(transferAttempts, hasLength(2));
    expect(
      transferAttempts.map((options) => options.headers['Idempotency-Key']),
      everyElement('intent-g01-1'),
    );
    expect(
      transferAttempts.map((options) => options.data),
      everyElement({'items': [{'item_id': 'item-1', 'received_quantity': 2}]}),
    );
  });

  test('unknown outcome mutation is refreshed but never resent', () async {
    await tokenStorage.startAuthenticatedSession(
      token: 'access-write',
      refreshToken: 'refresh-write',
      principalType: 'branch_manager',
      principalId: 'user-write',
    );

    final adapter = _MemoryAdapter((options) async =>
        _json(401, {'message': 'expired'}));
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid/api/v1/'));
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        client: dio,
        refreshSession: (refreshToken) async =>
            const SessionCredentialPair(
              accessToken: 'access-write-2',
              refreshToken: 'refresh-write-2',
            ),
      ),
    );

    await expectLater(
      dio.post<dynamic>('purchase/orders', data: {'amount': 12}),
      throwsA(isA<DioException>()),
    );
    expect(adapter.seen, hasLength(1));
    expect(await tokenStorage.getAccessToken(), 'access-write-2');
    expect(await tokenStorage.getRefreshToken(), 'refresh-write-2');
  });

  test('refresh refusal ends only the session that supplied the refresh token',
      () async {
    await tokenStorage.startAuthenticatedSession(
      token: 'access-refused',
      refreshToken: 'refresh-refused',
      principalType: 'branch_manager',
      principalId: 'user-refused',
    );
    final adapter = _MemoryAdapter(
      (options) async => _json(401, {'message': 'expired'}),
    );
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid/api/v1/'));
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        client: dio,
        refreshSession: (refreshToken) async {
          throw DioException(
            requestOptions: RequestOptions(path: 'auth/refresh'),
            response: Response<dynamic>(
              requestOptions: RequestOptions(path: 'auth/refresh'),
              statusCode: 401,
            ),
            type: DioExceptionType.badResponse,
          );
        },
      ),
    );

    await expectLater(dio.get<dynamic>('resource'), throwsA(isA<DioException>()));
    expect(await tokenStorage.getAccessToken(), isNull);
    expect(await tokenStorage.getRefreshToken(), isNull);
  });

  test('session switch during refresh does not overwrite or clear the new login',
      () async {
    await tokenStorage.startAuthenticatedSession(
      token: 'access-before-switch',
      refreshToken: 'refresh-before-switch',
      principalType: 'branch_manager',
      principalId: 'user-before-switch',
    );
    final refreshGate = Completer<SessionCredentialPair>();
    final refreshStarted = Completer<void>();
    final adapter = _MemoryAdapter(
      (options) async => _json(401, {'message': 'expired'}),
    );
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid/api/v1/'));
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        client: dio,
        refreshSession: (_) {
          if (!refreshStarted.isCompleted) refreshStarted.complete();
          return refreshGate.future;
        },
      ),
    );

    final pendingRequest = dio.get<dynamic>('resource');
    await refreshStarted.future;
    await tokenStorage.startAuthenticatedSession(
      token: 'access-after-switch',
      refreshToken: 'refresh-after-switch',
      principalType: 'cashier',
      principalId: 'user-after-switch',
    );
    refreshGate.complete(
      const SessionCredentialPair(
        accessToken: 'access-stale-refresh-result',
        refreshToken: 'refresh-stale-refresh-result',
      ),
    );

    await expectLater(pendingRequest, throwsA(isA<DioException>()));
    expect(await tokenStorage.getAccessToken(), 'access-after-switch');
    expect(await tokenStorage.getRefreshToken(), 'refresh-after-switch');
  });

  test('transient refresh failure preserves the current credentials', () async {
    await tokenStorage.startAuthenticatedSession(
      token: 'access-temporary',
      refreshToken: 'refresh-temporary',
      principalType: 'branch_manager',
      principalId: 'user-temporary',
    );
    final adapter = _MemoryAdapter(
      (options) async => _json(401, {'message': 'expired'}),
    );
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid/api/v1/'));
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        client: dio,
        refreshSession: (_) async {
          throw DioException(
            requestOptions: RequestOptions(path: 'auth/refresh'),
            type: DioExceptionType.connectionTimeout,
          );
        },
      ),
    );

    await expectLater(dio.get<dynamic>('resource'), throwsA(isA<DioException>()));
    expect(await tokenStorage.getAccessToken(), 'access-temporary');
    expect(await tokenStorage.getRefreshToken(), 'refresh-temporary');
  });

  test('second 401 after successful refresh ends the same logical session',
      () async {
    await tokenStorage.startAuthenticatedSession(
      token: 'access-second-401',
      refreshToken: 'refresh-second-401',
      principalType: 'branch_manager',
      principalId: 'user-second-401',
    );
    final adapter = _MemoryAdapter(
      (options) async => _json(401, {'message': 'still unauthorized'}),
    );
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid/api/v1/'));
    dio.httpClientAdapter = adapter;
    var refreshCount = 0;
    dio.interceptors.add(
      AuthInterceptor(
        client: dio,
        refreshSession: (_) async {
          refreshCount++;
          return const SessionCredentialPair(
            accessToken: 'access-second-401-rotated',
            refreshToken: 'refresh-second-401-rotated',
          );
        },
      ),
    );

    await expectLater(dio.get<dynamic>('resource'), throwsA(isA<DioException>()));
    expect(refreshCount, 1);
    expect(adapter.seen, hasLength(2));
    expect(await tokenStorage.getAccessToken(), isNull);
    expect(await tokenStorage.getRefreshToken(), isNull);
  });

  test('rotated refresh state is isolated across separate logins', () async {
    await tokenStorage.startAuthenticatedSession(
      token: 'access-session-one',
      refreshToken: 'refresh-session-one',
      principalType: 'branch_manager',
      principalId: 'user-one',
    );
    final adapter = _MemoryAdapter((options) async {
      final authorization = options.headers['Authorization'];
      if (authorization == 'Bearer access-session-one' ||
          authorization == 'Bearer access-session-two') {
        return _json(401, {'message': 'expired'});
      }
      return _json(200, {'ok': true});
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid/api/v1/'));
    dio.httpClientAdapter = adapter;
    final refreshTokens = <String>[];
    dio.interceptors.add(
      AuthInterceptor(
        client: dio,
        refreshSession: (refreshToken) async {
          refreshTokens.add(refreshToken);
          return SessionCredentialPair(
            accessToken: '$refreshToken-access',
            refreshToken: '$refreshToken-next',
          );
        },
      ),
    );

    await dio.get<dynamic>('resource/one');
    await tokenStorage.startAuthenticatedSession(
      token: 'access-session-two',
      refreshToken: 'refresh-session-two',
      principalType: 'cashier',
      principalId: 'user-two',
    );
    await dio.get<dynamic>('resource/two');

    expect(refreshTokens, ['refresh-session-one', 'refresh-session-two']);
    expect(await tokenStorage.getAccessToken(), 'refresh-session-two-access');
    expect(
      adapter.seen
          .where((options) => options.uri.path.endsWith('/resource/two'))
          .last
          .headers['Authorization'],
      'Bearer refresh-session-two-access',
    );
  });

  test('mutated G01 body is not retried under the original idempotency key',
      () async {
    await tokenStorage.startAuthenticatedSession(
      token: 'access-mutated-body',
      refreshToken: 'refresh-mutated-body',
      principalType: 'branch_manager',
      principalId: 'user-mutated-body',
    );
    final requestBody = <String, Object?>{
      'items': <Map<String, Object?>>[
        {'item_id': 'item-1', 'received_quantity': 2},
      ],
    };
    final adapter = _MemoryAdapter((options) async {
      requestBody['items'] = <Map<String, Object?>>[
        {'item_id': 'item-2', 'received_quantity': 1},
      ];
      return _json(401, {'message': 'expired'});
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://test.invalid/api/v1/'));
    dio.httpClientAdapter = adapter;
    dio.interceptors.add(
      AuthInterceptor(
        client: dio,
        refreshSession: (_) async => const SessionCredentialPair(
          accessToken: 'access-mutated-body-2',
          refreshToken: 'refresh-mutated-body-2',
        ),
      ),
    );

    await expectLater(
      dio.post<dynamic>(
        'purchase/receiving/orders/order-1/receive-internal-transfer',
        data: requestBody,
        options: Options(headers: {'Idempotency-Key': 'intent-mutated-1'}),
      ),
      throwsA(isA<DioException>()),
    );
    expect(adapter.seen, hasLength(1));
  });
}
