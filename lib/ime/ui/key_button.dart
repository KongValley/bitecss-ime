import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'ime_theme.dart';

typedef KeyPreviewShowCallback = void Function(
  int pointer,
  Rect rect,
  String label, {
  bool isAccent,
});

/// Material families used by the keyboard so every cap shares one recipe.
enum ImeKeyKind {
  /// Character keys (letters, digits, symbols): raised cap with a soft shadow.
  normal,

  /// Function keys (Shift, backspace, `?123`, ...): flat tinted cap.
  function,

  /// The single saturated primary action key with a coloured glow.
  accent,
}

/// Default inset around a key cap: 3dp on each side, so neighbouring caps
/// sit 6dp apart. The two letter boards pass a tighter inset of their own.
const EdgeInsets kImeKeyMargin =
    EdgeInsets.symmetric(horizontal: 3, vertical: 4.5);

/// Builds a [KeyButton] with the fill / border / shadow / glow recipe of [kind].
///
/// Keeping this in one place guarantees that caps of the same family always
/// share the same tactile and visual response across every skin and brightness.
KeyButton buildImeKey({
  Key? key,
  required ImeKeyboardTheme theme,
  required ImeKeyKind kind,
  required VoidCallback onTap,
  required Widget child,
  String? hintLabel,
  Color? hintColor,
  bool hintLeading = false,
  String? previewLabel,
  String? longPressPreviewLabel,
  VoidCallback? onPressDown,
  VoidCallback? onRepeat,
  VoidCallback? onLongPress,
  ValueChanged<int>? onLongPressRelease,
  VoidCallback? onSwipeUp,
  VoidCallback? onLongPressFeedback,
  KeyPreviewShowCallback? onPreviewShow,
  ValueChanged<int>? onPreviewHide,
  bool autoRepeat = false,
  ValueChanged<int>? onHorizontalScrubStep,
  ValueChanged<bool>? onScrubStateChanged,
  bool animateFeedback = true,
  bool highlighted = false,
  double? borderRadius,
  BorderRadius? corners,
  EdgeInsetsGeometry margin = kImeKeyMargin,
}) {
  final background = switch (kind) {
    ImeKeyKind.normal => theme.keyBg,
    ImeKeyKind.function => theme.functionKeyBg,
    ImeKeyKind.accent => theme.accentKeyBg,
  };
  final pressed = switch (kind) {
    ImeKeyKind.normal => theme.keyPressedBg,
    ImeKeyKind.function => theme.functionKeyPressedBg,
    ImeKeyKind.accent => theme.accentKeyPressedBg,
  };
  final foreground = switch (kind) {
    ImeKeyKind.normal => theme.keyFg,
    ImeKeyKind.function => theme.keyFg,
    ImeKeyKind.accent => theme.accentKeyFg,
  };
  final border = highlighted
      ? theme.accentKeyBg
      : switch (kind) {
          ImeKeyKind.normal => theme.keyBorder,
          ImeKeyKind.function => theme.functionKeyBorder,
          ImeKeyKind.accent => theme.accentKeyBorder,
        };
  final pressedBorder = highlighted
      ? theme.accentKeyBg
      : switch (kind) {
          ImeKeyKind.normal => theme.keyPressedBorder,
          ImeKeyKind.function => theme.functionKeyPressedBorder,
          ImeKeyKind.accent => theme.accentKeyBorder,
        };
  final ripple = switch (kind) {
    ImeKeyKind.normal => theme.keyRipple,
    ImeKeyKind.function => theme.functionKeyRipple,
    ImeKeyKind.accent => theme.accentKeyRipple,
  };
  final highlight = switch (kind) {
    ImeKeyKind.normal => theme.keyHighlight,
    ImeKeyKind.function => theme.functionKeyHighlight,
    ImeKeyKind.accent => theme.accentKeyHighlight,
  };
  final shade = switch (kind) {
    ImeKeyKind.normal => theme.keyShade,
    ImeKeyKind.function => theme.functionKeyShade,
    ImeKeyKind.accent => theme.accentKeyShade,
  };

  final resolvedRadius = borderRadius ??
      (kind == ImeKeyKind.accent
          ? theme.accentKeyBorderRadius
          : theme.keyBorderRadius);

  return KeyButton(
    key: key,
    backgroundColor: background,
    pressedColor: pressed,
    foregroundColor: foreground,
    shadowColor: theme.hardKeyShadow || kind == ImeKeyKind.normal || corners != null
        ? theme.keyShadow
        : Colors.transparent,
    borderColor: border,
    pressedBorderColor: pressedBorder,
    borderWidth: theme.keyBorderWidth,
    hardShadow: theme.hardKeyShadow,
    highlightColor: highlight,
    shadeColor: shade,
    fontFamily: theme.keyFontFamily,
    rippleColor: ripple,
    glowColor: !theme.hardKeyShadow && kind == ImeKeyKind.accent
        ? theme.accentKeyGlow
        : null,
    onTap: onTap,
    onPressDown: onPressDown,
    onRepeat: onRepeat,
    hintLabel: hintLabel,
    hintColor: hintColor,
    hintLeading: hintLeading,
    previewLabel: previewLabel,
    longPressPreviewLabel: longPressPreviewLabel,
    onLongPress: onLongPress,
    onLongPressRelease: onLongPressRelease,
    onSwipeUp: onSwipeUp,
    onLongPressFeedback: onLongPressFeedback,
    onPreviewShow: onPreviewShow,
    onPreviewHide: onPreviewHide,
    autoRepeat: autoRepeat,
    onHorizontalScrubStep: onHorizontalScrubStep,
    onScrubStateChanged: onScrubStateChanged,
    animateFeedback: animateFeedback,
    borderRadius: resolvedRadius,
    corners: corners,
    margin: margin,
    pressedScale: theme.hardKeyShadow
        ? 1.0
        : (kind == ImeKeyKind.accent ? 0.965 : 0.955),
    pressedTranslateY: theme.hardKeyShadow
        ? 2.0
        : (kind == ImeKeyKind.normal ? 1.0 : 0.0),
    child: child,
  );
}

