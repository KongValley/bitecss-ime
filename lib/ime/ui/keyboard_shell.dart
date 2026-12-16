import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import '../../shared/ime_models.dart';
import '../../shared/ime_settings.dart';
import '../controller/ime_controller.dart';
import '../pinyin/t9.dart';
import 'candidate_bar.dart';
import 'clipboard_popup.dart';
import 'emoji_panel.dart';
import 'ime_theme.dart';
import 'key_button.dart';
import 'skin_panel.dart';

class KeyboardShell extends StatelessWidget {
  const KeyboardShell({
    super.key,
    required this.controller,
  });

  final ImeController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _KeyboardSurface(
        // A pointer, its timers and the floating preview belong to one layout.
        key: ValueKey((controller, controller.layout, controller.candidatesExpanded)),
        controller: controller,
      ),
    );
  }
}

class _KeyboardSurface extends StatefulWidget {
  const _KeyboardSurface({super.key, required this.controller});

  final ImeController controller;

  @override
  State<_KeyboardSurface> createState() => _KeyboardSurfaceState();
}

class _KeyboardSurfaceState extends State<_KeyboardSurface> {
  final _preview = GlobalKey<_KeyPreviewLayerState>();
  final _heldPointers = <int>{};
  late final KeyboardLayout _layout;
  Record? _keyLayout;
  Widget? _keyArea;

