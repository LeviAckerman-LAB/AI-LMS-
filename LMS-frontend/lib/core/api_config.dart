/*
- FILE: api_config.dart
- PURPOSE: Provides the FastAPI backend base URL and HTTP timeout configuration
-          for Web, Desktop, and Android targets.
- INPUT: Optional compile-time `--dart-define=API_BASE_URL` override and
-        Flutter target platform flags (`kIsWeb`, `defaultTargetPlatform`).
- PROCESS: Uses the compile-time override if provided; otherwise defaults to
-          the deployed Render backend (`https://eduai-lms-backend.onrender.com`).
- OUTPUT: Exposes `ApiConfig.baseUrl`, timeout durations, and `platformHint`.
 */

import 'package:flutter/foundation.dart';

class ApiConfig {
  ApiConfig._();

  static const String _environmentBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  static const String _productionBaseUrl =
      'https://eduai-lms-backend.onrender.com';

  static String get baseUrl {
    if (_environmentBaseUrl.trim().isNotEmpty) {
      return _environmentBaseUrl.trim();
    } else {
      return _productionBaseUrl;
    }
  }

  static const Duration requestTimeout = Duration(seconds: 60);
  static const Duration generationTimeout = Duration(seconds: 120);
  static const Duration downloadTimeout = Duration(seconds: 45);

  static String get platformHint {
    if (kIsWeb) {
      return 'web';
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      return 'Android';
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      return 'iOS';
    } else {
      return 'desktop';
    }
  }
}
