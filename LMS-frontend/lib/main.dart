/*
 * FILE: main.dart
 * PURPOSE: Application entry point that initializes Flutter bindings, loads
 *          saved theme preferences, detects Supabase recovery links, and mounts
 *          the root MaterialApp.
 * INPUT: Persisted theme mode from `ThemeController.instance` and the current
 *        web URL (`Uri.base`) when opened from a password reset email.
 * PROCESS: Reads type=recovery/access_token from the URL fragment or query,
 *          then chooses `ResetPasswordScreen` or the normal `SplashScreen`.
 * OUTPUT: Renders `AiLmsApp` at the correct entry screen.
 */

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/supabase_config.dart';
import 'screens/reset_password_screen.dart';
import 'screens/splash_screen.dart';
import 'services/app_notification_service.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

String? _readRecoveryAccessToken() {
  final Uri base = Uri.base;
  final Map<String, String> params = <String, String>{
    ...base.queryParameters,
  };

  if (base.fragment.isNotEmpty) {
    try {
      params.addAll(Uri.splitQueryString(base.fragment));
    } catch (error) {
      // Ignore a malformed fragment and fall back to query parameters.
    }
  }

  final String type = params['type'] ?? '';
  final String accessToken = params['access_token'] ?? '';
  if (type == 'recovery' && accessToken.trim().isNotEmpty) {
    return accessToken.trim();
  }
  return null;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController.instance.load();
  await _initializeSupabase();
  final String? recoveryAccessToken = _readRecoveryAccessToken();
  runApp(AiLmsApp(recoveryAccessToken: recoveryAccessToken));
  unawaited(_initializeAppNotifications());
}

Future<void> _initializeAppNotifications() async {
  try {
    await AppNotificationService.instance.initialize();
  } catch (error) {
    debugPrint('App notification service initialization failed: $error');
  }
}

Future<void> _initializeSupabase() async {
  if (!SupabaseConfig.isConfigured) {
    debugPrint(
      'Supabase credentials are not configured. Realtime messaging is idle.',
    );
    return;
  }
  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      // ignore: deprecated_member_use
      anonKey: SupabaseConfig.anonKey,
    );
    SupabaseConfig.markReady();
  } catch (error) {
    SupabaseConfig.markNotReady();
    debugPrint('Supabase initialization failed: $error');
  }
}

class AiLmsApp extends StatelessWidget {
  const AiLmsApp({super.key, this.recoveryAccessToken});

  final String? recoveryAccessToken;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ThemeController.instance,
      builder: (BuildContext context, Widget? child) {
        return MaterialApp(
          title: 'AI-LMS EduAI',
          debugShowCheckedModeBanner: false,
          navigatorKey: AppNotificationService.instance.navigatorKey,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeController.instance.themeMode,
          home: recoveryAccessToken == null
              ? const SplashScreen()
              : ResetPasswordScreen(accessToken: recoveryAccessToken!),
        );
      },
    );
  }
}
