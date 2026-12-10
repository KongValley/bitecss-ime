import 'package:flutter/material.dart';

import '../../shared/ime_models.dart';
import '../controller/ime_controller.dart';
import 'ime_theme.dart';
import 'key_button.dart';

class EmojiPanel extends StatefulWidget {
  const EmojiPanel({
    super.key,
    required this.controller,
  });

  final ImeController controller;

  @override
  State<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends State<EmojiPanel> {
  int _selectedCategory = 0;

  static const _categories = [
    (label: '常用', icon: Icons.access_time_rounded),
    (label: '笑脸', icon: Icons.emoji_emotions_outlined),
    (label: '手势', icon: Icons.waving_hand_outlined),
    (label: '情感', icon: Icons.favorite_border_rounded),
    (label: '自然', icon: Icons.pets_outlined),
    (label: '食物', icon: Icons.fastfood_outlined),
  ];

  static const _emojiLists = <List<String>>[
    [], // Populated from controller.recentEmojis
    [
      '😀', '😃', '😄', '😁', '😆', '😅', '🤣', '😂',
      '🙂', '😉', '😊', '😇', '🥰', '😍', '🤩', '😘',
      '😋', '😛', '😜', '🤪', '😝', '🤑', '🤗', '🤭',
      '🤫', '🤔', '🤐', '🤨', '😐', '😑', '😶', '😏',
      '😒', '🙄', '😬', '😔', '😪', '😴', '😷', '🤒',
      '🥳', '😎', '🤓', '🧐', '😕', '😟', '😮', '😲',
      '😳', '🥺', '😦', '😢', '😭', '😤', '😠', '😡',
    ],
    [
      '👋', '🤚', '🖐️', '✋', '🖖', '👌', '🤌', '🤏',
      '✌️', '🤞', '🤟', '🤘', '🤙', '👈', '👉', '👆',
      '👇', '☝️', '👍', '👎', '✊', '👊', '🤛', '🤜',
      '👏', '🙌', '👐', '🤲', '🤝', '🙏', '💪', '✍️',
    ],
    [
      '❤️', '🧡', '💛', '💚', '💙', '💜', '🖤', '🤍',
      '💔', '❣️', '💕', '💞', '💓', '💗', '💖', '💘',
      '💝', '✨', '🌟', '💫', '💥', '💢', '💦', '💨',
      '🎉', '🎊', '🎈', '🎁', '🏆', '🥇', '💯', '🔥',
    ],
    [
      '🐶', '🐱', '🐭', '🐹', '🐰', '🦊', '🐻', '🐼',
      '🐨', '🐯', '🦁', '🐮', '🐷', '🐸', '🐵', '🐔',
      '🐧', '🐦', '🐤', '🦆', '🦉', '🦄', '🐝', '🦋',
      '🌸', '🌹', '🌻', '🌷', '🌱', '🌲', '🌈', '☀️',
    ],
    [
      '🍎', '🍐', '🍊', '🍋', '🍌', '🍉', '🍇', '🍓',
      '🍒', '🍑', '🥭', '🍍', '🥥', '🥑', '🍅', '🌽',
      '🍞', '🥐', '🧀', '🍔', '🍟', '🍕', '🌭', '🍜',
      '🍣', '🥟', '🍰', '🎂', '🍫', '☕', '🧋', '🍺',
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final theme = controller.theme;
    final emojis = _selectedCategory == 0
        ? controller.recentEmojis
        : _emojiLists[_selectedCategory];

    return Column(
      children: [
        Expanded(
          child: emojis.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.sentiment_satisfied_alt_rounded,
                        size: 34,
                        color: theme.hintFg,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '还没有常用表情',
                        style: TextStyle(
                          color: theme.secondaryFg,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                  gridDelegate:
                      const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 48,
                    mainAxisExtent: 48,
                    crossAxisSpacing: 2,
                    mainAxisSpacing: 2,
                  ),
                  itemCount: emojis.length,
                  itemBuilder: (context, index) {
                    final emoji = emojis[index];
                    return Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(theme.chipBorderRadius),
                      child: InkWell(
                        borderRadius:
                            BorderRadius.circular(theme.chipBorderRadius),
                        onTap: () => controller.onEmojiSelected(emoji),
                        child: Center(
                          child: Text(
                            emoji,
                            style: const TextStyle(fontSize: 25),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
          child: SizedBox(
            height: 46,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 2,
                  child: buildImeKey(
                    theme: theme,
                    kind: ImeKeyKind.function,
                    animateFeedback: controller.settings.keyAnimationEnabled,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.function),
                    onTap: () => controller.returnToPrimaryKeyboard(
                      triggerFeedback: false,
                    ),
                    child: const Text(
                      '返回',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
                for (var i = 0; i < _categories.length; i++)
                  Expanded(
                    child: _CategoryTab(
                      selected: _selectedCategory == i,
                      theme: theme,
                      icon: _categories[i].icon,
                      onTap: () {
                        controller.triggerKeyFeedback(ImeFeedbackType.function);
                        setState(() => _selectedCategory = i);
                      },
                    ),
                  ),
                Expanded(
                  flex: 2,
                  child: buildImeKey(
                    theme: theme,
                    kind: ImeKeyKind.function,
                    animateFeedback: controller.settings.keyAnimationEnabled,
                    autoRepeat: true,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.delete),
                    onRepeat: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.delete),
                    onTap: () => controller.onBackspace(triggerFeedback: false),
                    child: const Icon(Icons.backspace_outlined, size: 19),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryTab extends StatelessWidget {
  const _CategoryTab({
    required this.selected,
    required this.theme,
    required this.icon,
    required this.onTap,
  });

  final bool selected;
  final ImeKeyboardTheme theme;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(theme.chipBorderRadius);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Material(
        color: selected ? theme.candidatePrimaryBg : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            decoration: selected && theme.isPixel
                ? BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: theme.accentKeyBg, width: 1.5),
                  )
                : null,
            child: Center(
              child: Icon(
                icon,
                size: 20,
                color: selected ? theme.accentKeyBg : theme.secondaryFg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
