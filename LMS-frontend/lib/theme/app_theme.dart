/*
 * FILE: app_theme.dart
 * PURPOSE: Defines the strict Monochrome Liquid Glass color palette, 8px
 *          spacing grid, radii, Light/Dark ThemeData, and semantic palette
 *          extension for the AI-LMS Flutter frontend.
 * INPUT: Monochrome color tokens (#000000 to #FFFFFF) and typography rules.
 * PROCESS: Builds cohesive Light Mode and Dark Mode ThemeData objects plus
 *          `MonochromePalette` ThemeExtension for glass, border, and text roles.
 * OUTPUT: Exposes `AppColors`, `AppSpacing`, `AppRadii`, `MonochromePalette`,
 *         `AppTheme.light`, `AppTheme.dark`, and `AppTheme.paletteOf(context)`.
 */

import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Strict Monochrome Liquid Glass palette. Only these hex values are used,
  // always combined with `withValues(alpha: ...)` for translucency.
  static const Color black = Color(0xFF000000);
  static const Color nearBlack = Color(0xFF111111);
  static const Color charcoal = Color(0xFF1C1C1C);
  static const Color darkBorder = Color(0xFF404040);
  static const Color darkGray = Color(0xFF404040);
  static const Color mediumGray = Color(0xFF808080);
  static const Color lightGray = Color(0xFFE5E5E5);
  static const Color softLight = Color(0xFFE5E5E5);
  static const Color white = Color(0xFFFFFFFF);

  // Semantic monochrome aliases used across shared components.
  static const Color primary = black;
  static const Color primaryLight = charcoal;
  static const Color indigo = darkGray;
  static const Color emerald = nearBlack;
  static const Color emeraldBright = darkGray;
  static const Color emeraldSoft = lightGray;
  static const Color background = white;
  static const Color card = white;
  static const Color border = lightGray;
  static const Color textPrimary = nearBlack;
  static const Color textSecondary = darkGray;
  static const Color textMuted = mediumGray;
  static const Color danger = nearBlack;
  static const Color dangerSoft = lightGray;
  static const Color warning = darkGray;
  static const Color warningSoft = lightGray;
  static const Color success = charcoal;
  static const Color successSoft = lightGray;

  static const List<Color> navyGradient = <Color>[black, charcoal];

  static const List<Color> emeraldGradient = <Color>[nearBlack, darkGray];

  static const List<List<Color>> courseGradients = <List<Color>>[
    <Color>[black, charcoal],
    <Color>[nearBlack, darkGray],
    <Color>[charcoal, darkGray],
    <Color>[black, darkGray],
    <Color>[nearBlack, charcoal],
    <Color>[charcoal, mediumGray],
  ];

  static const List<IconData> courseIcons = <IconData>[
    Icons.memory_rounded,
    Icons.account_tree_rounded,
    Icons.psychology_alt_rounded,
    Icons.cloud_rounded,
    Icons.science_rounded,
    Icons.draw_rounded,
  ];
}

class AppSpacing {
  AppSpacing._();

  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

class AppRadii {
  AppRadii._();

  static const double input = 12;
  static const double button = 12;
  static const double card = 16;
  static const double dialog = 16;

  static const double small = 12;
  static const double medium = 12;
  static const double large = 16;
  static const double extraLarge = 16;
  static const double pill = 999;
}

@immutable
class MonochromePalette extends ThemeExtension<MonochromePalette> {
  const MonochromePalette({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.glassFill,
    required this.glassBorder,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.subtleFill,
    required this.skeletonBase,
    required this.skeletonHighlight,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color glassFill;
  final Color glassBorder;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color subtleFill;
  final Color skeletonBase;
  final Color skeletonHighlight;

  static const MonochromePalette light = MonochromePalette(
    canvas: AppColors.white,
    surface: AppColors.white,
    surfaceElevated: AppColors.white,
    glassFill: Color(0xCCFFFFFF),
    glassBorder: AppColors.lightGray,
    border: AppColors.lightGray,
    textPrimary: AppColors.nearBlack,
    textSecondary: AppColors.darkGray,
    textMuted: AppColors.mediumGray,
    accent: AppColors.black,
    onAccent: AppColors.white,
    subtleFill: AppColors.lightGray,
    skeletonBase: AppColors.lightGray,
    skeletonHighlight: AppColors.white,
  );

  static const MonochromePalette dark = MonochromePalette(
    canvas: AppColors.black,
    surface: AppColors.nearBlack,
    surfaceElevated: AppColors.charcoal,
    glassFill: Color(0xB3111111),
    glassBorder: AppColors.darkGray,
    border: AppColors.darkBorder,
    textPrimary: AppColors.white,
    textSecondary: AppColors.lightGray,
    textMuted: AppColors.mediumGray,
    accent: AppColors.white,
    onAccent: AppColors.black,
    subtleFill: AppColors.charcoal,
    skeletonBase: AppColors.charcoal,
    skeletonHighlight: AppColors.darkBorder,
  );

  @override
  MonochromePalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? glassFill,
    Color? glassBorder,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? onAccent,
    Color? subtleFill,
    Color? skeletonBase,
    Color? skeletonHighlight,
  }) {
    return MonochromePalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      glassFill: glassFill ?? this.glassFill,
      glassBorder: glassBorder ?? this.glassBorder,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      subtleFill: subtleFill ?? this.subtleFill,
      skeletonBase: skeletonBase ?? this.skeletonBase,
      skeletonHighlight: skeletonHighlight ?? this.skeletonHighlight,
    );
  }

