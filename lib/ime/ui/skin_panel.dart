import 'package:flutter/material.dart';

import '../../shared/ime_models.dart';
import '../../shared/ime_settings.dart';
import '../controller/ime_controller.dart';
import 'ime_theme.dart';
import 'key_button.dart';

/// Shared mini-keyboard swatch used both in the in-keyboard [SkinPanel] and in
/// the companion settings app so skin previews stay visually identical.
class MiniSkinPreview extends StatelessWidget {
  const MiniSkinPreview({
    super.key,
    required this.skin,
    required this.isDark,
  });

  final ImeSkin skin;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final previewTheme = ImeKeyboardTheme.resolve(skin: skin, isDark: isDark);
    final isPixel = previewTheme.isPixel;
    final outerRadius = BorderRadius.circular(isPixel ? 0 : 8);
    final capRadius = BorderRadius.circular(isPixel ? 0 : 3);
    final borderWidth = isPixel ? 1.4 : 0.7;

    Widget cap({
      required Color bg,
      required Color border,
      Color? highlight,
      int flex = 10,
    }) {
      return Expanded(
        flex: flex,
        child: Container(
          height: 11,
          margin: const EdgeInsets.symmetric(horizontal: 1.4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: capRadius,
            border: Border.all(
              color: border.a > 0 ? border : Colors.transparent,
              width: isPixel ? 1.1 : 0.6,
            ),
            boxShadow: isPixel
                ? [
                    BoxShadow(
                      color: previewTheme.keyShadow,
                      offset: const Offset(0, 1.5),
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: isPixel && highlight != null && highlight.a > 0
              ? Align(
                  alignment: Alignment.topCenter,
                  child: Container(height: 1.5, color: highlight),
                )
              : null,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
      decoration: BoxDecoration(
        color: previewTheme.backdrop,
        borderRadius: outerRadius,
        border: Border.all(
          color: isPixel ? previewTheme.keyBorder : previewTheme.divider,
          width: borderWidth,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (var i = 0; i < 6; i++)
                cap(
                  bg: previewTheme.keyBg,
                  border: previewTheme.keyBorder,
                  highlight: previewTheme.keyHighlight,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              cap(
                bg: previewTheme.functionKeyBg,
                border: previewTheme.functionKeyBorder,
                highlight: previewTheme.functionKeyHighlight,
                flex: 12,
              ),
              for (var i = 0; i < 4; i++)
                cap(
                  bg: previewTheme.keyBg,
                  border: previewTheme.keyBorder,
                  highlight: previewTheme.keyHighlight,
                ),
              cap(
                bg: previewTheme.functionKeyBg,
                border: previewTheme.functionKeyBorder,
                highlight: previewTheme.functionKeyHighlight,
                flex: 12,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              cap(
                bg: previewTheme.functionKeyBg,
                border: previewTheme.functionKeyBorder,
                highlight: previewTheme.functionKeyHighlight,
                flex: 14,
              ),
              cap(
                bg: previewTheme.keyBg,
                border: previewTheme.keyBorder,
                highlight: previewTheme.keyHighlight,
                flex: 32,
              ),
              cap(
                bg: previewTheme.accentKeyBg,
                border: previewTheme.accentKeyBorder,
                highlight: previewTheme.accentKeyHighlight,
                flex: 18,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Inline keyboard panel for switching visual skins and brightness modes live.
class SkinPanel extends StatelessWidget {
  const SkinPanel({
    super.key,
    required this.controller,
  });

  final ImeController controller;

  @override
  Widget build(BuildContext context) {
    final theme = controller.theme;
    final currentSkin = controller.settings.skin;
    final currentThemeMode = controller.settings.themeMode;
    final animate = controller.settings.keyAnimationEnabled;
    final isLandscape = controller.isLandscape;

    return Padding(
      padding: EdgeInsets.fromLTRB(8, isLandscape ? 4 : 6, 8, 6),
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final skin in ImeSkin.values) ...[
                  if (skin != ImeSkin.values.first) const SizedBox(width: 8),
                  Expanded(
                    child: _SkinOptionCard(
                      key: ValueKey('ime_skin_${skin.id}'),
                      skin: skin,
                      selected: currentSkin == skin,
                      isDark: controller.isDarkTheme,
                      theme: theme,
                      compact: isLandscape,
                      onTap: () => controller.setSkin(skin),
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: isLandscape ? 4 : 6),
          SizedBox(
            height: isLandscape ? 38 : 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 74,
                  child: buildImeKey(
                    key: const ValueKey('skin_panel_back'),
                    theme: theme,
                    kind: ImeKeyKind.function,
                    margin: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 2,
                    ),
                    animateFeedback: animate,
                    onPressDown: () => controller
                        .triggerKeyFeedback(ImeFeedbackType.function),
                    onTap: () => controller.returnToPrimaryKeyboard(
                      triggerFeedback: false,
                    ),
                    child: const Text(
                      '返回',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: theme.functionKeyBg,
                      borderRadius: BorderRadius.circular(
                        theme.isPixel ? 0 : 12,
                      ),
                      border: theme.isPixel
                          ? Border.all(
                              color: theme.functionKeyBorder,
                              width: theme.keyBorderWidth,
                            )
                          : null,
                    ),
                    child: Row(
                      children: [
                        for (final mode in ImeThemeMode.values)
                          Expanded(
                            child: _BrightnessSegment(
                              key: ValueKey('ime_theme_${mode.id}'),
                              label: mode == ImeThemeMode.system
                                  ? '自动'
                                  : mode.label,
                              selected: currentThemeMode == mode,
                              theme: theme,
                              onTap: () => controller.setThemeMode(mode),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SkinOptionCard extends StatelessWidget {
  const _SkinOptionCard({
    super.key,
    required this.skin,
    required this.selected,
    required this.isDark,
    required this.theme,
    required this.compact,
    required this.onTap,
  });

  final ImeSkin skin;
  final bool selected;
  final bool isDark;
  final ImeKeyboardTheme theme;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(theme.isPixel ? 0 : 14);
    final borderColor = selected
        ? theme.accentKeyBg
        : (theme.isPixel ? theme.keyBorder : theme.divider);

    return Semantics(
      button: true,
      selected: selected,
      label: skin.label,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? theme.candidatePrimaryBg : theme.keyBg,
          borderRadius: radius,
          border: Border.all(
            color: borderColor,
            width: selected ? 2.0 : theme.keyBorderWidth,
          ),
          boxShadow: theme.hardKeyShadow
              ? [
                  BoxShadow(
                    color: theme.keyShadow,
                    offset: const Offset(0, 2.5),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 10,
                vertical: compact ? 6 : 10,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Center(
                      child: MiniSkinPreview(
                        skin: skin,
                        isDark: isDark,
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 5 : 9),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          skin.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 13 : 14,
                            fontWeight: FontWeight.w700,
                            fontFamily: theme.keyFontFamily,
                            color: selected
                                ? theme.candidatePrimaryFg
                                : theme.keyFg,
                          ),
                        ),
                      ),
                      if (selected) ...[
                        const SizedBox(width: 4),
                        Icon(
                          theme.isPixel
                              ? Icons.check_box_rounded
                              : Icons.check_circle_rounded,
                          size: 15,
                          color: theme.accentKeyBg,
                        ),
                      ],
                    ],
                  ),
                  if (!compact) ...[
                    const SizedBox(height: 2),
                    Text(
                      skin.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontFamily: theme.keyFontFamily,
                        color: theme.secondaryFg,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrightnessSegment extends StatelessWidget {
  const _BrightnessSegment({
    super.key,
    required this.label,
    required this.selected,
    required this.theme,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final ImeKeyboardTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(theme.isPixel ? 0 : 9);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? theme.accentKeyBg : Colors.transparent,
            borderRadius: radius,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              fontFamily: theme.keyFontFamily,
              color: selected ? theme.accentKeyFg : theme.secondaryFg,
            ),
          ),
        ),
      ),
    );
  }
}
