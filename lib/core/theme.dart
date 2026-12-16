import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// StreamX design tokens. Midnight-indigo surfaces, one violet→pink signature
/// gradient (used only for primary actions and the active state), and a red
/// reserved for "live".
class C {
  static const ink = Color(0xFF0B0D1A);
  static const panel = Color(0xFF151934);
  static const panel2 = Color(0xFF1E2347);
  static const line = Color(0xFF2A3062);
  static const text = Color(0xFFF2F3FA);
  static const muted = Color(0xFF9AA0C7);
  static const violet = Color(0xFF7C5CFF);
  static const pink = Color(0xFFFF4D9D);
  static const live = Color(0xFFFF3B4A);
  static const star = Color(0xFFFFC857);

  static const gradient = LinearGradient(
    colors: [violet, pink],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  final text = GoogleFonts.cairoTextTheme(base.textTheme).apply(
    bodyColor: C.text,
    displayColor: C.text,
  );
  return base.copyWith(
    scaffoldBackgroundColor: C.ink,
    canvasColor: C.ink,
    colorScheme: const ColorScheme.dark(
      primary: C.violet,
      onPrimary: Colors.white,
      secondary: C.pink,
      surface: C.panel,
      onSurface: C.text,
      error: C.live,
    ),
    textTheme: text,
    primaryTextTheme: text,
    dividerColor: C.line,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.panel,
      indicatorColor: C.violet.withAlpha(70),
      height: 66,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? C.text : C.muted),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => text.labelSmall!.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: s.contains(WidgetState.selected) ? C.text : C.muted,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: C.panel,
      hintStyle: const TextStyle(color: C.muted),
      labelStyle: const TextStyle(color: C.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: C.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: C.violet, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: C.live),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: C.live, width: 1.6),
      ),
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 4,
      activeTrackColor: C.pink,
      inactiveTrackColor: Color(0x55FFFFFF),
      thumbColor: Colors.white,
      overlayColor: Color(0x33FF4D9D),
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.panel2,
      contentTextStyle: text.bodyMedium,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: C.panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: C.pink),
  );
}
