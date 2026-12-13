import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

import '../../shared/ime_models.dart';
import '../../shared/ime_settings.dart';
import '../controller/ime_controller.dart';
import 'candidate_bar.dart';
import 'clipboard_popup.dart';
import 'emoji_panel.dart';
import 'ime_theme.dart';
import 'key_button.dart';
import 'skin_panel.dart';

class KeyboardShell extends StatefulWidget {
  const KeyboardShell({
    super.key,
    required this.controller,
  });

  final ImeController controller;

  @override
  State<KeyboardShell> createState() => _KeyboardShellState();
}

class _KeyboardShellState extends State<KeyboardShell> {
  final _preview = GlobalKey<_KeyPreviewLayerState>();
  Record? _keyLayout;
  Widget? _keyArea;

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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final theme = controller.theme;

        final showBottomClipboard =
            controller.settings.bottomClipboardBarEnabled;
        final bottomBarHeight = showBottomClipboard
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
                          : _buildTypingArea(controller, theme),
                    ),
                    if (showBottomClipboard)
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
      },
    );
  }

  Widget _buildTypingArea(ImeController controller, ImeKeyboardTheme theme) {
    if (controller.layout != KeyboardLayout.zhQwerty &&
        controller.layout != KeyboardLayout.zhNineKey &&
        controller.layout != KeyboardLayout.enQwerty) {
      _keyLayout = null;
      _keyArea = null;
      return _buildKeys(controller, theme);
    }

    // Reuse the keys across candidate updates. The T9 rail listens separately.
    final layout = (
      controller,
      controller.layout,
      controller.settings,
      theme,
      controller.isLandscape,
      controller.layout == KeyboardLayout.zhNineKey && controller.isComposing,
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

/// Floating key preview: a rounded capsule with a soft drop shadow, a
/// hairline accent outline, elastic pop-in / fade-out motion, and an accent
/// fill when long-press switches to an alternate character.
class _KeyPreviewLayer extends StatefulWidget {
  const _KeyPreviewLayer({super.key, required this.controller});

  final ImeController controller;

  @override
  State<_KeyPreviewLayer> createState() => _KeyPreviewLayerState();
}

class _KeyPreviewLayerState extends State<_KeyPreviewLayer> {
  Rect? _previewRect;
  String? _previewLabel;
  bool _previewAccent = false;
  int? _previewPointer;
  bool get _previewVisible => _previewPointer != null;
  int _previewSequence = 0;
  int _shownSequence = 0;
  double _shellWidth = 0;

  void show(
    int pointer,
    Rect globalRect,
    String label, {
    bool isAccent = false,
  }) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    _shellWidth = box.size.width;
    final origin = box.localToGlobal(Offset.zero);
    final localRect = globalRect.shift(-origin);
    setState(() {
      _previewRect = localRect;
      _previewLabel = label;
      _previewAccent = isAccent;
      _previewPointer = pointer;
      _previewSequence += 1;
    });
  }

  void hide(int pointer) {
    if (_previewPointer != pointer) return;
    setState(() {
      _previewPointer = null;
      // A down/up pair may arrive before the first animation frame.
      if (!widget.controller.settings.keyAnimationEnabled ||
          _shownSequence != _previewSequence) {
        _previewRect = null;
        _previewLabel = null;
        _previewAccent = false;
      }
    });
  }

  void _clearDismissedPreview() {
    if (_previewVisible || (_previewRect == null && _previewLabel == null)) {
      return;
    }
    setState(() {
      _previewRect = null;
      _previewLabel = null;
      _previewAccent = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    _shownSequence = _previewSequence;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (controller.shouldShowKeyPreview &&
            _previewRect != null &&
            _previewLabel != null)
          _KeyPreviewBubble(
            keyRect: _previewRect!,
            label: _previewLabel!,
            isAccent: _previewAccent,
            visible: _previewVisible,
            sequence: _previewSequence,
            animate: controller.settings.keyAnimationEnabled,
            onDismissed: _clearDismissedPreview,
            theme: controller.theme,
            shellWidth: _shellWidth,
          ),
      ],
    );
  }
}

class _KeyPreviewBubble extends StatefulWidget {
  const _KeyPreviewBubble({
    required this.keyRect,
    required this.label,
    required this.isAccent,
    required this.visible,
    required this.sequence,
    required this.animate,
    required this.onDismissed,
    required this.theme,
    required this.shellWidth,
  });

  final Rect keyRect;
  final String label;
  final bool isAccent;
  final bool visible;
  final int sequence;
  final bool animate;
  final VoidCallback onDismissed;
  final ImeKeyboardTheme theme;
  final double shellWidth;

  @override
  State<_KeyPreviewBubble> createState() => _KeyPreviewBubbleState();
}

class _KeyPreviewBubbleState extends State<_KeyPreviewBubble>
    with SingleTickerProviderStateMixin {
  static const _tail = 7.0;
  static const _bodyHeight = 56.0;

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 78),
      reverseDuration: const Duration(milliseconds: 85),
    );
    _controller.addStatusListener(_handleStatusChanged);
    if (widget.visible) {
      if (widget.animate) {
        _controller.forward(from: 0.25);
      } else {
        _controller.value = 1.0;
      }
    }
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !widget.visible) {
      widget.onDismissed();
    }
  }

  @override
  void didUpdateWidget(covariant _KeyPreviewBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible) {
      if (!widget.animate) {
        _controller.value = 1.0;
      } else if (!oldWidget.visible || widget.sequence != oldWidget.sequence) {
        _controller.forward(from: 0.35);
      }
    } else if (oldWidget.visible) {
      if (widget.animate) {
        _controller.reverse();
      } else {
        _controller.value = 0.0;
        widget.onDismissed();
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final theme = widget.theme;
    final bubbleWidth = (54.0 + (label.length - 1) * 20.0).clamp(54.0, 164.0);
    final bubbleHeight = _bodyHeight + _tail;

    final bound = widget.shellWidth > 0
        ? widget.shellWidth
        : MediaQuery.sizeOf(context).width;
    final maxLeft =
        bound > bubbleWidth + 12 ? bound - bubbleWidth - 6.0 : 6.0;
    final left =
        (widget.keyRect.center.dx - bubbleWidth / 2).clamp(6.0, maxLeft);
    final top = (widget.keyRect.top - bubbleHeight + 14).clamp(2.0, 1000.0);
    final tailCenterX = widget.keyRect.center.dx - left;

    final fill = widget.isAccent ? theme.accentKeyBg : theme.previewBg;
    final fg = widget.isAccent ? theme.accentKeyFg : theme.previewFg;
    final border = widget.isAccent ? theme.accentKeyBorder : theme.previewBorder;
    final shadow = widget.isAccent ? theme.accentKeyGlow : theme.previewShadow;

    return Positioned(
      left: left,
      top: top,
      width: bubbleWidth,
      height: bubbleHeight,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = _controller.value;
            if (t <= 0.0 && !widget.visible) {
              return const SizedBox.shrink();
            }
            final isOpening = _controller.status != AnimationStatus.reverse;
            final scale = !widget.animate
                ? 1.0
                : isOpening
                    ? lerpDouble(
                        0.82,
                        widget.isAccent ? 1.06 : 1.0,
                        Curves.easeOutBack.transform(t),
                      )!
                    : lerpDouble(0.88, 1.0, Curves.easeOutQuad.transform(t))!;
            final dy = !widget.animate
                ? 0.0
                : lerpDouble(8.0, 0.0, Curves.easeOutCubic.transform(t))!;
            final opacity = !widget.animate ? 1.0 : t.clamp(0.0, 1.0);

            return Opacity(
              opacity: opacity,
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
              fill: fill,
              border: border,
              shadow: shadow,
              tail: _tail,
              tailCenterX: tailCenterX,
              radius: theme.previewBorderRadius,
              borderWidth: theme.keyBorderWidth,
              isPixel: theme.isPixel,
            ),
            child: Padding(
              padding: const EdgeInsets.only(bottom: _tail),
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: fg,
                    fontSize: 28,
                    height: 1.1,
                    fontFamily: theme.keyFontFamily,
                    fontWeight:
                        theme.isPixel ? FontWeight.w700 : FontWeight.w600,
                    letterSpacing: 1,
                  ),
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

  /// Portrait caps use a roomier vertical margin so 26-key caps stay compact
  /// (~48dp tall in normal height) instead of looking overly tall; landscape
  /// tightens the vertical margin to preserve touch target height.
  static const _portraitKeyMargin =
      EdgeInsets.symmetric(horizontal: 1.4, vertical: 6.0);
  static const _landscapeKeyMargin =
      EdgeInsets.symmetric(horizontal: 1.4, vertical: 3.5);

  EdgeInsets get _keyMargin =>
      controller.isLandscape ? _landscapeKeyMargin : _portraitKeyMargin;

  static const _row1 = [
    ('q', '1'),
    ('w', '2'),
    ('e', '3'),
    ('r', '4'),
    ('t', '5'),
    ('y', '6'),
    ('u', '7'),
    ('i', '8'),
    ('o', '9'),
    ('p', '0'),
  ];
  static const _row2 = ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'];
  static const _row3 = ['z', 'x', 'c', 'v', 'b', 'n', 'm'];

  @override
  Widget build(BuildContext context) {
    final isZh = controller.layout == KeyboardLayout.zhQwerty;
    final showUpper = controller.shiftMode != ShiftMode.off;
    final shiftActive = controller.shiftMode != ShiftMode.off;
    final animate = controller.settings.keyAnimationEnabled;

    return Padding(
      padding: EdgeInsets.fromLTRB(4, controller.isLandscape ? 2 : 4, 4, 6),
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in _row1)
                  Expanded(
                    child: _buildCharKey(
                      lower: item.$1,
                      hint: item.$2,
                      showUpper: showUpper,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(flex: 5),
                for (final ch in _row2)
                  Expanded(
                    flex: 10,
                    child: _buildCharKey(lower: ch, showUpper: showUpper),
                  ),
                const Spacer(flex: 5),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 15,
                  child: _buildShiftKey(shiftActive),
                ),
                for (final ch in _row3)
                  Expanded(
                    flex: 10,
                    child: _buildCharKey(lower: ch, showUpper: showUpper),
                  ),
                Expanded(
                  flex: 15,
                  child: buildImeKey(
                    theme: theme,
                    margin: _keyMargin,
                    kind: ImeKeyKind.function,
                    autoRepeat: true,
                    animateFeedback: animate,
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
                    margin: _keyMargin,
                    kind: ImeKeyKind.function,
                    animateFeedback: animate,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.function),
                    onTap: () => controller.openSymbols(triggerFeedback: false),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '?123',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: theme.isPixel ? 13.5 : 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 10,
                  child: buildImeKey(
                    theme: theme,
                    margin: _keyMargin,
                    kind: ImeKeyKind.function,
                    animateFeedback: animate,
                    previewLabel: isZh ? '，' : ',',
                    longPressPreviewLabel: isZh ? "'" : null,
                    onPreviewShow: onPreviewShow,
                    onPreviewHide: onPreviewHide,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.standard),
                    onLongPressFeedback: isZh
                        ? () => controller
                            .triggerKeyFeedback(ImeFeedbackType.longPress)
                        : null,
                    onTap: () => controller.onDirectTextKey(
                      isZh ? '，' : ',',
                      triggerFeedback: false,
                    ),
                    onLongPress: isZh
                        ? () => controller.onCharacterKey(
                              "'",
                              triggerFeedback: false,
                            )
                        : null,
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: isZh ? 5 : 0,
                        bottom: isZh ? 2 : 0,
                      ),
                      child: Text(
                        isZh ? '，' : ',',
                        style: const TextStyle(fontSize: 18),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 10,
                  child: buildImeKey(
                    theme: theme,
                    margin: _keyMargin,
                    kind: ImeKeyKind.function,
                    animateFeedback: animate,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.function),
                    onLongPressFeedback: () => controller
                        .triggerKeyFeedback(ImeFeedbackType.longPress),
                    onTap: () => controller.toggleLanguage(triggerFeedback: false),
                    onLongPress: () => controller.showInputMethodPicker(
                      triggerFeedback: false,
                    ),
                    child: const Icon(Icons.language_rounded, size: 20),
                  ),
                ),
                Expanded(
                  flex: 39,
                  child: _SpaceKey(
                    controller: controller,
                    theme: theme,

                    margin: _keyMargin,
                    isZh: isZh,
                    label: isZh ? '拼音' : 'English',
                  ),
                ),
                Expanded(
                  flex: 10,
                  child: buildImeKey(
                    theme: theme,
                    margin: _keyMargin,
                    kind: ImeKeyKind.function,
                    animateFeedback: animate,
                    hintLabel: isZh ? '？' : '?',
                    hintColor: theme.hintFg,
                    previewLabel: isZh ? '。' : '.',
                    longPressPreviewLabel: isZh ? '？' : '?',
                    onPreviewShow: onPreviewShow,
                    onPreviewHide: onPreviewHide,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.standard),
                    onLongPressFeedback: () => controller
                        .triggerKeyFeedback(ImeFeedbackType.longPress),
                    onTap: () => controller.onDirectTextKey(
                      isZh ? '。' : '.',
                      triggerFeedback: false,
                    ),
                    onLongPress: () => controller.onDirectTextKey(
                      isZh ? '？' : '?',
                      triggerFeedback: false,
                    ),
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: isZh ? 5 : 0,
                        bottom: isZh ? 2 : 0,
                      ),
                      child: Text(
                        isZh ? '。' : '.',
                        style: const TextStyle(fontSize: 18),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 16,
                  child: _EnterActionKey(
            controller: controller,
            theme: theme,
            margin: _keyMargin,
          ),
                ),
              ],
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
      hintLabel: hint,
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
      child: Text(
        label,
        style: TextStyle(
          fontSize: theme.isPixel ? 20 : 22,
          fontWeight: FontWeight.w400,
        ),
      ),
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

/// Chinese 9-key (T9) Pinyin board: a left rail (quick punctuation when idle,
/// selectable Pinyin syllable filter while composing), three digit columns, a
/// right function column, and a wide space bar on the bottom row. Long-pressing
/// a digit types the digit itself; the `1` key inserts `'` (`分词`) while
/// composing and `，`/`。` when idle.
class _NineKeyBoard extends StatelessWidget {
  const _NineKeyBoard({
    required this.controller,
    required this.theme,
    required this.onPreviewShow,
    required this.onPreviewHide,
  });

  final ImeController controller;
  final ImeKeyboardTheme theme;
  final KeyPreviewShowCallback onPreviewShow;
  final ValueChanged<int> onPreviewHide;

  static const _keyMargin =
      EdgeInsets.symmetric(horizontal: 2.0, vertical: 4.5);

  /// Extra breathing room separating the left/right side columns from the
  /// central 3x3 digit grid and space bar (combined gap: 8dp).
  static const _sectionGap = 4.0;

  static const _digitRows = [
    [('1', '，。'), ('2', 'ABC'), ('3', 'DEF')],
    [('4', 'GHI'), ('5', 'JKL'), ('6', 'MNO')],
    [('7', 'PQRS'), ('8', 'TUV'), ('9', 'WXYZ')],
  ];

  static const _idlePunctuations = ['，', '。', '？', '！'];

  @override
  Widget build(BuildContext context) {
    final animate = controller.settings.keyAnimationEnabled;
    final composing = controller.isComposing;

    return Padding(
      padding: EdgeInsets.fromLTRB(4, controller.isLandscape ? 2 : 4, 4, 6),
      child: Column(
        children: [
          Expanded(
            flex: 3,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 7,
                  child: RepaintBoundary(
                    child: ListenableBuilder(
                      listenable: controller,
                      builder: (context, _) => _buildLeftRail(),
                    ),
                  ),
                ),
                const SizedBox(width: _sectionGap),
                Expanded(
                  flex: 27,
                  child: Column(
                    children: [
                      for (final row in _digitRows)
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final key in row)
                                Expanded(
                                  child: _digitKey(key.$1, key.$2),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: _sectionGap),
                Expanded(
                  flex: 7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: buildImeKey(
                          theme: theme,
                          margin: _keyMargin,
                          kind: ImeKeyKind.function,
                          autoRepeat: true,
                          animateFeedback: animate,
                          onPressDown: () => controller
                              .triggerKeyFeedback(ImeFeedbackType.delete),
                          onRepeat: () => controller
                              .triggerKeyFeedback(ImeFeedbackType.delete),
                          onTap: () =>
                              controller.onBackspace(triggerFeedback: false),
                          child: const Icon(Icons.backspace_outlined, size: 20),
                        ),
                      ),
                      Expanded(
                        child: buildImeKey(
                          theme: theme,
                          margin: _keyMargin,
                          kind: ImeKeyKind.function,
                          animateFeedback: animate,
                          onPressDown: composing
                              ? () => controller
                                  .triggerKeyFeedback(ImeFeedbackType.delete)
                              : null,
                          onTap: () {
                            if (composing) {
                              controller.clearComposing(triggerFeedback: false);
                            }
                          },
                          child: Text(
                            '重输',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: composing
                                  ? theme.keyFg
                                  : theme.secondaryFg.withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: buildImeKey(
                          theme: theme,
                          margin: _keyMargin,
                          kind: ImeKeyKind.function,
                          animateFeedback: animate,
                          onPressDown: () => controller
                              .triggerKeyFeedback(ImeFeedbackType.function),
                          onLongPressFeedback: () => controller
                              .triggerKeyFeedback(ImeFeedbackType.longPress),
                          onTap: () =>
                              controller.toggleLanguage(triggerFeedback: false),
                          onLongPress: () => controller.showInputMethodPicker(
                            triggerFeedback: false,
                          ),
                          child: const Icon(Icons.language_rounded, size: 20),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 7,
                  child: buildImeKey(
                    theme: theme,
                    margin: _keyMargin,
                    kind: ImeKeyKind.function,
                    animateFeedback: animate,
                    onPressDown: () =>
                        controller.triggerKeyFeedback(ImeFeedbackType.function),
                    onTap: () => controller.openSymbols(triggerFeedback: false),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '?123',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: theme.isPixel ? 13.5 : 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: _sectionGap),
                Expanded(
                  flex: 27,
                  child: _SpaceKey(
                    controller: controller,
                    theme: theme,
                    margin: _keyMargin,
                    isZh: true,
                    label: '空格',
                  ),
                ),
                const SizedBox(width: _sectionGap),
                Expanded(
                  flex: 7,
                  child: _EnterActionKey(
                    controller: controller,
                    theme: theme,
                    margin: _keyMargin,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftRail() {
    final syllables = controller.t9LeadingSyllables;
    final showSyllables = controller.isComposing && syllables.isNotEmpty;
    final locked = controller.t9LockedSyllable;
    final radius = BorderRadius.circular(theme.keyBorderRadius);
    final itemRadius = BorderRadius.circular(theme.isPixel ? 0 : 8);

    return Padding(
      padding: _keyMargin,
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
                    offset: const Offset(0, 2.4),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: showSyllables
              ? KeyedSubtree(
                  key: const ValueKey('nine_key_syllable_rail'),
                  child: ListView.separated(
                    key: ValueKey<String>(controller.composingRaw),
                    scrollCacheExtent: const ScrollCacheExtent.pixels(76),
                    padding:
                        const EdgeInsets.symmetric(vertical: 3, horizontal: 3),
                    itemCount: syllables.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 2,
                      thickness: theme.isPixel ? 1.0 : 0.6,
                      indent: 6,
                      endIndent: 6,
                      color: theme.divider,
                    ),
                    itemBuilder: (context, index) {
                      final syl = syllables[index];
                      final selected = syl == locked;
                      return Material(
                        color:
                            selected ? theme.accentKeyBg : Colors.transparent,
                        borderRadius: itemRadius,
                        child: InkWell(
                          borderRadius: itemRadius,
                          onTap: () => controller.toggleT9LockedSyllable(syl),
                          child: SizedBox(
                            height: 36,
                            child: Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    syl,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontFamily: theme.keyFontFamily,
                                      fontWeight: selected || theme.isPixel
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: selected
                                          ? theme.accentKeyFg
                                          : theme.keyFg,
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
                          indent: 8,
                          endIndent: 8,
                          color: theme.divider,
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

  Widget _digitKey(String digit, String letters) {
    final isOneKey = digit == '1';
    final composingSeparator = isOneKey && controller.isComposing;
    final displayLetters = composingSeparator ? '分词' : letters;

    return buildImeKey(
      theme: theme,
      margin: _keyMargin,
      kind: ImeKeyKind.normal,
      animateFeedback: controller.settings.keyAnimationEnabled,
      hintLabel: digit,
      hintColor: theme.hintFg,
      hintLeading: true,
      previewLabel: displayLetters,
      longPressPreviewLabel: isOneKey ? (composingSeparator ? '1' : '。') : digit,
      onPreviewShow: onPreviewShow,
      onPreviewHide: onPreviewHide,
      onPressDown: () =>
          controller.triggerKeyFeedback(ImeFeedbackType.standard),
      onLongPressFeedback: () =>
          controller.triggerKeyFeedback(ImeFeedbackType.longPress),
      onTap: () {
        if (composingSeparator) {
          controller.onNineKeySeparator(triggerFeedback: false);
        } else if (isOneKey) {
          controller.onDirectTextKey('，', triggerFeedback: false);
        } else {
          controller.onNineKeyDigit(digit, triggerFeedback: false);
        }
      },
      onLongPress: () => controller.onDirectTextKey(
        isOneKey ? (composingSeparator ? '1' : '。') : digit,
        triggerFeedback: false,
      ),
      // Full-width punctuation ink sits at the left of its em box, so the
      // comma / period pair needs a small nudge to look centred.
      child: composingSeparator
          ? Text(
              '分词',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: theme.accentKeyBg,
              ),
            )
          : isOneKey
              ? Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    letters,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: theme.keyFg,
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      letters,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: theme.isPixel ? 14.5 : 16.5,
                        fontWeight:
                            theme.isPixel ? FontWeight.w400 : FontWeight.w500,
                        letterSpacing: theme.isPixel ? 0.5 : 1.2,
                        color: theme.keyFg,
                      ),
                    ),
                  ),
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
      child: Row(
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
      ),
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
      kind: ImeKeyKind.accent,
      animateFeedback: controller.settings.keyAnimationEnabled,
      margin: margin ?? kImeKeyMargin,
      onPressDown: () => controller.triggerKeyFeedback(ImeFeedbackType.enter),
      onTap: () => controller.onEnter(triggerFeedback: false),
      child: action.id == 'newline' && !controller.isComposing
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
            _funcTextKey(
              '.',
              () => controller.onDirectTextKey('.', triggerFeedback: false),
            ),
            _numKey('0'),
            _funcTextKey(
              '*',
              () => controller.onDirectTextKey('*', triggerFeedback: false),
            ),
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
