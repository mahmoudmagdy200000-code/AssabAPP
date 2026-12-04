import 'dart:convert';

import 'package:dio/dio.dart';

/// Shared redaction utility for network, error, realtime, and app logs.
///
/// Never mutates caller-owned [Map], [List], [FormData], or [RequestOptions]
/// instances so real wire payloads and headers remain unchanged.
class LogRedactor {
  const LogRedactor._();

  static const String redactedValue = '[REDACTED]';
  static const String redactedEmail = '[REDACTED_EMAIL]';
  static const String redactedPhone = '[REDACTED_PHONE]';
  static const String redactedJwt = '[REDACTED_JWT]';
  static const String redactedSanctumToken = '[REDACTED_TOKEN]';

  static const Set<String> _sensitiveHeaderKeys = {
    'authorization',
    'proxy-authorization',
    'x-api-key',
    'x-auth-token',
    'x-access-token',
    'x-refresh-token',
    'cookie',
    'set-cookie',
    'x-xsrf-token',
    'x-csrf-token',
    'api-key',
  };

  static const Set<String> _sensitiveCompactKeys = {
    'password',
    'newpassword',
    'currentpassword',
    'oldpassword',
    'passwordconfirmation',
    'confirmpassword',
    'passcode',
    'token',
    'accesstoken',
    'refreshtoken',
    'idtoken',
    'authtoken',
    'bearertoken',
    'fcmtoken',
    'devicetoken',
    'csrftoken',
    'xsrftoken',
    'otp',
    'otpcode',
    'verificationcode',
    'resetcode',
    'authcode',
    'pin',
    'pincode',
    'secret',
    'clientsecret',
    'appsecret',
    'apisecret',
    'secretkey',
    'apikey',
    'xapikey',
    'xauthtoken',
    'xaccesstoken',
    'xrefreshtoken',
    'xxsrftoken',
    'xcsrftoken',
    'authorization',
    'proxyauthorization',
    'auth',
    'cookie',
    'setcookie',
    'session',
    'sessionid',
    'signature',
    'privatekey',
    'email',
    'useremail',
    'emailaddress',
    'phone',
    'phonenumber',
    'mobile',
    'mobilenumber',
    'telephone',
    'tel',
    'identifier',
  };

  static const Set<String> _sensitiveQueryOnlyCompactKeys = {
    'code',
  };

  static const Set<String> _sensitiveSuffixTokens = {
    'password',
    'token',
    'secret',
    'otp',
    'pin',
    'email',
    'phone',
    'mobile',
    'apikey',
    'cookie',
    'authorization',
  };

  static const Set<String> _nonSecretBooleanPrefixes = {
    'has',
    'is',
    'can',
    'should',
    'requires',
    'require',
  };

  static final RegExp _camelBoundaryRe = RegExp(r'([a-z0-9])([A-Z])');
  static final RegExp _tokenSplitRe = RegExp(r'[-_\s.]+');

  static final RegExp _bearerRe = RegExp(
    r'\b(Bearer|Basic)\s+[A-Za-z0-9\-._~+/|]+=*',
    caseSensitive: false,
  );

  static final RegExp _headerLineRe = RegExp(
    r'(^|[\s,{])((?:proxy-)?authorization|x-api-key|x-auth-token|x-access-token|x-refresh-token|x-csrf-token|x-xsrf-token|set-cookie|cookie|api-key)\s*:\s*([^\r\n,}]+)',
    caseSensitive: false,
  );

  static final RegExp _jwtRe = RegExp(
    r'\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b',
  );

  static final RegExp _sanctumTokenRe = RegExp(
    r'(?<![A-Za-z0-9_|])\d+\|[A-Za-z0-9\-._~+/]{8,}=*(?![A-Za-z0-9_|])',
  );

