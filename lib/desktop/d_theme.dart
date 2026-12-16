
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Desktop design tokens.
///
/// Product surface (Operate mode): a cool neutral shell with a darker second
/// layer for the sidebar, one warm amber accent that only marks the primary
/// action, the current selection and focus, and red reserved for "live".
/// Every text/background pair below is >= 4.5:1.
class D {
  // surfaces
  static const canvas = Color(0xFF12141A);
  static const side = Color(0xFF0D0F14);
  static const elev = Color(0xFF1B1E27);
  static const elev2 = Color(0xFF242834);
  static const line = Color(0xFF2E3340);
  // text
  static const text = Color(0xFFEEF0F5);
  static const muted = Color(0xFFA3A9B8);
  static const faint = Color(0xFF7D8394);
  // roles
  static const accent = Color(0xFFFFB547);
  static const onAccent = Color(0xFF1A1204);
  static const live = Color(0xFFFF5A5F);
  static const star = Color(0xFFFFC857);

  // spacing scale (4-based)
  static const double s4 = 4, s8 = 8, s12 = 12, s16 = 16, s24 = 24, s32 = 32, s48 = 48;

  // fixed type scale (~1.2 steps); light-on-dark gets a little extra leading
  static const double fCaption = 12, fLabel = 13, fBody = 15, fLead = 18, fTitle = 22, fHead = 28, fDisplay = 36;

  static const tabular = [FontFeature.tabularFigures()];

  static TextStyle caption({Color color = muted, FontWeight w = FontWeight.w500}) =>
      TextStyle(fontSize: fCaption, height: 1.4, color: color, fontWeight: w);
  static TextStyle label({Color color = text, FontWeight w = FontWeight.w700}) =>
      TextStyle(fontSize: fLabel, height: 1.35, color: color, fontWeight: w);
  static TextStyle body({Color color = text, FontWeight w = FontWeight.w500}) =>
      TextStyle(fontSize: fBody, height: 1.6, color: color, fontWeight: w);
  static TextStyle lead({Color color = text}) =>
      TextStyle(fontSize: fLead, height: 1.45, color: color, fontWeight: FontWeight.w700);
  static TextStyle title({Color color = text}) =>
      TextStyle(fontSize: fTitle, height: 1.3, color: color, fontWeight: FontWeight.w800);
  static TextStyle head({Color color = text}) =>
      TextStyle(fontSize: fHead, height: 1.25, color: color, fontWeight: FontWeight.w800);
  static TextStyle display({Color color = text}) =>
      TextStyle(fontSize: fDisplay, height: 1.2, color: color, fontWeight: FontWeight.w800);
}

/// Respects the OS "reduce motion" setting.
Duration dur(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: ms);

ThemeData buildDeskTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  final text = GoogleFonts.cairoTextTheme(base.textTheme).apply(bodyColor: D.text, displayColor: D.text);
  return base.copyWith(
    scaffoldBackgroundColor: D.canvas,
    canvasColor: D.canvas,
    colorScheme: const ColorScheme.dark(
      primary: D.accent,
      onPrimary: D.onAccent,
      secondary: D.accent,
      surface: D.elev,
      onSurface: D.text,
      error: D.live,
    ),
    textTheme: text,
    primaryTextTheme: text,
    dividerColor: D.line,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    scrollbarTheme: ScrollbarThemeData(
      thickness: WidgetStateProperty.all(8),
      radius: const Radius.circular(8),
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.hovered) ? D.faint : D.line,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 450),
      decoration: BoxDecoration(color: D.elev2, borderRadius: BorderRadius.circular(8), border: Border.all(color: D.line)),
      textStyle: D.caption(color: D.text),
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 4,
      activeTrackColor: D.accent,
      inactiveTrackColor: Color(0x55FFFFFF),
      thumbColor: D.accent,
      overlayColor: Color(0x22FFB547),
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      width: 420,
      backgroundColor: D.elev2,
      contentTextStyle: D.body(),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: D.elev2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: const BorderSide(color: D.line)),
      textStyle: D.body(),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: D.accent),
  );
}

InputDecoration dField({String? label, String? hint, IconData? icon, Widget? suffix, bool dense = false}) {
  OutlineInputBorder b(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: D.body(color: D.muted),
    hintStyle: D.body(color: D.faint),
    prefixIcon: icon == null ? null : Icon(icon, size: 20, color: D.muted),
    suffixIcon: suffix,
    filled: true,
    fillColor: D.elev,
    isDense: dense,
    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: dense ? 12 : 16),
    border: b(D.line),
    enabledBorder: b(D.line),
    focusedBorder: b(D.accent, 1.6),
    errorBorder: b(D.live),
    focusedErrorBorder: b(D.live, 1.6),
  );
}
