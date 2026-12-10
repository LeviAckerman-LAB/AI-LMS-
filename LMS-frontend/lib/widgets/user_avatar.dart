/*
 * FILE: user_avatar.dart
 * PURPOSE: Renders a crisp monochrome initials badge for the signed-in user.
 * INPUT: `UserProfile`, `size`, and optional `showRing` flag.
 * PROCESS: Displays user initials centered inside a high-contrast monochrome
 *          circle with a 1px hairline border.
 * OUTPUT: Exposes `UserAvatar`.
 */

import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../theme/app_theme.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.user,
    this.size = 44,
    this.showRing = true,
  });

  final UserProfile user;
  final double size;
  final bool showRing;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(showRing ? 2 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: showRing ? Border.all(color: palette.border, width: 1.5) : null,
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.accent,
          border: Border.all(color: palette.border),
        ),
        alignment: Alignment.center,
        child: Text(
          user.initials,
          style: TextStyle(
            fontSize: size * 0.34,
            fontWeight: FontWeight.w800,
            color: palette.onAccent,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }
}
