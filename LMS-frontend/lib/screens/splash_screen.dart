/*
 * FILE: splash_screen.dart
 * PURPOSE: Displays the monochrome academic splash screen while restoring any
 *          saved authentication session from secure storage.
 * INPUT: Stored access token validated via `ApiService.instance.restoreSession()`.
 * PROCESS: Animates the monochrome `BrandMark` and navigates either to
 *          `RoleHomeScreen` (authenticated) or `LoginScreen` (unauthenticated).
 * OUTPUT: Replaces itself with the appropriate entry screen.
 */

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_mark.dart';
import '../widgets/liquid_glass_container.dart';
import 'login_screen.dart';
import 'role_home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _pulseController.repeat(reverse: true);
    _restoreSession();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _restoreSession() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    UserProfile? user;
    String? startupMessage;
    try {
      user = await ApiService.instance.restoreSession();
    } on ApiException catch (error) {
      startupMessage = error.message;
    } catch (error) {
      startupMessage =
          'We could not restore your session. Please sign in again.';
    }
    if (!mounted) {
      return;
    }
    if (user != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return RoleHomeScreen(user: user!);
          },
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return LoginScreen(initialMessage: startupMessage);
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: LiquidGlassContainer(
                borderRadius: AppRadii.card,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xl,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    ScaleTransition(
                      scale: Tween<double>(begin: 0.96, end: 1.04).animate(
                        CurvedAnimation(
                          parent: _pulseController,
                          curve: Curves.easeInOut,
                        ),
                      ),
                      child: const BrandMark(size: 80),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'AI-LMS',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'E D U A I',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2.4,
                        color: palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Academic Learning & Assessment Platform',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    SizedBox(
                      width: 160,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        child: LinearProgressIndicator(
                          minHeight: 4,
                          backgroundColor: palette.border,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            palette.accent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Verifying session...',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
