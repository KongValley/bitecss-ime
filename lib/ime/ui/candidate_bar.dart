import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import '../../shared/ime_settings.dart';
import '../controller/ime_controller.dart';
import '../pinyin/pinyin_engine.dart';
import 'clipboard_popup.dart';
import 'ime_theme.dart';

/// Top row of the keyboard: candidates while composing, tool row otherwise.
class CandidateBar extends StatelessWidget {
  const CandidateBar({
    super.key,
    required this.controller,
  });

  final ImeController controller;

  @override
  Widget build(BuildContext context) {
    final theme = controller.theme;
    final target = controller.forgetTarget;
    if (target != null) {
      return SizedBox(
        height: ImeKeyboardTheme.toolbarHeight,
        child: Row(
          children: [
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '删除「${target.text}」的记忆？',
                style: TextStyle(color: theme.keyFg),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () => controller.requestForget(null),
              child: const Text('取消'),
            ),
            TextButton(
              key: const ValueKey('forget_confirm'),
              onPressed: () => controller.forgetCandidate(target),
              child: Text('删除', style: TextStyle(color: theme.dangerFg)),
            ),
          ],
        ),
      );
    }
    if (controller.isComposing) {
      return _ComposingBar(controller: controller, theme: theme);
    }
    if (controller.usePinyinToolbar) {
      return _PinyinToolbar(controller: controller);
    }
    return _IdleToolbar(controller: controller, theme: theme);
  }
}

class _PinyinToolbar extends StatelessWidget {
  const _PinyinToolbar({required this.controller});

  final ImeController controller;

  @override
  Widget build(BuildContext context) {
    final theme = controller.theme;
    final nine = controller.layout == KeyboardLayout.zhNineKey;
    final buttons = <Widget>[
      IconButton(
        key: const ValueKey('toolbar_settings'),
        tooltip: controller.isPrivateSession ? '设置（无痕防护中）' : '设置',
        onPressed: controller.openSettingsFromIme,
        icon: Badge(
          isLabelVisible: controller.isPrivateSession,
          key: controller.isPrivateSession ? const ValueKey('private_session_dot') : null,
          backgroundColor: theme.accentKeyBg,
          child: const Icon(Icons.grid_view_rounded, size: 23),
        ),
      ),
      IconButton(
        key: const ValueKey('toolbar_layout_switch'),
        tooltip: nine ? '切换到 26 键' : '切换到 9 键',
        onPressed: controller.toggleLayoutMode,
        icon: CustomPaint(
          size: const Size.square(24),
          painter: _KeyboardGlyph(theme.keyFg),
        ),
      ),
      IconButton(
        tooltip: '表情',
        onPressed: controller.openEmojiPanel,
        icon: const Icon(Icons.emoji_emotions_outlined),
      ),
      IconButton(
        tooltip: '编辑文字',
        onPressed: controller.openEditTools,
        icon: const Icon(Icons.edit_rounded),
      ),
      IconButton(
        key: const ValueKey('toolbar_skin'),
        tooltip: '键盘皮肤',
        onPressed: controller.openSkinPanel,
        icon: const Icon(Icons.palette_outlined, size: 23),
      ),
      if (controller.isLandscape && !controller.settings.bottomClipboardBarEnabled)
        IconButton(
          key: const ValueKey('toolbar_clipboard'),
          tooltip: '剪贴板',
          onPressed: () => controller.toggleClipboardPopup(anchorRight: true),
          icon: ClipboardStackIcon(color: theme.keyFg),
        ),
      IconButton(
        tooltip: '收起键盘',
        onPressed: controller.hideKeyboard,
        icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
      ),
    ];
    return SizedBox(
      height: ImeKeyboardTheme.toolbarHeight,
      child: IconTheme(
        data: IconThemeData(color: theme.keyFg, size: 25),
        child: Row(
          children: [
            for (final button in buttons) Expanded(child: Center(child: button)),
          ],
        ),
      ),
    );
  }
}

