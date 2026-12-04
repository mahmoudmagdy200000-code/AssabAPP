import 'dart:convert';

import 'package:assab/core/di/dependency_injection.dart';
import 'package:assab/core/errors/api_error_handler.dart';
import 'package:assab/core/errors/api_failure.dart';
import 'package:assab/core/errors/error_logger.dart';
import 'package:assab/core/network/api_endpoints.dart';
import 'package:assab/core/network/auth_interceptor.dart';
import 'package:assab/core/network/cancel_token_interceptor.dart';
import 'package:assab/core/network/dio_client.dart';
import 'package:assab/core/network/dio_logger_interceptor.dart';
import 'package:assab/core/network/idempotency_interceptor.dart';
import 'package:assab/core/network/server_time_interceptor.dart';
import 'package:assab/core/services/token_storage_service.dart';
import 'package:assab/core/utils/app_logger.dart';
import 'package:assab/core/utils/log_redactor.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryTokenStorage extends TokenStorageService {
  String? _access;

  _InMemoryTokenStorage([this._access]) : super(const FlutterSecureStorage());

  @override
  Future<String?> getAccessToken() async => _access;

  @override
  Future<void> saveAccessToken(String token) async => _access = token;
}

class _CapturedLog {
  final String name;
  final String message;
  final Object? error;
  final StackTrace? stackTrace;

  const _CapturedLog({
    required this.name,
    required this.message,
    this.error,
    this.stackTrace,
  });
}

class _CapturedWireRequest {
  final String method;
  final Uri uri;
  final Map<String, dynamic> headers;
  final dynamic data;

  const _CapturedWireRequest({
    required this.method,
    required this.uri,
    required this.headers,
    required this.data,
  });
}

class _StubHttpAdapter implements HttpClientAdapter {
  final ResponseBody Function(RequestOptions options) handler;
  final List<_CapturedWireRequest> wireRequests = [];

