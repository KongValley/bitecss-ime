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

  /// Highlight behind the alternate character in the classic preview.
  static const Color previewSelection = Color(0xFF3681FF);

  /// Height of a single-line toolbar.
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

  /// The same neutral selection on the T9 rail and expanded syllable list.
  Color get selectedSyllableBg =>
      Color.alphaBlend(keyFg.withValues(alpha: 0.16), keyBg);

  /// Outline for highlighted chips.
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
      ImeSkin.yahei => isDark ? yaheiDark : yaheiLight,
    };
  }

  static const light = ImeKeyboardTheme(
    skin: ImeSkin.classic,
    backdrop: kImeLightBackdrop,
    toolbarBg: kImeLightBackdrop,
    keyBg: kImeLightSurface,
    keyPressedBg: Color(0xFFE1E3E6),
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
    keyPressedBorder: Color(0x14000000),
    keyRipple: Color(0x0F000000),
    functionKeyBorder: Color(0x00000000),
    functionKeyPressedBorder: Color(0x00000000),
    functionKeyRipple: Color(0x140F172A),
    accentKeyBorder: Color(0x00000000),
    accentKeyRipple: Color(0x33FFFFFF),
    accentKeyGlow: Color(0x592F6FED),
    hintFg: Color(0xFF8A94A6),
    chipBorder: Color(0x382F6FED),
    popupBg: kImeLightSurface,
    popupPillBg: Color(0xFFF1F4F9),
    popupBorder: kImeLightBorder,
    popupShadow: Color(0x33101828),
    previewBorder: kImeLightBorder,
    previewShadow: Color(0x33101828),
    dangerFg: kImeLightDanger,
    dangerBg: kImeLightDangerSoft,
    scrim: Color(0x52101828),
  );

  static const dark = ImeKeyboardTheme(
    skin: ImeSkin.classic,
    backdrop: Color(0xFF1D1D1D),
    toolbarBg: Color(0xFF1D1D1D),
    keyBg: Color(0xFF434343),
    keyPressedBg: Color(0xFF242424),
    functionKeyBg: Color(0xFF242424),
    functionKeyPressedBg: Color(0xFF393939),
    accentKeyBg: kImeDarkAccent,
    accentKeyPressedBg: kImeDarkAccentPressed,
    accentKeyFg: kImeDarkOnAccent,
    keyFg: Color(0xFFF9F9F9),
    secondaryFg: kImeDarkTextSecondary,
    divider: kImeDarkBorder,
    candidatePrimaryBg: kImeDarkAccentSoft,
    candidatePrimaryFg: kImeDarkOnAccentSoft,
    previewBg: Color(0xFF434343),
    previewFg: Color(0xFFFFFFFF),
    keyShadow: Color(0xEB000000),
    keyBorder: Colors.transparent,
    keyPressedBorder: Colors.transparent,
    keyRipple: Color(0x14FFFFFF),
    functionKeyBorder: Color(0x00000000),
    functionKeyPressedBorder: Color(0x00000000),
    functionKeyRipple: Color(0x1FFFFFFF),
    accentKeyBorder: Color(0x00000000),
    accentKeyRipple: Color(0x3306101F),
    accentKeyGlow: Color(0x665B8DEF),
    hintFg: Color(0xFFA7A7A7),
    chipBorder: Color(0x595B8DEF),
    popupBg: Color(0xFF1B1F27),
    popupPillBg: kImeDarkSurfaceMuted,
    popupBorder: kImeDarkBorder,
    popupShadow: Color(0x99000000),
    previewBorder: Colors.transparent,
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

  /// Muted charcoal and lavender-grey caps inspired by the Yahei reference.
  static const yaheiLight = ImeKeyboardTheme(
    skin: ImeSkin.yahei,
    backdrop: Color(0xFFE8E7EC),
    toolbarBg: Color(0xFFD7D6DE),
    keyBg: Color(0xFFF0EFF3),
    keyPressedBg: Color(0xFFD8D6E0),
    functionKeyBg: Color(0xFFDCDBE2),
    functionKeyPressedBg: Color(0xFFC9C7D1),
    accentKeyBg: Color(0xFFCBC9D3),
    accentKeyPressedBg: Color(0xFFB9B7C2),
    accentKeyFg: Color(0xFF55535F),
    keyFg: Color(0xFF55535F),
    secondaryFg: Color(0xFF777580),
    divider: Color(0xFFD0CFD7),
    candidatePrimaryBg: Color(0xFFD8D6E0),
    candidatePrimaryFg: Color(0xFF55535F),
    previewBg: Color(0xFFF7F6F9),
    previewFg: Color(0xFF55535F),
    keyShadow: Color(0x180E0D15),
    keyBorder: Color(0x1F393743),
    keyPressedBorder: Color(0x665F5D6B),
    keyRipple: Color(0x185F5D6B),
    functionKeyBorder: Color(0x00000000),
    functionKeyPressedBorder: Color(0x00000000),
    functionKeyRipple: Color(0x140E0D15),
    accentKeyBorder: Color(0x00000000),
    accentKeyRipple: Color(0x1AFFFFFF),
    accentKeyGlow: Color(0x335F5D6B),
    hintFg: Color(0xFF96949F),
    chipBorder: Color(0x335F5D6B),
    popupBg: Color(0xFFF0EFF3),
    popupPillBg: Color(0xFFE4E3E9),
    popupBorder: Color(0xFFD0CFD7),
    popupShadow: Color(0x261C1A24),
    previewBorder: Color(0x335F5D6B),
    previewShadow: Color(0x261C1A24),
    dangerFg: Color(0xFFB94B55),
    dangerBg: Color(0x1FB94B55),
    scrim: Color(0x521C1A24),
    keyBorderRadius: 4.5,
    accentKeyBorderRadius: 5,
    chipBorderRadius: 6,
    popupBorderRadius: 16,
    previewBorderRadius: 8,
  );

  /// Low-contrast charcoal keyboard with the dusty purple-grey tones in the
  /// supplied reference image.
  static const yaheiDark = ImeKeyboardTheme(
    skin: ImeSkin.yahei,
    backdrop: Color(0xFF302F38),
    toolbarBg: Color(0xFF53525D),
    keyBg: Color(0xFF4B4A55),
    keyPressedBg: Color(0xFF5B5A66),
    functionKeyBg: Color(0xFF41404A),
    functionKeyPressedBg: Color(0xFF55545F),
    accentKeyBg: Color(0xFF575661),
    accentKeyPressedBg: Color(0xFF666570),
    accentKeyFg: Color(0xFFC1C0C8),
    keyFg: Color(0xFFB8B7C0),
    secondaryFg: Color(0xFF96959F),
    divider: Color(0xFF3A3943),
    candidatePrimaryBg: Color(0xFF5A5965),
    candidatePrimaryFg: Color(0xFFD0CFD6),
    previewBg: Color(0xFF5A5965),
    previewFg: Color(0xFFD0CFD6),
    keyShadow: Color(0x660F0E15),
    keyBorder: Color(0xFF373640),
    keyPressedBorder: Color(0xFF777681),
    keyRipple: Color(0x1FFFFFFF),
    functionKeyBorder: Color(0x00000000),
    functionKeyPressedBorder: Color(0x00000000),
    functionKeyRipple: Color(0x1FFFFFFF),
    accentKeyBorder: Color(0x00000000),
    accentKeyRipple: Color(0x1FFFFFFF),
    accentKeyGlow: Color(0x33514F5D),
    hintFg: Color(0xFF92919B),
    chipBorder: Color(0xFF5B5A66),
    popupBg: Color(0xFF393842),
    popupPillBg: Color(0xFF484751),
    popupBorder: Color(0xFF55545F),
    popupShadow: Color(0x990F0E15),
    previewBorder: Color(0xFF686773),
    previewShadow: Color(0x990F0E15),
    dangerFg: Color(0xFFFF929A),
    dangerBg: Color(0x33FF6B76),
    scrim: Color(0x880F0E15),
    keyBorderRadius: 4.5,
    accentKeyBorderRadius: 5,
    chipBorderRadius: 6,
    popupBorderRadius: 16,
    previewBorderRadius: 8,
  );
}