class KeyButton extends StatefulWidget {
  const KeyButton({
    super.key,
    required this.backgroundColor,
    required this.pressedColor,
    required this.foregroundColor,
    required this.shadowColor,
    required this.onTap,
    required this.child,
    this.onPressDown,
    this.onRepeat,
    this.hintLabel,
    this.hintColor,
    this.hintLeading = false,
    this.previewLabel,
    this.longPressPreviewLabel,
    this.onLongPress,
    this.onLongPressRelease,
    this.onSwipeUp,
    this.onLongPressFeedback,
    this.onPreviewShow,
    this.onPreviewHide,
    this.autoRepeat = false,
    this.onHorizontalScrubStep,
    this.onScrubStateChanged,
    this.animateFeedback = true,
    this.borderRadius = ImeKeyboardTheme.keyRadius,
    this.corners,
    this.margin = kImeKeyMargin,
    this.borderColor = Colors.transparent,
    this.pressedBorderColor = Colors.transparent,
    this.borderWidth = 1.0,
    this.hardShadow = false,
    this.highlightColor = Colors.transparent,
    this.shadeColor = Colors.transparent,
    this.fontFamily,
    this.rippleColor = Colors.transparent,
    this.glowColor,
    this.pressedScale = 0.955,
    this.pressedTranslateY = 1.0,
    this.feedbackDuration = const Duration(milliseconds: 55),
  });

  final Color backgroundColor;
  final Color pressedColor;
  final Color foregroundColor;
  final Color shadowColor;
  final VoidCallback onTap;

  /// Called immediately on pointer down so haptic / audio feedback has zero delay.
  final VoidCallback? onPressDown;

