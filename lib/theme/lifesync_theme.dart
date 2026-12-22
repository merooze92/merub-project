import 'package:flutter/material.dart';

extension LifeColors on BuildContext {
  ColorScheme get tones => Theme.of(this).colorScheme;
}

abstract final class LifeSyncSpacing {
  static const double page = 24;
  static const double card = 20;
  static const double section = 28;
}

abstract final class LifeSyncTheme {
  static final light = _build(false);
  static final dark = _build(true);
  static ThemeData _build(bool dark) {
    Color pair(int day, int night) => Color(dark ? night : day);
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xff00bfc1),
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: pair(0xff08757a, 0xff40e0d0),
      onPrimary: pair(0xffffffff, 0xff003c37),
      secondary: pair(0xff086069, 0xffa7f3e8),
      tertiary: pair(0xff95531e, 0xffffc794),
      primaryContainer: pair(0xffa7f3e8, 0xff103f41),
      onPrimaryContainer: pair(0xff064940, 0xffa7f3d0),
      secondaryContainer: pair(0xffcff7f5, 0xff0d363c),
      tertiaryContainer: pair(0xffffefdf, 0xff4a3126),
      surface: pair(0xffffffff, 0xff0e292e),
      surfaceContainerLowest: pair(0xfff0fdfa, 0xff091d20),
      surfaceContainerLow: pair(0xfff1faf8, 0xff193839),
      onSurface: pair(0xff173b3d, 0xffe6faf7),
      onSurfaceVariant: pair(0xff385d60, 0xffb4d8d6),
      outlineVariant: pair(0xffa3cecb, 0xff305051),
      error: pair(0xffad392f, 0xffffb4ab),
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      hoverColor: scheme.primary.withValues(alpha: .09),
      focusColor: scheme.primary.withValues(alpha: .16),
      splashColor: scheme.primary.withValues(alpha: .13),
    );
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(18));
    final overlay = WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.disabled)) return null;
      if (states.contains(WidgetState.focused)) {
        return scheme.primary.withValues(alpha: .18);
      }
      if (states.contains(WidgetState.hovered)) {
        return scheme.primary.withValues(alpha: .10);
      }
      return null;
    });
    const speed = Duration(milliseconds: 230);
    const turquoise = Color(0xff40e0d0);
    const selectedInk = Color(0xff003f43);
    return base.copyWith(
      sliderTheme: SliderThemeData(
          trackHeight: 6,
          activeTrackColor: scheme.primary,
          thumbColor: scheme.primary,
          overlayColor: turquoise.withValues(alpha: .20),
          inactiveTrackColor: scheme.outlineVariant),
      switchTheme: SwitchThemeData(
          trackColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? null
                  : states.contains(WidgetState.selected)
                      ? turquoise
                      : null),
          thumbColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) &&
                      !states.contains(WidgetState.disabled)
                  ? selectedInk
                  : null)),
      bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: scheme.surface,
          showDragHandle: true,
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)))),
      popupMenuTheme:
          PopupMenuThemeData(color: scheme.surface, shape: shape, elevation: 6),
      menuTheme: MenuThemeData(
          style: MenuStyle(
              backgroundColor: WidgetStatePropertyAll(scheme.surface),
              shape: WidgetStatePropertyAll(shape))),
      iconButtonTheme: IconButtonThemeData(
          style: ButtonStyle(overlayColor: overlay, animationDuration: speed)),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style:
              ElevatedButton.styleFrom(animationDuration: speed, shape: shape)),
      listTileTheme: ListTileThemeData(shape: shape, iconColor: scheme.primary),
      textTheme: base.textTheme.copyWith(
        headlineLarge: TextStyle(
          color: scheme.onSurface,
          fontSize: 34,
          height: 1.12,
          fontWeight: FontWeight.w700,
          letterSpacing: -1.1,
        ),
        headlineMedium: TextStyle(
          color: scheme.onSurface,
          fontSize: 28,
          height: 1.2,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.65,
        ),
        headlineSmall: TextStyle(
          color: scheme.onSurface,
          fontSize: 22,
          height: 1.25,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
        ),
        titleLarge: TextStyle(
          color: scheme.onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          color: scheme.onSurface,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: scheme.onSurface,
          fontSize: 15,
          height: 1.5,
        ),
        bodyMedium: TextStyle(
          color: scheme.onSurface,
          fontSize: 13,
          height: 1.45,
        ),
        bodySmall: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 11,
          height: 1.4,
        ),
        labelLarge: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface.withValues(alpha: .68),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        toolbarHeight: 72,
        iconTheme: IconThemeData(color: scheme.primary),
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface.withValues(alpha: dark ? .68 : .63),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface.withValues(alpha: dark ? .81 : .74),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
        hoverColor: scheme.primary.withValues(alpha: .055),
        border: WidgetStateInputBorder.resolveWith((states) {
          final focused = states.contains(WidgetState.focused);
          final hover = states.contains(WidgetState.hovered) &&
              !states.contains(WidgetState.disabled);
          return OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide(
                  color: states.contains(WidgetState.error)
                      ? scheme.error
                      : focused
                          ? scheme.primary
                          : hover
                              ? scheme.primary.withValues(alpha: .68)
                              : scheme.outlineVariant,
                  width: focused
                      ? 2
                      : hover
                          ? 1.4
                          : 1));
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          animationDuration: speed,
          elevation: 1,
          shadowColor: scheme.primary.withValues(alpha: .28),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          animationDuration: speed,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          side: BorderSide(color: scheme.outlineVariant),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          animationDuration: speed,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 74,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? selectedInk
                : scheme.onSurfaceVariant)),
        overlayColor: overlay,
        backgroundColor: scheme.surface.withValues(alpha: .91),
        surfaceTintColor: Colors.transparent,
        indicatorColor: turquoise,
        elevation: 8,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface.withValues(alpha: .73),
        indicatorColor: turquoise,
        selectedIconTheme: const IconThemeData(color: selectedInk),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
          fontSize: 11,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: scheme.surface,
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.primaryContainer,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        space: 1,
        thickness: 1,
      ),
    );
  }
}
