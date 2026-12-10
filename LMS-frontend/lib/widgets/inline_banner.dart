/*
 * FILE: inline_banner.dart
 * PURPOSE: Displays high-contrast monochrome status banners for errors,
 *          warnings, successes, and informational messages.
 * INPUT: Message string, `InlineBannerType`, and optional `onDismiss` callback.
 * PROCESS: Selects a semantic monochrome icon and border treatment based on
 *          `InlineBannerType` and current Light/Dark palette.
 * OUTPUT: Renders an accessible banner with >= 48px dismiss button target.
 */

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum InlineBannerType { error, warning, success, info }

class InlineBanner extends StatelessWidget {
  const InlineBanner({
    super.key,
    required this.message,
    this.type = InlineBannerType.error,
    this.onDismiss,
  });

  final String message;
  final InlineBannerType type;
  final VoidCallback? onDismiss;

  IconData get _icon {
    if (type == InlineBannerType.error) {
      return Icons.error_outline_rounded;
    }
    if (type == InlineBannerType.warning) {
      return Icons.warning_amber_rounded;
    }
    if (type == InlineBannerType.success) {
      return Icons.check_circle_outline_rounded;
    }
    return Icons.info_outline_rounded;
  }

  String get _label {
    if (type == InlineBannerType.error) {
      return 'ERROR';
    }
    if (type == InlineBannerType.warning) {
      return 'NOTICE';
    }
    if (type == InlineBannerType.success) {
      return 'CONFIRMED';
    }
    return 'INFO';
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final bool isStrong =
        type == InlineBannerType.error || type == InlineBannerType.success;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.button),
        border: Border.all(
          color: isStrong ? palette.textPrimary : palette.border,
          width: isStrong ? 1.4 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isStrong ? palette.accent : palette.subtleFill,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: palette.border),
            ),
            child: Icon(
              _icon,
              color: isStrong ? palette.onAccent : palette.textPrimary,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  _label,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              tooltip: 'Dismiss',
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: palette.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