  /// Called on each auto-repeat tick after the initial press.
  final VoidCallback? onRepeat;
  final Widget child;
  final String? hintLabel;
  final Color? hintColor;

  /// Draws the hint in the top-leading corner instead of top-trailing.
  final bool hintLeading;

  /// Label shown on hold for keys without an alternate character.
  final String? previewLabel;

  /// Alternate label displayed in the floating bubble once long-press fires.
  final String? longPressPreviewLabel;
  final VoidCallback? onLongPress;

  /// Commit a draggable preview only when its owning pointer lifts.
  final ValueChanged<int>? onLongPressRelease;
  final VoidCallback? onSwipeUp;
  final VoidCallback? onLongPressFeedback;
  final KeyPreviewShowCallback? onPreviewShow;
  final ValueChanged<int>? onPreviewHide;
  final bool autoRepeat;
  final ValueChanged<int>? onHorizontalScrubStep;
  final ValueChanged<bool>? onScrubStateChanged;

  /// Whether scale, vertical sink, and touch glow animations are active.
  final bool animateFeedback;
  final double borderRadius;
  final BorderRadius? corners;
  final EdgeInsetsGeometry margin;

  /// Outline drawn inside the cap.
  final Color borderColor;

  /// Highlighted outline while the cap is pressed.
  final Color pressedBorderColor;

  /// Stroke width of the cap outline.
  final double borderWidth;

  /// When true, renders a crisp zero-blur pixel ledge shadow instead of blur.
  final bool hardShadow;

  /// Optional 2px top/left inner highlight colour for pixel-bevel caps.
  final Color highlightColor;

  /// Optional 2px bottom/right inner shade colour for pixel-bevel caps.
  final Color shadeColor;

  /// Optional font family merged into key labels.
  final String? fontFamily;

  /// Touch glow colour emitted from the pointer contact point.
  final Color rippleColor;

  /// Optional coloured glow under the cap (used by the accent key).
  final Color? glowColor;

  /// Scale applied while the pointer is down.
  final double pressedScale;

  /// Subtle downward travel in logical pixels while the pointer is down.
  final double pressedTranslateY;

  /// Duration of the release spring-back.
  final Duration feedbackDuration;

  @override
  State<KeyButton> createState() => _KeyButtonState();
}

class _KeyButtonState extends State<KeyButton> with TickerProviderStateMixin {
  final GlobalKey _keyBounds = GlobalKey();

  late final AnimationController _pressController;
  late final AnimationController _rippleController;

  int? _activePointer;
  bool _isPressed = false;
  bool _longPressTriggered = false;
  bool _scrubbing = false;
  Offset? _downPosition;
  Offset? _tapLocalPosition;
  double _accumulatedDx = 0;

