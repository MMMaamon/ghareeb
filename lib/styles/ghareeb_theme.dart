import 'package:flutter/material.dart';

import 'palette.dart';

const _fontFallbacks = [
  'Arabic',
  'Punctuation',
  'GlobalLatin',
  // Full fonts first, so a word never mixes two copies once they arrive.
  'Han',
  'Hangul',
  'LanguageHan',
  'LanguageHangul',
];

ThemeData ghareebTheme(bool dark, {AppPalette palette = AppPalette.violet}) {
  final colors = palette.scheme(dark);
  RoundedRectangleBorder round(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: colors.outlineVariant),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    scaffoldBackgroundColor: palette.backdrop(dark),
    fontFamily: 'Roboto',
    fontFamilyFallback: _fontFallbacks,
    dividerColor: colors.outlineVariant,
    focusColor: colors.primary.withValues(alpha: .14),
    hoverColor: colors.primary.withValues(alpha: .06),
    splashFactory: InkRipple.splashFactory,
    textTheme: const TextTheme(
      bodyMedium: TextStyle(fontSize: 15, height: 1.55),
      bodyLarge: TextStyle(fontSize: 16, height: 1.55),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        height: 1.5,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.5,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colors.surface,
      selectedColor: colors.primaryContainer,
      side: BorderSide(color: colors.outlineVariant),
      shape: const StadiumBorder(),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: round(14),
        minimumSize: const Size(48, 48),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colors.outlineVariant,
      space: 1,
      thickness: 1,
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 450),
      decoration: BoxDecoration(
        color: colors.onSurface,
        borderRadius: BorderRadius.circular(9),
      ),
      textStyle: TextStyle(
        color: colors.surface,
        fontFamily: 'Roboto',
        fontFamilyFallback: _fontFallbacks,
        fontSize: 13,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.onSurface,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        fontFamilyFallback: _fontFallbacks,
        color: colors.onSurface,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: round(16),
        minimumSize: const Size(64, 48),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          fontFamily: 'Roboto',
          fontFamilyFallback: _fontFallbacks,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: round(16),
        minimumSize: const Size(56, 48),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      prefixIconColor: colors.onSurfaceVariant,
      hintStyle: TextStyle(
        color: colors.onSurfaceVariant,
        fontWeight: FontWeight.w400,
        fontSize: 15,
      ),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 1.6),
      ),
      errorBorder: border.copyWith(borderSide: BorderSide(color: colors.error)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: colors.primary,
      linearTrackColor: colors.surfaceContainerHighest,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surface,
      shape: round(26),
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: round(16),
      elevation: 5,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: round(14),
    ),
  );
}
