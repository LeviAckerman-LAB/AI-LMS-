/*
 * FILE: brand_mark.dart
 * PURPOSE: Renders the monochrome AI-LMS academic brand mark and lockup.
 * INPUT: Optional `size`, `showGlow`, and optional text/subtitle colors.
 * PROCESS: Builds a crisp monochrome square badge (`#000000` / `#1C1C1C` in
 *          light mode, `#FFFFFF` / `#E5E5E5` in dark mode or explicit colors)
 *          with geometric academic mark and typography.
 * OUTPUT: Exposes `BrandMark` and `BrandLockup`.
 */

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 64,
    this.showGlow = true,
    this.inverted = false,
  });

  final double size;
  final bool showGlow;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color backgroundTop = inverted
        ? AppColors.white
        : (isDark ? AppColors.white : AppColors.black);
    final Color backgroundBottom = inverted
        ? AppColors.lightGray
        : (isDark ? AppColors.lightGray : AppColors.charcoal);
    final Color foreground = inverted
        ? AppColors.black
        : (isDark ? AppColors.black : AppColors.white);
    final Color accentDot = inverted
        ? AppColors.darkGray
        : (isDark ? AppColors.darkGray : AppColors.mediumGray);

    final double radius = size * 0.25;
    final double iconSize = size * 0.48;
    final double dotSize = size * 0.16;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[backgroundTop, backgroundBottom],
        ),
        border: Border.all(color: palette.border),
        boxShadow: <BoxShadow>[
          if (showGlow)
            BoxShadow(
              color: AppColors.black.withValues(alpha: isDark ? 0.4 : 0.14),
              blurRadius: size * 0.36,
              offset: Offset(0, size * 0.14),
            ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Positioned(
            top: size * 0.14,
            right: size * 0.14,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: accentDot,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Icon(Icons.school_rounded, size: iconSize, color: foreground),
        ],
      ),
    );
  }
}

class BrandLockup extends StatelessWidget {
  const BrandLockup({
    super.key,
    this.markSize = 48,
    this.textColor,
    this.subtitleColor,
    this.alignCenter = false,
    this.inverted = false,
  });

  final double markSize;
  final Color? textColor;
  final Color? subtitleColor;
  final bool alignCenter;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final Color resolvedText = textColor ?? palette.textPrimary;
    final Color resolvedSubtitle = subtitleColor ?? palette.textMuted;
    final CrossAxisAlignment alignment = alignCenter
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        BrandMark(size: markSize, showGlow: false, inverted: inverted),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: alignment,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'AI-LMS',
              style: TextStyle(
                fontSize: markSize * 0.4,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                height: 1.05,
                color: resolvedText,
              ),
            ),
            Text(
              'EDUAI ACADEMIC',
              style: TextStyle(
                fontSize: (markSize * 0.2).clamp(10, 12),
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
                color: resolvedSubtitle,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
