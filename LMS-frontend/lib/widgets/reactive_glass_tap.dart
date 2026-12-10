/*
 * FILE: reactive_glass_tap.dart
 * PURPOSE: Wraps any tappable glass surface with snappy, tactile monochrome
 *          micro-interactions (press scale, hover border brightening, cursor).
 * INPUT: A child widget, an optional `onTap`, radius, padding, base fill and
 *        border colors, and optional semantic label.
 * PROCESS: `MouseRegion` tracks hover and switches to `SystemMouseCursors.click`
 *          while `GestureDetector` tracks press. The surface scales to 0.97 over
 *          100ms with `Curves.easeOutCubic` and springs back on release/cancel.
 *          Touch devices receive `HapticFeedback.lightImpact()` on tap. Hover
 *          brightens the border (#404040 -> #808080 / #FFFFFF @ 0.25 alpha) and
 *          adds a subtle monochrome surface highlight (alpha 0.06).
 * OUTPUT: An accessible, animated, glass-styled tappable wrapper.
 */

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

class ReactiveGlassTap extends StatefulWidget {
  const ReactiveGlassTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(AppRadii.button),
    ),
    this.padding,
    this.baseColor,
    this.borderColor,
    this.showBorder = true,
    this.enableHaptics = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? baseColor;
  final Color? borderColor;
  final bool showBorder;
  final bool enableHaptics;
  final String? semanticLabel;

  @override
  State<ReactiveGlassTap> createState() => _ReactiveGlassTapState();
}

class _ReactiveGlassTapState extends State<ReactiveGlassTap> {
  bool _isPressed = false;
  bool _isHovered = false;

  bool get _isEnabled {
    return widget.onTap != null || widget.onLongPress != null;
  }

  void _setPressed(bool value) {
    if (!_isEnabled) {
      return;
    }
    if (_isPressed == value) {
      return;
    }
    setState(() {
      _isPressed = value;
    });
  }

  void _handleTap() {
    if (widget.onTap == null) {
      return;
    }
    if (widget.enableHaptics && !kIsWeb) {
      HapticFeedback.lightImpact();
    }
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    Color resolvedBorder = widget.borderColor ?? palette.glassBorder;
    if (_isHovered && _isEnabled) {
      if (isDark) {
        resolvedBorder = AppColors.white.withValues(alpha: 0.25);
      } else {
        resolvedBorder = AppColors.mediumGray;
      }
    }

    Color resolvedFill = widget.baseColor ?? Colors.transparent;
    if (_isHovered && _isEnabled) {
      resolvedFill = Color.alphaBlend(
        palette.textPrimary.withValues(alpha: 0.06),
        resolvedFill,
      );
    }

    final MouseCursor cursor = _isEnabled
        ? SystemMouseCursors.click
        : SystemMouseCursors.basic;

    return Semantics(
      button: _isEnabled,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: cursor,
        onEnter: (PointerEnterEvent event) {
          if (_isEnabled && !_isHovered) {
            setState(() {
              _isHovered = true;
            });
          }
        },
        onExit: (PointerExitEvent event) {
          if (_isHovered) {
            setState(() {
              _isHovered = false;
            });
          }
          if (_isPressed) {
            _setPressed(false);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (TapDownDetails details) {
            _setPressed(true);
          },
          onTapUp: (TapUpDetails details) {
            _setPressed(false);
          },
          onTapCancel: () {
            _setPressed(false);
          },
          onTap: widget.onTap == null ? null : _handleTap,
          onLongPress: widget.onLongPress,
          child: AnimatedScale(
            scale: _isPressed ? 0.97 : 1.0,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOutCubic,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOutCubic,
              padding: widget.padding,
              decoration: BoxDecoration(
                color: resolvedFill,
                borderRadius: widget.borderRadius,
                border: widget.showBorder
                    ? Border.all(color: resolvedBorder, width: 1)
                    : null,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