  @override
  MonochromePalette lerp(
    covariant ThemeExtension<MonochromePalette>? other,
    double t,
  ) {
    if (other is! MonochromePalette) {
      return this;
    }
    return MonochromePalette(
      canvas: Color.lerp(canvas, other.canvas, t) ?? canvas,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceElevated:
          Color.lerp(surfaceElevated, other.surfaceElevated, t) ??
          surfaceElevated,
      glassFill: Color.lerp(glassFill, other.glassFill, t) ?? glassFill,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t) ?? glassBorder,
      border: Color.lerp(border, other.border, t) ?? border,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      onAccent: Color.lerp(onAccent, other.onAccent, t) ?? onAccent,
      subtleFill: Color.lerp(subtleFill, other.subtleFill, t) ?? subtleFill,
      skeletonBase:
          Color.lerp(skeletonBase, other.skeletonBase, t) ?? skeletonBase,
      skeletonHighlight:
          Color.lerp(skeletonHighlight, other.skeletonHighlight, t) ??
          skeletonHighlight,
    );
  }
}

class AppTheme {
  AppTheme._();

  static MonochromePalette paletteOf(BuildContext context) {
    final MonochromePalette? extension = Theme.of(
      context,
    ).extension<MonochromePalette>();
    if (extension != null) {
      return extension;
    }
    if (Theme.of(context).brightness == Brightness.dark) {
      return MonochromePalette.dark;
    }
    return MonochromePalette.light;
  }

