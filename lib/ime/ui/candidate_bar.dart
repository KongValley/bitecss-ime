import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import '../../shared/ime_settings.dart';
import '../controller/ime_controller.dart';
import '../pinyin/pinyin_engine.dart';
import '../pinyin/pinyin_syllables.dart';
import 'clipboard_popup.dart';
import 'ime_theme.dart';

/// Reserve both lines before typing so the keys stay under the user's fingers.
double _toolbarHeight(ImeController controller) {
  if (!controller.isPinyinBoard && !controller.isComposing) {
    return ImeKeyboardTheme.toolbarHeight;
  }
  return controller.isLandscape ? 54 : 66;
}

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
        height: _toolbarHeight(controller),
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
              child: Text('取消', style: TextStyle(color: theme.keyFg)),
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
      height: _toolbarHeight(controller),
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

  String get _pinyinLabel {
    final text = controller.composingDisplay;
    if (controller.layout != KeyboardLayout.zhNineKey || text.endsWith("'")) {
      return text;
    }
    final last = text.substring(text.lastIndexOf("'") + 1);
    final complete = kValidPinyinSyllables.contains(last);
    return complete || controller.composingRaw.endsWith("'") ? "$text'" : text;
  }

  @override
  Widget build(BuildContext context) {
    final candidates = controller.candidates;
    final expanded = controller.candidatesExpanded;
    final landscape = controller.isLandscape;
    return Material(
      color: theme.toolbarBg,
      child: SizedBox(
        height: _toolbarHeight(controller),
        child: Column(
          children: [
            SizedBox(
              height: landscape ? 21 : 26,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SingleChildScrollView(
                    key: ValueKey(controller.candidateRevision),
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    child: Text(
                      _pinyinLabel,
                      maxLines: 1,
                      style: TextStyle(
                        color: theme.keyFg,
                        fontSize: landscape ? 15 : 17,
                        fontFamily: theme.keyFontFamily,
                        height: 1.1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildCandidates(candidates)),
                  if (expanded || candidates.length > 5)
                    SizedBox(
                      width: 44,
                      child: IconButton(
                        key: const ValueKey('expand_candidates'),
                        tooltip: expanded ? '收起候选词' : '展开候选词',
                        padding: EdgeInsets.zero,
                        iconSize: 30,
                        color: theme.keyFg,
                        onPressed: controller.toggleCandidatesExpanded,
                        icon: Icon(
                          expanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.chevron_right_rounded,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (theme.isPixel)
              Divider(height: 1.5, thickness: 1.5, color: theme.divider),
          ],
        ),
      ),
    );
  }

  Widget _buildCandidates(List<PinyinCandidate> candidates) {
    if (candidates.isEmpty) {
      if (controller.composingRaw == controller.composingDisplay) {
        return const SizedBox.shrink();
      }
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            controller.composingRaw,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: theme.secondaryFg, fontSize: 15),
          ),
        ),
      );
    }
    return ListView.builder(
      key: ValueKey(controller.candidateRevision),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      scrollDirection: Axis.horizontal,
      scrollCacheExtent: const ScrollCacheExtent.pixels(80),
      itemCount: candidates.length,
      itemBuilder: (context, index) => _CandidateOption(
        controller: controller,
        candidate: candidates[index],
      ),
    );
  }
}

class _CandidateOption extends StatelessWidget {
  const _CandidateOption({
    required this.controller,
    required this.candidate,
    this.inGrid = false,
  });

  final ImeController controller;
  final PinyinCandidate candidate;
  final bool inGrid;

  static const double gridFontSize = 16;

  @override
  Widget build(BuildContext context) {
    final theme = controller.theme;
    return InkWell(
      onTap: () => controller.selectCandidate(candidate),
      onLongPress: controller.canForget(candidate)
          ? () => controller.requestForget(candidate)
          : null,
      overlayColor: WidgetStatePropertyAll(theme.functionKeyRipple),
      borderRadius: BorderRadius.circular(theme.chipBorderRadius),
      child: Center(
        child: Padding(
          padding: inGrid
              ? const EdgeInsets.all(6)
              : const EdgeInsets.symmetric(horizontal: 18),
          child: Text(
            candidate.text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: inGrid ? gridFontSize : 20,
              fontWeight: FontWeight.w400,
              color: theme.keyFg,
              height: 1.2,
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

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.toolbarBg,
        border: theme.isPixel
            ? Border(
                bottom: BorderSide(color: theme.divider, width: 1.5),
              )
            : null,
      ),
      child: SizedBox(
        height: _toolbarHeight(controller),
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
    final syllables = controller.t9SyllableKeys;
    final lockedSyllable = controller.t9LockedSyllable;
    final showSyllableFilter = controller.layout == KeyboardLayout.zhNineKey &&
        (syllables.length > 1 || lockedSyllable != null);

    return Container(
      color: theme.backdrop,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
      child: Column(
        children: [
          if (showSyllableFilter) ...[
            SizedBox(
              height: 32,
              child: ListView.separated(
                key: ValueKey((controller.composingRaw, lockedSyllable)),
                scrollDirection: Axis.horizontal,
                itemCount: syllables.length,
                separatorBuilder: (context, index) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final syl = syllables[index];
                  final selected = syl == lockedSyllable;
                  return Material(
                    color: selected
                        ? theme.selectedSyllableBg
                        : theme.functionKeyBg,
                    borderRadius: filterRadius,
                    child: InkWell(
                      borderRadius: filterRadius,
                      overlayColor: WidgetStatePropertyAll(
                        theme.functionKeyRipple,
                      ),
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
                            syl.split("'").last,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontFamily: theme.keyFontFamily,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: theme.keyFg,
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
                final em = MediaQuery.textScalerOf(context).scale(
                  _CandidateOption.gridFontSize,
                );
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
                            child: _buildCandidate(candidates[i], theme),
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

  Widget _buildCandidate(PinyinCandidate candidate, ImeKeyboardTheme theme) {
    final radius = BorderRadius.circular(theme.chipBorderRadius);
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      decoration: BoxDecoration(
        color: theme.keyBg,
        borderRadius: radius,
        border: Border.all(
          color: theme.keyBorder,
          width: theme.isPixel ? theme.keyBorderWidth : 0.8,
        ),
        boxShadow: theme.hardKeyShadow
            ? [BoxShadow(color: theme.keyShadow, offset: const Offset(0, 2))]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: _CandidateOption(
          controller: controller,
          candidate: candidate,
          inGrid: true,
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
