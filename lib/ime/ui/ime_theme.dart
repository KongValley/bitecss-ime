import 'package:flutter/material.dart';

import '../../shared/ime_palette.dart';

/// Design tokens for the keyboard surface.
///
/// The look is soft-minimal: a quiet neutral backdrop, raised white (or
/// graphite in dark mode) character caps with a wide radius and a soft
/// shadow, flat tinted function caps, and one saturated blue accent reserved
/// for the primary action and active states.
@immutable
class ImeKeyboardTheme {
  const ImeKeyboardTheme({
    required this.backdrop,
    required this.toolbarBg,
    required this.keyBg,
    required this.keyPressedBg,
    required this.functionKeyBg,
    required this.functionKeyPressedBg,
    required this.accentKeyBg,
    required this.accentKeyPressedBg,
    required this.accentKeyFg,
    required this.keyFg,
    required this.secondaryFg,
    required this.divider,
    required this.candidatePrimaryBg,
    required this.candidatePrimaryFg,
    required this.previewBg,
    required this.previewFg,
    required this.keyShadow,
    required this.keyBorder,
    required this.keyPressedBorder,
    required this.keyRipple,
    required this.functionKeyBorder,
    required this.functionKeyPressedBorder,
    required this.functionKeyRipple,
    required this.accentKeyBorder,
    required this.accentKeyRipple,
    required this.accentKeyGlow,
    required this.hintFg,
    required this.chipBg,
    required this.chipBorder,
    required this.popupBg,
    required this.popupPillBg,
    required this.popupBorder,
    required this.popupShadow,
    required this.previewBorder,
    required this.previewShadow,
    required this.dangerFg,
    required this.dangerBg,
    required this.scrim,
  });

  /// Corner radius of character and function caps.
  static const double keyRadius = 12;

  /// Corner radius of the accent action cap.
  static const double accentKeyRadius = 14;

  /// Corner radius of candidates, chips and toolbar buttons.
  static const double chipRadius = 12;

  /// Corner radius of the floating clipboard card.
  static const double popupRadius = 24;

  /// Corner radius of the key preview bubble.
  static const double previewRadius = 16;

  /// Height of the candidate bar / idle toolbar row.
  static const double toolbarHeight = 48;

  final Color backdrop;
  final Color toolbarBg;
  final Color keyBg;
  final Color keyPressedBg;
  final Color functionKeyBg;
  final Color functionKeyPressedBg;
  final Color accentKeyBg;
  final Color accentKeyPressedBg;
  final Color accentKeyFg;
  final Color keyFg;
  final Color secondaryFg;
  final Color divider;
  final Color candidatePrimaryBg;
  final Color candidatePrimaryFg;
  final Color previewBg;
  final Color previewFg;
  final Color keyShadow;

  /// Hairline outline drawn around a character key cap.
  final Color keyBorder;

  /// Highlighted outline when a character key cap is pressed.
  final Color keyPressedBorder;

  /// Radial touch glow drawn inside a pressed character key.
  final Color keyRipple;

  /// Outline for function keys (Shift, backspace, `?123`, ...).
  final Color functionKeyBorder;

  /// Outline when a function key is pressed.
  final Color functionKeyPressedBorder;

  /// Radial touch glow drawn inside a pressed function key.
  final Color functionKeyRipple;

  /// Outline for the accent action key.
  final Color accentKeyBorder;

  /// Radial touch glow drawn inside the pressed accent key.
  final Color accentKeyRipple;

  /// Coloured drop shadow under the accent key.
  final Color accentKeyGlow;

  /// Corner hint digits (`1`-`0`) on the top QWER row and 9-key caps.
  final Color hintFg;

  /// Pinyin segmentation capsule fill.
  final Color chipBg;

  /// Pinyin segmentation capsule outline.
  final Color chipBorder;

  /// Floating clipboard / phrases card fill.
  final Color popupBg;

  /// Neutral pill fill inside the floating card.
  final Color popupPillBg;

  /// Floating card outline.
  final Color popupBorder;

  /// Floating card elevation shadow.
  final Color popupShadow;

  /// Key preview bubble outline.
  final Color previewBorder;

  /// Key preview bubble elevation shadow.
  final Color previewShadow;

