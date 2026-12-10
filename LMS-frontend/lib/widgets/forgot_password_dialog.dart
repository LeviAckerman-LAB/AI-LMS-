/*
 * FILE: forgot_password_dialog.dart
 * PURPOSE: Collects an email address in a Monochrome Liquid Glass dialog and
 *          asks the backend to send a Supabase password reset link.
 * INPUT: An optional `initialEmail` pre-filled from the login form.
 * PROCESS: Validates the email, calls `requestPasswordReset()`, and renders
 *          InlineBanner success/error feedback with a 48px+ primary action.
 * OUTPUT: Closes when the user taps Cancel/Close or finishes reading feedback.
 */

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/validators.dart';
import '../services/api_exception.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'inline_banner.dart';
import 'liquid_glass_container.dart';
import 'primary_button.dart';

class ForgotPasswordDialog extends StatefulWidget {
  const ForgotPasswordDialog({super.key, required this.initialEmail});

  final String initialEmail;

  @override
  State<ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<ForgotPasswordDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;

  bool _isSubmitting = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail.trim());
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  String? _resetRedirectUrl() {
    if (!kIsWeb) {
      return null;
    }
    final Uri base = Uri.base;
    if (base.scheme != 'http' && base.scheme != 'https') {
      return null;
    }
    final String path = base.path.isEmpty ? '/' : base.path;
    return '${base.origin}$path';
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
      final String message = await ApiService.instance.requestPasswordReset(
        _emailController.text.trim(),
        redirectTo: _resetRedirectUrl(),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _successMessage = message;
      });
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
        _errorMessage =
            'We could not send the reset email right now. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _clearFeedback() {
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
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: LiquidGlassContainer(
          borderRadius: AppRadii.dialog,
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          borderRadius: BorderRadius.circular(AppRadii.button),
                        ),
                        child: Icon(
                          Icons.key_rounded,
                          color: palette.onAccent,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Reset your password',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                        tooltip: 'Close',
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Enter the email linked to your account and we will send a secure reset link.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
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
                    const SizedBox(height: AppSpacing.md),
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
                    const SizedBox(height: AppSpacing.md),
                  ],
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    autofillHints: const <String>[AutofillHints.email],
                    validator: Validators.email,
                    onChanged: (String value) {
                      _clearFeedback();
                    },
                    onFieldSubmitted: (String value) {
                      if (!_isSubmitting) {
                        _submit();
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                      hintText: 'you@university.edu',
                      prefixIcon: Icon(Icons.alternate_email_rounded),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: 'Send Reset Link',
                    icon: Icons.email_outlined,
                    isLoading: _isSubmitting,
                    onPressed: _isSubmitting ? null : _submit,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      child: Text(
                        _successMessage != null ? 'Close' : 'Cancel',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
