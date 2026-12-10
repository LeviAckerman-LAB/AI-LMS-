/*
 * FILE: login_screen.dart
 * PURPOSE: Authenticates students and teachers against the FastAPI backend on a
 *          Monochrome Liquid Glass campus backdrop.
 * INPUT: Email and password form fields, plus optional `initialMessage`.
 * PROCESS: Validates credentials, calls `ApiService.instance.login()`, and
 *          routes authenticated users to `RoleHomeScreen`. On wide screens it
 *          pairs a quiet campus manifesto panel with the 440px frosted card.
 * OUTPUT: Navigates to `RoleHomeScreen` or `RegisterScreen`.
 */

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/validators.dart';
import '../models/user_profile.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_mark.dart';
import '../widgets/forgot_password_dialog.dart';
import '../widgets/inline_banner.dart';
import '../widgets/liquid_glass_container.dart';
import '../widgets/monochrome_campus_backdrop.dart';
import '../widgets/primary_button.dart';
import 'register_screen.dart';
import 'role_home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.initialMessage});

  final String? initialMessage;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _errorMessage = widget.initialMessage;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final bool isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final UserProfile user = await ApiService.instance.login(
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (!mounted) {
        return;
      }
      HapticFeedback.mediumImpact();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return RoleHomeScreen(user: user);
          },
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.message;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'We could not sign you in right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _openRegister() async {
    final String? registeredEmail = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (BuildContext context) {
          return const RegisterScreen();
        },
      ),
    );
    if (!mounted) {
      return;
    }
    if (registeredEmail != null) {
      _emailController.text = registeredEmail;
      _passwordController.clear();
      setState(() {
        _errorMessage = null;
        _successMessage =
            'Your account is ready. Sign in with your new password.';
      });
    }
  }

  Future<void> _openForgotPassword() async {
    FocusScope.of(context).unfocus();
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return ForgotPasswordDialog(
          initialEmail: _emailController.text.trim(),
        );
      },
    );
  }

  void _clearBanners() {
    if (_errorMessage == null && _successMessage == null) {
      return;
    }
    setState(() {
      _errorMessage = null;
      _successMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Scaffold(
      backgroundColor: palette.canvas,
      body: MonochromeCampusBackdrop(
        child: GestureDetector(
          onTap: () {
            FocusScope.of(context).unfocus();
          },
          child: SafeArea(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final bool isWide = constraints.maxWidth >= 980;
                return Center(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: isWide ? 48 : 20,
                      vertical: 28,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isWide ? 1160 : 440,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _buildTopBar(palette),
                          SizedBox(height: isWide ? 48 : 30),
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                Expanded(child: _buildHero(palette)),
                                const SizedBox(width: 56),
                                SizedBox(
                                  width: 440,
                                  child: _buildFormCard(palette),
                                ),
                              ],
                            )
                          else
                            _buildFormCard(palette),
                          const SizedBox(height: 22),
                          _buildFooter(palette),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(MonochromePalette palette) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool showLocation = constraints.maxWidth >= 520;
        return Row(
          children: <Widget>[
            const BrandLockup(markSize: 42),
            const Spacer(),
            if (showLocation) ...<Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.location_on_outlined,
                      size: 13,
                      color: palette.textMuted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'MSU-TCTO CAMPUS',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
            ],
            const ThemeToggleButton(compact: true),
          ],
        );
      },
    );
  }

  Widget _buildHero(MonochromePalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: palette.textPrimary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'MONOCHROME CAMPUS INTELLIGENCE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.6,
                color: palette.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'One quiet interface for your whole semester.',
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
            fontSize: 46,
            height: 1.05,
            letterSpacing: -1.8,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Lecture PDFs, AI-generated assessments, and graded results — '
          'lit by the MSU-TCTO campus and rendered in pure grayscale.',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: palette.textSecondary,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 26),
        _HeroFeature(
          icon: Icons.auto_awesome_outlined,
          title: 'AI exam generation',
          detail: 'Turn any lecture into a balanced practice exam in seconds.',
        ),
        const SizedBox(height: 14),
        _HeroFeature(
          icon: Icons.menu_book_outlined,
          title: 'Lecture-first learning',
          detail: 'Every course keeps its PDFs, notes, and quizzes in one place.',
        ),
        const SizedBox(height: 14),
        _HeroFeature(
          icon: Icons.insights_outlined,
          title: 'Results that explain themselves',
          detail: 'See the reasoning behind every graded answer.',
        ),
      ],
    );
  }

  Widget _buildFooter(MonochromePalette palette) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(Icons.shield_outlined, size: 15, color: palette.textMuted),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            'Protected by encrypted token storage on your device.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  Widget _buildFormCard(MonochromePalette palette) {
    return LiquidGlassContainer(
      borderRadius: AppRadii.card,
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: palette.accent,
                borderRadius: BorderRadius.circular(AppRadii.button),
              ),
              child: Icon(
                Icons.lock_open_rounded,
                size: 22,
                color: palette.onAccent,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Welcome back.',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Sign in to continue',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            if (_successMessage != null) ...<Widget>[
              InlineBanner(
                message: _successMessage!,
                type: InlineBannerType.success,
                onDismiss: () {
                  setState(() {
                    _successMessage = null;
                  });
                },
              ),
              const SizedBox(height: 16),
            ],
            if (_errorMessage != null) ...<Widget>[
              InlineBanner(
                message: _errorMessage!,
                type: InlineBannerType.error,
                onDismiss: () {
                  setState(() {
                    _errorMessage = null;
                  });
                },
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const <String>[AutofillHints.username],
              validator: Validators.email,
              onChanged: (String value) {
                _clearBanners();
              },
              decoration: const InputDecoration(
                labelText: 'Email address',
                hintText: 'you@university.edu',
                prefixIcon: Icon(Icons.alternate_email_rounded),
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isSubmitting ? null : _openForgotPassword,
                child: const Text('Forgot password?'),
              ),
            ),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const <String>[AutofillHints.password],
              validator: Validators.password,
              onFieldSubmitted: (String value) {
                if (!_isSubmitting) {
                  _submit();
                }
              },
              onChanged: (String value) {
                _clearBanners();
              },
              decoration: InputDecoration(
                labelText: 'Password',
                hintText: 'Enter your password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                ),
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Sign In',
              icon: Icons.arrow_forward_rounded,
              isLoading: _isSubmitting,
              onPressed: _isSubmitting ? null : _submit,
            ),
            const SizedBox(height: 18),
            const Divider(),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  'New to AI-LMS?',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(width: 4),
                TextButton(
                  onPressed: _isSubmitting ? null : _openRegister,
                  child: const Text('Create account'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroFeature extends StatelessWidget {
  const _HeroFeature({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadii.button),
            border: Border.all(color: palette.border),
          ),
          child: Icon(icon, size: 18, color: palette.textPrimary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(
                detail,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
