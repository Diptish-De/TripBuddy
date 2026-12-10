import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_palette.dart';
import 'app_typography.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme => _build(AppPalette.dark);
  static ThemeData get lightTheme => _build(AppPalette.light);

  static ThemeData _build(AppPalette p) {
    final brightness = p.isDark ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryPurple,
      brightness: brightness,
    ).copyWith(
      primary: AppColors.primaryPurple,
      onPrimary: Colors.white,
      secondary: AppColors.coral,
      onSecondary: Colors.white,
      surface: p.surface,
      onSurface: p.textPrimary,
      onSurfaceVariant: p.textSecondary,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surfaceAlt,
      surfaceContainerHighest: p.surfaceHigh,
      outline: p.border,
      outlineVariant: p.border,
      error: AppColors.error,
      onError: Colors.white,
    );

    final overlay = p.isDark
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: p.surface,
            systemNavigationBarIconBrightness: Brightness.light,
          )
        : SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: p.surface,
            systemNavigationBarIconBrightness: Brightness.dark,
          );

    final baseText = TextTheme(
      displayLarge: AppTypography.displayLarge,
      displayMedium: AppTypography.displayMedium,
      displaySmall: AppTypography.displaySmall,
      headlineLarge: AppTypography.headlineLarge,
      headlineMedium: AppTypography.headlineMedium,
      headlineSmall: AppTypography.headlineSmall,
      titleLarge: AppTypography.headlineMedium,
      titleMedium: AppTypography.labelLarge,
      titleSmall: AppTypography.labelMedium,
      bodyLarge: AppTypography.bodyLarge,
      bodyMedium: AppTypography.bodyMedium,
      bodySmall: AppTypography.bodySmall,
      labelLarge: AppTypography.labelLarge,
      labelMedium: AppTypography.labelMedium,
      labelSmall: AppTypography.labelSmall,
    ).apply(bodyColor: p.textPrimary, displayColor: p.textPrimary);

    OutlineInputBorder inputBorder(Color color, [double width = 1.2]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    final sheetColor = p.isDark ? p.surface : const Color(0xFFFFFAF4);
    final pillBorder = p.isDark ? p.border : const Color(0xFFD8CCE3);
    final toastColor = p.isDark ? AppColors.darkSurfaceHigh : AppColors.navy;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      textTheme: baseText,
      extensions: [p],
      splashFactory: InkSparkle.splashFactory,

      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: overlay,
        titleTextStyle: AppTypography.headlineSmall.copyWith(color: p.textPrimary),
        iconTheme: IconThemeData(color: p.textPrimary),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.isDark ? p.surface : const Color(0xFFFFFDF6),
        surfaceTintColor: Colors.transparent,
        indicatorColor: p.isDark ? AppColors.primaryPurple.withValues(alpha: 0.32) : const Color(0xFFE8E2FF),
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 0,
        height: 70,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? p.brand : p.textTertiary,
            size: 24,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppTypography.caption.copyWith(
            color: selected ? p.brand : p.textTertiary,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            letterSpacing: 0.1,
          );
        }),
      ),

      cardTheme: CardThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.cardBorder, width: 1.5),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.isDark ? p.surfaceAlt : const Color(0xFFFAFBFC),
        border: inputBorder(p.border),
        enabledBorder: inputBorder(p.border),
        focusedBorder: inputBorder(AppColors.primaryPurple, 1.8),
        errorBorder: inputBorder(AppColors.error),
        focusedErrorBorder: inputBorder(AppColors.error, 1.8),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: AppTypography.bodyMedium.copyWith(color: p.textTertiary),
        labelStyle: AppTypography.bodyMedium.copyWith(color: p.textSecondary),
        floatingLabelStyle: AppTypography.labelMedium.copyWith(color: p.brand),
        prefixIconColor: p.textTertiary,
        suffixIconColor: p.textTertiary,
        errorStyle: AppTypography.caption.copyWith(color: AppColors.error),
      ),

      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.primaryPurple,
        selectionColor: AppColors.primaryPurple.withValues(alpha: 0.3),
        selectionHandleColor: AppColors.primaryPurple,
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryPurple,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: AppTypography.labelLarge.copyWith(fontWeight: FontWeight.w700),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryPurple,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: AppTypography.labelLarge.copyWith(fontWeight: FontWeight.w700),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.brand,
          textStyle: AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          backgroundColor: p.surface,
          side: BorderSide(color: pillBorder, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: AppTypography.labelLarge.copyWith(fontWeight: FontWeight.w700),
        ),
      ),

      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: p.textPrimary),
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primaryPurple,
        foregroundColor: Colors.white,
        elevation: 2,
        highlightElevation: 4,
        extendedTextStyle: AppTypography.labelLarge.copyWith(fontWeight: FontWeight.w800),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: AppColors.coral,
        disabledColor: p.surfaceAlt,
        side: BorderSide(color: pillBorder, width: 1.5),
        labelStyle: AppTypography.labelSmall.copyWith(color: p.textSecondary),
        secondaryLabelStyle: AppTypography.labelSmall.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
        checkmarkColor: Colors.white,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        showCheckmark: false,
      ),

      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: BorderSide(color: p.textTertiary, width: 1.6),
        fillColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.primaryPurple : Colors.transparent),
        checkColor: const WidgetStatePropertyAll(Colors.white),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? Colors.white : p.textTertiary),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.primaryPurple : p.surfaceHigh),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),

      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: p.isDark ? p.surfaceAlt : const Color(0xFFE7DEF3),
          foregroundColor: p.textSecondary,
          selectedBackgroundColor: p.surface,
          selectedForegroundColor: p.isDark ? p.brand : const Color(0xFF4E40BF),
          side: BorderSide(color: p.isDark ? p.border : const Color(0xFFE7DEF3), width: 1.5),
          textStyle: AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),

      dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),

      listTileTheme: ListTileThemeData(
        iconColor: p.textSecondary,
        textColor: p.textPrimary,
        titleTextStyle: AppTypography.bodyLarge.copyWith(color: p.textPrimary),
        subtitleTextStyle: AppTypography.bodySmall.copyWith(color: p.textSecondary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: sheetColor,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: sheetColor,
        showDragHandle: false,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: sheetColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: AppTypography.headlineSmall.copyWith(color: p.textPrimary),
        contentTextStyle: AppTypography.bodyMedium.copyWith(color: p.textSecondary),
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.cardBorder, width: 1.5),
        ),
        textStyle: AppTypography.bodyMedium.copyWith(color: p.textPrimary),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: toastColor,
        contentTextStyle: AppTypography.bodyMedium.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
        actionTextColor: AppColors.sun,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.isDark ? p.border : Colors.white, width: 2),
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.primaryPurple,
        linearTrackColor: p.surfaceHigh,
        circularTrackColor: p.surfaceHigh,
      ),

      datePickerTheme: DatePickerThemeData(
        backgroundColor: sheetColor,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: AppColors.primaryPurple,
        headerForegroundColor: Colors.white,
        rangeSelectionBackgroundColor: AppColors.primaryPurple.withValues(alpha: 0.18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),

      timePickerTheme: TimePickerThemeData(
        backgroundColor: sheetColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),

      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: toastColor,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: AppTypography.caption.copyWith(color: Colors.white),
      ),
    );
  }
}
