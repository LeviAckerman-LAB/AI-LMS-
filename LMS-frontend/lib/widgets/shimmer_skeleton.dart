/*
 * FILE: shimmer_skeleton.dart
 * PURPOSE: Renders animated monochrome loading skeleton blocks that adapt
 *          automatically to Light and Dark Mode.
 * INPUT: Optional width, height, borderRadius, and optional color overrides.
 * PROCESS: Animates a linear gradient sweep across monochrome gray shades.
 * OUTPUT: Exposes `ShimmerSkeleton`.
 */

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ShimmerSkeleton extends StatefulWidget {
  const ShimmerSkeleton({
    super.key,
    this.width,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.baseColor,
    this.highlightColor,
  });

  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final Color? baseColor;
  final Color? highlightColor;

  @override
  State<ShimmerSkeleton> createState() => _ShimmerSkeletonState();
}

class _ShimmerSkeletonState extends State<ShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final Color base = widget.baseColor ?? palette.skeletonBase;
    final Color highlight = widget.highlightColor ?? palette.skeletonHighlight;

    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double progress = _controller.value;
        final double start = -2.2 + (progress * 4.4);
        final double end = -1.1 + (progress * 4.4);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            gradient: LinearGradient(
              begin: Alignment(start, 0),
              end: Alignment(end, 0),
              colors: <Color>[base, highlight, base],
              stops: const <double>[0.15, 0.5, 0.85],
            ),
          ),
        );
      },
    );
  }
}
