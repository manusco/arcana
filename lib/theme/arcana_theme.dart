import 'package:flutter/material.dart';

abstract final class ArcanaTheme {
  static const voidInk = Color(0xFF100D16);
  static const surface = Color(0xFF191423);
  static const raised = Color(0xFF241C30);
  static const line = Color(0xFF473955);
  static const parchment = Color(0xFFF7EACF);
  static const mist = Color(0xFFC9B9D2);
  static const gold = Color(0xFFEAC47E);
  static const accent = Color(0xFFBA95E1);
  static const success = Color(0xFFB7D7AE);
  static const danger = Color(0xFFEDAAA7);

  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: gold,
      onPrimary: voidInk,
      secondary: accent,
      onSecondary: voidInk,
      surface: surface,
      onSurface: parchment,
      onSurfaceVariant: mist,
      outline: line,
      error: danger,
      onError: voidInk,
    );
    final theme = ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: voidInk,
      useMaterial3: true,
      fontFamily: 'Roboto',
      fontFamilyFallback: const ['Arcana Symbols'],
    );
    final text = theme.textTheme;
    return theme.copyWith(
      textTheme: text.copyWith(
        displayLarge: text.displayLarge?.copyWith(
          fontFamily: 'Arcana Display',
          letterSpacing: 0.6,
        ),
        displaySmall: text.displaySmall?.copyWith(fontFamily: 'Arcana Display'),
        headlineMedium: text.headlineMedium?.copyWith(
          fontFamily: 'Arcana Display',
        ),
        headlineSmall: text.headlineSmall?.copyWith(
          fontFamily: 'Arcana Display',
        ),
        bodyLarge: text.bodyLarge?.copyWith(height: 1.48),
        bodyMedium: text.bodyMedium?.copyWith(height: 1.45),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: parchment,
          minimumSize: const Size(64, 48),
          side: const BorderSide(color: line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: voidInk,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: line),
        ),
      ),
      dividerTheme: const DividerThemeData(color: line),
      chipTheme: theme.chipTheme.copyWith(
        selectedColor: gold.withValues(alpha: 0.17),
        checkmarkColor: gold,
        side: const BorderSide(color: line),
      ),
    );
  }
}