  // Crisp 120ms monochrome press/hover/focus overlays for filled actions.
  static WidgetStateProperty<Color?> _filledOverlay(MonochromePalette palette) {
    return WidgetStateProperty.resolveWith<Color?>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return Colors.transparent;
      }
      if (states.contains(WidgetState.pressed)) {
        return palette.onAccent.withValues(alpha: 0.18);
      }
      if (states.contains(WidgetState.focused)) {
        return palette.onAccent.withValues(alpha: 0.12);
      }
      if (states.contains(WidgetState.hovered)) {
        return palette.onAccent.withValues(alpha: 0.08);
      }
      return null;
    });
  }

  // Crisp 120ms monochrome overlays for ghost (outlined / text / icon) actions.
  static WidgetStateProperty<Color?> _ghostOverlay(MonochromePalette palette) {
    return WidgetStateProperty.resolveWith<Color?>((Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return Colors.transparent;
      }
      if (states.contains(WidgetState.pressed)) {
        return palette.textPrimary.withValues(alpha: 0.14);
      }
      if (states.contains(WidgetState.focused)) {
        return palette.textPrimary.withValues(alpha: 0.10);
      }
      if (states.contains(WidgetState.hovered)) {
        return palette.textPrimary.withValues(alpha: 0.06);
      }
      return null;
    });
  }

  static const Duration _overlayDuration = Duration(milliseconds: 120);

  static ThemeData get light {
    return _buildTheme(
      brightness: Brightness.light,
      palette: MonochromePalette.light,
    );
  }

  static ThemeData get dark {
    return _buildTheme(
      brightness: Brightness.dark,
      palette: MonochromePalette.dark,
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required MonochromePalette palette,
  }) {
    final bool isDark = brightness == Brightness.dark;
    final ThemeData base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'PlusJakartaSans',
      fontFamilyFallback: const <String>['Roboto', 'Arial', 'sans-serif'],
      scaffoldBackgroundColor: palette.canvas,
      visualDensity: VisualDensity.standard,
      extensions: <ThemeExtension<dynamic>>[palette],
    );

    final TextTheme textTheme = base.textTheme.copyWith(
      displaySmall: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.0,
        height: 1.12,
        color: palette.textPrimary,
      ),
      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
        height: 1.15,
        color: palette.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        height: 1.2,
        color: palette.textPrimary,
      ),
      headlineSmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.25,
        color: palette.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        height: 1.3,
        color: palette.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
        height: 1.35,
        color: palette.textPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.35,
        color: palette.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: palette.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: palette.textPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.45,
        color: palette.textMuted,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
        color: palette.textPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: palette.textMuted,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4,
        color: palette.textMuted,
      ),
    );

    final ColorScheme colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: palette.onAccent,
      primaryContainer: palette.subtleFill,
      onPrimaryContainer: palette.textPrimary,
      secondary: palette.textSecondary,
      onSecondary: palette.onAccent,
      secondaryContainer: palette.subtleFill,
      onSecondaryContainer: palette.textPrimary,
      tertiary: palette.textMuted,
      onTertiary: palette.onAccent,
      tertiaryContainer: palette.subtleFill,
      onTertiaryContainer: palette.textPrimary,
      error: palette.textPrimary,
      onError: palette.onAccent,
      errorContainer: palette.subtleFill,
      onErrorContainer: palette.textPrimary,
      surface: palette.surfaceElevated,
      onSurface: palette.textPrimary,
      onSurfaceVariant: palette.textSecondary,
      outline: palette.border,
      outlineVariant: palette.textMuted,
      shadow: const Color(0x1A000000),
      scrim: const Color(0x99000000),
      inverseSurface: palette.accent,
      onInverseSurface: palette.onAccent,
      inversePrimary: palette.subtleFill,
      surfaceTint: Colors.transparent,
    );

    return base.copyWith(
      colorScheme: colorScheme,
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarThemeData(
        backgroundColor: palette.canvas,
        foregroundColor: palette.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: palette.textPrimary,
        ),
        iconTheme: IconThemeData(color: palette.textPrimary),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: isDark ? AppColors.nearBlack : AppColors.white,
        isDense: false,
        constraints: const BoxConstraints(minHeight: 48),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: palette.textMuted,
        ),
        labelStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: palette.textSecondary,
        ),
        floatingLabelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: palette.textPrimary,
        ),
        prefixIconColor: palette.textSecondary,
        suffixIconColor: palette.textSecondary,
        errorStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: palette.textPrimary,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: palette.accent, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: palette.textPrimary, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.input),
          borderSide: BorderSide(color: palette.textPrimary, width: 1.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.onAccent,
          disabledBackgroundColor: palette.border,
          disabledForegroundColor: palette.textMuted,
          elevation: 0,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ).copyWith(
          overlayColor: _filledOverlay(palette),
          animationDuration: _overlayDuration,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.onAccent,
          disabledBackgroundColor: palette.border,
          disabledForegroundColor: palette.textMuted,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ).copyWith(
          overlayColor: _filledOverlay(palette),
          animationDuration: _overlayDuration,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          disabledForegroundColor: palette.textMuted,
          side: BorderSide(color: palette.border),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ).copyWith(
          overlayColor: _ghostOverlay(palette),
          animationDuration: _overlayDuration,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.textPrimary,
          disabledForegroundColor: palette.textMuted,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ).copyWith(
          overlayColor: _ghostOverlay(palette),
          animationDuration: _overlayDuration,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: palette.textPrimary,
          disabledForegroundColor: palette.textMuted,
        ).copyWith(
          overlayColor: _ghostOverlay(palette),
          animationDuration: _overlayDuration,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) {
            return palette.onAccent;
          }
          return palette.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) {
            return palette.accent;
          }
          return palette.border;
        }),
        trackOutlineColor: WidgetStatePropertyAll<Color>(palette.border),
        overlayColor: _ghostOverlay(palette),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: BorderSide(color: palette.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.surface,
        selectedColor: palette.accent,
        disabledColor: palette.border,
        side: BorderSide(color: palette.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        labelStyle: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: palette.textSecondary,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: palette.onAccent,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        showCheckmark: false,
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.accent,
        linearTrackColor: palette.border,
        circularTrackColor: palette.border,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.accent,
        contentTextStyle: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: palette.onAccent,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        modalBarrierColor: Color(0x99000000),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.dialog),
          side: BorderSide(color: palette.border),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.horizontal(
            right: Radius.circular(AppRadii.card),
          ),
          side: BorderSide(color: palette.border),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.accent,
        foregroundColor: palette.onAccent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
        ),
      ),
      iconTheme: IconThemeData(color: palette.textSecondary, size: 22),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.accent,
        selectionColor: palette.textMuted.withValues(alpha: 0.25),
        selectionHandleColor: palette.accent,
      ),
    );
  }
}
