/*
 * FILE: primary_button.dart
 * PURPOSE: Provides the primary monochrome action button with loading state,
 *          optional icon, and Fitts's Law compliant 48px+ minimum height.
 * INPUT: Label, `onPressed`, optional `icon`, `isLoading`, custom colors,
 *        height (>= 48), and `expand` flag.
 * PROCESS: Resolves active Light/Dark palette defaults, triggers haptic feedback
 *          on tap, and swaps cleanly between label and spinner states.
 * OUTPUT: Renders `PrimaryButton`.
 */

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.backgroundColor,
    this.foregroundColor,
    this.height = 50,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final Color resolvedBg = backgroundColor ?? palette.accent;
    final Color resolvedFg = foregroundColor ?? palette.onAccent;
    final double resolvedHeight = height < 48 ? 48 : height;
    final bool isEnabled = onPressed != null && !isLoading;

    return SizedBox(
      height: resolvedHeight,
      width: expand ? double.infinity : null,
      child: ElevatedButton(
        onPressed: isEnabled
            ? () {
                HapticFeedback.lightImpact();
                onPressed!();
              }
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: resolvedBg,
          foregroundColor: resolvedFg,
          disabledBackgroundColor: palette.border,
          disabledForegroundColor: palette.textMuted,
          elevation: 0,
          minimumSize: Size(48, resolvedHeight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: isLoading
              ? Row(
                  key: const ValueKey<String>('loading'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(resolvedFg),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Please wait...',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: resolvedFg,
                      ),
                    ),
                  ],
                )
              : Row(
                  key: const ValueKey<String>('label'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (icon != null) ...<Widget>[
                      Icon(icon, size: 19, color: resolvedFg),
                      const SizedBox(width: 10),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: resolvedFg,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
