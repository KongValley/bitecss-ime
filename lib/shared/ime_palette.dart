import 'package:flutter/material.dart';

// Light palette
const Color kImeLightAccent = Color(0xFF2F6FED);
const Color kImeLightAccentPressed = Color(0xFF1F56C8);
const Color kImeLightOnAccent = Color(0xFFFFFFFF);
const Color kImeLightAccentSoft = Color(0xFFE1EBFF);
const Color kImeLightOnAccentSoft = Color(0xFF1D4FD8);
const Color kImeLightBackdrop = Color(0xFFEEF1F6);
const Color kImeLightSurface = Color(0xFFFFFFFF);
const Color kImeLightSurfaceMuted = Color(0xFFE3E8F0);
const Color kImeLightBorder = Color(0x140F172A);
const Color kImeLightText = Color(0xFF111827);
const Color kImeLightTextSecondary = Color(0xFF5B6678);
const Color kImeLightDanger = Color(0xFFE5484D);
const Color kImeLightDangerSoft = Color(0x1AE5484D);
const Color kImeLightSuccess = Color(0xFF2E9E5B);

// Dark palette
const Color kImeDarkAccent = Color(0xFF5B8DEF);
const Color kImeDarkAccentPressed = Color(0xFF3F73DC);
const Color kImeDarkOnAccent = Color(0xFF06101F);
const Color kImeDarkAccentSoft = Color(0xFF1B2E52);
const Color kImeDarkOnAccentSoft = Color(0xFFA9C7FF);
const Color kImeDarkBackdrop = Color(0xFF0E1014);
const Color kImeDarkSurface = Color(0xFF262B35);
const Color kImeDarkSurfaceMuted = Color(0xFF1A1E26);
const Color kImeDarkBorder = Color(0x14FFFFFF);
const Color kImeDarkText = Color(0xFFF3F5F9);
const Color kImeDarkTextSecondary = Color(0xFF9AA4B5);
const Color kImeDarkDanger = Color(0xFFFF8A80);
const Color kImeDarkDangerSoft = Color(0x26FF5252);
const Color kImeDarkSuccess = Color(0xFF4CC38A);

/// Brand palette shared by the keyboard surface and the companion settings app
/// so both read as one product: soft neutral surfaces and a single blue accent.
@immutable
class ImePalette {
  const ImePalette({
    required this.accent,
    required this.accentPressed,
    required this.onAccent,
    required this.accentSoft,
    required this.onAccentSoft,
    required this.backdrop,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.text,
    required this.textSecondary,
    required this.danger,
    required this.dangerSoft,
    required this.success,
  });

  /// Saturated blue reserved for the primary action and active states.
  final Color accent;
  final Color accentPressed;
  final Color onAccent;

  /// Tinted fill behind selected chips, active toolbar buttons and pills.
  final Color accentSoft;
  final Color onAccentSoft;

  /// Page / keyboard body.
  final Color backdrop;

  /// Raised cards and character key caps.
  final Color surface;

  /// Flat secondary fills (function keys, pills, input fields).
  final Color surfaceMuted;

  /// Hairline outline colour.
  final Color border;

  final Color text;
  final Color textSecondary;
  final Color danger;
  final Color dangerSoft;
  final Color success;

  static const light = ImePalette(
    accent: kImeLightAccent,
    accentPressed: kImeLightAccentPressed,
    onAccent: kImeLightOnAccent,
    accentSoft: kImeLightAccentSoft,
    onAccentSoft: kImeLightOnAccentSoft,
    backdrop: kImeLightBackdrop,
    surface: kImeLightSurface,
    surfaceMuted: kImeLightSurfaceMuted,
    border: kImeLightBorder,
    text: kImeLightText,
    textSecondary: kImeLightTextSecondary,
    danger: kImeLightDanger,
    dangerSoft: kImeLightDangerSoft,
    success: kImeLightSuccess,
  );

  static const dark = ImePalette(
    accent: kImeDarkAccent,
    accentPressed: kImeDarkAccentPressed,
    onAccent: kImeDarkOnAccent,
    accentSoft: kImeDarkAccentSoft,
    onAccentSoft: kImeDarkOnAccentSoft,
    backdrop: kImeDarkBackdrop,
    surface: kImeDarkSurface,
    surfaceMuted: kImeDarkSurfaceMuted,
    border: kImeDarkBorder,
    text: kImeDarkText,
    textSecondary: kImeDarkTextSecondary,
    danger: kImeDarkDanger,
    dangerSoft: kImeDarkDangerSoft,
    success: kImeDarkSuccess,
  );

  static ImePalette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}
