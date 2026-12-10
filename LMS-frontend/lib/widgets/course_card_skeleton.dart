/*
 * FILE: course_card_skeleton.dart
 * PURPOSE: Provides a monochrome loading placeholder card matching `CourseCard`
 *          dimensions and 8px spacing grid.
 * INPUT: None.
 * PROCESS: Combines `ShimmerSkeleton` bars inside a bordered 16px-radius card.
 * OUTPUT: Exposes `CourseCardSkeleton` and `CourseListSkeleton`.
 */

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'shimmer_skeleton.dart';

class CourseCardSkeleton extends StatelessWidget {
  const CourseCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const ShimmerSkeleton(
            width: double.infinity,
            height: 84,
            borderRadius: BorderRadius.zero,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  FractionallySizedBox(
                    widthFactor: 0.9,
                    alignment: Alignment.centerLeft,
                    child: ShimmerSkeleton(
                      height: 14,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FractionallySizedBox(
                    widthFactor: 0.65,
                    alignment: Alignment.centerLeft,
                    child: ShimmerSkeleton(
                      height: 14,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FractionallySizedBox(
                    widthFactor: 0.5,
                    alignment: Alignment.centerLeft,
                    child: ShimmerSkeleton(
                      height: 12,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const Spacer(),
                  const ShimmerSkeleton(
                    width: double.infinity,
                    height: 6,
                    borderRadius: BorderRadius.all(Radius.circular(4)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CourseListSkeleton extends StatelessWidget {
  const CourseListSkeleton({super.key, this.itemCount = 3});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    return Column(
      children: <Widget>[
        for (int index = 0; index < itemCount; index++) ...<Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: <Widget>[
                ShimmerSkeleton(
                  width: 48,
                  height: 48,
                  borderRadius: BorderRadius.circular(AppRadii.button),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      FractionallySizedBox(
                        widthFactor: 0.72,
                        alignment: Alignment.centerLeft,
                        child: ShimmerSkeleton(
                          height: 16,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FractionallySizedBox(
                        widthFactor: 0.48,
                        alignment: Alignment.centerLeft,
                        child: ShimmerSkeleton(
                          height: 12,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (index != itemCount - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}
