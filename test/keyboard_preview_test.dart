import 'dart:io';
import 'dart:ui' as ui;

import 'package:android_ime_flutter/ime/bridge/ime_bridge.dart';
import 'package:android_ime_flutter/ime/controller/ime_controller.dart';
import 'package:android_ime_flutter/ime/ui/keyboard_shell.dart';
import 'package:android_ime_flutter/shared/ime_models.dart';
import 'package:android_ime_flutter/shared/ime_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'preview_fonts.dart';

/// Design snapshot harness: renders the keyboard in a set of states and, when
/// `IME_PREVIEW=1` is set, writes PNG files to `build/preview/`.
///
///   cmd /c "set IME_PREVIEW=1&& flutter test test/keyboard_preview_test.dart"
///
/// Without the variable the test only checks that every state renders without
/// layout overflow. A CJK font found on the host is registered as `Roboto`
/// so the snapshots show real glyphs instead of the test font.
void main() {
  final capture = Platform.environment['IME_PREVIEW'] == '1';

  setUpAll(loadPreviewFonts);

  Future<ImeController> pumpKeyboard(
    WidgetTester tester, {
    required GlobalKey boundaryKey,
    bool dark = false,
    bool landscape = false,
    EditorState editor = const EditorState(),
    ImeSettings settings = const ImeSettings(),
  }) async {
    tester.view.physicalSize = landscape
        ? const Size(2340, 1080)
        : const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final bridge = _PreviewBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await controller.initialize();
    bridge.startInputView(
      editor,
      settings: settings,
      dark: dark,
      landscape: landscape,
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          fontFamilyFallback: const ['Roboto', 'Segoe UI Emoji'],
        ),
        home: Scaffold(
          backgroundColor: const Color(0xFF20242C),
          body: Align(
            alignment: Alignment.bottomCenter,
            child: RepaintBoundary(
              key: boundaryKey,
              child: KeyboardShell(controller: controller),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> snap(
    WidgetTester tester,
    GlobalKey boundaryKey,
    String name,
  ) async {
    expect(tester.takeException(), isNull);
    if (!capture) return;
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/preview/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    });
  }

  testWidgets('one-hand mode with number row', (tester) async {
    final key = GlobalKey();
    await pumpKeyboard(
      tester,
      boundaryKey: key,
      settings: const ImeSettings(handMode: ImeHandMode.right, numberRow: true),
    );
    await snap(tester, key, '26_right_hand_numbers');
    await pumpKeyboard(
      tester,
      boundaryKey: key,
      settings: const ImeSettings(
        layoutMode: ImeLayoutMode.nineKey,
        handMode: ImeHandMode.left,
        numberRow: true,
        heightOffset: -24,
        heightMode: ImeHeightMode.compact,
      ),
    );
    await snap(tester, key, '27_left_hand_t9');
  });

  testWidgets('26-key boards', (tester) async {
    final key = GlobalKey();
    var controller = await pumpKeyboard(tester, boundaryKey: key);
    await snap(tester, key, '01_qwerty_light');

    for (final ch in 'nihao'.split('')) {
      await controller.onCharacterKey(ch);
    }
    await tester.pumpAndSettle();
    await snap(tester, key, '02_qwerty_composing_light');

    controller.toggleCandidatesExpanded();
    await tester.pumpAndSettle();
    await snap(tester, key, '03_qwerty_candidates_light');

    await pumpKeyboard(tester, boundaryKey: key, dark: true);
    await snap(tester, key, '04_qwerty_dark');

    controller = await pumpKeyboard(tester, boundaryKey: key, dark: true);
    for (final ch in 'shurufa'.split('')) {
      await controller.onCharacterKey(ch);
    }
    await tester.pumpAndSettle();
    await snap(tester, key, '05_qwerty_composing_dark');

    controller = await pumpKeyboard(tester, boundaryKey: key, dark: true);
    await controller.toggleLanguage();
    await tester.pumpAndSettle();
    await snap(tester, key, '06_english_dark');
  });

  testWidgets('9-key boards', (tester) async {
    final key = GlobalKey();
    var controller = await pumpKeyboard(tester, boundaryKey: key);
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    await tester.pumpAndSettle();
    await snap(tester, key, '07_ninekey_light');

    for (final digit in '64426'.split('')) {
      await controller.onNineKeyDigit(digit);
    }
    await tester.pumpAndSettle();
    await snap(tester, key, '08_ninekey_composing_light');

    controller = await pumpKeyboard(tester, boundaryKey: key, dark: true);
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    await tester.pumpAndSettle();
    await snap(tester, key, '09_ninekey_dark');
    final keyPosition = tester.getRect(find.text('ABC'));
    for (final digit in '94664486'.split('')) {
      await controller.onNineKeyDigit(digit);
    }
    await tester.pumpAndSettle();
    final pinyin = find.text("zhong'guo'");
    final first = find.text(controller.candidates.first.text);
    final second = find.text(controller.candidates[1].text);
    expect(tester.getRect(find.text('ABC')), keyPosition);
    expect(tester.getRect(pinyin).bottom, lessThan(tester.getRect(first).top));
    expect(tester.widget<Text>(pinyin).style!.color, controller.theme.keyFg);
    expect(tester.widget<Text>(first).style!.color, controller.theme.keyFg);
    expect(tester.widget<Text>(first).style, tester.widget<Text>(second).style);
    await snap(tester, key, '09_ninekey_composing_dark');

    await controller.clearComposing();
    await tester.pump();
    for (final label in ['ABC', 'DEF', 'PQRS', 'GHI', 'GHI']) {
      final finger = await tester.startGesture(tester.getCenter(find.text(label)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.text(label), findsOneWidget);
      if (label == 'PQRS') await snap(tester, key, 't9-quick-tap');
      await finger.up();
      await tester.pump(const Duration(milliseconds: 8));
      expect(find.text(label), findsOneWidget);
    }
    await snap(tester, key, 't9-rapid-input');
    expect(find.text("ce'shi'"), findsOneWidget);
    expect(controller.t9LeadingSyllables, ['ce', 'a', 'b', 'c']);
    await tester.pumpAndSettle();
    await snap(tester, key, 't9-ceshi-dark');
    controller.toggleCandidatesExpanded();
    await tester.pumpAndSettle();
    await snap(tester, key, 't9-ceshi-expanded');

    await controller.clearComposing();
    await tester.pumpAndSettle();
    for (final (label, digit, name) in [
      ('JKL', '5', 't9-long-press-jkl'),
      ('ABC', '2', 't9-long-press'),
    ]) {
      final hold = await tester.startGesture(tester.getCenter(find.text(label)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 380));
      await tester.pump(const Duration(milliseconds: 70));
      expect(find.text(digit), findsNWidgets(2));
      expect(tester.widget<Text>(find.text(digit).last).style!.color, Colors.white);
      await snap(tester, key, name);
      if (label == 'JKL') {
        await hold.moveBy(const Offset(-56, 0));
        await tester.pump();
        await snap(tester, key, 't9-slide-uppercase');
        await hold.moveBy(const Offset(112, 0));
        await tester.pump();
        await snap(tester, key, 't9-slide-lowercase');
      }
      await hold.up();
      await tester.pump();
      expect(find.text(digit), findsOneWidget);
    }
    await snap(tester, key, 't9-released');

    controller = await pumpKeyboard(
      tester,
      boundaryKey: key,
      dark: true,
      landscape: true,
    );
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    await tester.pumpAndSettle();
    await snap(tester, key, '10_ninekey_landscape_dark');
  });

  testWidgets('panels', (tester) async {
    final key = GlobalKey();
    var controller = await pumpKeyboard(tester, boundaryKey: key);
    await controller.toggleClipboardPopup(anchorRight: true);
    await tester.pumpAndSettle();
    await snap(tester, key, '11_clipboard_light');
    controller.closeClipboardPopup();

    controller.openSymbols();
    await tester.pumpAndSettle();
    await snap(tester, key, '12_symbols_light');

    controller.openEditTools();
    await tester.pumpAndSettle();
    await snap(tester, key, '13_edit_tools_light');

    controller.openEmojiPanel();
    await tester.pumpAndSettle();
    await snap(tester, key, '14_emoji_light');

    controller = await pumpKeyboard(
      tester,
      boundaryKey: key,
      editor: const EditorState(isNumber: true),
    );
    await snap(tester, key, '15_numpad_light');

    controller = await pumpKeyboard(
      tester,
      boundaryKey: key,
      dark: true,
      landscape: true,
    );
    await snap(tester, key, '16_qwerty_landscape_dark');

    controller = await pumpKeyboard(tester, boundaryKey: key, dark: true);
    await controller.toggleClipboardPopup(anchorRight: true);
    await tester.pumpAndSettle();
    await snap(tester, key, '17_clipboard_dark');
    controller.closeClipboardPopup();

    controller = await pumpKeyboard(
      tester,
      boundaryKey: key,
      settings: const ImeSettings(bottomClipboardBarEnabled: true),
    );
    await snap(tester, key, '18_bottom_clipboard_qwerty_light');
  });

  testWidgets('pixel skin boards', (tester) async {
    final key = GlobalKey();
    const pixelSettings = ImeSettings(skin: ImeSkin.pixel);

    var controller = await pumpKeyboard(
      tester,
      boundaryKey: key,
      settings: pixelSettings,
    );
    await snap(tester, key, '19_pixel_qwerty_light');

    for (final ch in 'nihao'.split('')) {
      await controller.onCharacterKey(ch);
    }
    await tester.pumpAndSettle();
    await snap(tester, key, '20_pixel_composing_light');

    controller = await pumpKeyboard(
      tester,
      boundaryKey: key,
      dark: true,
      settings: pixelSettings,
    );
    await snap(tester, key, '21_pixel_qwerty_dark');

    controller.openSkinPanel();
    await tester.pumpAndSettle();
    await snap(tester, key, '22_pixel_skin_panel_dark');

    controller = await pumpKeyboard(
      tester,
      boundaryKey: key,
      settings: const ImeSettings(
        skin: ImeSkin.pixel,
        layoutMode: ImeLayoutMode.nineKey,
      ),
    );
    await snap(tester, key, '23_pixel_ninekey_light');

    await controller.toggleClipboardPopup(anchorRight: true);
    await tester.pumpAndSettle();
    await snap(tester, key, '24_pixel_clipboard_light');

    controller = await pumpKeyboard(
      tester,
      boundaryKey: key,
      dark: true,
      settings: pixelSettings,
    );
    await controller.toggleLanguage();
    controller.onShiftPressed();
    await tester.pumpAndSettle();
    await snap(tester, key, '25_pixel_english_upper_dark');
  });

  testWidgets('yahei skin boards', (tester) async {
    final key = GlobalKey();
    const yaheiSettings = ImeSettings(skin: ImeSkin.yahei);

    await pumpKeyboard(tester, boundaryKey: key, settings: yaheiSettings);
    await snap(tester, key, '26_yahei_qwerty_light');

    await pumpKeyboard(
      tester,
      boundaryKey: key,
      dark: true,
      settings: yaheiSettings,
    );
    await snap(tester, key, '27_yahei_qwerty_dark');

    await pumpKeyboard(
      tester,
      boundaryKey: key,
      dark: true,
      settings: const ImeSettings(
        skin: ImeSkin.yahei,
        layoutMode: ImeLayoutMode.nineKey,
      ),
    );
    await snap(tester, key, '28_yahei_ninekey_dark');
  });
}

class _PreviewBridge implements ImeBridge {
  StartInputViewCallback? _onStartInputView;

  void startInputView(
    EditorState editor, {
    ImeSettings settings = const ImeSettings(),
    required bool dark,
    required bool landscape,
  }) {
    _onStartInputView?.call(editor, settings, dark, landscape);
  }

  @override
  void setHandlers({
    StartInputCallback? onStartInput,
    StartInputViewCallback? onStartInputView,
    VoidCallback? onFinishInputView,
    VoidCallback? onSelectionReset,
    SettingsChangedCallback? onSettingsChanged,
    ConfigChangedCallback? onConfigChanged,
    ClipboardUpdatedCallback? onClipboardUpdated,
    TypingMemoryUpdatedCallback? onTypingMemoryUpdated,
  }) {
    _onStartInputView = onStartInputView;
  }

  @override
  Future<bool> commitText(String text, {int newCursorPosition = 1}) async =>
      true;

  @override
  Future<void> setComposingText(
    String text, {
    int newCursorPosition = 1,
  }) async {}

  @override
  Future<void> finishComposingText() async {}

  @override
  Future<void> deleteSurroundingText({
    int beforeLength = 1,
    int afterLength = 0,
  }) async {}

  @override
  Future<void> performEnterAction() async {}

  @override
  Future<void> moveCursor(int delta) async {}

  @override
  Future<void> contextMenuAction(String action) async {}

  @override
  Future<void> hideKeyboard() async {}

  @override
  Future<void> showInputMethodPicker() async {}

  @override
  Future<void> switchToNextInputMethod() async {}

  @override
  Future<void> keyFeedback(ImeFeedbackType type) async {}

  @override
  Future<void> hapticFeedback() async {}

  @override
  Future<void> updateKeyboardHeight(double heightDp) async {}

  @override
  Future<void> updateSystemBarColor(
    int colorArgb, {
    required bool isDark,
  }) async {}

  @override
  Future<ImeSettings> getSettings() async => const ImeSettings();

  @override
  Future<ImeSettings> saveSettings(ImeSettings settings) async => settings;

  @override
  Future<ClipboardSnapshot> getClipboardData() async => const ClipboardSnapshot(
    clipboardItems: [
      ClipboardItem(
        id: 'c1',
        text: 'https://city-frame.app.work/demo',
        pinned: true,
      ),
      ClipboardItem(id: 'c2', text: '目前请假同学：刘念、叶克'),
      ClipboardItem(id: 'c3', text: '9787040671506'),
      ClipboardItem(id: 'c4', text: '会议纪要：周五下午三点，线上同步进度'),
    ],
    phrases: [
      QuickPhrase(id: 'p1', text: '好的，收到！'),
      QuickPhrase(id: 'p2', text: '麻烦稍等，我确认一下'),
    ],
  );

  @override
  Future<ClipboardSnapshot> deleteClipboardItem(String id) async =>
      getClipboardData();

  @override
  Future<ClipboardSnapshot> togglePinClipboardItem(String id) async =>
      getClipboardData();

  @override
  Future<ClipboardSnapshot> clearClipboardHistory() async =>
      const ClipboardSnapshot();

  @override
  Future<ClipboardSnapshot> addPhrase(String text) async => getClipboardData();

  @override
  Future<ClipboardSnapshot> deletePhrase(String id) async => getClipboardData();

  @override
  Future<ClipboardSnapshot> togglePinPhrase(String id) async =>
      getClipboardData();

  @override
  Future<TypingMemorySnapshot> getTypingMemory() async =>
      const TypingMemorySnapshot();

  @override
  Future<void> recordTypingSelection({
    required String pinyinKey,
    required String text,
    bool isUserPhrase = false,
    String? previousText,
    int? timestampMs,
  }) async {}

  @override
  Future<void> recordRecentEmoji(String emoji) async {}

  @override
  Future<TypingMemorySnapshot> deleteTypingMemoryEntry({
    required String pinyinKey,
    required String text,
  }) async => const TypingMemorySnapshot();

  @override
  Future<TypingMemorySnapshot> clearTypingMemory() async =>
      const TypingMemorySnapshot();

  @override
  Future<void> openSettings() async {}
}
