import 'package:flutter/material.dart';

import '../../shared/ime_palette.dart';
import '../../shared/ime_settings.dart';

/// Design tokens for the keyboard surface across skins and brightness modes.
///
/// The classic skin is soft-minimal (quiet neutral backdrop, raised rounded
/// caps with a soft shadow, flat tinted function caps, and a blue accent).
/// The pixel skin switches to 8-bit retro geometry: sharp 0-radius caps,
/// chunky 2px pixel outlines, 2px inner bevel highlights/shades, a hard
/// zero-blur drop ledge, subtle dot-matrix backdrop texture, and monospace
/// key typography.
@immutable
class ImeKeyboardTheme {
  const ImeKeyboardTheme({
    this.skin = ImeSkin.classic,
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
    this.keyBorderRadius = keyRadius,
    this.accentKeyBorderRadius = accentKeyRadius,
    this.chipBorderRadius = chipRadius,
    this.popupBorderRadius = popupRadius,
    this.previewBorderRadius = previewRadius,
    this.keyBorderWidth = 1.0,
    this.hardKeyShadow = false,
    this.keyHighlight = Colors.transparent,
    this.keyShade = Colors.transparent,
    this.functionKeyHighlight = Colors.transparent,
    this.functionKeyShade = Colors.transparent,
    this.accentKeyHighlight = Colors.transparent,
    this.accentKeyShade = Colors.transparent,
    this.backdropPattern = Colors.transparent,
    this.keyFontFamily,
  });

  /// Default corner radius of character and function caps (classic skin).
  static const double keyRadius = 12;

  /// Default corner radius of the accent action cap (classic skin).
  static const double accentKeyRadius = 14;

  /// Default corner radius of candidates, chips and toolbar buttons (classic).
  static const double chipRadius = 12;

  /// Default corner radius of the floating clipboard card (classic skin).
  static const double popupRadius = 24;

  /// Default corner radius of the key preview bubble (classic skin).
  static const double previewRadius = 16;

  /// Height of the candidate bar / idle toolbar row.
  static const double toolbarHeight = 48;

  final ImeSkin skin;

  bool get isPixel => skin == ImeSkin.pixel;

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

  /// Outline drawn around a character key cap.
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

  /// Per-skin radii & geometry tokens.
  final double keyBorderRadius;
  final double accentKeyBorderRadius;
  final double chipBorderRadius;
  final double popupBorderRadius;
  final double previewBorderRadius;
  final double keyBorderWidth;

  /// When true, key caps use a crisp zero-blur hard drop ledge instead of a
  /// diffused elevation shadow.
  final bool hardKeyShadow;

  /// Inner top/left highlight and bottom/right shade for pixel-bevel caps.
  final Color keyHighlight;
  final Color keyShade;
  final Color functionKeyHighlight;
  final Color functionKeyShade;
  final Color accentKeyHighlight;
  final Color accentKeyShade;

  /// Optional subtle dot-matrix pattern drawn across the keyboard backdrop.
  final Color backdropPattern;

  /// Optional font family applied to key labels (e.g. `'monospace'` for pixel).
  final String? keyFontFamily;

  static ImeKeyboardTheme resolve({
    required ImeSkin skin,
    required bool isDark,
  }) {
    return switch (skin) {
      ImeSkin.classic => isDark ? dark : light,
      ImeSkin.pixel => isDark ? pixelDark : pixelLight,
    };
  }