  _StubHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    wireRequests.add(
      _CapturedWireRequest(
        method: options.method,
        uri: options.uri,
        headers: Map<String, dynamic>.from(options.headers),
        data: options.data,
      ),
    );
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(
  int statusCode,
  Map<String, dynamic> payload, {
  Map<String, List<String>>? extraHeaders,
}) {
  return ResponseBody.fromString(
    jsonEncode(payload),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      ...?extraHeaders,
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const syntheticBaseUrl = 'http://127.0.0.1:8000/api/v1/';

  // Synthetic markers ONLY — never real tokens, passwords, or PII.
  const synthBearer = 'SYNTH_BEARER_TOKEN_12345';
  const synthProxyAuth = 'SYNTH_PROXY_AUTH_54321';
  const synthApiKey = 'SYNTH_X_API_KEY_98765';
  const synthAuthToken = 'SYNTH_X_AUTH_TOKEN_88888';
  const synthCookie = 'session=SYNTH_COOKIE_SESSION_444';
  const synthSetCookie = 'synth_sid=SYNTH_SET_COOKIE_555; HttpOnly; Path=/';
  const synthXsrf = 'SYNTH_XSRF_TOKEN_666';
  const synthCsrf = 'SYNTH_CSRF_TOKEN_777';

  const synthQueryToken = 'SYNTH_QUERY_TOKEN_111';
  const synthQueryAccessToken = 'SYNTH_QUERY_ACCESS_112';
  const synthQueryRefreshToken = 'SYNTH_QUERY_REFRESH_113';
  const synthQueryOtp = 'SYNTH_QUERY_OTP_222';
  const synthQueryCode = 'SYNTH_QUERY_CODE_223';
  const synthQueryPassword = 'SYNTH_QUERY_PASS_224';
  const synthQueryEmail = 'synth.query@fixture.invalid';
  const synthQueryPhone = '+966500000001';
  const synthQuerySecret = 'SYNTH_QUERY_SECRET_225';
  const synthQueryApiKey = 'SYNTH_QUERY_APIKEY_226';

  const synthPassword = 'SYNTH_PASSWORD_SECRET_111';
  const synthNewPassword = 'SYNTH_NEW_PASSWORD_112';
  const synthCurrentPassword = 'SYNTH_CURRENT_PASSWORD_113';
  const synthNestedPassword = 'SYNTH_NESTED_PASSWORD_777';
  const synthOtp = 'SYNTH_OTP_CODE_222';
  const synthPin = 'SYNTH_PIN_8899';
  const synthSecret = 'SYNTH_BODY_SECRET_9900';
  const synthEmail = 'synth.user@fixture.invalid';
  const synthPhone = '+966500000099';
  const synthMobile = '+966500000098';
  const synthReqRefreshToken = 'SYNTH_REQ_REFRESH_TOKEN_666';
  const synthReqAccessToken = 'SYNTH_REQ_ACCESS_TOKEN_667';

  const synthRespToken = 'SYNTH_RESP_ACCESS_TOKEN_333';
  const synthRespRefreshToken = 'SYNTH_RESP_REFRESH_TOKEN_444';
  const synthRespEmail = 'synth.resp@fixture.invalid';
  const synthRespPhone = '+966500000003';

  const synthErrBearer = 'SYNTH_ERR_BEARER_123';
  const synthErrQueryOtp = 'SYNTH_ERR_QUERY_OTP_456';
  const synthErrPassword = 'SYNTH_ERR_PASSWORD_789';
  const synthErrOtp = 'SYNTH_ERR_OTP_012';
  const synthErrEmail = 'synth.err@fixture.invalid';
  const synthErrPhone = '+966500000004';
  const synthErrRespToken = 'SYNTH_ERR_RESP_TOKEN_345';

  const synthFormPassword = 'SYNTH_FORM_PASSWORD_111';
  const synthFormOtp = 'SYNTH_FORM_OTP_222';
  const synthFormEmail = 'synth.form@fixture.invalid';
  const synthFormPhone = '+966500000005';

  const synthExToken = 'SYNTH_EX_TOKEN_999';
  const synthExEmail = 'synth.ex@fixture.invalid';
  const synthJwt =
      'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJzeW50aCJ9.SYNTH_JWT_SIG_12345';

  setUp(() async {
    await getIt.reset();
    ApiEndpoint.debugTestBaseUrl = syntheticBaseUrl;
    getIt.registerSingleton<TokenStorageService>(_InMemoryTokenStorage());
    ErrorLogger.debugLogSink = null;
    AppLogger.debugLogSink = null;
  });

  tearDown(() async {
    ErrorLogger.debugLogSink = null;
    AppLogger.debugLogSink = null;
    ApiEndpoint.debugTestBaseUrl = null;
    await getIt.reset();
  });

  test(
    'P24 POST: DioLoggerInterceptor redacts all 31+ leak vectors while preserving wire data and diagnostics',
    () async {
      expect(kDebugMode, isTrue);

      final captured = <_CapturedLog>[];
      void capture(String message, {String name = ''}) {
        captured.add(_CapturedLog(name: name, message: message));
      }

      // Verify DioClient interceptor stack remains intact.
      final prodDio = DioClient.create(customBaseUrl: syntheticBaseUrl);
      expect(
        prodDio.interceptors.map((i) => i.runtimeType.toString()).toList(),
        equals([
          'ImplyContentTypeInterceptor',
          'DioRequestTimingInterceptor',
          'DioLoggerInterceptor',
          'ServerTimeInterceptor',
          'AuthInterceptor',
          'CancelTokenInterceptor',
          'IdempotencyInterceptor',
        ]),
      );

      final dio = Dio(
        BaseOptions(
          baseUrl: syntheticBaseUrl,
          contentType: 'application/json',
          responseType: ResponseType.json,
        ),
      );
      dio.interceptors.addAll(
        DioLoggerInterceptor.createInterceptors(logger: capture),
      );

      final adapter = _StubHttpAdapter((options) {
        if (options.path.contains('error-case')) {
          return _jsonResponse(422, {
            'success': false,
            'statusCode': 422,
            'message': 'Validation failed for $synthErrEmail',
            'errors': {
              'phone': ['Invalid phone $synthErrPhone'],
              'token': ['Rejected $synthErrRespToken'],
            },
          });
        }
        if (options.path.contains('json-string-case')) {
          return _jsonResponse(200, {
            'success': true,
            'diagnostic_id': 707,
            'data': {
              'token': synthRespToken,
              'nested_json': jsonEncode({
                'refresh_token': synthRespRefreshToken,
                'email': synthRespEmail,
                'branch_id': 12,
              }),
            },
          });
        }
        if (options.path.contains('auth/login')) {
          final role = options.path.split('/').first;
          return _jsonResponse(200, {
            'success': true,
            'message': '$role login ok',
            'data': {
              'token': 'SYNTH_ROLE_${role.toUpperCase()}_TOKEN',
              'refresh_token': 'SYNTH_ROLE_${role.toUpperCase()}_REFRESH',
              'user': {
                'id': 101,
                'email': 'synth.$role@fixture.invalid',
                'phone': '+966500000101',
              },
            },
          });
        }
        return _jsonResponse(
          200,
          {
            'success': true,
            'message': 'OK',
            'data': {
              'token': synthRespToken,
              'refresh_token': synthRespRefreshToken,
              'user': {
                'id': 42,
                'email': synthRespEmail,
                'phone': synthRespPhone,
              },
            },
          },
          extraHeaders: {
            'set-cookie': [synthSetCookie],
            'x-request-id': ['req-diag-42'],
          },
        );
      });
      dio.httpClientAdapter = adapter;

      // Case A: Request + Response with sensitive headers, queryParams, nested JSON, list items.
      await dio.post<Map<String, dynamic>>(
        'branch-manager/auth/verify-otp',
        queryParameters: {
          'token': synthQueryToken,
          'access_token': synthQueryAccessToken,
          'refresh_token': synthQueryRefreshToken,
          'otp': synthQueryOtp,
          'code': synthQueryCode,
          'password': synthQueryPassword,
          'email': synthQueryEmail,
          'phone': synthQueryPhone,
          'secret': synthQuerySecret,
          'api_key': synthQueryApiKey,
          'page': 2,
        },
        options: Options(
          headers: {
            'Authorization': 'Bearer $synthBearer',
            'Proxy-Authorization': 'Basic $synthProxyAuth',
            'X-Api-Key': synthApiKey,
            'X-Auth-Token': synthAuthToken,
            'Cookie': synthCookie,
            'X-Xsrf-Token': synthXsrf,
            'X-Csrf-Token': synthCsrf,
            'X-App-Client': 'assab-mobile',
          },
        ),
        data: {
          'branch_id': 15,
          'identifier': synthEmail,
          'phone': synthPhone,
          'mobile': synthMobile,
          'password': synthPassword,
          'new_password': synthNewPassword,
          'current_password': synthCurrentPassword,
          'otp': synthOtp,
          'pin': synthPin,
          'secret': synthSecret,
          'note': 'Bearer $synthJwt for $synthEmail ($synthPhone)',
          'items': [
            {'sku': 'SKU-100', 'token': synthReqAccessToken},
          ],
          'credentials': {
            'password': synthNestedPassword,
            'refresh_token': synthReqRefreshToken,
            'access_token': synthReqAccessToken,
            'x-api-key': synthApiKey,
          },
        },
      );

      // Verify wire payload and headers were NOT mutated by logger redaction.
      final firstWire = adapter.wireRequests.first;
      expect(firstWire.headers['Authorization'], equals('Bearer $synthBearer'));
      expect(firstWire.headers['X-Api-Key'], equals(synthApiKey));
      expect(firstWire.headers['Cookie'], equals(synthCookie));
      expect(firstWire.uri.queryParameters['token'], equals(synthQueryToken));
      expect(
        (firstWire.data as Map<String, dynamic>)['password'],
        equals(synthPassword),
      );

      // Case B: onError with Authorization, queryParameters, request body, error response body.
      DioException? capturedDioError;
      try {
        await dio.post<Map<String, dynamic>>(
          'branch-manager/auth/error-case',
          queryParameters: {'otp': synthErrQueryOtp, 'attempt': 1},
          options: Options(headers: {'Authorization': 'Bearer $synthErrBearer'}),
          data: {
            'email': synthErrEmail,
            'password': synthErrPassword,
            'otp': synthErrOtp,
          },
        );
      } on DioException catch (e) {
        capturedDioError = e;
      }
      expect(capturedDioError, isNotNull);

      // Case C: FormData request body.
      await dio.post<Map<String, dynamic>>(
        'branch-manager/auth/form-case',
        data: FormData.fromMap({
          'email': synthFormEmail,
          'password': synthFormPassword,
          'otp': synthFormOtp,
          'phone': synthFormPhone,
          'branch_code': 'BR-01',
        }),
      );

      // Case C2: JSON-encoded String request & nested JSON string response.
      await dio.post<Map<String, dynamic>>(
        'branch-manager/auth/json-string-case',
        data: jsonEncode({
          'password': synthPassword,
          'access_token': synthReqAccessToken,
          'device_id': 'DEV-99',
        }),
      );

      // Case D: All 4 mobile role login routes through full interceptor stack + wire verification.
      final fourRoleDio = Dio(
        BaseOptions(
          baseUrl: syntheticBaseUrl,
          contentType: 'application/json',
          responseType: ResponseType.json,
        ),
      );
      fourRoleDio.interceptors.addAll([
        ...DioLoggerInterceptor.createInterceptors(logger: capture),
        ServerTimeInterceptor(),
        AuthInterceptor(),
        CancelTokenInterceptor(),
        IdempotencyInterceptor(),
      ]);
      fourRoleDio.httpClientAdapter = adapter;

      final roleLoginPaths = [
        ApiEndpoint.branchManagerLogin,
        ApiEndpoint.cashierLogin,
        ApiEndpoint.supplierLogin,
        ApiEndpoint.brandOwnerLogin,
      ];
      for (final path in roleLoginPaths) {
        final role = path.split('/').first;
        final expectedPass = 'SYNTH_PASS_${role.toUpperCase()}';
        final expectedId = 'synth.$role@fixture.invalid';
        await fourRoleDio.post<Map<String, dynamic>>(
          path,
          data: {'identifier': expectedId, 'password': expectedPass},
        );
        final lastWire = adapter.wireRequests.last;
        expect((lastWire.data as Map)['password'], equals(expectedPass));
        expect((lastWire.data as Map)['identifier'], equals(expectedId));
      }

      // Wire check for stored token via AuthInterceptor.
      const storedToken = 'SYNTH_STORED_TOKEN_ORDER_CHECK';
      await getIt<TokenStorageService>().saveAccessToken(storedToken);
      await fourRoleDio.get<Map<String, dynamic>>('branch-manager/expenses');
      expect(
        adapter.wireRequests.last.headers['Authorization'],
        equals('Bearer $storedToken'),
      );

      // Case E: logResponseHeaders=true with Set-Cookie / Authorization / non-sensitive headers.
      final respHdrLogs = <_CapturedLog>[];
      final respHdrDio = Dio(BaseOptions(baseUrl: syntheticBaseUrl));
      respHdrDio.interceptors.addAll(
        DioLoggerInterceptor.createInterceptors(
          logResponseHeaders: true,
          logger: (msg, {name = ''}) =>
              respHdrLogs.add(_CapturedLog(name: name, message: msg)),
        ),
      );
      respHdrDio.httpClientAdapter = adapter;
      await respHdrDio.get<Map<String, dynamic>>('health');

      final allLogs = captured.map((e) => e.message).join('\n');
      final respHdrJoined = respHdrLogs.map((e) => e.message).join('\n');
      final combined = '$allLogs\n$respHdrJoined';

      // Assert EVERY synthetic secret and PII marker is completely absent from logs.
      const forbiddenSecrets = [
        synthBearer,
        synthProxyAuth,
        synthApiKey,
        synthAuthToken,
        synthCookie,
        synthSetCookie,
        synthXsrf,
        synthCsrf,
        synthQueryToken,
        synthQueryAccessToken,
        synthQueryRefreshToken,
        synthQueryOtp,
        synthQueryCode,
        synthQueryPassword,
        synthQueryEmail,
        synthQueryPhone,
        synthQuerySecret,
        synthQueryApiKey,
        synthPassword,
        synthNewPassword,
        synthCurrentPassword,
        synthNestedPassword,
        synthOtp,
        synthPin,
        synthSecret,
        synthEmail,
        synthPhone,
        synthMobile,
        synthReqRefreshToken,
        synthReqAccessToken,
        synthRespToken,
        synthRespRefreshToken,
        synthRespEmail,
        synthRespPhone,
        synthErrBearer,
        synthErrQueryOtp,
        synthErrPassword,
        synthErrOtp,
        synthErrEmail,
        synthErrPhone,
        synthErrRespToken,
        synthFormPassword,
        synthFormOtp,
        synthFormEmail,
        synthFormPhone,
        synthJwt,
        'SYNTH_PASS_BRANCH-MANAGER',
        'SYNTH_PASS_CASHIER',
        'SYNTH_PASS_SUPPLIER',
        'SYNTH_PASS_BRAND-OWNER',
        'SYNTH_ROLE_BRANCH-MANAGER_TOKEN',
        'SYNTH_ROLE_CASHIER_TOKEN',
        'SYNTH_ROLE_SUPPLIER_TOKEN',
        'SYNTH_ROLE_BRAND-OWNER_TOKEN',
        'SYNTH_ROLE_BRANCH-MANAGER_REFRESH',
        'SYNTH_ROLE_CASHIER_REFRESH',
        'SYNTH_ROLE_SUPPLIER_REFRESH',
        'SYNTH_ROLE_BRAND-OWNER_REFRESH',
        'synth.branch-manager@fixture.invalid',
        'synth.cashier@fixture.invalid',
        'synth.supplier@fixture.invalid',
        'synth.brand-owner@fixture.invalid',
        '+966500000101',
        storedToken,
      ];

      for (final secret in forbiddenSecrets) {
        expect(
          combined.contains(secret),
          isFalse,
          reason: 'Expected secret/PII "$secret" to be redacted from logs',
        );
      }

      // Verify structural diagnostics & header presence remain intact.
      expect(allLogs, contains('POST'));
      expect(allLogs, contains('branch-manager/auth/verify-otp'));
      expect(allLogs, contains('Authorization: [REDACTED]'));
      expect(allLogs, contains('Proxy-Authorization: [REDACTED]'));
      expect(allLogs, contains('X-Api-Key: [REDACTED]'));
      expect(allLogs, contains('X-Auth-Token: [REDACTED]'));
      expect(allLogs, contains('Cookie: [REDACTED]'));
      expect(allLogs, contains('X-Xsrf-Token: [REDACTED]'));
      expect(allLogs, contains('X-Csrf-Token: [REDACTED]'));
      expect(allLogs, contains('X-App-Client: assab-mobile'));
      expect(allLogs, contains('page: 2'));
      expect(allLogs, contains('"branch_id": 15'));
      expect(allLogs, contains('"sku": "SKU-100"'));
      expect(allLogs, contains('"diagnostic_id": 707'));
      expect(allLogs, contains('"branch_id": 12'));
      expect(allLogs, contains('branch_code: BR-01'));
      expect(allLogs, contains('DEV-99'));
      expect(allLogs, contains('attempt: 1'));
      expect(allLogs, contains('422 Unprocessable Entity'));
      expect(respHdrJoined, contains('set-cookie: [REDACTED]'));
      expect(respHdrJoined, contains('x-request-id: req-diag-42'));
    },
  );

  test(
    'P24 POST: ErrorLogger and ApiErrorHandler redact secrets/PII in logs and raw error summaries',
    () {
      final errorLogs = <_CapturedLog>[];
      ErrorLogger.debugLogSink = (
        String message, {
        String name = '',
        Object? error,
        StackTrace? stackTrace,
      }) {
        errorLogs.add(
          _CapturedLog(
            name: name,
            message: message,
            error: error,
            stackTrace: stackTrace,
          ),
        );
      };

      final dioError = DioException(
        requestOptions: RequestOptions(
          path: 'http://127.0.0.1:8000/api/v1/branch-manager/auth/verify?otp=$synthErrQueryOtp',
          method: 'POST',
          headers: {'Authorization': 'Bearer $synthErrBearer'},
          data: {'password': synthErrPassword},
        ),
        type: DioExceptionType.badResponse,
        message: 'Http status error for $synthErrEmail Bearer $synthErrBearer',
        response: Response(
          requestOptions: RequestOptions(path: 'branch-manager/auth/verify'),
          statusCode: 422,
          data: {
            'success': false,
            'message': 'Validation failed for $synthErrEmail',
            'errors': {
              'phone': ['Invalid phone $synthErrPhone'],
              'token': ['Rejected $synthErrRespToken'],
            },
          },
        ),
      );

      final failureFromDio = ApiErrorHandler.handle(dioError, StackTrace.current);
      expect(failureFromDio, isA<ValidationFailure>());

      final failureFromEx = ApiErrorHandler.handle(
        Exception('Token $synthExToken rejected for $synthExEmail'),
        StackTrace.fromString(
          '#0 foo (package:assab/a.dart:1:1) token=$synthExToken $synthExEmail',
        ),
      );
      expect(failureFromEx, isA<UnknownFailure>());
      expect(failureFromEx.error.getErrorMessage, isNot(contains(synthExToken)));
      expect(failureFromEx.error.getErrorMessage, isNot(contains(synthExEmail)));

      final joined = errorLogs
          .map(
            (e) =>
                '${e.name}\n${e.message}\n${e.error}\n${e.stackTrace ?? ''}',
          )
          .join('\n');

      for (final secret in [
        synthErrBearer,
        synthErrQueryOtp,
        synthErrPassword,
        synthErrEmail,
        synthErrPhone,
        synthErrRespToken,
        synthExToken,
        synthExEmail,
      ]) {
        expect(
          joined.contains(secret),
          isFalse,
          reason: 'ErrorLogger must not emit "$secret"',
        );
      }

      // Raw DioException object must NOT be passed unredacted as error object.
      expect(errorLogs.first.error, isA<String>());
      expect(errorLogs.first.error.toString(), contains('otp=[REDACTED]'));
      expect(errorLogs.first.message, contains('422'));
    },
  );

  test(
    'P24 POST: AppLogger.log and AppLogger.logMessage redact sensitive payloads',
    () {
      final appLogs = <_CapturedLog>[];
      AppLogger.debugLogSink = (String message, {String name = ''}) {
        appLogs.add(_CapturedLog(name: name, message: message));
      };

      AppLogger.log(
        'Authorization response missing "auth" field for "private-ch". '
        'Response: ${LogRedactor.redactForLog({
          'token': synthRespToken,
          'email': synthRespEmail,
          'phone': synthRespPhone,
          'status': 'missing_auth',
        })}',
        tag: 'PusherRealtimeService',
      );
      AppLogger.logMessage(
        'Direct message Authorization: Bearer $synthBearer '
        'email=$synthEmail phone=$synthPhone password=$synthPassword',
      );

      final joined = appLogs.map((e) => e.message).join('\n');
      for (final secret in [
        synthRespToken,
        synthRespEmail,
        synthRespPhone,
        synthBearer,
        synthEmail,
        synthPhone,
        synthPassword,
      ]) {
        expect(
          joined.contains(secret),
          isFalse,
          reason: 'AppLogger must redact "$secret"',
        );
      }
      expect(joined, contains('missing_auth'));
      expect(joined, contains('[PusherRealtimeService]'));
    },
  );

  test(
    'P24 POST: LogRedactor preserves non-sensitive diagnostics and never mutates input collections',
    () {
      final nestedInput = <String, dynamic>{
        'statusCode': 200,
        'branch_id': 77,
        'branch_code': 'BR-77',
        'has_password': true,
        'credentials': <String, dynamic>{
          'new_password': synthNewPassword,
          'current_password': synthCurrentPassword,
          'pin': synthPin,
          'secret': synthSecret,
        },
      };

      final redacted = LogRedactor.redactDynamic(nestedInput) as Map<String, dynamic>;

      // Original map must remain completely unmutated.
      expect(
        (nestedInput['credentials'] as Map<String, dynamic>)['new_password'],
        equals(synthNewPassword),
      );
      expect(
        (redacted['credentials'] as Map<String, dynamic>)['new_password'],
        equals('[REDACTED]'),
      );
      expect(
        (redacted['credentials'] as Map<String, dynamic>)['current_password'],
        equals('[REDACTED]'),
      );
      expect(
        (redacted['credentials'] as Map<String, dynamic>)['pin'],
        equals('[REDACTED]'),
      );
      expect(
        (redacted['credentials'] as Map<String, dynamic>)['secret'],
        equals('[REDACTED]'),
      );

      // Structural diagnostic fields remain intact.
      expect(redacted['statusCode'], equals(200));
      expect(redacted['branch_id'], equals(77));
      expect(redacted['branch_code'], equals('BR-77'));
      expect(redacted['has_password'], equals(true));

      final redactedUri = LogRedactor.redactUri(
        Uri.parse(
          'https://synth_user:SYNTH_PASS@example.com/api/v1/verify?code=SYNTH_CODE_9&token=$synthQueryToken&page=3',
        ),
      );
      expect(redactedUri, isNot(contains('SYNTH_PASS')));
      expect(redactedUri, isNot(contains('SYNTH_CODE_9')));
      expect(redactedUri, isNot(contains(synthQueryToken)));
      expect(redactedUri, contains('code=[REDACTED]'));
      expect(redactedUri, contains('token=[REDACTED]'));
      expect(redactedUri, contains('page=3'));
    },
  );

  test(
    'P24 AUD-01: redacts full Laravel Sanctum tokens across text logs and errors without mutating wire request',
    () async {
      const sanctumId = '90421';
      const sanctumSecret = 'SynthSanctumSecretPart9876543210XyZ';
      const fullSanctumToken = '$sanctumId|$sanctumSecret';
      const bearerSanctum = 'Bearer $fullSanctumToken';

      final logs = <String>[];
      AppLogger.debugLogSink = (String message, {String name = ''}) {
        logs.add('$name:$message');
      };

      final interceptor = DioLoggerInterceptor(
        logRequestHeaders: true,
        logResponseHeaders: true,
        logResponseBody: true,
      );

      final requestOptions = RequestOptions(
        path: '/api/v1/auth/me',
        method: 'GET',
        headers: <String, dynamic>{
          'Authorization': bearerSanctum,
          'Accept': 'application/json',
        },
        queryParameters: <String, dynamic>{'access_token': fullSanctumToken},
        data: <String, dynamic>{'session_note': 'Active $bearerSanctum'},
      );

      interceptor.onRequest(requestOptions, _NoopRequestHandler());
      interceptor.onError(
        DioException(
          requestOptions: requestOptions,
          message: 'Auth failed for $bearerSanctum and raw $fullSanctumToken',
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(
            requestOptions: requestOptions,
            statusCode: 401,
            data: <String, dynamic>{
              'error': 'Invalid token $fullSanctumToken',
              'raw': bearerSanctum,
            },
          ),
        ),
        _NoopErrorHandler(),
      );

      final errorLogs = <String>[];
      ErrorLogger.debugLogSink = (
        String message, {
        String name = '',
        Object? error,
        StackTrace? stackTrace,
      }) {
        errorLogs.add('$name::$message::${error ?? ''}::${stackTrace ?? ''}');
      };
      try {
        final failure = ApiErrorHandler.handle(
          Exception('Sanctum error $bearerSanctum / $fullSanctumToken'),
          StackTrace.fromString(
            '#0 auth (package:app/auth.dart:10) token=$fullSanctumToken',
          ),
        );
        expect(failure.error.getErrorMessage, isNot(contains(sanctumSecret)));
        expect(failure.error.getErrorMessage, isNot(contains('$sanctumId|')));

        AppLogger.log('Header $bearerSanctum raw $fullSanctumToken');
        AppLogger.logMessage('Error text $fullSanctumToken');
      } finally {
        ErrorLogger.debugLogSink = null;
        AppLogger.debugLogSink = null;
      }

      final combined = <String>[
        ...logs,
        ...errorLogs,
        LogRedactor.redactText('Unhandled exception: $bearerSanctum / $fullSanctumToken'),
      ].join('\n');

      expect(combined, isNot(contains(fullSanctumToken)));
      expect(combined, isNot(contains(sanctumSecret)));
      expect(combined, isNot(contains('$sanctumId|')));
      expect(combined, contains('[REDACTED]'));

      // Wire request data & headers must remain completely untouched.
      expect(requestOptions.headers['Authorization'], equals(bearerSanctum));
      expect(
        requestOptions.queryParameters['access_token'],
        equals(fullSanctumToken),
      );
      expect(
        (requestOptions.data as Map<String, dynamic>)['session_note'],
        equals('Active $bearerSanctum'),
      );
    },
  );
}

class _NoopRequestHandler extends RequestInterceptorHandler {
  @override
  void next(RequestOptions requestOptions) {}
}

class _NoopErrorHandler extends ErrorInterceptorHandler {
  @override
  void next(DioException err) {}
}
