/*
 * FILE: liquid_glass_container.dart
 * PURPOSE: Provides restrained Liquid Glass surfaces (frosted blur + crisp 1px
 *          monochrome border) and an accessible Light/Dark theme toggle button.
 * INPUT: Child widget, optional padding/radius/sigma, and ThemeController state.
 * PROCESS: Wraps elevated cards, navigation shells, and modal surfaces in
 *          `BackdropFilter` (`ImageFilter.blur`) using active palette tokens.
 * OUTPUT: Exposes `LiquidGlassContainer` and `ThemeToggleButton`.
 */

import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';

class LiquidGlassContainer extends StatelessWidget {
  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = AppRadii.card,
    this.blurSigma = 16,
    this.showBorder = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final double blurSigma;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final BorderRadius radius = BorderRadius.circular(borderRadius);

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: palette.glassFill,
            borderRadius: radius,
            border: showBorder
                ? Border.all(color: palette.glassBorder, width: 1)
                : null,
          ),
          child: child,
        ),
      ),
    );
  }
}

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key, this.compact = true});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return AnimatedBuilder(
      animation: ThemeController.instance,
      builder: (BuildContext context, Widget? child) {
        final bool isDark = ThemeController.instance.isDark;
        final IconData icon = isDark
            ? Icons.light_mode_outlined
            : Icons.dark_mode_outlined;
        final String label = isDark ? 'Light mode' : 'Dark mode';

        if (compact) {
          return Tooltip(
            message: label,
            child: InkWell(
              onTap: () {
                ThemeController.instance.toggle();
              },
              borderRadius: BorderRadius.circular(AppRadii.button),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(AppRadii.button),
                  border: Border.all(color: palette.border),
                ),
                child: Icon(icon, size: 20, color: palette.textPrimary),
              ),
            ),
          );
        }

        return SizedBox(
          height: 48,
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () {
              ThemeController.instance.toggle();
            },
            icon: Icon(icon, size: 18),
            label: Text(label),
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        );
      },
    );
  }
}
