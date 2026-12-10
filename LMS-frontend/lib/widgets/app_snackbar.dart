/*
 * FILE: app_snackbar.dart
 * PURPOSE: Shows high-contrast monochrome floating feedback snackbars with
 *          semantic icons for error, success, and info states.
 * INPUT: BuildContext, message string, and `AppSnackBarType`.
 * PROCESS: Resolves current theme palette and displays a floating SnackBar.
 * OUTPUT: Presents a monochrome notification via `ScaffoldMessenger`.
 */

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum AppSnackBarType { error, success, info }

void showAppSnackBar(
  BuildContext context,
  String message, {
  AppSnackBarType type = AppSnackBarType.info,
}) {
  final MonochromePalette palette = AppTheme.paletteOf(context);
  IconData icon = Icons.info_outline_rounded;
  if (type == AppSnackBarType.error) {
    icon = Icons.error_outline_rounded;
  }
  if (type == AppSnackBarType.success) {
    icon = Icons.check_circle_outline_rounded;
  }

  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: palette.accent,
      content: Row(
        children: <Widget>[
          Icon(icon, color: palette.onAccent, size: 19),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: palette.onAccent,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
