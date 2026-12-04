import 'dart:developer' as dev;

import 'package:flutter/foundation.dart';

import 'log_redactor.dart';

class AppLogger {
  const AppLogger._();

  @visibleForTesting
  static void Function(String message, {String name})? debugLogSink;

  static bool get _enabled => kDebugMode;

  static void log(String message, {String tag = 'LOG'}) {
    if (!_enabled) return;
    final safeTag = LogRedactor.redactText(tag);
    final safeMessage = LogRedactor.redactText(message);
    _emit('[$safeTag] $safeMessage');
  }

  static void logMessage(String message) {
    if (!_enabled) return;
    _emit(LogRedactor.redactText(message));
  }

  static void _emit(String sanitizedMessage) {
    if (debugLogSink != null) {
      debugLogSink!(sanitizedMessage, name: 'AppLogger');
      return;
    }
    dev.log(sanitizedMessage, name: 'AppLogger');
  }
}
