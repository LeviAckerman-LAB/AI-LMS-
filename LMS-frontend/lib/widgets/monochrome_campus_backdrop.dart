/*
 * FILE: monochrome_campus_backdrop.dart
 * PURPOSE: Renders the MSU-TCTO campus photo as a low-key grayscale backdrop
 *          behind the frosted Liquid Glass app shell.
 * INPUT: A child widget (the screen content), an optional asset path, and an
 *        optional scrim strength multiplier.
 * PROCESS: Loads `assets/images/msu_campus.jpg`, applies a full grayscale
 *          `ColorFilter.matrix`, then paints a deep charcoal gradient scrim in
 *          Dark Mode (0.78-0.88 opacity) or a subtle desaturated light-gray
 *          scrim in Light Mode. If the image asset is missing, a monochrome
 *          architectural grid fallback is painted so the app never crashes.
 * OUTPUT: A full-bleed stacked backdrop with the child rendered on top.
 */

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class MonochromeCampusBackdrop extends StatelessWidget {
  const MonochromeCampusBackdrop({
    super.key,
    required this.child,
    this.assetPath = 'assets/images/msu_campus.jpg',
    this.scrimStrength = 1.0,
  });

  final Widget child;
  final String assetPath;
  final double scrimStrength;

  static const ColorFilter _grayscale = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final MonochromePalette palette = AppTheme.paletteOf(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final double strength = scrimStrength.clamp(0.0, 1.0);

    List<Color> scrimColors;
    if (isDark) {
      scrimColors = <Color>[
        AppColors.black.withValues(alpha: 0.78 * strength),
        AppColors.black.withValues(alpha: 0.88 * strength),
      ];
    } else {
      scrimColors = <Color>[
        AppColors.white.withValues(alpha: 0.62 * strength),
        AppColors.lightGray.withValues(alpha: 0.82 * strength),
      ];
    }

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ColoredBox(
          color: palette.canvas,
          child: ColorFiltered(
            colorFilter: _grayscale,
            child: Image.asset(
              assetPath,
              fit: BoxFit.cover,
              errorBuilder:
                  (BuildContext context, Object error, StackTrace? stackTrace) {
                    return _CampusGridFallback(palette: palette);
                  },
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: scrimColors,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _CampusGridFallback extends StatelessWidget {
  const _CampusGridFallback({required this.palette});

  final MonochromePalette palette;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CampusGridPainter(
        lineColor: palette.textPrimary.withValues(alpha: 0.05),
        buildingColor: palette.textPrimary.withValues(alpha: 0.09),
        windowColor: palette.textPrimary.withValues(alpha: 0.14),
        palmColor: palette.textPrimary.withValues(alpha: 0.10),
      ),
      size: Size.infinite,
    );
  }
}

class _CampusGridPainter extends CustomPainter {
  _CampusGridPainter({
    required this.lineColor,
    required this.buildingColor,
    required this.windowColor,
    required this.palmColor,
  });

  final Color lineColor;
  final Color buildingColor;
  final Color windowColor;
  final Color palmColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint gridPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;

    const double step = 48;
    double x = 0;
    while (x <= size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      x = x + step;
    }
    double y = 0;
    while (y <= size.height) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      y = y + step;
    }

    final Paint buildingPaint = Paint()..color = buildingColor;
    final Paint windowPaint = Paint()..color = windowColor;

    final double baseY = size.height * 0.92;
    final List<Rect> buildings = <Rect>[
      Rect.fromLTWH(size.width * 0.04, baseY - size.height * 0.30,
          size.width * 0.20, size.height * 0.30),
      Rect.fromLTWH(size.width * 0.27, baseY - size.height * 0.42,
          size.width * 0.16, size.height * 0.42),
      Rect.fromLTWH(size.width * 0.47, baseY - size.height * 0.22,
          size.width * 0.24, size.height * 0.22),
      Rect.fromLTWH(size.width * 0.74, baseY - size.height * 0.36,
          size.width * 0.22, size.height * 0.36),
    ];

    for (final Rect building in buildings) {
      canvas.drawRect(building, buildingPaint);
      final double windowSize = 8;
      double wx = building.left + 12;
      while (wx < building.right - 12) {
        double wy = building.top + 14;
        while (wy < building.bottom - 10) {
          canvas.drawRect(
            Rect.fromLTWH(wx, wy, windowSize, windowSize),
            windowPaint,
          );
          wy = wy + 20;
        }
        wx = wx + 20;
      }
    }

    final Paint palmPaint = Paint()
      ..color = palmColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    _drawPalm(canvas, Offset(size.width * 0.90, baseY), 74, palmPaint);
    _drawPalm(canvas, Offset(size.width * 0.12, baseY), 58, palmPaint);
  }

  void _drawPalm(Canvas canvas, Offset root, double height, Paint paint) {
    final Offset crown = Offset(root.dx, root.dy - height);
    canvas.drawLine(root, crown, paint);
    for (int index = 0; index < 5; index = index + 1) {
      final double spread = (index - 2) * 0.55;
      final Offset tip = Offset(
        crown.dx + spread * 34,
        crown.dy - 26 + spread.abs() * 10,
      );
      canvas.drawLine(crown, tip, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CampusGridPainter oldDelegate) {
    if (oldDelegate.lineColor != lineColor) {
      return true;
    }
    if (oldDelegate.buildingColor != buildingColor) {
      return true;
    }
    if (oldDelegate.windowColor != windowColor) {
      return true;
    }
    if (oldDelegate.palmColor != palmColor) {
      return true;
    }
    return false;
  }
}