  static final RegExp _emailRe = RegExp(
    r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}',
  );

  static final RegExp _phoneRe = RegExp(
    r'(?<!\d)(?:\+\d{1,3}[\s\-]?\d[\d\s\-]{6,14}\d|\b05\d{8}\b)',
  );

  static final RegExp _uriCredentialsRe = RegExp(
    r'(https?://)([^/\s:@]+:[^/\s@]+)@',
    caseSensitive: false,
  );

  static final RegExp _querySecretRe = RegExp(
    r'([?&])(token|access_token|refresh_token|id_token|auth_token|otp|otp_code|code|pin|password|new_password|current_password|password_confirmation|secret|client_secret|api_key|apikey|x-api-key|email|phone|mobile|identifier|session|session_id|signature)=([^&\s#]+)',
    caseSensitive: false,
  );

  static final RegExp _jsonSecretRe = RegExp(
    r'"(password|new_password|current_password|old_password|password_confirmation|confirm_password|token|access_token|refresh_token|id_token|auth_token|fcm_token|device_token|otp|otp_code|pin|secret|client_secret|api_key|apikey|x-api-key|x-auth-token|authorization|proxy-authorization|cookie|set-cookie|email|phone|mobile|identifier)"\s*:\s*"([^"]*)"',
    caseSensitive: false,
  );

  static final RegExp _kvSecretRe = RegExp(
    r'\b(password|new_password|current_password|access_token|refresh_token|id_token|auth_token|api_key|apikey|secret|otp|pin|token)\s*([:=])\s*([^\s&,}\]]+)',
    caseSensitive: false,
  );

  static final RegExp _spacedSecretRe = RegExp(
    r'\b(token|access_token|refresh_token|password|secret|otp|api_key|apikey)\s+(?=[A-Za-z0-9._~+/=-]*[\d_\-.+=/])[A-Za-z0-9._~+/=-]{4,}',
    caseSensitive: false,
  );

  static bool isSensitiveHeaderKey(String key) {
    return _sensitiveHeaderKeys.contains(key.trim().toLowerCase());
  }

  static bool isSensitiveBodyKey(String key) =>
      _isSensitiveKey(key, includeQueryOnly: false);

  static bool isSensitiveQueryKey(String key) =>
      _isSensitiveKey(key, includeQueryOnly: true);

  static bool _isSensitiveKey(String key, {required bool includeQueryOnly}) {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return false;

    final lower = trimmed.toLowerCase();
    final compact = lower.replaceAll(RegExp(r'[-_\s.]'), '');

    if (_sensitiveCompactKeys.contains(compact)) return true;
    if (includeQueryOnly && _sensitiveQueryOnlyCompactKeys.contains(compact)) {
      return true;
    }

    final snake = trimmed
        .replaceAllMapped(_camelBoundaryRe, (m) => '${m[1]}_${m[2]}')
        .toLowerCase();
    final tokens = snake
        .split(_tokenSplitRe)
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return false;

    if (tokens.length > 1 && _nonSecretBooleanPrefixes.contains(tokens.first)) {
      return false;
    }

    return _sensitiveSuffixTokens.contains(tokens.last);
  }

  static String redactHeaderValue(String key, String value) {
    if (isSensitiveHeaderKey(key)) return redactedValue;
    return redactText(value);
  }

  static String redactQueryParamValue(String key, dynamic value) {
    if (isSensitiveQueryKey(key)) return redactedValue;
    if (value is List) {
      return redactDynamic(value).toString();
    }
    if (value is Map) {
      return redactDynamic(value).toString();
    }
    return redactText(value?.toString() ?? 'null');
  }

  static String redactFormFieldValue(String key, String value) {
    if (isSensitiveBodyKey(key)) return redactedValue;
    return redactFormValueText(value);
  }

  static String redactFormValueText(String value) {
    final trimmed = value.trim();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        final decoded = jsonDecode(trimmed);
        return jsonEncode(redactDynamic(decoded));
      } catch (_) {
        // Fall back to text pattern redaction below.
      }
    }
    return redactText(value);
  }

  static String redactUri(Uri uri) {
    final sanitizedUserInfo = uri.userInfo.isNotEmpty ? 'REDACTED' : null;
    final sanitizedFragment = uri.hasFragment ? redactText(uri.fragment) : null;

    var updated = uri;
    if (sanitizedUserInfo != null) {
      updated = updated.replace(userInfo: sanitizedUserInfo);
    }

    if (!uri.hasQuery) {
      if (sanitizedFragment != null) {
        updated = updated.replace(fragment: sanitizedFragment);
      }
      return updated.toString();
    }

    final queryParts = <String>[];
    uri.queryParametersAll.forEach((key, values) {
      final encodedKey = Uri.encodeQueryComponent(key);
      if (isSensitiveQueryKey(key)) {
        queryParts.add('$encodedKey=$redactedValue');
      } else if (values.isEmpty) {
        queryParts.add(encodedKey);
      } else {
        for (final val in values) {
          final safeVal = Uri.encodeQueryComponent(redactText(val));
          queryParts.add('$encodedKey=$safeVal');
        }
      }
    });

    final rawStr = updated.toString();
    final qIdx = rawStr.indexOf('?');
    final fIdx = rawStr.indexOf('#');
    final cutIdx = qIdx == -1
        ? fIdx
        : (fIdx == -1 ? qIdx : (qIdx < fIdx ? qIdx : fIdx));
    final basePart = cutIdx == -1 ? rawStr : rawStr.substring(0, cutIdx);
    final querySuffix = queryParts.isEmpty ? '' : '?${queryParts.join('&')}';
    final fragmentSuffix =
        sanitizedFragment == null || sanitizedFragment.isEmpty
            ? ''
            : '#$sanitizedFragment';
    return '$basePart$querySuffix$fragmentSuffix';
  }

  static String redactUrlString(String raw) {
    if (raw.isEmpty) return raw;
    final parsed = Uri.tryParse(raw);
    if (parsed != null &&
        (parsed.hasQuery || parsed.userInfo.isNotEmpty || parsed.hasFragment)) {
      return redactUri(parsed);
    }
    return redactText(raw);
  }

  /// Recursively redacts sensitive keys and embedded patterns in [value],
  /// returning a new structure without mutating [value].
  static dynamic redactDynamic(
    dynamic value, {
    bool forceRedactLeaves = false,
  }) {
    if (value == null) return null;

    if (value is Map) {
      final out = <String, dynamic>{};
      value.forEach((rawKey, rawVal) {
        final key = rawKey.toString();
        final shouldRedact = forceRedactLeaves || isSensitiveBodyKey(key);
        if (shouldRedact) {
          if (rawVal == null) {
            out[key] = null;
          } else if (rawVal is Map) {
            out[key] = redactDynamic(rawVal, forceRedactLeaves: true);
          } else if (rawVal is List) {
            out[key] = rawVal
                .map(
                  (item) => item is Map || item is List
                      ? redactDynamic(item, forceRedactLeaves: true)
                      : redactedValue,
                )
                .toList();
          } else {
            out[key] = redactedValue;
          }
        } else {
          out[key] = redactDynamic(rawVal);
        }
      });
      return out;
    }

    if (value is List) {
      return value
          .map(
            (item) => redactDynamic(item, forceRedactLeaves: forceRedactLeaves),
          )
          .toList();
    }

    if (value is String) {
      if (forceRedactLeaves) return redactedValue;
      final trimmed = value.trim();
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map || decoded is List) {
            return redactDynamic(decoded);
          }
        } catch (_) {
          // Treat as normal text if not valid JSON.
        }
      }
      return redactText(value);
    }

    if (forceRedactLeaves) return redactedValue;
    return value;
  }

  static String redactForLog(dynamic value) {
    if (value == null) return 'null';
    if (value is Map || value is List) {
      try {
        return jsonEncode(redactDynamic(value));
      } catch (_) {
        return redactText(value.toString());
      }
    }
    if (value is String) {
      return redactFormValueText(value);
    }
    return redactText(value.toString());
  }

  static String redactText(String input) {
    if (input.isEmpty) return input;

    var out = input;
    out = out.replaceAllMapped(_uriCredentialsRe, (m) => '${m[1]}$redactedValue@');
    out = out.replaceAllMapped(
      _querySecretRe,
      (m) => '${m[1]}${m[2]}=$redactedValue',
    );
    out = out.replaceAllMapped(
      _bearerRe,
      (m) => '${m[1]} $redactedValue',
    );
    out = out.replaceAllMapped(
      _headerLineRe,
      (m) => '${m[1]}${m[2]}: $redactedValue',
    );
    out = out.replaceAllMapped(
      _jsonSecretRe,
      (m) => '"${m[1]}": "$redactedValue"',
    );
    out = out.replaceAll(_jwtRe, redactedJwt);
    out = out.replaceAll(_sanctumTokenRe, redactedSanctumToken);
    out = out.replaceAll(_emailRe, redactedEmail);
    out = out.replaceAll(_phoneRe, redactedPhone);
    out = out.replaceAllMapped(
      _kvSecretRe,
      (m) => '${m[1]}${m[2]}${m[2] == ':' ? ' ' : ''}$redactedValue',
    );
    out = out.replaceAllMapped(
      _spacedSecretRe,
      (m) => '${m[1]} $redactedValue',
    );
    return out;
  }

  /// Converts an arbitrary [error] object into a sanitized diagnostic summary
  /// safe for `developer.log` / debug output. Never forwards raw [DioException]
  /// instances that carry request headers, query params, or bodies.
  static String sanitizeErrorObject(Object error) {
    if (error is DioException) {
      final method = error.requestOptions.method.toUpperCase();
      final uri = redactUri(error.requestOptions.uri);
      final status = error.response?.statusCode;
      final msg = error.message == null || error.message!.isEmpty
          ? ''
          : ', message: ${redactText(error.message!)}';
      return 'DioException [${error.type.name}]: $method $uri'
          '${status != null ? ' (status: $status)' : ''}$msg';
    }
    return redactText(error.toString());
  }
}