  Timer? _longPressTimer;
  Timer? _repeatTimer;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 24),
      reverseDuration: widget.feedbackDuration,
    );
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
  }

  @override
  void didUpdateWidget(covariant KeyButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.feedbackDuration != widget.feedbackDuration) {
      _pressController.reverseDuration = widget.feedbackDuration;
    }
    if (!widget.animateFeedback && oldWidget.animateFeedback) {
      _rippleController.reset();
      _pressController.value = _isPressed ? 1.0 : 0.0;
    }
  }

  @override
  void dispose() {
    // Flutter may still dispatch the matching up event to a detached listener.
    _activePointer = null;
    _cancelTimers();
    _pressController.dispose();
    _rippleController.dispose();
    super.dispose();
  }

  void _cancelTimers() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _repeatTimer?.cancel();
    _repeatTimer = null;
  }

  void _showLongPressPreview() {
    final pointer = _activePointer;
    final alternate = widget.longPressPreviewLabel;
    final label = alternate ?? widget.previewLabel;
    final callback = widget.onPreviewShow;
    if (pointer == null || label == null || callback == null) return;
    final box = _keyBounds.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final topLeft = box.localToGlobal(Offset.zero);
    callback(pointer, topLeft & box.size, label, isAccent: alternate != null);
  }

  void _hidePreview() {
    final pointer = _activePointer;
    if (pointer != null) widget.onPreviewHide?.call(pointer);
  }

  void _triggerVisualPulse() {
    if (!widget.animateFeedback || widget.rippleColor.a <= 0) return;
    _rippleController.forward(from: 0.0);
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    _downPosition = event.position;
    _tapLocalPosition = event.localPosition;
    _accumulatedDx = 0;
    _longPressTriggered = false;
    _scrubbing = false;
    _isPressed = true;

    if (widget.animateFeedback) {
      // Snap down fast so even a 25ms rapid tap reaches full visual feedback.
      _pressController.animateTo(
        1.0,
        duration: const Duration(milliseconds: 22),
        curve: Curves.easeOutQuad,
      );
      _triggerVisualPulse();
    } else {
      _pressController.value = 1.0;
    }

    widget.onPressDown?.call();

    if (widget.autoRepeat) {
      widget.onTap();
      _longPressTimer = Timer(const Duration(milliseconds: 380), () {
        if (!mounted || _activePointer == null) return;
        _repeatTimer = Timer.periodic(const Duration(milliseconds: 55), (_) {
          if (!mounted || _activePointer == null) return;
          _triggerVisualPulse();
          widget.onRepeat?.call();
          widget.onTap();
        });
      });
    } else if (widget.onLongPress != null ||
        widget.onLongPressRelease != null ||
        widget.previewLabel != null) {
      _longPressTimer = Timer(const Duration(milliseconds: 380), () {
        if (!mounted || _activePointer != event.pointer || _scrubbing) return;
        _showLongPressPreview();
        final longPress = widget.onLongPress;
        // A plain symbol still commits its ordinary tap when released.
        if (longPress == null && widget.onLongPressRelease == null) return;
        _longPressTriggered = true;
        if (widget.longPressPreviewLabel == null) _triggerVisualPulse();
        widget.onLongPressFeedback?.call();
        longPress?.call();
      });
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;
    final scrub = widget.onHorizontalScrubStep;
    final start = _downPosition;
    if (start == null) return;
    if (widget.onSwipeUp != null && !_longPressTriggered &&
        start.dy - event.position.dy >= 24 &&
        (start.dx - event.position.dx).abs() < 22) {
      _longPressTimer?.cancel();
      _longPressTriggered = true;
      widget.onSwipeUp!();
      return;
    }
    if (scrub == null) return;

    final totalDx = event.position.dx - start.dx;
    if (!_scrubbing && totalDx.abs() >= 18) {
      _scrubbing = true;
      _longPressTimer?.cancel();
      _hidePreview();
      widget.onScrubStateChanged?.call(true);
    }

    if (_scrubbing) {
      _accumulatedDx += event.delta.dx;
      const stepPx = 12.0;
      if (_accumulatedDx.abs() >= stepPx) {
        final steps = (_accumulatedDx / stepPx).truncate();
        if (steps != 0) {
          _accumulatedDx -= steps * stepPx;
          scrub(steps);
        }
      }
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    final shouldTap =
        !widget.autoRepeat && !_longPressTriggered && !_scrubbing;
    if (_longPressTriggered && !_scrubbing) {
      widget.onLongPressRelease?.call(event.pointer);
    }
    _resetPointerState();
    if (shouldTap) {
      widget.onTap();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    _resetPointerState();
  }

  void _resetPointerState() {
    final wasScrubbing = _scrubbing;
    _cancelTimers();
    _hidePreview();
    _activePointer = null;
    _downPosition = null;
    _longPressTriggered = false;
    _scrubbing = false;
    if (wasScrubbing) {
      widget.onScrubStateChanged?.call(false);
    }
    if (_isPressed && mounted) {
      _isPressed = false;
      _tapLocalPosition = null;
      _rippleController.reset();
      if (widget.animateFeedback) {
        _pressController.reverse();
      } else {
        _pressController.value = 0.0;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.corners ?? BorderRadius.circular(widget.borderRadius);
    final innerRadius = radius - BorderRadius.circular(widget.borderWidth);
    final hasBevel = widget.highlightColor.a > 0 || widget.shadeColor.a > 0;

    final keyContent = Stack(
      fit: StackFit.expand,
      children: [
        Center(
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: widget.foregroundColor,
              fontFamily: widget.fontFamily,
            ),
            child: IconTheme.merge(
              data: IconThemeData(color: widget.foregroundColor),
              child: widget.child,
            ),
          ),
        ),
        if (widget.hintLabel != null)
          Positioned(
            top: widget.hardShadow ? 3.5 : 4.5,
            left: widget.hintLeading ? 6 : null,
            right: widget.hintLeading ? null : 5.5,
            child: Text(
              widget.hintLabel!,
              style: TextStyle(
                fontSize: widget.hardShadow ? 10.5 : 10.5,
                height: 1.0,
                fontWeight:
                    widget.hardShadow ? FontWeight.w500 : FontWeight.w600,
                fontFamily: widget.fontFamily,
                color: widget.hintColor ??
                    widget.foregroundColor.withValues(alpha: 0.55),
              ),
            ),
          ),
      ],
    );

    // Raw pointer events only: no gesture arena, no tap recogniser delay.
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerUp,
      onPointerCancel: _handlePointerCancel,
      child: RepaintBoundary(
        key: _keyBounds,
        child: AnimatedBuilder(
          animation: _pressController,
          child: keyContent,
          builder: (context, child) {
            final pressT = _pressController.value;
            final animated = widget.animateFeedback;

            final scale =
                animated ? lerpDouble(1.0, widget.pressedScale, pressT)! : 1.0;
            final translateY = animated
                ? lerpDouble(0.0, widget.pressedTranslateY, pressT)!
                : (pressT > 0.5 ? widget.pressedTranslateY : 0.0);
            // Only the key's motion springs back. Clear its tint on release.
            final tint = _isPressed ? pressT : 0.0;
            final fill =
                Color.lerp(widget.backgroundColor, widget.pressedColor, tint)!;
            final border = Color.lerp(
              widget.borderColor,
              widget.pressedBorderColor.a > 0
                  ? widget.pressedBorderColor
                  : widget.borderColor,
              tint,
            )!;
            final borderWidth = widget.hardShadow
                ? widget.borderWidth
                : lerpDouble(widget.borderWidth, widget.borderWidth + 0.2, tint)!;

            // A pressed cap settles into the board as its shadow eases out.
            final shadowFactor = (1.0 - pressT).clamp(0.0, 1.0);
            final glow = widget.glowColor;
            final shadows = <BoxShadow>[
              if (widget.hardShadow) ...[
                if (shadowFactor > 0.08 && widget.shadowColor.a > 0)
                  BoxShadow(
                    color: widget.shadowColor,
                    offset: Offset(0, (2.4 * shadowFactor).clamp(0.5, 2.4)),
                    blurRadius: 0,
                  ),
              ] else ...[
                // A translucent edge avoids a blur pass for every letter.
                if (shadowFactor > 0.02 && widget.shadowColor.a > 0)
                  BoxShadow(
                    color: widget.shadowColor.withValues(
                      alpha: widget.shadowColor.a * shadowFactor * 0.65,
                    ),
                    offset: Offset(0, 1.5 * shadowFactor),
                  ),
                if (shadowFactor > 0.02 && glow != null)
                  BoxShadow(
                    color: glow.withValues(alpha: glow.a * shadowFactor),
                    offset: Offset(0, 5 * shadowFactor),
                    blurRadius: 12 * shadowFactor,
                    spreadRadius: -4,
                  ),
              ],
            ];

            final showRipple = animated &&
                widget.rippleColor.a > 0 &&
                _tapLocalPosition != null;

            return Transform.translate(
              offset: Offset(0, translateY),
              child: Transform.scale(
                scale: scale,
                child: Padding(
                  padding: widget.margin,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: radius,
                      border: Border.all(color: border, width: borderWidth),
                      boxShadow: shadows,
                    ),
                    // Animating the border must not relayout the key label.
                    child: Padding(
                      padding: EdgeInsets.all(widget.borderWidth),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (hasBevel)
                            IgnorePointer(
                              child: CustomPaint(
                                painter: _PixelBevelPainter(
                                  highlight: widget.highlightColor,
                                  shade: widget.shadeColor,
                                  pressed: pressT > 0.45,
                                ),
                              ),
                            ),
                          if (showRipple)
                            IgnorePointer(
                              child: CustomPaint(
                                painter: _KeyPressGlowPainter(
                                  animation: _rippleController,
                                  origin: _tapLocalPosition,
                                  color: widget.rippleColor,
                                  clipRadius: innerRadius,
                                ),
                              ),
                            ),
                          child!,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Crisp 2px pixel-art inner bevel (top/left highlight, bottom/right shade)
/// that flattens/inverts when the key cap is depressed.
class _PixelBevelPainter extends CustomPainter {
  const _PixelBevelPainter({
    required this.highlight,
    required this.shade,
    required this.pressed,
  });

  final Color highlight;
  final Color shade;
  final bool pressed;

  @override
  void paint(Canvas canvas, Size size) {
    const bevel = 2.0;
    if (size.width <= bevel * 2 || size.height <= bevel * 2) return;

    final topLeftColor = pressed ? shade : highlight;
    final bottomRightColor = pressed ? Colors.transparent : shade;

    if (topLeftColor.a > 0) {
      final paint = Paint()..color = topLeftColor;
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, bevel), paint);
      canvas.drawRect(Rect.fromLTWH(0, 0, bevel, size.height), paint);
    }
    if (bottomRightColor.a > 0) {
      final paint = Paint()..color = bottomRightColor;
      canvas.drawRect(
        Rect.fromLTWH(0, size.height - bevel, size.width, bevel),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTWH(size.width - bevel, bevel, bevel, size.height - bevel),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PixelBevelPainter oldDelegate) {
    return oldDelegate.highlight != highlight ||
        oldDelegate.shade != shade ||
        oldDelegate.pressed != pressed;
  }
}

/// Soft radial glow that blooms from the touch point and fades out.
class _KeyPressGlowPainter extends CustomPainter {
  _KeyPressGlowPainter({
    required this.animation,
    required this.origin,
    required this.color,
    required this.clipRadius,
  }) : super(repaint: animation);

  final BorderRadius clipRadius;
  final Animation<double> animation;
  final Offset? origin;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final progress = animation.value;
    if (progress <= 0 || progress >= 1) return;
    final eased = Curves.easeOutCubic.transform(progress);
    final fade = (1.0 - Curves.easeInQuad.transform(progress)).clamp(0.0, 1.0);
    if (fade <= 0.005) return;

    final center = origin != null
        ? Offset(
            origin!.dx.clamp(0.0, size.width),
            origin!.dy.clamp(0.0, size.height),
          )
        : Offset(size.width / 2, size.height / 2);

    final maxRadius =
        math.sqrt(size.width * size.width + size.height * size.height) * 0.8;
    final radius = lerpDouble(maxRadius * 0.2, maxRadius, eased)!;

    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: color.a * fade),
          color.withValues(alpha: color.a * fade * 0.4),
          color.withValues(alpha: 0),
        ],
        stops: const [0.0, 0.6, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.save();
    canvas.clipRRect(clipRadius.toRRect(Offset.zero & size));
    canvas.drawCircle(center, radius, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _KeyPressGlowPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.clipRadius != clipRadius ||
        oldDelegate.origin != origin ||
        oldDelegate.color != color;
  }
}
