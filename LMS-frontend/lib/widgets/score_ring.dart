import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.percentage,
    required this.size,
    this.trackColor = const Color(0x33FFFFFF),
    this.labelColor = Colors.white,
    this.child,
  });

  final int percentage;
  final double size;
  final Color trackColor;
  final Color labelColor;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final double value = percentage.clamp(0, 100) / 100;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ScoreRingPainter(value: value, trackColor: trackColor),
        child: Center(
          child:
              child ??
              Text(
                '$percentage%',
                style: TextStyle(
                  fontSize: size * 0.23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  color: labelColor,
                ),
              ),
        ),
      ),
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  _ScoreRingPainter({required this.value, required this.trackColor});

  final double value;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double strokeWidth = size.width * 0.075;
    final double radius = (size.width - strokeWidth) / 2;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    final Paint trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (value <= 0) {
      return;
    }

    final Paint progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: <Color>[
          AppColors.white,
          AppColors.lightGray,
          AppColors.mediumGray,
        ],
      ).createShader(rect);

    final double sweep = 2 * math.pi * value;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter oldDelegate) {
    if (oldDelegate.value != value) {
      return true;
    }
    if (oldDelegate.trackColor != trackColor) {
      return true;
    }
    return false;
  }
}
