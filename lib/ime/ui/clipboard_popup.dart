import 'package:flutter/material.dart';

import '../controller/ime_controller.dart';
import 'ime_theme.dart';

/// Stacked-sheets clipboard icon matching the bottom bar action buttons.
class ClipboardStackIcon extends StatelessWidget {
  const ClipboardStackIcon({
    super.key,
    required this.color,
    this.size = 20,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ClipboardStackPainter(color: color),
    );
  }
}

class _ClipboardStackPainter extends CustomPainter {
  const _ClipboardStackPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.085
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // Back sheet (L-shaped top-left offset).
    final backPath = Path()
      ..moveTo(w * 0.16, h * 0.72)
      ..lineTo(w * 0.16, h * 0.24)
      ..quadraticBezierTo(w * 0.16, h * 0.14, w * 0.26, h * 0.14)
      ..lineTo(w * 0.68, h * 0.14);
    canvas.drawPath(backPath, stroke);

    // Front sheet rounded rect.
    final frontRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.30, h * 0.28, w * 0.54, h * 0.58),
      Radius.circular(w * 0.10),
    );
    canvas.drawRRect(frontRect, stroke);

    // Two text lines on the front sheet.
    canvas.drawLine(
      Offset(w * 0.43, h * 0.48),
      Offset(w * 0.71, h * 0.48),
      stroke,
    );
    canvas.drawLine(
      Offset(w * 0.43, h * 0.64),
      Offset(w * 0.65, h * 0.64),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _ClipboardStackPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class ClipboardPopup extends StatefulWidget {
  const ClipboardPopup({
    super.key,
    required this.controller,
  });

  final ImeController controller;

  @override
  State<ClipboardPopup> createState() => _ClipboardPopupState();
}

class _ClipboardPopupState extends State<ClipboardPopup> {
  String? _activeActionId;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final theme = controller.theme;
    final isLandscape = controller.isLandscape;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = (screenWidth * 0.80).clamp(240.0, 356.0);

    final isClipboardTab = controller.clipboardTab == ClipboardTab.clipboard;
    final clips = controller.clipboardItems;
    final hasPinned = clips.any((item) => item.pinned);
    final canAct = !controller.clipboardError &&
        (isClipboardTab ? clips.any((item) => !item.pinned) : clips.isNotEmpty);
    final headerHeight = isLandscape ? 44.0 : 50.0;
    final footerHeight = isLandscape ? 44.0 : 52.0;
    final cardRadius = BorderRadius.circular(theme.popupBorderRadius);

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.closeClipboardPopup,
            child: ColoredBox(color: theme.scrim),
          ),
        ),
        Positioned(
          top: 6,
          bottom: 6,
          left: controller.clipboardAnchorRight ? null : 6,
          right: controller.clipboardAnchorRight ? 6 : null,
          width: cardWidth,
          child: Container(
            decoration: BoxDecoration(
              color: theme.popupBg,
              borderRadius: cardRadius,
              border: Border.all(
                color: theme.popupBorder,
                width: theme.isPixel ? 2.0 : 0.8,
              ),
              boxShadow: theme.hardKeyShadow
                  ? [
                      BoxShadow(
                        color: theme.popupShadow,
                        blurRadius: 0,
                        offset: const Offset(4, 4),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: theme.popupShadow,
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: cardRadius,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SizedBox(
                    height: headerHeight,
                    child: Center(
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: theme.popupPillBg,
                          borderRadius:
                              BorderRadius.circular(theme.isPixel ? 0 : 18),
                          border: theme.isPixel
                              ? Border.all(
                                  color: theme.popupBorder,
                                  width: 1.5,
                                )
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _TabButton(
                              label: '剪贴板',
                              selected: isClipboardTab,
                              theme: theme,
                              onTap: () {
                                setState(() => _activeActionId = null);
                                controller
                                    .setClipboardTab(ClipboardTab.clipboard);
                              },
                            ),
                            _TabButton(
                              label: '常用语',
                              selected: !isClipboardTab,
                              theme: theme,
                              onTap: () {
                                setState(() => _activeActionId = null);
                                controller
                                    .setClipboardTab(ClipboardTab.phrases);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: controller.clipboardError
                        ? Center(
                            child: TextButton(
                              onPressed: controller.reloadClipboard,
                              child: Text(
                                '本地数据暂时不可用，点按重试',
                                style: TextStyle(color: theme.dangerFg),
                              ),
                            ),
                          )
                        : isClipboardTab
                            ? _buildClipboardList(controller, theme)
                            : _buildPhrasesList(controller, theme),
                  ),
                  SizedBox(
                    height: footerHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _FooterPillButton(
                              label: isClipboardTab ? '设置' : '管理常用语',
                              theme: theme,
                              onTap: controller.openSettingsFromIme,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _FooterPillButton(
                              label: isClipboardTab
                                  ? (hasPinned ? '清除未置顶' : '清除全部')
                                  : '存当前剪贴',
                              theme: theme,
                              emphasized: canAct,
                              onTap: !canAct
                                  ? null
                                  : isClipboardTab
                                      ? () {
                                          setState(() => _activeActionId = null);
                                          controller.clearClipboardHistory();
                                        }
                                      : () {
                                          setState(() => _activeActionId = null);
                                          controller.saveLatestClipToPhrase();
                                        },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildClipboardList(
    ImeController controller,
    ImeKeyboardTheme theme,
  ) {
    final items = controller.clipboardItems;
    if (items.isEmpty) {
      return _EmptyState(
        theme: theme,
        icon: ClipboardStackIcon(color: theme.secondaryFg, size: 24),
        message: controller.isPrivateSession || !controller.settings.clipboardEnabled
            ? '暂无剪贴板记录\n自动记录已暂停'
            : '暂无剪贴板记录\n复制普通文本后会自动保存',
      );
    }

    return _FadeBottomScroll(
      enabled: items.length >= 4,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 6),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return _EntryRow(
            key: ValueKey('clip_${item.id}'),
            text: item.text,
            isUrl: item.isUrl,
            pinned: item.pinned,
            showFavoriteAction: true,
            actionsOpen: _activeActionId == item.id,
            theme: theme,
            onCommit: () => controller.commitClipboardEntry(item.text),
            onToggleActions: () {
              setState(() {
                _activeActionId =
                    _activeActionId == item.id ? null : item.id;
              });
            },
            onTogglePin: () {
              setState(() => _activeActionId = null);
              controller.togglePinClipboardItem(item.id);
            },
            onFavorite: () {
              setState(() => _activeActionId = null);
              controller.saveClipboardToPhrase(item.text);
            },
            onDelete: () {
              setState(() => _activeActionId = null);
              controller.deleteClipboardItem(item.id);
            },
          );
        },
      ),
    );
  }

  Widget _buildPhrasesList(
    ImeController controller,
    ImeKeyboardTheme theme,
  ) {
    final items = controller.phrases;
    if (items.isEmpty) {
      return _EmptyState(
        theme: theme,
        icon: Icon(
          Icons.chat_bubble_outline_rounded,
          size: 24,
          color: theme.secondaryFg,
        ),
        message: '暂无常用语\n可点击“存当前剪贴”或在设置中添加',
      );
    }

    return _FadeBottomScroll(
      enabled: items.length >= 4,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 6),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return _EntryRow(
            key: ValueKey('phrase_${item.id}'),
            text: item.text,
            isUrl: item.isUrl,
            pinned: item.pinned,
            showFavoriteAction: false,
            actionsOpen: _activeActionId == item.id,
            theme: theme,
            onCommit: () => controller.commitClipboardEntry(item.text),
            onToggleActions: () {
              setState(() {
                _activeActionId =
                    _activeActionId == item.id ? null : item.id;
              });
            },
            onTogglePin: () {
              setState(() => _activeActionId = null);
              controller.togglePinPhrase(item.id);
            },
            onFavorite: null,
            onDelete: () {
              setState(() => _activeActionId = null);
              controller.deletePhrase(item.id);
            },
          );
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.theme,
    required this.icon,
    required this.message,
  });

  final ImeKeyboardTheme theme;
  final Widget icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: theme.popupPillBg,
                shape: theme.isPixel ? BoxShape.rectangle : BoxShape.circle,
                border: theme.isPixel
                    ? Border.all(color: theme.popupBorder, width: 1.5)
                    : null,
              ),
              child: Center(child: icon),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.secondaryFg,
                fontSize: 13,
                height: 1.55,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FadeBottomScroll extends StatelessWidget {
  const _FadeBottomScroll({
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return ShaderMask(
      shaderCallback: (rect) {
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0.0, 0.82, 1.0],
        ).createShader(rect);
      },
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? theme.accentKeyBg : Colors.transparent,
          borderRadius: BorderRadius.circular(theme.isPixel ? 0 : 15),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: selected ? theme.accentKeyFg : theme.secondaryFg,
          ),
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    super.key,
    required this.text,
    required this.isUrl,
    required this.pinned,
    required this.showFavoriteAction,
    required this.actionsOpen,
    required this.theme,
    required this.onCommit,
    required this.onToggleActions,
    required this.onTogglePin,
    required this.onFavorite,
    required this.onDelete,
  });

  final String text;
  final bool isUrl;
  final bool pinned;
  final bool showFavoriteAction;
  final bool actionsOpen;
  final ImeKeyboardTheme theme;
  final VoidCallback onCommit;
  final VoidCallback onToggleActions;
  final VoidCallback onTogglePin;
  final VoidCallback? onFavorite;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final singleLine = text.replaceAll(RegExp(r'\s+'), ' ').trim();

    if (actionsOpen) {
      return Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        color: theme.popupPillBg.withValues(alpha: 0.55),
        child: Row(
          children: [
            Expanded(
              child: Text(
                singleLine,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: theme.secondaryFg,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 6),
            _InlineActionPill(
              label: pinned ? '取消置顶' : '置顶',
              foreground: theme.accentKeyBg,
              background: theme.candidatePrimaryBg,
              isPixel: theme.isPixel,
              onTap: onTogglePin,
            ),
            if (showFavoriteAction && onFavorite != null) ...[
              const SizedBox(width: 6),
              _InlineActionPill(
                label: '常用语',
                foreground: theme.keyFg,
                background: theme.popupPillBg,
                isPixel: theme.isPixel,
                onTap: onFavorite!,
              ),
            ],
            const SizedBox(width: 6),
            _InlineActionPill(
              label: '删除',
              foreground: theme.dangerFg,
              background: theme.dangerBg,
              isPixel: theme.isPixel,
              onTap: onDelete,
            ),
            IconButton(
              onPressed: onToggleActions,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 26, height: 26),
              icon: Icon(Icons.close_rounded, size: 17, color: theme.secondaryFg),
            ),
          ],
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onCommit,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.only(left: 14, right: 4),
            child: Row(
              children: [
                if (pinned) ...[
                  Icon(
                    Icons.push_pin_rounded,
                    size: 14,
                    color: theme.accentKeyBg,
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    singleLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      color: theme.keyFg,
                    ),
                  ),
                ),
                if (isUrl)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: theme.candidatePrimaryBg,
                      borderRadius:
                          BorderRadius.circular(theme.isPixel ? 0 : 7),
                      border: theme.isPixel
                          ? Border.all(color: theme.chipBorder, width: 1.2)
                          : null,
                    ),
                    child: Icon(
                      Icons.link_rounded,
                      size: 15,
                      color: theme.accentKeyBg,
                    ),
                  ),
                IconButton(
                  onPressed: onToggleActions,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints.tightFor(width: 32, height: 32),
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 18,
                    color: theme.secondaryFg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineActionPill extends StatelessWidget {
  const _InlineActionPill({
    required this.label,
    required this.foreground,
    required this.background,
    required this.onTap,
    this.isPixel = false,
  });

  final String label;
  final Color foreground;
  final Color background;
  final VoidCallback onTap;
  final bool isPixel;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(isPixel ? 0 : 13);
    return Material(
      color: background,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterPillButton extends StatelessWidget {
  const _FooterPillButton({
    required this.label,
    required this.theme,
    required this.onTap,
    this.emphasized = true,
  });

  final String label;
  final ImeKeyboardTheme theme;
  final VoidCallback? onTap;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(theme.isPixel ? 0 : 20);
    return Container(
      decoration: BoxDecoration(
        color: theme.popupPillBg,
        borderRadius: radius,
        border: Border.all(
          color: theme.popupBorder,
          width: theme.isPixel ? 1.6 : 0.8,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: emphasized ? theme.keyFg : theme.secondaryFg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
