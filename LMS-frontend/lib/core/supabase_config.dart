/*
 * FILE: supabase_config.dart
 * PURPOSE: Centralizes Supabase project credentials used by the Flutter
 *          frontend for realtime messaging, presence, and video-call records.
 * INPUT: Optional compile-time `--dart-define=SUPABASE_URL` and
 *        `--dart-define=SUPABASE_ANON_KEY` values.
 * PROCESS: Falls back to clearly marked placeholder constants so every
 *          credential lives in one place. `isConfigured` detects whether real
 *          credentials have been supplied, and `isReady` tracks whether
 *          `Supabase.initialize` completed successfully.
 * OUTPUT: Exposes `SupabaseConfig.SUPABASE_URL`, `SUPABASE_ANON_KEY`, `url`,
 *         `anonKey`, `isConfigured`, and `isReady`.
 */

class SupabaseConfig {
  SupabaseConfig._();

  // Paste your Supabase project values here, or pass them at build time:
  //   flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co \
  //               --dart-define=SUPABASE_ANON_KEY=eyJ...
  static const String _placeholderUrl =
      'https://syudimmlqrnvtpkztfyz.supabase.co';
  static const String _placeholderAnonKey =
      'sb_publishable_JmhCI9FA2AcMVpK0nqTxiQ_boDlmYTz';

  // ignore: constant_identifier_names
  static const String SUPABASE_URL = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: _placeholderUrl,
  );

  // ignore: constant_identifier_names
  static const String SUPABASE_ANON_KEY = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: _placeholderAnonKey,
  );

  static String get url {
    return SUPABASE_URL.trim();
  }

  static String get anonKey {
    return SUPABASE_ANON_KEY.trim();
  }

  static bool get isConfigured {
    final String resolvedUrl = url;
    final String resolvedKey = anonKey;
    if (resolvedUrl.isEmpty || resolvedKey.isEmpty) {
      return false;
    }
    if (resolvedUrl == _placeholderUrl || resolvedKey == _placeholderAnonKey) {
      return false;
    }
    return resolvedUrl.startsWith('http');
  }

  static bool _ready = false;

  static bool get isReady {
    return _ready;
  }

  static void markReady() {
    _ready = true;
  }

  static void markNotReady() {
    _ready = false;
  }
}
