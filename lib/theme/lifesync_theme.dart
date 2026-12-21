import 'package:flutter/material.dart';

abstract final class LifeSyncPalette {
  static const forest = Color(0xFF183D32);
  static const forestLight = Color(0xFF285846);
  static const leaf = Color(0xFF6D9A74);
  static const gold = Color(0xFFC19A54);
  static const ink = Color(0xFF1F2C25);
  static const muted = Color(0xFF718078);
  static const canvas = Color(0xFFF4F6F2);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFE6EAE3);
  static const paleGreen = Color(0xFFEAF1E9);
  static const paleGold = Color(0xFFF6F0E3);
}

abstract final class LifeSyncSpacing {
  static const double page = 24;
  static const double card = 20;
  static const double section = 28;
}

abstract final class LifeSyncTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: LifeSyncPalette.forest,
      brightness: Brightness.light,
      primary: LifeSyncPalette.forest,
      secondary: LifeSyncPalette.gold,
      surface: LifeSyncPalette.surface,
      error: const Color(0xFFB4483E),
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: LifeSyncPalette.canvas,
      visualDensity: VisualDensity.standard,
    );

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        headlineLarge: const TextStyle(
          color: LifeSyncPalette.ink,
          fontSize: 34,
          height: 1.12,
          fontWeight: FontWeight.w700,
          letterSpacing: -1.1,
        ),
        headlineMedium: const TextStyle(
          color: LifeSyncPalette.ink,
          fontSize: 28,
          height: 1.2,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.65,
        ),
        headlineSmall: const TextStyle(
          color: LifeSyncPalette.ink,
          fontSize: 22,
          height: 1.25,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
        ),
        titleLarge: const TextStyle(
          color: LifeSyncPalette.ink,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: const TextStyle(
          color: LifeSyncPalette.ink,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: const TextStyle(
          color: LifeSyncPalette.ink,
          fontSize: 15,
          height: 1.5,
        ),
        bodyMedium: const TextStyle(
          color: LifeSyncPalette.ink,
          fontSize: 13,
          height: 1.45,
        ),
        bodySmall: const TextStyle(
          color: LifeSyncPalette.muted,
          fontSize: 11,
          height: 1.4,
        ),
        labelLarge: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: LifeSyncPalette.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        toolbarHeight: 72,
        iconTheme: IconThemeData(color: LifeSyncPalette.forest),
        titleTextStyle: TextStyle(
          color: LifeSyncPalette.ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: LifeSyncPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: LifeSyncPalette.line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: LifeSyncPalette.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: const TextStyle(color: LifeSyncPalette.muted, fontSize: 13),
        labelStyle: const TextStyle(color: LifeSyncPalette.muted, fontSize: 13),
        prefixIconColor: LifeSyncPalette.muted,
        suffixIconColor: LifeSyncPalette.muted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: LifeSyncPalette.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: LifeSyncPalette.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              const BorderSide(color: LifeSyncPalette.forest, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          side: const BorderSide(color: LifeSyncPalette.line),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: LifeSyncPalette.forest,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 74,
        backgroundColor: LifeSyncPalette.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: LifeSyncPalette.paleGreen,
        elevation: 8,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? LifeSyncPalette.forest : LifeSyncPalette.muted,
          );
        }),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: LifeSyncPalette.surface,
        indicatorColor: LifeSyncPalette.paleGreen,
        selectedIconTheme: IconThemeData(color: LifeSyncPalette.forest),
        unselectedIconTheme: IconThemeData(color: LifeSyncPalette.muted),
        selectedLabelTextStyle: TextStyle(
          color: LifeSyncPalette.forest,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: LifeSyncPalette.muted,
          fontWeight: FontWeight.w500,
          fontSize: 11,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: LifeSyncPalette.surface,
        selectedColor: LifeSyncPalette.paleGreen,
        side: const BorderSide(color: LifeSyncPalette.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: LifeSyncPalette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: LifeSyncPalette.line),
        ),
        titleTextStyle: const TextStyle(
          color: LifeSyncPalette.ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: LifeSyncPalette.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: LifeSyncPalette.forest,
        linearTrackColor: LifeSyncPalette.paleGreen,
      ),
      dividerTheme: const DividerThemeData(
        color: LifeSyncPalette.line,
        space: 1,
        thickness: 1,
      ),
    );
  }
}