class _KeyboardGlyph extends CustomPainter {
  const _KeyboardGlyph(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const radius = Radius.circular(0.8);
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 4; col++) {
        final rect = Rect.fromLTWH(1 + col * 6.0, 4 + row * 6.0, 3.6, 3.6);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), paint);
      }
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(1, 17, 21.6, 3), radius),
      paint,
    );
  }

  @override
  bool shouldRepaint(_KeyboardGlyph oldDelegate) => oldDelegate.color != color;
}

class _ComposingBar extends StatelessWidget {
  const _ComposingBar({
    required this.controller,
    required this.theme,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;

  @override
  Widget build(BuildContext context) {
    final candidates = controller.candidates;
    final radius = BorderRadius.circular(theme.chipBorderRadius);

    return Container(
      decoration: BoxDecoration(
        color: theme.toolbarBg,
        border: theme.isPixel
            ? Border(
                bottom: BorderSide(color: theme.divider, width: 1.5),
              )
            : null,
      ),
      child: SizedBox(
        height: ImeKeyboardTheme.toolbarHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              // Pinyin segmentation capsule.
              Container(
                constraints: const BoxConstraints(maxWidth: 150),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: theme.chipBg,
                  borderRadius: radius,
                  border: Border.all(
                    color: theme.chipBorder,
                    width: theme.isPixel ? 1.6 : 0.8,
                  ),
                ),
                child: SingleChildScrollView(
                  key: ValueKey(controller.candidateRevision),
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Text(
                    controller.composingDisplay,
                    maxLines: 1,
                    style: TextStyle(
                      color: theme.accentKeyBg,
                      fontSize: theme.isPixel ? 14.5 : 13.5,
                      fontFamily: theme.keyFontFamily,
                      fontWeight:
                          theme.isPixel ? FontWeight.w500 : FontWeight.w600,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: candidates.isEmpty
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          controller.composingRaw,
                          style: TextStyle(
                            color: theme.secondaryFg,
                            fontSize: 15,
                          ),
                        ),
                      )
                    : ListView.builder(
                        key: ValueKey<int>(controller.candidateRevision),
                        scrollDirection: Axis.horizontal,
                        // A new keystroke replaces this list before most
                        // offscreen chips are ever scrolled into view.
                        scrollCacheExtent: const ScrollCacheExtent.pixels(80),
                        itemCount: candidates.length,
                        itemBuilder: (context, index) {
                          final item = candidates[index];
                          return _CandidateChip(
                            candidate: item,
                            isPrimary: index == 0,
                            theme: theme,
                            onTap: () => controller.selectCandidate(item),
                            onLongPress: controller.canForget(item)
                                ? () => controller.requestForget(item)
                                : null,
                          );
                        },
                      ),
              ),
              if (candidates.length > 5)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: _RoundIconButton(
                    key: const ValueKey('expand_candidates'),
                    icon: controller.candidatesExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    theme: theme,
                    onTap: controller.toggleCandidatesExpanded,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CandidateChip extends StatelessWidget {
  const _CandidateChip({
    required this.candidate,
    required this.isPrimary,
    required this.theme,
    required this.onTap,
    this.onLongPress,
  });

  final PinyinCandidate candidate;
  final bool isPrimary;
  final ImeKeyboardTheme theme;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(theme.chipBorderRadius);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Material(
        color: isPrimary ? theme.candidatePrimaryBg : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: radius,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: isPrimary && theme.isPixel
                ? BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(
                      color: theme.chipBorder,
                      width: 1.5,
                    ),
                  )
                : null,
            child: Text(
              candidate.text,
              style: TextStyle(
                fontSize: isPrimary ? 17 : 16,
                fontWeight: isPrimary ? FontWeight.w700 : FontWeight.w500,
                color: isPrimary ? theme.candidatePrimaryFg : theme.keyFg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IdleToolbar extends StatelessWidget {
  const _IdleToolbar({
    required this.controller,
    required this.theme,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;

  @override
  Widget build(BuildContext context) {
    final emojiActive = controller.layout == KeyboardLayout.emoji;
    final editActive = controller.layout == KeyboardLayout.editTools;
    final skinActive = controller.layout == KeyboardLayout.skinPicker;
    final clipboardActive = controller.clipboardPopupOpen;
    final showLayoutSwitch = controller.isChineseMode &&
        !controller.editor.prefersEnglish &&
        !controller.editor.isNumber;

    return Container(
      decoration: BoxDecoration(
        color: theme.toolbarBg,
        border: theme.isPixel
            ? Border(
                bottom: BorderSide(color: theme.divider, width: 1.5),
              )
            : null,
      ),
      child: SizedBox(
        height: ImeKeyboardTheme.toolbarHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              _LanguagePill(controller: controller, theme: theme),
              const SizedBox(width: 3),
              _ToolbarButton(
                onTap: controller.openEmojiPanel,
                theme: theme,
                active: emojiActive,
                icon: Icons.emoji_emotions_outlined,
              ),
              const SizedBox(width: 1),
              _ToolbarButton(
                onTap: controller.openEditTools,
                theme: theme,
                active: editActive,
                icon: Icons.edit_note_rounded,
              ),
              const SizedBox(width: 1),
              _ToolbarButton(
                key: const ValueKey('toolbar_skin'),
                onTap: controller.openSkinPanel,
                theme: theme,
                active: skinActive,
                icon: Icons.palette_outlined,
              ),
              const SizedBox(width: 1),
              _ToolbarButton(
                key: const ValueKey('toolbar_settings'),
                onTap: controller.openSettingsFromIme,
                theme: theme,
                icon: Icons.settings_outlined,
              ),
              const Spacer(),
              if (showLayoutSwitch) ...[
                _LayoutModeSwitch(controller: controller, theme: theme),
                const SizedBox(width: 2),
              ],
              if (!controller.settings.bottomClipboardBarEnabled) ...[
                _ToolbarButton(
                  key: const ValueKey('toolbar_clipboard'),
                  onTap: () =>
                      controller.toggleClipboardPopup(anchorRight: true),
                  theme: theme,
                  active: clipboardActive,
                  child: ClipboardStackIcon(
                    color: clipboardActive ? theme.accentKeyBg : theme.keyFg,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 1),
              ],
              _ToolbarButton(
                onTap: controller.hideKeyboard,
                theme: theme,
                muted: true,
                icon: Icons.keyboard_hide_outlined,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguagePill extends StatelessWidget {
  const _LanguagePill({
    required this.controller,
    required this.theme,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(theme.chipBorderRadius);
    final isPrivate = controller.isPrivateSession;
    return Semantics(
      button: true,
      label:
          '${controller.isChineseMode ? '切换到英文' : '切换到中文'}${isPrivate ? '（无痕防护中）' : ''}',
      child: Container(
        decoration: BoxDecoration(
          color: theme.functionKeyBg,
          borderRadius: radius,
          border: theme.isPixel
              ? Border.all(
                  color: isPrivate ? theme.accentKeyBg : theme.functionKeyBorder,
                  width: 1.5,
                )
              : (isPrivate
                  ? Border.all(
                      color: theme.accentKeyBg.withValues(alpha: 0.65),
                      width: 1.1,
                    )
                  : null),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            onTap: controller.editor.prefersEnglish || controller.editor.isNumber
                ? null
                : controller.toggleLanguage,
            borderRadius: radius,
            child: SizedBox(
              width: 38,
              height: 32,
              child: Stack(
                children: [
                  Center(
                    child: Text(
                      controller.isChineseMode ? '中' : 'En',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontFamily: theme.keyFontFamily,
                        fontWeight:
                            theme.isPixel ? FontWeight.w700 : FontWeight.w600,
                        color: theme.keyFg,
                      ),
                    ),
                  ),
                  if (isPrivate)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: Container(
                        key: const ValueKey('private_session_dot'),
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: theme.accentKeyBg,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Segmented pill that switches between the 26-key and 9-key Pinyin boards.
class _LayoutModeSwitch extends StatelessWidget {
  const _LayoutModeSwitch({
    required this.controller,
    required this.theme,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;

  @override
  Widget build(BuildContext context) {
    final isNine = controller.settings.layoutMode == ImeLayoutMode.nineKey;
    return Container(
      key: const ValueKey('toolbar_layout_switch'),
      height: 32,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: theme.functionKeyBg,
        borderRadius: BorderRadius.circular(theme.isPixel ? 0 : 16),
        border: theme.isPixel
            ? Border.all(color: theme.functionKeyBorder, width: 1.5)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segment('26', !isNine, ImeLayoutMode.qwerty),
          _segment('9', isNine, ImeLayoutMode.nineKey),
        ],
      ),
    );
  }

  Widget _segment(String label, bool selected, ImeLayoutMode mode) {
    return Semantics(
      button: true,
      selected: selected,
      label: mode.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: selected ? null : () => controller.setLayoutMode(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          width: 30,
          height: 27,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? theme.accentKeyBg : Colors.transparent,
            borderRadius: BorderRadius.circular(theme.isPixel ? 0 : 13.5),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: theme.isPixel ? 13.5 : 12.5,
              fontFamily: theme.keyFontFamily,
              fontWeight: theme.isPixel ? FontWeight.w500 : FontWeight.w600,
              color: selected ? theme.accentKeyFg : theme.secondaryFg,
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    super.key,
    required this.onTap,
    required this.theme,
    this.icon,
    this.child,
    this.active = false,
    this.muted = false,
  });

  final VoidCallback onTap;
  final ImeKeyboardTheme theme;
  final IconData? icon;
  final Widget? child;
  final bool active;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(theme.chipBorderRadius);
    final foreground = active
        ? theme.accentKeyBg
        : (muted ? theme.secondaryFg : theme.keyFg);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: active ? theme.candidatePrimaryBg : Colors.transparent,
        borderRadius: radius,
        border: active && theme.isPixel
            ? Border.all(color: theme.accentKeyBg, width: 1.5)
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            height: 32,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Center(
                child: child ??
                    Icon(
                      icon,
                      size: 20,
                      color: foreground,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.theme,
  });

  final IconData icon;
  final VoidCallback onTap;
  final ImeKeyboardTheme theme;

  @override
  Widget build(BuildContext context) {
    final ShapeBorder shape = theme.isPixel
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(color: theme.functionKeyBorder, width: 1.5),
          )
        : const CircleBorder();
    return SizedBox(
      width: 34,
      height: 34,
      child: Material(
        color: theme.functionKeyBg,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Icon(icon, size: 20, color: theme.keyFg),
        ),
      ),
    );
  }
}

/// Full-height candidate grid shown while composing.
class ExpandedCandidateGrid extends StatelessWidget {
  const ExpandedCandidateGrid({
    super.key,
    required this.controller,
  });

  final ImeController controller;

  @override
  Widget build(BuildContext context) {
    final theme = controller.theme;
    final candidates = controller.candidates;
    final filterRadius = BorderRadius.circular(theme.isPixel ? 0 : 10);
    final showSyllableFilter = controller.layout == KeyboardLayout.zhNineKey &&
        controller.t9LeadingSyllables.length > 1;
    final lockedSyllable = controller.t9LockedSyllable;

    return Container(
      color: theme.backdrop,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      child: Column(
        children: [
          if (showSyllableFilter) ...[
            SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: controller.t9LeadingSyllables.length,
                separatorBuilder: (context, index) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final syl = controller.t9LeadingSyllables[index];
                  final selected = syl == lockedSyllable;
                  return Material(
                    color: selected ? theme.accentKeyBg : theme.functionKeyBg,
                    borderRadius: filterRadius,
                    child: InkWell(
                      borderRadius: filterRadius,
                      onTap: () => controller.toggleT9LockedSyllable(syl),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: theme.isPixel
                            ? BoxDecoration(
                                borderRadius: filterRadius,
                                border: Border.all(
                                  color: theme.functionKeyBorder,
                                  width: 1.5,
                                ),
                              )
                            : null,
                        child: Center(
                          child: Text(
                            syl,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontFamily: theme.keyFontFamily,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? theme.accentKeyFg : theme.keyFg,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
          ],
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const gap = 6.0;
                final width = constraints.maxWidth;
                final columns = ((width + gap) / (96 + gap)).ceil();
                final cellWidth = (width + gap) / columns - gap;
                final em = MediaQuery.textScalerOf(context).scale(16);
                final border = theme.isPixel ? theme.keyBorderWidth : 0.8;
                final textWidth = cellWidth - 12 - 2 * border;
                bool fitsCell(int index) =>
                    candidates[index].text.length * em <= textWidth;

                // Preserve ranking when sentences and shorter prefixes mix.
                final rows = <({int start, int count, bool fullWidth})>[];
                for (var start = 0; start < candidates.length;) {
                  final fullWidth = !fitsCell(start);
                  var count = 1;
                  while (!fullWidth &&
                      count < columns &&
                      start + count < candidates.length &&
                      fitsCell(start + count)) {
                    count++;
                  }
                  rows.add((start: start, count: count, fullWidth: fullWidth));
                  start += count;
                }
                return ListView.separated(
                  key: ValueKey(controller.candidateRevision),
                  padding: EdgeInsets.zero,
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: gap),
                  itemBuilder: (context, index) {
                    final row = rows[index];
                    return Row(
                      spacing: gap,
                      children: [
                        for (var i = row.start; i < row.start + row.count; i++)
                          SizedBox(
                            width: row.fullWidth ? width : cellWidth,
                            child: _buildCandidate(candidates[i], i == 0, theme),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _GridFooterButton(
                  theme: theme,
                  onTap: controller.toggleCandidatesExpanded,
                  child: Text(
                    '返回键盘',
                    style: TextStyle(
                      color: theme.keyFg,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 84,
                child: _GridFooterButton(
                  theme: theme,
                  onTap: controller.onBackspace,
                  child: Icon(
                    Icons.backspace_outlined,
                    size: 20,
                    color: theme.keyFg,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCandidate(
    PinyinCandidate candidate,
    bool isPrimary,
    ImeKeyboardTheme theme,
  ) {
    final radius = BorderRadius.circular(theme.chipBorderRadius);
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      decoration: BoxDecoration(
        color: isPrimary ? theme.candidatePrimaryBg : theme.keyBg,
        borderRadius: radius,
        border: Border.all(
          color: isPrimary ? theme.chipBorder : theme.keyBorder,
          width: theme.isPixel ? theme.keyBorderWidth : 0.8,
        ),
        boxShadow: theme.hardKeyShadow
            ? [BoxShadow(color: theme.keyShadow, offset: const Offset(0, 2))]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: () => controller.selectCandidate(candidate),
          onLongPress: controller.canForget(candidate)
              ? () => controller.requestForget(candidate)
              : null,
          borderRadius: radius,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                candidate.text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: isPrimary ? FontWeight.w700 : FontWeight.w500,
                  color: isPrimary ? theme.candidatePrimaryFg : theme.keyFg,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GridFooterButton extends StatelessWidget {
  const _GridFooterButton({
    required this.theme,
    required this.onTap,
    required this.child,
  });

  final ImeKeyboardTheme theme;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(theme.chipBorderRadius);
    return SizedBox(
      height: 38,
      child: Container(
        decoration: BoxDecoration(
          color: theme.functionKeyBg,
          borderRadius: radius,
          border: theme.isPixel
              ? Border.all(
                  color: theme.functionKeyBorder,
                  width: theme.keyBorderWidth,
                )
              : null,
          boxShadow: theme.hardKeyShadow
              ? [
                  BoxShadow(
                    color: theme.keyShadow,
                    offset: const Offset(0, 2),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
