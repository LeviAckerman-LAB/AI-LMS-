/*
 * FILE: api_config.dart
 * PURPOSE: Provides the FastAPI backend base URL and HTTP timeout configuration
 *          for Web, Desktop, and Android Emulator targets.
 * INPUT: Optional compile-time `--dart-define=API_BASE_URL` override and
 *        Flutter target platform flags (`kIsWeb`, `defaultTargetPlatform`).
 * PROCESS: Checks for an explicit environment override first; otherwise selects
 *          `http://127.0.0.1:8001` for Web/Desktop or `http://10.0.2.2:8001`
 *          for Android emulator.
 * OUTPUT: Exposes `ApiConfig.baseUrl`, timeout durations, and `platformHint`.
 */

import 'package:flutter/foundation.dart';

class ApiConfig {
  ApiConfig._();

  static const String _environmentBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  static const String _localHostBaseUrl = 'http://127.0.0.1:8001';
  static const String _androidEmulatorBaseUrl = 'http://10.0.2.2:8001';

  static String get baseUrl {
    if (_environmentBaseUrl.isNotEmpty) {
      return _environmentBaseUrl;
    } else if (kIsWeb) {
      return _localHostBaseUrl;
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      return _androidEmulatorBaseUrl;
    } else {
      return _localHostBaseUrl;
    }
  }

  static const Duration requestTimeout = Duration(seconds: 30);
  static const Duration generationTimeout = Duration(seconds: 120);
  static const Duration downloadTimeout = Duration(seconds: 30);

  static String get platformHint {
    if (kIsWeb) {
      return 'web';
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      return 'Android emulator';
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      return 'iOS simulator';
    } else {
      return 'desktop';
    }
  }
}
