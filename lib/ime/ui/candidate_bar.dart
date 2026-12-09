import 'package:flutter/material.dart';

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
    if (controller.isComposing) {
      return _ComposingBar(controller: controller, theme: theme);
    }
    return _IdleToolbar(controller: controller, theme: theme);
  }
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
    final radius = BorderRadius.circular(ImeKeyboardTheme.chipRadius);

    return ColoredBox(
      color: theme.toolbarBg,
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
                  border: Border.all(color: theme.chipBorder, width: 0.8),
                ),
                child: Text(
                  controller.composingDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.accentKeyBg,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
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
                        itemCount: candidates.length,
                        itemBuilder: (context, index) {
                          final item = candidates[index];
                          return _CandidateChip(
                            candidate: item,
                            isPrimary: index == 0,
                            theme: theme,
                            onTap: () => controller.selectCandidate(item),
                          );
                        },
                      ),
              ),
              if (candidates.length > 5)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: _RoundIconButton(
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
  });

  final PinyinCandidate candidate;
  final bool isPrimary;
  final ImeKeyboardTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ImeKeyboardTheme.chipRadius);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Material(
        color: isPrimary ? theme.candidatePrimaryBg : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              candidate.text,
              style: TextStyle(
                fontSize: isPrimary ? 17 : 16,
                fontWeight: isPrimary ? FontWeight.w600 : FontWeight.w400,
                color:
                    isPrimary ? theme.candidatePrimaryFg : theme.keyFg,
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
    final clipboardActive = controller.clipboardPopupOpen;
    final showLayoutSwitch = controller.isChineseMode &&
        !controller.editor.prefersEnglish &&
        !controller.editor.isNumber;

    return ColoredBox(
      color: theme.toolbarBg,
      child: SizedBox(
        height: ImeKeyboardTheme.toolbarHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              _LanguagePill(controller: controller, theme: theme),
              const SizedBox(width: 4),
              _ToolbarButton(
                onTap: controller.openEmojiPanel,
                theme: theme,
                active: emojiActive,
                icon: Icons.emoji_emotions_outlined,
              ),
              const SizedBox(width: 2),
              _ToolbarButton(
                onTap: controller.openEditTools,
                theme: theme,
                active: editActive,
                icon: Icons.edit_note_rounded,
              ),
              const SizedBox(width: 2),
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
                const SizedBox(width: 2),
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
    final radius = BorderRadius.circular(ImeKeyboardTheme.chipRadius);
    return Semantics(
      button: true,
      label: controller.isChineseMode ? '切换到英文' : '切换到中文',
      child: Material(
        color: theme.functionKeyBg,
        borderRadius: radius,
        child: InkWell(
          onTap: controller.toggleLanguage,
          borderRadius: radius,
          child: SizedBox(
            width: 40,
            height: 34,
            child: Center(
              child: Text(
                controller.isChineseMode ? '中' : 'En',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: theme.keyFg,
                ),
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
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.functionKeyBg,
        borderRadius: BorderRadius.circular(17),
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
          width: 32,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? theme.accentKeyBg : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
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
    final radius = BorderRadius.circular(ImeKeyboardTheme.chipRadius);
    final foreground = active
        ? theme.accentKeyBg
        : (muted ? theme.secondaryFg : theme.keyFg);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: active ? theme.candidatePrimaryBg : Colors.transparent,
        borderRadius: radius,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            height: 34,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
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
    required this.icon,
    required this.onTap,
    required this.theme,
  });

  final IconData icon;
  final VoidCallback onTap;
  final ImeKeyboardTheme theme;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 34,
      child: Material(
        color: theme.functionKeyBg,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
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
    final radius = BorderRadius.circular(ImeKeyboardTheme.chipRadius);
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
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => controller.toggleT9LockedSyllable(syl),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Center(
                          child: Text(
                            syl,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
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
            child: GridView.builder(
              key: ValueKey<int>(controller.candidateRevision),
              padding: EdgeInsets.zero,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 96,
                mainAxisExtent: 46,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: candidates.length,
              itemBuilder: (context, index) {
                final candidate = candidates[index];
                final isPrimary = index == 0;
                return Material(
                  color:
                      isPrimary ? theme.candidatePrimaryBg : theme.keyBg,
                  borderRadius: radius,
                  child: InkWell(
                    onTap: () => controller.selectCandidate(candidate),
                    borderRadius: radius,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(
                          color: isPrimary
                              ? theme.chipBorder
                              : theme.keyBorder,
                          width: 0.8,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          candidate.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight:
                                isPrimary ? FontWeight.w600 : FontWeight.w400,
                            color: isPrimary
                                ? theme.candidatePrimaryFg
                                : theme.keyFg,
                          ),
                        ),
                      ),
                    ),
                  ),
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
    final radius = BorderRadius.circular(ImeKeyboardTheme.chipRadius);
    return SizedBox(
      height: 38,
      child: Material(
        color: theme.functionKeyBg,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Center(child: child),
        ),
      ),
    );
  }
}
