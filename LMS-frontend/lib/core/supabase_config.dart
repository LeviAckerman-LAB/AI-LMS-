class SupabaseConfig {
  SupabaseConfig._();

  static const String _defaultUrl = 'https://syudimmlqrnvtpkztfyz.supabase.co';
  static const String _defaultAnonKey =
      'sb_publishable_JmhCI9FA2AcMVpK0nqTxiQ_boDlmYTz';

  // ignore: constant_identifier_names
  static const String SUPABASE_URL = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: _defaultUrl,
  );

  // ignore: constant_identifier_names
  static const String SUPABASE_ANON_KEY = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: _defaultAnonKey,
  );

  static String get url {
    return SUPABASE_URL.trim();
  }

  static String get anonKey {
    return SUPABASE_ANON_KEY.trim();
  }

  static bool get isConfigured {
    if (url.isEmpty || anonKey.isEmpty) {
      return false;
    }
    if (url.contains('YOUR_PROJECT') || anonKey.contains('YOUR_ANON_KEY')) {
      return false;
    }
    return url.startsWith('https://');
  }

  static bool isReady = false;

  static void markReady() {
    isReady = true;
  }

  static void markNotReady() {
    isReady = false;
  }
}