  static const light = ImeKeyboardTheme(
    skin: ImeSkin.classic,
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
    skin: ImeSkin.classic,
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

  /// Retro handheld / Famicom light pixel skin: warm cartridge ivory caps,
  /// charcoal 2px outlines, 3D pixel bevels, and vermilion arcade accent.
  static const pixelLight = ImeKeyboardTheme(
    skin: ImeSkin.pixel,
    backdrop: Color(0xFFDAD3BD),
    toolbarBg: Color(0xFFCEC6AE),
    keyBg: Color(0xFFFAF6E8),
    keyPressedBg: Color(0xFFF6D9CF),
    functionKeyBg: Color(0xFFC4BCA3),
    functionKeyPressedBg: Color(0xFFB0A78B),
    accentKeyBg: Color(0xFFCC3F2E),
    accentKeyPressedBg: Color(0xFFA82D1F),
    accentKeyFg: Color(0xFFFFFDF7),
    keyFg: Color(0xFF1F1D26),
    secondaryFg: Color(0xFF565146),
    divider: Color(0x55232129),
    candidatePrimaryBg: Color(0xFFF7DCD4),
    candidatePrimaryFg: Color(0xFFA82D1F),
    previewBg: Color(0xFFFFFBF0),
    previewFg: Color(0xFF1F1D26),
    keyShadow: Color(0xFF232129),
    keyBorder: Color(0xFF232129),
    keyPressedBorder: Color(0xFFCC3F2E),
    keyRipple: Color(0x00000000),
    functionKeyBorder: Color(0xFF232129),
    functionKeyPressedBorder: Color(0xFF232129),
    functionKeyRipple: Color(0x00000000),
    accentKeyBorder: Color(0xFF232129),
    accentKeyRipple: Color(0x00000000),
    accentKeyGlow: Color(0xFF232129),
    hintFg: Color(0xFF766F5F),
    chipBg: Color(0xFFF7DCD4),
    chipBorder: Color(0xFF232129),
    popupBg: Color(0xFFF5EFE0),
    popupPillBg: Color(0xFFE3DCC7),
    popupBorder: Color(0xFF232129),
    popupShadow: Color(0xFF232129),
    previewBorder: Color(0xFF232129),
    previewShadow: Color(0xFF232129),
    dangerFg: Color(0xFFC53028),
    dangerBg: Color(0x26CC3F2E),
    scrim: Color(0x661F1D26),
    keyBorderRadius: 0,
    accentKeyBorderRadius: 0,
    chipBorderRadius: 0,
    popupBorderRadius: 0,
    previewBorderRadius: 0,
    keyBorderWidth: 1.8,
    hardKeyShadow: true,
    keyHighlight: Color(0xFFFFFFFF),
    keyShade: Color(0xFFDDD5BC),
    functionKeyHighlight: Color(0xFFDBD4BF),
    functionKeyShade: Color(0xFF9F967B),
    accentKeyHighlight: Color(0xFFEA6A5A),
    accentKeyShade: Color(0xFF8F2215),
    backdropPattern: Color(0x16232129),
    keyFontFamily: 'DepartureMono',
  );

  /// Midnight 8-bit arcade / CRT dark pixel skin: deep indigo cabinet,
  /// chunky slate caps, crisp black pixel ink borders, and neon emerald accent.
  static const pixelDark = ImeKeyboardTheme(
    skin: ImeSkin.pixel,
    backdrop: Color(0xFF141320),
    toolbarBg: Color(0xFF1A182B),
    keyBg: Color(0xFF2C2A45),
    keyPressedBg: Color(0xFF1A4B38),
    functionKeyBg: Color(0xFF201E34),
    functionKeyPressedBg: Color(0xFF333052),
    accentKeyBg: Color(0xFF2EE084),
    accentKeyPressedBg: Color(0xFF1FB868),
    accentKeyFg: Color(0xFF091E13),
    keyFg: Color(0xFFF3F1FF),
    secondaryFg: Color(0xFFA7A3C4),
    divider: Color(0xFF3C385C),
    candidatePrimaryBg: Color(0xFF153D2B),
    candidatePrimaryFg: Color(0xFF6EF5AC),
    previewBg: Color(0xFF363357),
    previewFg: Color(0xFFF3F1FF),
    keyShadow: Color(0xFF07060D),
    keyBorder: Color(0xFF090812),
    keyPressedBorder: Color(0xFF2EE084),
    keyRipple: Color(0x00000000),
    functionKeyBorder: Color(0xFF090812),
    functionKeyPressedBorder: Color(0xFF565180),
    functionKeyRipple: Color(0x00000000),
    accentKeyBorder: Color(0xFF090812),
    accentKeyRipple: Color(0x00000000),
    accentKeyGlow: Color(0xFF07060D),
    hintFg: Color(0xFF8782A8),
    chipBg: Color(0xFF153D2B),
    chipBorder: Color(0xFF2EE084),
    popupBg: Color(0xFF1C1A2F),
    popupPillBg: Color(0xFF272540),
    popupBorder: Color(0xFF524D78),
    popupShadow: Color(0xFF07060D),
    previewBorder: Color(0xFF2EE084),
    previewShadow: Color(0xFF07060D),
    dangerFg: Color(0xFFFF7A7A),
    dangerBg: Color(0x33FF5252),
    scrim: Color(0x8807060D),
    keyBorderRadius: 0,
    accentKeyBorderRadius: 0,
    chipBorderRadius: 0,
    popupBorderRadius: 0,
    previewBorderRadius: 0,
    keyBorderWidth: 1.8,
    hardKeyShadow: true,
    keyHighlight: Color(0xFF45426B),
    keyShade: Color(0xFF1A182C),
    functionKeyHighlight: Color(0xFF333052),
    functionKeyShade: Color(0xFF121020),
    accentKeyHighlight: Color(0xFF7AF2B2),
    accentKeyShade: Color(0xFF168A4D),
    backdropPattern: Color(0x18FFFFFF),
    keyFontFamily: 'DepartureMono',
  );
}