  @override
  void initState() {
    super.initState();
    _layout = widget.controller.layout;
    widget.controller.addListener(_cancelOnLayoutChange);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_cancelOnLayoutChange);
    super.dispose();
  }

  void _cancelOnLayoutChange() {
    // An up event can arrive after the controller switches languages but
    // before the next frame unmounts the old keys.
    if (_layout == widget.controller.layout) return;
    for (final pointer in _heldPointers) {
      WidgetsBinding.instance.cancelPointer(pointer);
    }
    _heldPointers.clear();
  }

  void _showPreview(
    int pointer,
    Rect rect,
    String label, {
    bool isAccent = false,
  }) {
    if (!widget.controller.shouldShowKeyPreview) return;
    _preview.currentState?.show(pointer, rect, label, isAccent: isAccent);
  }

  void _hidePreview(int pointer) => _preview.currentState?.hide(pointer);

  void _commitNineKeyChoice(int pointer) {
    final controller = widget.controller;
    if (controller.layout != KeyboardLayout.zhNineKey ||
        !controller.shouldShowKeyPreview) {
      return;
    }
    final choice = _preview.currentState?.selectedCharacter(pointer);
    if (choice != null) controller.onDirectTextKey(choice, triggerFeedback: false);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final theme = controller.theme;

    final shortcuts = controller.showPinyinShortcuts;
    final showBottomClipboard = controller.settings.bottomClipboardBarEnabled;
    final bottomBarHeight = shortcuts || showBottomClipboard
        ? ImeSettings.bottomClipboardBarHeightDp(
            isLandscape: controller.isLandscape,
          )
        : 0.0;

    return Material(
      color: theme.backdrop,
      child: SizedBox(
        height: controller.keyboardHeightDp,
        width: double.infinity,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (theme.backdropPattern.a > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _PixelBackdropPainter(
                      dotColor: theme.backdropPattern,
                    ),
                  ),
                ),
              ),
            Column(
              children: [
                RepaintBoundary(child: CandidateBar(controller: controller)),
                Expanded(
                  child: controller.candidatesExpanded &&
                          controller.isComposing
                      ? ExpandedCandidateGrid(controller: controller)
                      : Listener(
                          onPointerDown: (event) => _heldPointers.add(event.pointer),
                          onPointerMove: (event) => _preview.currentState?.move(event),
                          onPointerUp: (event) => _heldPointers.remove(event.pointer),
                          onPointerCancel: (event) => _heldPointers.remove(event.pointer),
                          child: _buildTypingArea(controller, theme),
                        ),
                ),
                if (shortcuts)
                  _PinyinShortcuts(controller: controller, height: bottomBarHeight)
                else if (showBottomClipboard)
                  _BottomClipboardBar(
                    controller: controller,
                    theme: theme,
                    height: bottomBarHeight,
                  ),
              ],
            ),
            if (controller.clipboardPopupOpen)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                bottom: bottomBarHeight,
                child: ClipboardPopup(controller: controller),
              ),
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: _KeyPreviewLayer(
                    key: _preview,
                    controller: controller,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypingArea(ImeController controller, ImeKeyboardTheme theme) {
    if (!controller.isPinyinBoard && controller.layout != KeyboardLayout.enQwerty) {
      return _buildKeys(controller, theme);
    }

    // Reuse the keys across candidate updates. The T9 rail listens separately.
    final layout = (
      controller.settings,
      theme,
      controller.isLandscape,
      controller.isChineseMode,
      controller.shiftMode,
      controller.editor.imeAction,
    );
    if (_keyLayout != layout) {
      _keyArea = RepaintBoundary(child: _buildKeys(controller, theme));
      _keyLayout = layout;
    }
    return _keyArea!;
  }

  Widget _buildKeys(ImeController controller, ImeKeyboardTheme theme) {
    final board = _buildBody(controller, theme);
    if (controller.isLandscape ||
        !const {
          KeyboardLayout.zhQwerty,
          KeyboardLayout.zhNineKey,
          KeyboardLayout.enQwerty,
        }.contains(controller.layout)) {
      return board;
    }
    final settings = controller.settings;
    final keys = settings.numberRow
        ? Column(
            children: [
              SizedBox(
                height: 42,
                child: Row(
                  children: [
                    for (final digit in '1234567890'.split(''))
                      Expanded(
                        child: buildImeKey(
                          key: ValueKey('digit_$digit'),
                          theme: theme,
                          kind: ImeKeyKind.function,
                          animateFeedback: settings.keyAnimationEnabled,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 3),
                          onTap: () => controller.onDirectTextKey(digit),
                          child: Text(digit),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(child: board),
            ],
          )
        : board;
    if (settings.handMode == ImeHandMode.full) return keys;
    final left = settings.handMode == ImeHandMode.left;
    return LayoutBuilder(builder: (context, constraints) {
      final gutter = (constraints.maxWidth * 0.16)
          .clamp(0.0, (constraints.maxWidth - 276).clamp(0.0, 96.0));
      if (gutter < 36) return keys;
      return Row(
        textDirection: left ? TextDirection.ltr : TextDirection.rtl,
        children: [
          Expanded(child: keys),
          SizedBox(
            width: gutter.toDouble(),
            child: IconButton(
              key: const ValueKey('hand_expand'),
              tooltip: '恢复全宽键盘',
              color: theme.secondaryFg,
              onPressed: controller.restoreFullWidth,
              icon: Icon(left ? Icons.chevron_right : Icons.chevron_left),
            ),
          ),
        ],
      );
    });
  }

  Widget _buildBody(ImeController controller, ImeKeyboardTheme theme) {
    return switch (controller.layout) {
      KeyboardLayout.zhQwerty || KeyboardLayout.enQwerty => _QwertyBoard(
          controller: controller,
          theme: theme,
          onPreviewShow: _showPreview,
          onPreviewHide: _hidePreview,
        ),
      KeyboardLayout.zhNineKey => _NineKeyBoard(
          controller: controller,
          theme: theme,
          onPreviewShow: _showPreview,
          onPreviewHide: _hidePreview,
          onChoiceRelease: _commitNineKeyChoice,
        ),
      KeyboardLayout.symbols1 || KeyboardLayout.symbols2 => _SymbolsBoard(
          controller: controller,
          theme: theme,
          secondPage: controller.layout == KeyboardLayout.symbols2,
          onPreviewShow: _showPreview,
          onPreviewHide: _hidePreview,
        ),
      KeyboardLayout.numpad => _NumpadBoard(
          controller: controller,
          theme: theme,
        ),
      KeyboardLayout.emoji => EmojiPanel(controller: controller),
      KeyboardLayout.editTools => _EditToolsBoard(
          controller: controller,
          theme: theme,
        ),
      KeyboardLayout.skinPicker => SkinPanel(controller: controller),
    };
  }
}

class _PinyinShortcuts extends StatelessWidget {
  const _PinyinShortcuts({required this.controller, required this.height});

  final ImeController controller;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = controller.theme;
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: '选择输入法',
              color: theme.keyFg,
              onPressed: controller.showInputMethodPicker,
              icon: const Icon(Icons.keyboard_alt_outlined, size: 25),
            ),
            IconButton(
              key: const ValueKey('pinyin_clipboard_shortcut'),
              tooltip: '剪贴板',
              onPressed: () => controller.toggleClipboardPopup(anchorRight: true),
              icon: ClipboardStackIcon(
                size: 26,
                color: controller.clipboardPopupOpen ? theme.accentKeyBg : theme.keyFg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Optional bottom clipboard strip with symmetric left/right quick buttons so
/// either thumb can open the anchored clipboard popup.
class _BottomClipboardBar extends StatelessWidget {
  const _BottomClipboardBar({
    required this.controller,
    required this.theme,
    required this.height,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;
  final double height;

  @override
  Widget build(BuildContext context) {
    final popupOpen = controller.clipboardPopupOpen;
    final leftActive = popupOpen && !controller.clipboardAnchorRight;
    final rightActive = popupOpen && controller.clipboardAnchorRight;

    return Container(
      key: const ValueKey('bottom_clipboard_bar'),
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: theme.toolbarBg,
        border: theme.isPixel
            ? Border(
                top: BorderSide(color: theme.divider, width: 1.5),
              )
            : null,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _BottomClipboardButton(
            key: const ValueKey('bottom_clipboard_left'),
            active: leftActive,
            theme: theme,
            onTap: () => controller.toggleClipboardPopup(anchorRight: false),
          ),
          _BottomClipboardButton(
            key: const ValueKey('bottom_clipboard_right'),
            active: rightActive,
            theme: theme,
            onTap: () => controller.toggleClipboardPopup(anchorRight: true),
          ),
        ],
      ),
    );
  }
}

class _BottomClipboardButton extends StatelessWidget {
  const _BottomClipboardButton({
    super.key,
    required this.active,
    required this.theme,
    required this.onTap,
  });

  final bool active;
  final ImeKeyboardTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(theme.isPixel ? 0 : 10);
    return Semantics(
      button: true,
      label: '剪贴板',
      child: Material(
        color: active ? theme.candidatePrimaryBg : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            width: 44,
            height: 32,
            decoration: active && theme.isPixel
                ? BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(
                      color: theme.accentKeyBg,
                      width: 1.5,
                    ),
                  )
                : null,
            child: Center(
              child: ClipboardStackIcon(
                color: active ? theme.accentKeyBg : theme.secondaryFg,
                size: 21,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The most recent long press owns the bubble until its pointer is released.
class _KeyPreviewLayer extends StatefulWidget {
  const _KeyPreviewLayer({super.key, required this.controller});

  final ImeController controller;

  @override
  State<_KeyPreviewLayer> createState() => _KeyPreviewLayerState();
}

class _KeyPreviewLayerState extends State<_KeyPreviewLayer> {
  ({int pointer, Rect rect, String label, bool isAccent, double width})? _preview;
  _NineKeyChoices? _choices;

  void show(
    int pointer,
    Rect globalRect,
    String label, {
    bool isAccent = false,
  }) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final origin = box.localToGlobal(Offset.zero);
    final rect = globalRect.shift(-origin);
    final letters = widget.controller.layout == KeyboardLayout.zhNineKey
        ? kT9DigitLetters[label]
        : null;
    setState(() {
      _preview = (
        pointer: pointer,
        rect: rect,
        label: label,
        isAccent: isAccent,
        width: box.size.width,
      );
      _choices = letters == null
          ? null
          : _NineKeyChoices(letters, label, rect, box.size.width, origin);
    });
  }

  void move(PointerMoveEvent event) {
    final choices = _choices;
    if (choices == null || _preview?.pointer != event.pointer) return;
    final index = choices.indexFor(event);
    if (index != choices.selected) setState(() => choices.selected = index);
  }

  String? selectedCharacter(int pointer) {
    final choices = _choices;
    if (choices == null || _preview?.pointer != pointer) return null;
    return choices.characters[choices.selected];
  }

  void hide(int pointer) {
    if (_preview?.pointer != pointer) return;
    setState(() {
      _preview = null;
      _choices = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final preview = _preview;
    final choices = _choices;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (choices != null && controller.shouldShowKeyPreview)
          _NineKeyChoiceStrip(choices: choices, theme: controller.theme)
        else if (preview != null && controller.shouldShowKeyPreview)
          _KeyPreviewBubble(
            key: ValueKey(preview.pointer),
            keyRect: preview.rect,
            label: preview.label,
            isAccent: preview.isAccent,
            animate: controller.settings.keyAnimationEnabled,
            theme: controller.theme,
            shellWidth: preview.width,
          ),
      ],
    );
  }
}

class _NineKeyChoices {
  _NineKeyChoices(
    String letters,
    String digit,
    Rect keyRect,
    this.shellWidth,
    this.origin,
  ) : characters = '$letters$digit${letters.toLowerCase()}',
      selected = letters.length {
    final width = math.min(characters.length * 28.0 + 2 * padding, shellWidth - 12);
    final left = (keyRect.center.dx - width / 2).clamp(6.0, shellWidth - width - 6);
    bounds = Rect.fromLTWH(left, math.max(2.0, keyRect.top - 54), width, 54);
  }

  static const padding = 12.0;
  final String characters;
  final double shellWidth;
  final Offset origin;
  late final Rect bounds;
  int selected;
  double? _startX;

  int indexFor(PointerMoveEvent event) {
    final position = event.position - origin;
    final start = _startX ??= position.dx - event.delta.dx;
    final middle = characters.length ~/ 2;
    final cell = (bounds.width - 2 * padding) / characters.length;
    // Point at a character inside the strip, or slide relative to the
    // original touch below it. Shorten the travel near screen edges.
    final dx = position.dx - start;
    final room = dx < 0 ? start : shellWidth - start;
    final step = math.min(cell, math.max(1.0, (room - 6) / middle));
    final offset = position.dy <= bounds.bottom
        ? (position.dx - bounds.center.dx) / cell
        : dx / step;
    return (middle + offset.round()).clamp(0, characters.length - 1);
  }
}

class _NineKeyChoiceStrip extends StatelessWidget {
  const _NineKeyChoiceStrip({required this.choices, required this.theme});

  final _NineKeyChoices choices;
  final ImeKeyboardTheme theme;

  @override
  Widget build(BuildContext context) {
    return Positioned.fromRect(
      rect: choices.bounds,
      child: DecoratedBox(
        key: const ValueKey('nine_key_choices'),
        decoration: BoxDecoration(
          color: theme.previewBg,
          borderRadius: BorderRadius.circular(theme.isPixel ? 0 : 6),
          boxShadow: [
            BoxShadow(
              color: theme.previewShadow,
              blurRadius: theme.isPixel ? 0 : 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _NineKeyChoices.padding),
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              for (var index = 0; index < choices.characters.length; index++)
                Expanded(child: _character(index)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _character(int index) {
    final selected = index == choices.selected;
    final classic = theme.skin == ImeSkin.classic;
    final highlight = classic ? ImeKeyboardTheme.previewSelection : theme.accentKeyBg;
    final onHighlight = classic ? Colors.white : theme.accentKeyFg;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? highlight : Colors.transparent,
        borderRadius: BorderRadius.circular(theme.isPixel ? 0 : 5),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          choices.characters[index],
          maxLines: 1,
          style: TextStyle(
            color: selected ? onHighlight : theme.previewFg,
            fontFamily: theme.keyFontFamily,
            fontSize: 25,
            height: 1.1,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _KeyPreviewBubble extends StatelessWidget {
  const _KeyPreviewBubble({
    super.key,
    required this.keyRect,
    required this.label,
    required this.isAccent,
    required this.animate,
    required this.theme,
    required this.shellWidth,
  });

  final Rect keyRect;
  final String label;
  final bool isAccent;
  final bool animate;
  final ImeKeyboardTheme theme;
  final double shellWidth;

  @override
  Widget build(BuildContext context) {
    const tail = 7.0;
    const bubbleHeight = 56.0 + tail;
    final bubbleWidth = (54.0 + (label.length - 1) * 20.0).clamp(54.0, 164.0);
    final maxLeft = shellWidth > bubbleWidth + 12
        ? shellWidth - bubbleWidth - 6.0
        : 6.0;
    final left = (keyRect.center.dx - bubbleWidth / 2).clamp(6.0, maxLeft);
    final highlightLabel = isAccent && theme.skin == ImeSkin.classic;
    final highlightBubble = isAccent && !highlightLabel;
    final top = (keyRect.top - bubbleHeight + (highlightLabel ? 4 : 14))
        .clamp(2.0, 1000.0);

    return Positioned(
      left: left,
      top: top,
      width: bubbleWidth,
      height: bubbleHeight,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: animate ? 0.25 : 1.0, end: 1.0),
        duration: animate ? const Duration(milliseconds: 60) : Duration.zero,
        builder: (context, t, child) {
          if (!animate) return child!;
          final scale = lerpDouble(
            0.82,
            isAccent ? 1.06 : 1.0,
            Curves.easeOutBack.transform(t),
          )!;
          final dy = lerpDouble(8.0, 0.0, Curves.easeOutCubic.transform(t))!;
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, dy),
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.bottomCenter,
                child: child,
              ),
            ),
          );
        },
        child: CustomPaint(
          painter: _PreviewBubblePainter(
            fill: highlightBubble ? theme.accentKeyBg : theme.previewBg,
            border: highlightBubble ? theme.accentKeyBorder : theme.previewBorder,
            shadow: highlightBubble ? theme.accentKeyGlow : theme.previewShadow,
            tail: tail,
            tailCenterX: keyRect.center.dx - left,
            radius: theme.previewBorderRadius,
            borderWidth: theme.keyBorderWidth,
            isPixel: theme.isPixel,
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: tail),
            child: Center(
              child: highlightLabel
                  ? Container(
                      constraints: const BoxConstraints(minWidth: 26),
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                      decoration: BoxDecoration(
                        color: ImeKeyboardTheme.previewSelection,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          height: 1.1,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    )
                  : Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        color: isAccent ? theme.accentKeyFg : theme.previewFg,
                        fontSize: 28,
                        height: 1.1,
                        fontFamily: theme.keyFontFamily,
                        fontWeight: theme.isPixel ? FontWeight.w700 : FontWeight.w600,
                        letterSpacing: 1,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewBubblePainter extends CustomPainter {
  const _PreviewBubblePainter({
    required this.fill,
    required this.border,
    required this.shadow,
    required this.tail,
    required this.tailCenterX,
    required this.radius,
    this.borderWidth = 1.0,
    this.isPixel = false,
  });

  final Color fill;
  final Color border;
  final Color shadow;
  final double tail;
  final double tailCenterX;
  final double radius;
  final double borderWidth;
  final bool isPixel;

  @override
  void paint(Canvas canvas, Size size) {
    final bodyBottom = size.height - tail;
    if (isPixel) {
      const tailHalf = 6.0;
      const minTailX = 10.0;
      final maxTailX = (size.width - 10.0).clamp(minTailX, size.width);
      final tx = tailCenterX.clamp(minTailX, maxTailX);

      final path = Path()
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, bodyBottom)
        ..lineTo(tx + tailHalf, bodyBottom)
        ..lineTo(tx + tailHalf, bodyBottom + tail * 0.5)
        ..lineTo(tx + tailHalf * 0.45, bodyBottom + tail * 0.5)
        ..lineTo(tx + tailHalf * 0.45, size.height)
        ..lineTo(tx - tailHalf * 0.45, size.height)
        ..lineTo(tx - tailHalf * 0.45, bodyBottom + tail * 0.5)
        ..lineTo(tx - tailHalf, bodyBottom + tail * 0.5)
        ..lineTo(tx - tailHalf, bodyBottom)
        ..lineTo(0, bodyBottom)
        ..close();

      // Crisp zero-blur pixel shadow offset down-right.
      canvas.save();
      canvas.translate(3, 3);
      canvas.drawPath(path, Paint()..color = shadow);
      canvas.restore();

      canvas.drawPath(path, Paint()..color = fill);
      canvas.drawPath(
        path,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..strokeJoin = StrokeJoin.miter,
      );
      return;
    }

    final r = radius;
    const tailHalf = 7.0;
    final minTailX = r + tailHalf;
    final maxTailX = (size.width - r - tailHalf).clamp(minTailX, size.width);
    final tx = tailCenterX.clamp(minTailX, maxTailX);

    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(size.width - r, 0)
      ..arcToPoint(Offset(size.width, r), radius: Radius.circular(r))
      ..lineTo(size.width, bodyBottom - r)
      ..arcToPoint(Offset(size.width - r, bodyBottom), radius: Radius.circular(r))
      ..lineTo(tx + tailHalf, bodyBottom)
      ..lineTo(tx, size.height)
      ..lineTo(tx - tailHalf, bodyBottom)
      ..lineTo(r, bodyBottom)
      ..arcToPoint(Offset(0, bodyBottom - r), radius: Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..close();

    canvas.drawShadow(path, shadow, 8, false);

    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth,
    );
  }

  @override
  bool shouldRepaint(covariant _PreviewBubblePainter oldDelegate) {
    return oldDelegate.fill != fill ||
        oldDelegate.border != border ||
        oldDelegate.shadow != shadow ||
        oldDelegate.tail != tail ||
        oldDelegate.tailCenterX != tailCenterX ||
        oldDelegate.radius != radius ||
        oldDelegate.borderWidth != borderWidth ||
        oldDelegate.isPixel != isPixel;
  }
}

/// Subtle retro dot-matrix texture drawn behind pixel-skin keys.
class _PixelBackdropPainter extends CustomPainter {
  const _PixelBackdropPainter({required this.dotColor});

  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 8.0;
    const dotSize = 1.5;
    final paint = Paint()..color = dotColor;
    for (var y = 4.0; y < size.height; y += spacing) {
      for (var x = 4.0; x < size.width; x += spacing) {
        canvas.drawRect(Rect.fromLTWH(x, y, dotSize, dotSize), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelBackdropPainter oldDelegate) {
    return oldDelegate.dotColor != dotColor;
  }
}

BorderRadius _capCorners(ImeKeyboardTheme theme) => theme.isPixel
    ? BorderRadius.zero
    : const BorderRadius.all(Radius.circular(4.5));

class _KeyLabel extends StatelessWidget {
  const _KeyLabel(this.text, {this.size = 17});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w400, height: 1.1),
      ),
    );
  }
}

class _PinyinLegend extends StatelessWidget {
  const _PinyinLegend(this.label, this.hint, {required this.theme, required this.size});

  final String label;
  final String hint;
  final ImeKeyboardTheme theme;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(hint, style: TextStyle(color: theme.hintFg, fontSize: 11, height: 1)),
            Text(label, style: TextStyle(fontSize: size, height: 1.1, fontWeight: FontWeight.w400)),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

Widget _backspaceKey(ImeController controller, ImeKeyboardTheme theme, EdgeInsets margin) {
  return buildImeKey(
    theme: theme,
    margin: margin,
    corners: controller.isPinyinBoard ? _capCorners(theme) : null,
    kind: ImeKeyKind.function,
    autoRepeat: true,
    animateFeedback: controller.settings.keyAnimationEnabled,
    onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.delete),
    onRepeat: () => controller.triggerKeyFeedback(ImeFeedbackType.delete),
    onTap: () => controller.onBackspace(triggerFeedback: false),
    child: Icon(Icons.backspace_outlined, size: controller.isPinyinBoard ? 24 : 20),
  );
}

class _QwertyBoard extends StatelessWidget {
  const _QwertyBoard({
    required this.controller,
    required this.theme,
    required this.onPreviewShow,
    required this.onPreviewHide,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;
  final KeyPreviewShowCallback onPreviewShow;
  final ValueChanged<int> onPreviewHide;

  static const _letters = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
  static const _hints = ['1234567890', '~!@/%""*?', '()-_:;、'];

  bool get _isZh => controller.layout == KeyboardLayout.zhQwerty;
  EdgeInsets get _keyMargin => EdgeInsets.symmetric(
    horizontal: _isZh ? 2.8 : 1.4,
    vertical: controller.isLandscape ? 3 : 5.3,
  );

  @override
  Widget build(BuildContext context) {
    final margin = _keyMargin;
    final animate = controller.settings.keyAnimationEnabled;
    return Padding(
      padding: _isZh ? const EdgeInsets.symmetric(horizontal: 3) : const EdgeInsets.all(4),
      child: Column(
        children: [
          for (var row = 0; row < _letters.length; row++)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (row == 1) const Spacer(flex: 5),
                  if (row == 2)
                    Expanded(
                      flex: 15,
                      child: _isZh
                          ? buildImeKey(
                              theme: theme,
                              corners: _capCorners(theme),
                              kind: ImeKeyKind.function,
                              margin: margin,
                              animateFeedback: animate,
                              onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.function),
                              onTap: () => controller.onCharacterKey("'", triggerFeedback: false),
                              child: const _KeyLabel('分词', size: 16),
                            )
                          : _buildShiftKey(controller.shiftMode != ShiftMode.off),
                    ),
                  for (var i = 0; i < _letters[row].length; i++)
                    Expanded(
                      flex: 10,
                      child: _buildCharKey(
                        lower: _letters[row][i],
                        hint: _isZh || row == 0 ? _hints[row][i] : null,
                        showUpper: _isZh || controller.shiftMode != ShiftMode.off,
                      ),
                    ),
                  if (row == 1) const Spacer(flex: 5),
                  if (row == 2)
                    Expanded(
                      flex: 15,
                      child: _backspaceKey(controller, theme, margin),
                    ),
                ],
              ),
            ),
          Expanded(
            child: _BottomKeyRow(
              controller: controller,
              theme: theme,
              margin: margin,
              onPreviewShow: onPreviewShow,
              onPreviewHide: onPreviewHide,
            ),
          ),
        ],
      ),
    );
  }

  /// Shift key: classic hollow `⇧` outline when off, solid filled arrow for
  /// one-shot Shift, and solid arrow with underline bar for Caps Lock.
  Widget _buildShiftKey(bool active) {
    final mode = controller.shiftMode;
    return buildImeKey(
      theme: theme,
      margin: _keyMargin,
      kind: active ? ImeKeyKind.accent : ImeKeyKind.function,
      animateFeedback: controller.settings.keyAnimationEnabled,
      onPressDown: () =>
          controller.triggerKeyFeedback(ImeFeedbackType.function),
      onTap: () => controller.onShiftPressed(triggerFeedback: false),
      child: _ShiftKeyGlyph(
        key: const ValueKey('shift_key_icon'),
        mode: mode,
        color: active ? theme.accentKeyFg : theme.keyFg,
        pixel: theme.isPixel,
      ),
    );
  }

  Widget _buildCharKey({
    required String lower,
    String? hint,
    required bool showUpper,
  }) {
    final label = showUpper ? lower.toUpperCase() : lower;
    return buildImeKey(
      theme: theme,
      margin: _keyMargin,
      kind: ImeKeyKind.normal,
      animateFeedback: controller.settings.keyAnimationEnabled,
      corners: _isZh ? _capCorners(theme) : null,
      hintLabel: _isZh ? null : hint,
      hintColor: theme.hintFg,
      previewLabel: label,
      longPressPreviewLabel: hint,
      onPreviewShow: onPreviewShow,
      onPreviewHide: onPreviewHide,
      onPressDown: () =>
          controller.triggerKeyFeedback(ImeFeedbackType.standard),
      onLongPressFeedback: hint == null
          ? null
          : () => controller.triggerKeyFeedback(ImeFeedbackType.longPress),
      onTap: () => controller.onCharacterKey(lower, triggerFeedback: false),
      onSwipeUp: hint == null
          ? null
          : () => controller.onDirectTextKey(hint, triggerFeedback: false),
      onLongPress: hint == null
          ? null
          : () => controller.onDirectTextKey(hint, triggerFeedback: false),
      child: _isZh
          ? _PinyinLegend(label, hint!, theme: theme, size: 20)
          : Text(label, style: TextStyle(fontSize: theme.isPixel ? 20 : 22)),
    );
  }
}

/// Standard mobile keyboard Shift / Caps Lock glyph (`⇧` / filled `⇧` / `⇪`).
class _ShiftKeyGlyph extends StatelessWidget {
  const _ShiftKeyGlyph({
    super.key,
    required this.mode,
    required this.color,
    this.pixel = false,
  });

  final ShiftMode mode;
  final Color color;
  final bool pixel;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size.square(22),
      painter: _ShiftKeyPainter(mode: mode, color: color, pixel: pixel),
    );
  }
}

class _ShiftKeyPainter extends CustomPainter {
  const _ShiftKeyPainter({
    required this.mode,
    required this.color,
    this.pixel = false,
  });

  final ShiftMode mode;
  final Color color;
  final bool pixel;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final isCapsLock = mode == ShiftMode.capsLock;
    final isFilled = mode != ShiftMode.off;

    if (pixel) {
      // Stepped 8-bit arrow aligned to a 9x9 pixel grid.
      final u = w / 9.0;
      final paint = Paint()..color = color;
      void px(int x, int y, [int cols = 1, int rows = 1]) {
        canvas.drawRect(Rect.fromLTWH(x * u, y * u, cols * u, rows * u), paint);
      }

      if (isFilled) {
        px(4, 1);
        px(3, 2, 3);
        px(2, 3, 5);
        px(1, 4, 7);
        px(3, 5, 3, isCapsLock ? 2 : 3);
      } else {
        px(4, 1);
        px(3, 2);
        px(5, 2);
        px(2, 3);
        px(6, 3);
        px(1, 4, 3);
        px(5, 4, 3);
        px(3, 5, 1, 2);
        px(5, 5, 1, 2);
        px(3, 7, 3);
      }
      if (isCapsLock) {
        px(2, 8, 5);
      }
      return;
    }

    // Shift slightly upward in Caps Lock mode to make room for the base bar.
    final topY = isCapsLock ? h * 0.08 : h * 0.14;
    final midY = isCapsLock ? h * 0.44 : h * 0.51;
    final botY = isCapsLock ? h * 0.70 : h * 0.84;

    final arrow = Path()
      ..moveTo(w * 0.50, topY)
      ..lineTo(w * 0.85, midY)
      ..lineTo(w * 0.65, midY)
      ..lineTo(w * 0.65, botY)
      ..lineTo(w * 0.35, botY)
      ..lineTo(w * 0.35, midY)
      ..lineTo(w * 0.15, midY)
      ..close();

    if (isFilled) {
      canvas.drawPath(
        arrow,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        arrow,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawPath(
        arrow,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }

    if (isCapsLock) {
      final bar = RRect.fromRectAndRadius(
        Rect.fromLTRB(w * 0.32, h * 0.82, w * 0.68, h * 0.92),
        Radius.circular(h * 0.05),
      );
      canvas.drawRRect(bar, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _ShiftKeyPainter oldDelegate) {
    return oldDelegate.mode != mode ||
        oldDelegate.color != color ||
        oldDelegate.pixel != pixel;
  }
}

/// T9 uses the same left column for punctuation and syllable selection.
class _NineKeyBoard extends StatelessWidget {
  const _NineKeyBoard({
    required this.controller,
    required this.theme,
    required this.onPreviewShow,
    required this.onPreviewHide,
    required this.onChoiceRelease,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;
  final KeyPreviewShowCallback onPreviewShow;
  final ValueChanged<int> onPreviewHide;
  final ValueChanged<int> onChoiceRelease;

  static const _keyMargin = EdgeInsets.symmetric(horizontal: 2.6, vertical: 3);
  static const _idlePunctuations = ['，', '。', '？', '！'];

  @override
  Widget build(BuildContext context) {
    final animate = controller.settings.keyAnimationEnabled;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        children: [
          Expanded(
            flex: 3,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 16,
                  child: RepaintBoundary(
                    child: ListenableBuilder(
                      listenable: controller,
                      builder: (context, _) => _buildLeftRail(),
                    ),
                  ),
                ),
                for (var col = 0; col < 3; col++)
                  Expanded(
                    flex: 23,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var row = 0; row < 3; row++)
                          Expanded(child: _digitKey('${row * 3 + col + 1}')),
                      ],
                    ),
                  ),
                Expanded(
                  flex: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _backspaceKey(controller, theme, _keyMargin)),
                      Expanded(
                        child: buildImeKey(
                          theme: theme,
                          margin: _keyMargin,
                          corners: _capCorners(theme),
                          kind: ImeKeyKind.function,
                          animateFeedback: animate,
                          onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.delete),
                          onTap: () => controller.clearComposing(triggerFeedback: false),
                          child: const _KeyLabel('清除', size: 14),
                        ),
                      ),
                      Expanded(
                        child: buildImeKey(
                          theme: theme,
                          margin: _keyMargin,
                          corners: _capCorners(theme),
                          kind: ImeKeyKind.function,
                          animateFeedback: animate,
                          onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.standard),
                          onTap: () => controller.onDirectTextKey('0', triggerFeedback: false),
                          child: const _KeyLabel('0', size: 19),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _BottomKeyRow(
              controller: controller,
              theme: theme,
              margin: _keyMargin,
              onPreviewShow: onPreviewShow,
              onPreviewHide: onPreviewHide,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftRail() {
    final syllables = controller.t9SyllableKeys;
    final showSyllables = controller.isComposing && syllables.isNotEmpty;
    final locked = controller.t9LockedSyllable;
    final radius = _capCorners(theme);
    final itemRadius = BorderRadius.circular(theme.isPixel ? 0 : 8);

    return Padding(
      padding: _keyMargin,
      child: Container(
        decoration: BoxDecoration(
          color: theme.keyBg,
          borderRadius: radius,
          border: theme.isPixel
              ? Border.all(
                  color: theme.functionKeyBorder,
                  width: theme.keyBorderWidth,
                )
              : null,
          boxShadow: [
            BoxShadow(color: theme.keyShadow, offset: Offset(0, theme.isPixel ? 2.4 : 1.2)),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: showSyllables
              ? KeyedSubtree(
                  key: const ValueKey('nine_key_syllable_rail'),
                  child: ListView.builder(
                    key: ValueKey((controller.composingRaw, locked)),
                    scrollCacheExtent: const ScrollCacheExtent.pixels(76),
                    padding: EdgeInsets.zero,
                    itemCount: syllables.length,
                    itemExtentBuilder: (_, dimensions) =>
                        dimensions.viewportMainAxisExtent / 4,
                    itemBuilder: (context, index) {
                      final syl = syllables[index];
                      final selected = syl == locked;
                      return Material(
                        color: selected
                            ? theme.selectedSyllableBg
                            : Colors.transparent,
                        borderRadius: itemRadius,
                        child: InkWell(
                          borderRadius: itemRadius,
                          overlayColor: WidgetStatePropertyAll(
                            theme.functionKeyRipple,
                          ),
                          onTap: () => controller.toggleT9LockedSyllable(syl),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: index == 0
                                  ? null
                                  : Border(
                                      top: BorderSide(
                                        color: theme.backdrop,
                                        width: theme.isPixel ? 1 : 0.5,
                                      ),
                                    ),
                            ),
                            child: Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    syl.split("'").last,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontFamily: theme.keyFontFamily,
                                      fontWeight: selected || theme.isPixel
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                      color: theme.keyFg,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < _idlePunctuations.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: theme.isPixel ? 1.0 : 0.6,
                          color: theme.backdrop,
                        ),
                      Expanded(
                        child: InkWell(
                          onTap: () => controller
                              .onDirectTextKey(_idlePunctuations[i]),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Text(
                                _idlePunctuations[i],
                                style: TextStyle(
                                  fontSize: 17,
                                  fontFamily: theme.keyFontFamily,
                                  fontWeight: theme.isPixel
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                  color: theme.keyFg,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _digitKey(String digit) {
    final label = digit == '1' ? '分词' : kT9DigitLetters[digit]!;
    final canChoose = digit != '1' && controller.shouldShowKeyPreview;
    return buildImeKey(
      theme: theme,
      margin: _keyMargin,
      corners: _capCorners(theme),
      kind: ImeKeyKind.normal,
      animateFeedback: controller.settings.keyAnimationEnabled,
      previewLabel: label,
      longPressPreviewLabel: digit,
      onPreviewShow: onPreviewShow,
      onPreviewHide: onPreviewHide,
      onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.standard),
      onLongPressFeedback: () => controller.triggerKeyFeedback(ImeFeedbackType.longPress),
      onTap: () {
        if (digit == '1') {
          controller.onNineKeySeparator(triggerFeedback: false);
        } else {
          controller.onNineKeyDigit(digit, triggerFeedback: false);
        }
      },
      onLongPress: canChoose
          ? null
          : () => controller.onDirectTextKey(digit, triggerFeedback: false),
      onLongPressRelease: canChoose ? onChoiceRelease : null,
      child: _PinyinLegend(label, digit, theme: theme, size: digit == '1' ? 14 : 18.5),
    );
  }
}

class _BottomKeyRow extends StatelessWidget {
  const _BottomKeyRow({
    required this.controller,
    required this.theme,
    required this.margin,
    required this.onPreviewShow,
    required this.onPreviewHide,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;
  final EdgeInsets margin;
  final KeyPreviewShowCallback onPreviewShow;
  final ValueChanged<int> onPreviewHide;

  @override
  Widget build(BuildContext context) {
    final zh = controller.isPinyinBoard;
    final nine = controller.layout == KeyboardLayout.zhNineKey;
    final corners = zh ? _capCorners(theme) : null;
    final animate = controller.settings.keyAnimationEnabled;
    final languageKey = buildImeKey(
      theme: theme,
      margin: margin,
      corners: corners,
      kind: ImeKeyKind.function,
      animateFeedback: animate,
      onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.function),
      onLongPressFeedback: () => controller.triggerKeyFeedback(ImeFeedbackType.longPress),
      onTap: () => controller.toggleLanguage(triggerFeedback: false),
      onLongPress: () => controller.showInputMethodPicker(triggerFeedback: false),
      child: Semantics(
        label: zh ? '切换到英文' : '切换到中文',
        excludeSemantics: true,
        child: const _KeyLabel('中/英', size: 14),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: nine ? 16 : (zh ? 14 : 15),
          child: buildImeKey(
            theme: theme,
            margin: margin,
            corners: controller.usePinyinToolbar
                ? corners!.copyWith(bottomLeft: const Radius.circular(24))
                : corners,
            kind: ImeKeyKind.function,
            animateFeedback: animate,
            onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.function),
            onTap: () => controller.openSymbols(triggerFeedback: false),
            child: zh ? const _KeyLabel('符') : const _KeyLabel('?123', size: 13.5),
          ),
        ),
        if (zh)
          Expanded(
            flex: nine ? 16 : 12,
            child: buildImeKey(
              theme: theme,
              margin: margin,
              corners: corners,
              kind: ImeKeyKind.function,
              animateFeedback: animate,
              onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.function),
              onTap: () => controller.openNumpad(triggerFeedback: false),
              child: const _KeyLabel('123', size: 16),
            ),
          ),
        if (!nine) Expanded(flex: 10, child: _punctuation(zh ? '，' : ',')),
        if (!zh) Expanded(flex: 11, child: languageKey),
        Expanded(
          flex: nine ? 37 : (zh ? 27 : 39),
          child: _SpaceKey(
            controller: controller,
            theme: theme,
            margin: margin,
            isZh: zh,
            label: zh ? '空格' : 'English',
          ),
        ),
        if (!nine) Expanded(flex: 10, child: _punctuation(zh ? '。' : '.')),
        if (zh) Expanded(flex: nine ? 16 : 12, child: languageKey),
        Expanded(
          flex: nine || !zh ? 16 : 14,
          child: _EnterActionKey(controller: controller, theme: theme, margin: margin),
        ),
      ],
    );
  }

  Widget _punctuation(String text) {
    final zh = controller.isPinyinBoard;
    final alternate = switch (text) {
      '，' => "'",
      '。' => '？',
      '.' => '?',
      _ => null,
    };
    return buildImeKey(
      theme: theme,
      margin: margin,
      corners: zh ? _capCorners(theme) : null,
      kind: zh ? ImeKeyKind.normal : ImeKeyKind.function,
      animateFeedback: controller.settings.keyAnimationEnabled,
      previewLabel: text,
      hintLabel: zh ? null : alternate,
      longPressPreviewLabel: alternate,
      onPreviewShow: onPreviewShow,
      onPreviewHide: onPreviewHide,
      onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.standard),
      onTap: () => controller.onDirectTextKey(text, triggerFeedback: false),
      onLongPressFeedback: () => controller.triggerKeyFeedback(ImeFeedbackType.longPress),
      onLongPress: alternate == null ? null : () {
        if (alternate == "'") {
          controller.onCharacterKey(alternate, triggerFeedback: false);
        } else {
          controller.onDirectTextKey(alternate, triggerFeedback: false);
        }
      },
      child: Padding(
        padding: EdgeInsets.only(left: zh ? 6 : 0, bottom: zh ? 3 : 0),
        child: _KeyLabel(text, size: 18),
      ),
    );
  }
}

class _SpaceKey extends StatefulWidget {
  const _SpaceKey({
    required this.controller,
    required this.theme,
    required this.isZh,
    required this.label,
    this.margin,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;
  final bool isZh;
  final String label;
  final EdgeInsetsGeometry? margin;

  @override
  State<_SpaceKey> createState() => _SpaceKeyState();
}

class _SpaceKeyState extends State<_SpaceKey> {
  bool _scrubbing = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final controller = widget.controller;
    final chevronColor = _scrubbing ? theme.accentKeyBg : theme.hintFg;
    final labelColor = _scrubbing ? theme.accentKeyBg : theme.secondaryFg;
    final label = _scrubbing
        ? (widget.isZh ? '滑动光标' : 'Cursor')
        : widget.label;

    return buildImeKey(
      theme: theme,
      kind: ImeKeyKind.normal,
      animateFeedback: controller.settings.keyAnimationEnabled,
      highlighted: _scrubbing,
      corners: widget.isZh ? _capCorners(theme) : null,
      margin: widget.margin ?? kImeKeyMargin,
      onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.space),
      onTap: () => controller.onSpace(triggerFeedback: false),
      onHorizontalScrubStep: (steps) {
        controller.moveCursor(steps);
      },
      onScrubStateChanged: (active) {
        if (!mounted || _scrubbing == active) return;
        setState(() {
          _scrubbing = active;
        });
      },
      child: widget.isZh && !_scrubbing
          ? _KeyLabel(label)
          : FittedBox(fit: BoxFit.scaleDown, child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chevron_left_rounded,
            size: _scrubbing ? 15 : 13,
            color: chevronColor,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: _scrubbing ? FontWeight.w600 : FontWeight.w500,
              color: labelColor,
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.chevron_right_rounded,
            size: _scrubbing ? 15 : 13,
            color: chevronColor,
          ),
        ],
      )),
    );
  }
}

class _EnterActionKey extends StatelessWidget {
  const _EnterActionKey({
    required this.controller,
    required this.theme,
    this.margin,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _buildKey(),
    );
  }

  Widget _buildKey() {
    final action = controller.editor.imeAction;
    final pinyin = controller.isPinyinBoard;
    final label = controller.isComposing
        ? '确定'
        : (controller.isChineseMode ? action.zhLabel : action.enLabel);
    final icon = switch (action.id) {
      'search' => Icons.search_rounded,
      'send' => Icons.send_rounded,
      'done' => Icons.check_rounded,
      'next' => Icons.arrow_forward_rounded,
      'go' => Icons.arrow_forward_rounded,
      'previous' => Icons.arrow_back_rounded,
      _ => Icons.keyboard_return_rounded,
    };

    return buildImeKey(
      theme: theme,
      kind: pinyin ? ImeKeyKind.function : ImeKeyKind.accent,
      corners: controller.usePinyinToolbar
          ? _capCorners(theme).copyWith(bottomRight: const Radius.circular(24))
          : null,
      animateFeedback: controller.settings.keyAnimationEnabled,
      margin: margin ?? kImeKeyMargin,
      onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.enter),
      onTap: () => controller.onEnter(triggerFeedback: false),
      child: pinyin ? _KeyLabel(label) : action.id == 'newline' && !controller.isComposing
          ? Icon(icon, size: 20)
          : Text(
              label,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
    );
  }
}

class _SymbolsBoard extends StatelessWidget {
  const _SymbolsBoard({
    required this.controller,
    required this.theme,
    required this.secondPage,
    required this.onPreviewShow,
    required this.onPreviewHide,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;
  final bool secondPage;
  final KeyPreviewShowCallback onPreviewShow;
  final ValueChanged<int> onPreviewHide;

  static const _page1Rows = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['@', '#', '¥', '_', '&', '-', '+', '(', ')', '/'],
    ['*', '"', '\'', ':', ';', '!', '?', '~'],
  ];

  static const _page2Rows = [
    ['[', ']', '{', '}', '#', '%', '^', '*', '+', '='],
    ['_', '\\', '|', '<', '>', '€', '£', '¥', '·', '`'],
    ['…', '—', '、', '《', '》', '【', '】', '℃'],
  ];

  @override
  Widget build(BuildContext context) {
    final rows = secondPage ? _page2Rows : _page1Rows;
    return Padding(
      padding: EdgeInsets.fromLTRB(4, controller.isLandscape ? 2 : 4, 4, 6),
      child: Column(
        children: [
          for (var r = 0; r < 2; r++)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final sym in rows[r])
                    Expanded(
                      child: _symbolKey(sym),
                    ),
                ],
              ),
            ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 15,
                  child: buildImeKey(
                    theme: theme,
                    kind: ImeKeyKind.function,
                    animateFeedback: controller.settings.keyAnimationEnabled,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.function),
                    onTap: () =>
                        controller.toggleSymbolsPage(triggerFeedback: false),
                    child: Text(
                      secondPage ? '1/2' : '2/2',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                for (final sym in rows[2])
                  Expanded(
                    flex: 10,
                    child: _symbolKey(sym),
                  ),
                Expanded(
                  flex: 15,
                  child: buildImeKey(
                    theme: theme,
                    kind: ImeKeyKind.function,
                    autoRepeat: true,
                    animateFeedback: controller.settings.keyAnimationEnabled,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.delete),
                    onRepeat: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.delete),
                    onTap: () => controller.onBackspace(triggerFeedback: false),
                    child: const Icon(Icons.backspace_outlined, size: 20),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 15,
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
                      'ABC',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 10,
                  child: _symbolKey(','),
                ),
                Expanded(
                  flex: 49,
                  child: buildImeKey(
                    theme: theme,
                    kind: ImeKeyKind.normal,
                    animateFeedback: controller.settings.keyAnimationEnabled,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.space),
                    onTap: () => controller.onSpace(triggerFeedback: false),
                    child: Text(
                      '空格',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: theme.secondaryFg,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 10,
                  child: _symbolKey('.'),
                ),
                Expanded(
                  flex: 16,
                  child: _EnterActionKey(controller: controller, theme: theme),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _symbolKey(String symbol) {
    return buildImeKey(
      theme: theme,
      kind: ImeKeyKind.normal,
      animateFeedback: controller.settings.keyAnimationEnabled,
      previewLabel: symbol,
      onPreviewShow: onPreviewShow,
      onPreviewHide: onPreviewHide,
      onPressDown: () =>
          controller.triggerKeyFeedback(ImeFeedbackType.standard),
      onTap: () => controller.onDirectTextKey(symbol, triggerFeedback: false),
      child: Text(symbol, style: const TextStyle(fontSize: 19)),
    );
  }
}

class _NumpadBoard extends StatelessWidget {
  const _NumpadBoard({
    required this.controller,
    required this.theme,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, controller.isLandscape ? 2 : 4, 4, 6),
      child: Column(
        children: [
          _numRow([
            _numKey('1'),
            _numKey('2'),
            _numKey('3'),
            _funcTextKey(
              '-',
              () => controller.onDirectTextKey('-', triggerFeedback: false),
            ),
          ]),
          _numRow([
            _numKey('4'),
            _numKey('5'),
            _numKey('6'),
            _funcTextKey(
              '+',
              () => controller.onDirectTextKey('+', triggerFeedback: false),
            ),
          ]),
          _numRow([
            _numKey('7'),
            _numKey('8'),
            _numKey('9'),
            buildImeKey(
              theme: theme,
              kind: ImeKeyKind.function,
              autoRepeat: true,
              animateFeedback: controller.settings.keyAnimationEnabled,
              onPressDown: () =>
                  controller.triggerKeyFeedback(ImeFeedbackType.delete),
              onRepeat: () =>
                  controller.triggerKeyFeedback(ImeFeedbackType.delete),
              onTap: () => controller.onBackspace(triggerFeedback: false),
              child: const Icon(Icons.backspace_outlined, size: 20),
            ),
          ]),
          _numRow([
            if (controller.editor.isNumber)
              _numKey('.')
            else
              _funcTextKey('返回', () => controller.returnToPrimaryKeyboard(triggerFeedback: false)),
            _numKey('0'),
            _numKey(controller.editor.isNumber ? '*' : '.'),
            _EnterActionKey(controller: controller, theme: theme),
          ]),
        ],
      ),
    );
  }

  Widget _numRow(List<Widget> children) {
    return Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final child in children) Expanded(child: child),
        ],
      ),
    );
  }

  Widget _numKey(String digit) {
    return buildImeKey(
      theme: theme,
      kind: ImeKeyKind.normal,
      animateFeedback: controller.settings.keyAnimationEnabled,
      onPressDown: () =>
          controller.triggerKeyFeedback(ImeFeedbackType.standard),
      onTap: () => controller.onDirectTextKey(digit, triggerFeedback: false),
      child: Text(
        digit,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _funcTextKey(String label, VoidCallback onTap) {
    return buildImeKey(
      theme: theme,
      kind: ImeKeyKind.function,
      animateFeedback: controller.settings.keyAnimationEnabled,
      onPressDown: () =>
          controller.triggerKeyFeedback(ImeFeedbackType.standard),
      onTap: onTap,
      child: Text(
        label,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _EditToolsBoard extends StatelessWidget {
  const _EditToolsBoard({
    required this.controller,
    required this.theme,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, controller.isLandscape ? 2 : 4, 4, 6),
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: buildImeKey(
                    theme: theme,
                    kind: ImeKeyKind.normal,
                    autoRepeat: true,
                    animateFeedback: controller.settings.keyAnimationEnabled,
                    onTap: () => controller.moveCursor(-1),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.arrow_back_rounded, size: 20),
                        SizedBox(width: 6),
                        Text('左移光标', style: TextStyle(fontSize: 14)),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: buildImeKey(
                    theme: theme,
                    kind: ImeKeyKind.normal,
                    autoRepeat: true,
                    animateFeedback: controller.settings.keyAnimationEnabled,
                    onTap: () => controller.moveCursor(1),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('右移光标', style: TextStyle(fontSize: 14)),
                        SizedBox(width: 6),
                        Icon(Icons.arrow_forward_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _actionKey('全选', 'selectAll'),
                _actionKey('复制', 'copy'),
                _actionKey('剪切', 'cut'),
                _actionKey('粘贴', 'paste'),
              ],
            ),
          ),
          Expanded(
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
                      '返回键盘',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
                Expanded(
                  child: buildImeKey(
                    theme: theme,
                    kind: ImeKeyKind.function,
                    autoRepeat: true,
                    animateFeedback: controller.settings.keyAnimationEnabled,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.delete),
                    onRepeat: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.delete),
                    onTap: () => controller.onBackspace(triggerFeedback: false),
                    child: const Icon(Icons.backspace_outlined, size: 20),
                  ),
                ),
                Expanded(
                  child: buildImeKey(
                    theme: theme,
                    kind: ImeKeyKind.function,
                    animateFeedback: controller.settings.keyAnimationEnabled,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.function),
                    onTap: () => controller.switchToNextInputMethod(
                      triggerFeedback: false,
                    ),
                    child: const Icon(Icons.swap_horiz_rounded, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionKey(String label, String action) {
    return Expanded(
      child: buildImeKey(
        theme: theme,
        kind: ImeKeyKind.normal,
        animateFeedback: controller.settings.keyAnimationEnabled,
        onPressDown: () =>
            controller.triggerKeyFeedback(ImeFeedbackType.function),
        onTap: () =>
            controller.performEditMenuAction(action, triggerFeedback: false),
        child: Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}