  /// Destructive inline action colour.
  final Color dangerFg;

  /// Destructive inline action fill.
  final Color dangerBg;

  /// Dim layer behind the floating clipboard card.
  final Color scrim;

  static const light = ImeKeyboardTheme(
    backdrop: kImeLightBackdrop,
    toolbarBg: kImeLightBackdrop,
    keyBg: kImeLightSurface,
    keyPressedBg: Color(0xFFDCE8FF),
    functionKeyBg: kImeLightSurfaceMuted,
    functionKeyPressedBg: Color(0xFFCDD5E3),
    accentKeyBg: kImeLightAccent,
    accentKeyPressedBg: kImeLightAccentPressed,
    accentKeyFg: kImeLightOnAccent,
    keyFg: kImeLightText,
    secondaryFg: kImeLightTextSecondary,
    divider: kImeLightBorder,
    candidatePrimaryBg: kImeLightAccentSoft,
    candidatePrimaryFg: kImeLightOnAccentSoft,
    previewBg: kImeLightSurface,
    previewFg: kImeLightText,
    keyShadow: Color(0x1F0F172A),
    keyBorder: Color(0x0F0F172A),
    keyPressedBorder: Color(0x662F6FED),
    keyRipple: Color(0x1F2F6FED),
    functionKeyBorder: Color(0x00000000),
    functionKeyPressedBorder: Color(0x00000000),
    functionKeyRipple: Color(0x140F172A),
    accentKeyBorder: Color(0x00000000),
    accentKeyRipple: Color(0x33FFFFFF),
    accentKeyGlow: Color(0x592F6FED),
    hintFg: Color(0xFF8A94A6),
    chipBg: kImeLightAccentSoft,
    chipBorder: Color(0x382F6FED),
    popupBg: kImeLightSurface,
    popupPillBg: Color(0xFFF1F4F9),
    popupBorder: kImeLightBorder,
    popupShadow: Color(0x33101828),
    previewBorder: Color(0x382F6FED),
    previewShadow: Color(0x33101828),
    dangerFg: kImeLightDanger,
    dangerBg: kImeLightDangerSoft,
    scrim: Color(0x52101828),
  );

  static const dark = ImeKeyboardTheme(
    backdrop: kImeDarkBackdrop,
    toolbarBg: kImeDarkBackdrop,
    keyBg: kImeDarkSurface,
    keyPressedBg: Color(0xFF2C4A80),
    functionKeyBg: kImeDarkSurfaceMuted,
    functionKeyPressedBg: Color(0xFF2B313D),
    accentKeyBg: kImeDarkAccent,
    accentKeyPressedBg: kImeDarkAccentPressed,
    accentKeyFg: kImeDarkOnAccent,
    keyFg: kImeDarkText,
    secondaryFg: kImeDarkTextSecondary,
    divider: kImeDarkBorder,
    candidatePrimaryBg: kImeDarkAccentSoft,
    candidatePrimaryFg: kImeDarkOnAccentSoft,
    previewBg: Color(0xFF3A4252),
    previewFg: Color(0xFFFFFFFF),
    keyShadow: Color(0x73000000),
    keyBorder: Color(0x14FFFFFF),
    keyPressedBorder: Color(0x995B8DEF),
    keyRipple: Color(0x335B8DEF),
    functionKeyBorder: Color(0x00000000),
    functionKeyPressedBorder: Color(0x00000000),
    functionKeyRipple: Color(0x1FFFFFFF),
    accentKeyBorder: Color(0x00000000),
    accentKeyRipple: Color(0x3306101F),
    accentKeyGlow: Color(0x665B8DEF),
    hintFg: Color(0xFF717B8C),
    chipBg: kImeDarkAccentSoft,
    chipBorder: Color(0x595B8DEF),
    popupBg: Color(0xFF1B1F27),
    popupPillBg: kImeDarkSurfaceMuted,
    popupBorder: kImeDarkBorder,
    popupShadow: Color(0x99000000),
    previewBorder: Color(0x4D5B8DEF),
    previewShadow: Color(0x99000000),
    dangerFg: kImeDarkDanger,
    dangerBg: kImeDarkDangerSoft,
    scrim: Color(0x73000000),
  );
}
