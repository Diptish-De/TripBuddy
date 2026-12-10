import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Brightness-dependent colors. Read with `context.palette`.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final bool isDark;
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceHigh;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  /// Accent color for text/icons that needs to stay readable on [surface].
  final Color brand;

  /// Outline color for "sticker" cards.
  final Color ink;

  /// Solid offset shadow under cards (the design's `0 5px 0` look).
  final Color shadow;

  /// Background dots on pages.
  final Color dots;

  const AppPalette({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceHigh,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.brand,
    required this.ink,
    required this.shadow,
    required this.dots,
  });

  static const dark = AppPalette(
    isDark: true,
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceAlt: AppColors.darkSurfaceAlt,
    surfaceHigh: AppColors.darkSurfaceHigh,
    border: Color(0x26FFFFFF),
    textPrimary: Color(0xFFF4F1FF),
    textSecondary: Color(0xFFB4AECB),
    textTertiary: Color(0xFF7D7898),
    brand: Color(0xFFA99CFF),
    ink: Color(0xFF5A5584),
    shadow: Color(0xFF0C0B1A),
    dots: Color(0x14FFD166),
  );

  static const light = AppPalette(
    isDark: false,
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceAlt: AppColors.lightSurfaceAlt,
    surfaceHigh: AppColors.lightSurfaceHigh,
    border: Color(0xFFE7E0F0),
    textPrimary: AppColors.navy,
    textSecondary: Color(0xFF746F82),
    textTertiary: Color(0xFF9D98AB),
    brand: AppColors.primaryPurple,
    ink: AppColors.ink,
    shadow: Color(0xFFDCD3EA),
    dots: Color(0x55F2C94C),
  );

  /// Soft border used on cards (ink at low opacity).
  Color get cardBorder => isDark ? border : const Color(0x2E3A3654);

  /// A pastel tile color that also works in dark mode.
  Color tile(Color pastel) => isDark ? Color.lerp(pastel, surface, 0.86)! : pastel;

  @override
  AppPalette copyWith({
    bool? isDark,
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? surfaceHigh,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? brand,
    Color? ink,
    Color? shadow,
    Color? dots,
  }) {
    return AppPalette(
      isDark: isDark ?? this.isDark,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      brand: brand ?? this.brand,
      ink: ink ?? this.ink,
      shadow: shadow ?? this.shadow,
      dots: dots ?? this.dots,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      isDark: t < 0.5 ? isDark : other.isDark,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      dots: Color.lerp(dots, other.dots, t)!,
    );
  }
}

extension PaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
