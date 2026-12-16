import 'package:android_ime_flutter/ime/bridge/ime_bridge.dart';
import 'package:android_ime_flutter/ime/controller/ime_controller.dart';
import 'package:android_ime_flutter/ime/pinyin/t9.dart';
import 'package:android_ime_flutter/ime/ui/candidate_bar.dart';
import 'package:android_ime_flutter/ime/ui/ime_app.dart';
import 'package:android_ime_flutter/ime/ui/key_button.dart';
import 'package:android_ime_flutter/ime/ui/keyboard_shell.dart';
import 'package:android_ime_flutter/shared/ime_models.dart';
import 'package:android_ime_flutter/shared/ime_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';

class _WidgetFakeBridge implements ImeBridge {
  final List<String> committedTexts = [];
  final List<String> composingTexts = [];
  final List<ImeFeedbackType> feedbacks = [];
  int moveCursorTotal = 0;
  double? lastHeightDp;
  int openSettingsCalls = 0;
  int pickerCalls = 0;
  StartInputViewCallback? _onStartInputView;
  List<ClipboardItem> storedClips = [
    const ClipboardItem(id: 'c1', text: 'https://city-frame.app.work/demo'),
    const ClipboardItem(id: 'c2', text: '9787040671506'),
  ];
  List<QuickPhrase> storedPhrases = [
    const QuickPhrase(id: 'p1', text: '好的，收到！'),
  ];

  void triggerTheme(bool isDark) {
    _onStartInputView?.call(
      const EditorState(),
      const ImeSettings(),
      isDark,
      false,
    );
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
  Future<bool> commitText(String text, {int newCursorPosition = 1}) async {
    committedTexts.add(text);
    return true;
  }

  @override
  Future<void> setComposingText(String text, {int newCursorPosition = 1}) async {
    composingTexts.add(text);
  }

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
  Future<void> moveCursor(int delta) async {
    moveCursorTotal += delta;
  }

  @override
  Future<void> contextMenuAction(String action) async {}

  @override
  Future<void> hideKeyboard() async {}

  @override
  Future<void> showInputMethodPicker() async {
    pickerCalls++;
  }

  @override
  Future<void> switchToNextInputMethod() async {}

  @override
  Future<void> keyFeedback(ImeFeedbackType type) async {
    feedbacks.add(type);
  }

  @override
  Future<void> hapticFeedback() async {
    feedbacks.add(ImeFeedbackType.standard);
  }

  @override
  Future<void> updateKeyboardHeight(double heightDp) async {
    lastHeightDp = heightDp;
  }

  @override
  Future<void> updateSystemBarColor(int colorArgb, {required bool isDark}) async {}

  @override
  Future<ImeSettings> getSettings() async => const ImeSettings();

  @override
  Future<ImeSettings> saveSettings(ImeSettings settings) async => settings;

  ClipboardSnapshot _snapshot() => ClipboardSnapshot(
        clipboardItems: List.of(storedClips),
        phrases: List.of(storedPhrases),
      );

  @override
  Future<ClipboardSnapshot> getClipboardData() async => _snapshot();

  @override
  Future<ClipboardSnapshot> deleteClipboardItem(String id) async {
    storedClips = storedClips.where((e) => e.id != id).toList();
    return _snapshot();
  }

  @override
  Future<ClipboardSnapshot> togglePinClipboardItem(String id) async {
    final mapped = storedClips
        .map((e) => e.id == id ? e.copyWith(pinned: !e.pinned) : e)
        .toList();
    storedClips = [
      ...mapped.where((e) => e.pinned),
      ...mapped.where((e) => !e.pinned),
    ];
    return _snapshot();
  }

  @override
  Future<ClipboardSnapshot> clearClipboardHistory() async {
    storedClips = storedClips.where((item) => item.pinned).toList();
    return _snapshot();
  }

  @override
  Future<ClipboardSnapshot> addPhrase(String text) async {
    storedPhrases = [
      QuickPhrase(id: 'p_${storedPhrases.length + 1}', text: text),
      ...storedPhrases,
    ];
    return _snapshot();
  }

  @override
  Future<ClipboardSnapshot> deletePhrase(String id) async {
    storedPhrases = storedPhrases.where((e) => e.id != id).toList();
    return _snapshot();
  }

  @override
  Future<ClipboardSnapshot> togglePinPhrase(String id) async {
    final mapped = storedPhrases
        .map((e) => e.id == id ? e.copyWith(pinned: !e.pinned) : e)
        .toList();
    storedPhrases = [
      ...mapped.where((e) => e.pinned),
      ...mapped.where((e) => !e.pinned),
    ];
    return _snapshot();
  }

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
  }) async =>
      const TypingMemorySnapshot();

  @override
  Future<TypingMemorySnapshot> clearTypingMemory() async =>
      const TypingMemorySnapshot();

  @override
  Future<void> openSettings() async {
    openSettingsCalls += 1;
  }
}

void main() {
  testWidgets('Chinese 26-key and T9 boards use the compact reference layout', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await controller.initialize();
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));
    expect(find.byTooltip('选择输入法'), findsOneWidget);
    expect(find.byTooltip('切换到 9 键'), findsOneWidget);
    expect(find.text('分词'), findsOneWidget);
    expect(find.text('符'), findsOneWidget);
    expect(find.text('123'), findsOneWidget);
    expect(find.text('空格'), findsOneWidget);
    expect(controller.keyboardHeightDp, 338);
    expect(bridge.lastHeightDp, 338);

    await tester.tap(find.byTooltip('切换到 9 键'));
    await tester.pumpAndSettle();
    expect(controller.layout, KeyboardLayout.zhNineKey);
    expect(find.text('ABC'), findsOneWidget);
    expect(find.text('清除'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.byKey(const ValueKey('pinyin_clipboard_shortcut')), findsOneWidget);
    expect(controller.keyboardHeightDp, 338);
    expect(bridge.lastHeightDp, 338);

    await tester.tap(find.text('中/英'));
    await tester.pumpAndSettle();
    expect(controller.layout, KeyboardLayout.enQwerty);
    expect(controller.keyboardHeightDp, 298);
    expect(bridge.lastHeightDp, 298);
    expect(find.byTooltip('选择输入法'), findsNothing);
    await tester.longPress(find.text('中/英'));
    await tester.pumpAndSettle();
    expect(bridge.pickerCalls, 1);
    expect(controller.layout, KeyboardLayout.enQwerty);
    await tester.tap(find.text('中/英'));
    await tester.pumpAndSettle();
    expect(controller.layout, KeyboardLayout.zhNineKey);
    expect(tester.takeException(), isNull);
  });

  for (final (held, sameFrame) in [('A', false), ('，', false), ('A', true)]) {
    testWidgets('language switch cancels held $held (same frame $sameFrame)', (tester) async {
      final bridge = _WidgetFakeBridge();
      final controller = ImeController(bridge: bridge);
      addTearDown(controller.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Align(child: KeyboardShell(controller: controller)),
      ));
      final finger = await tester.startGesture(
        tester.getCenter(find.text(held)), pointer: 1,
      );
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text(held), findsOneWidget);
      await tester.tap(find.text('中/英'), pointer: 2);
      if (!sameFrame) {
        await tester.pump();
        expect(find.text(held), findsNothing);
        if (held == 'A') await tester.pump(const Duration(milliseconds: 400));
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(controller.layout, KeyboardLayout.enQwerty);
      expect(bridge.committedTexts, isEmpty);
      expect(bridge.pickerCalls, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('landscape toolbar fits a 320 dp window on both boards', (tester) async {
    tester.view.physicalSize = const Size(320, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    bridge._onStartInputView!(const EditorState(), const ImeSettings(), true, true);
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('切换到 9 键'));
    await tester.pumpAndSettle();
    expect(controller.layout, KeyboardLayout.zhNineKey);
    expect(tester.getRect(find.byTooltip('收起键盘')).right, lessThanOrEqualTo(320));
    expect(find.byTooltip('剪贴板').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('123 accepts decimals and returns to the selected Pinyin board', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));
    for (final layout in [KeyboardLayout.zhQwerty, KeyboardLayout.zhNineKey]) {
      if (layout == KeyboardLayout.zhNineKey) {
        await tester.tap(find.byTooltip('切换到 9 键'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('123'));
      await tester.pumpAndSettle();
      expect(find.text('ABC'), findsNothing);
      bridge.committedTexts.clear();
      for (final digit in '3.50'.split('')) {
        await tester.tap(find.text(digit));
        await tester.pump();
      }
      expect(bridge.committedTexts.join(), '3.50');
      await tester.tap(find.text('返回'));
      await tester.pumpAndSettle();
      expect(controller.layout, layout);
    }
    bridge._onStartInputView!(
      const EditorState(isNumber: true), const ImeSettings(), false, false,
    );
    await tester.pumpAndSettle();
    expect(find.text('返回'), findsNothing);
    expect(find.text('.'), findsOneWidget);
    expect(find.text('*'), findsOneWidget);
  });

  testWidgets('overlapping quick taps type both letters without previews', (tester) async {
    const frame = Duration(microseconds: 8333);
    final controller = ImeController(bridge: _WidgetFakeBridge());
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));
    final q = await tester.startGesture(tester.getCenter(find.text('Q')), pointer: 1);
    await tester.pump(frame);
    expect(find.text('Q'), findsOneWidget);
    final w = await tester.startGesture(tester.getCenter(find.text('W')), pointer: 2);
    await q.up();
    await tester.pump(frame);
    expect(find.text('Q'), findsOneWidget);
    expect(find.text('W'), findsOneWidget);
    await w.up();
    await tester.pumpAndSettle(frame);
    expect(find.text('W'), findsOneWidget);
    expect(controller.composingRaw, 'qw');
  });

  testWidgets('only the finger showing the long-press preview can dismiss it', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));
    final q = await tester.startGesture(tester.getCenter(find.text('Q')), pointer: 1);
    await tester.pump(const Duration(milliseconds: 380));
    expect(find.text('1'), findsNWidgets(2));
    final w = await tester.startGesture(tester.getCenter(find.text('W')), pointer: 2);
    await tester.pump(const Duration(milliseconds: 380));
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsNWidgets(2));
    await q.up();
    await tester.pump();
    expect(find.text('2'), findsNWidgets(2));
    await w.cancel();
    await tester.pump();
    expect(find.text('2'), findsOneWidget);
    expect(bridge.committedTexts, ['1', '2']);
  });

  testWidgets('expanded T9 sentences show their endings and select the tapped text', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await tester.runAsync(controller.warmUpPinyinDictionary);
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    for (final digit in t9DigitsOf('womenyiqiquchifanba').split('')) {
      await controller.onNineKeyDigit(digit, triggerFeedback: false);
    }
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));
    await tester.tap(find.byKey(const ValueKey('expand_candidates')));
    await tester.pumpAndSettle();
    final panel = find.byType(ExpandedCandidateGrid);
    Finder choice(String text) => find.descendant(of: panel, matching: find.text(text));
    final first = controller.candidates.first.text;
    final second = controller.candidates[1].text;
    expect(first, '我们一起去吃饭吧');
    for (final text in [first, second]) {
      final paragraph = tester.renderObject<RenderParagraph>(choice(text));
      expect(paragraph.didExceedMaxLines, isFalse);
    }
    expect(tester.getTopLeft(choice(first)).dy, lessThan(tester.getTopLeft(choice(second)).dy));
    await tester.tap(choice(second));
    await tester.pumpAndSettle();
    expect(bridge.committedTexts, [second]);
    expect(controller.isComposing, isFalse);
  });

  testWidgets('120 Hz tap frames keep the toolbar and adjacent keys stable', (tester) async {
    const frame = Duration(microseconds: 8333);
    final controller = ImeController(bridge: _WidgetFakeBridge());
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));
    final toolbar = find.byType(CandidateBar);
    final originalBar = tester.widget(toolbar);
    final neighbor = find.ancestor(of: find.text('W'), matching: find.byType(KeyButton));
    final originalKey = tester.widget(neighbor);
    final press = await tester.startGesture(tester.getCenter(find.text('Q')));
    await tester.pump(frame);
    await tester.pump(frame);
    expect(find.text('Q'), findsOneWidget);
    expect(tester.widget(toolbar), same(originalBar));
    await press.up();
    await tester.pumpAndSettle(frame);
    expect(controller.composingRaw, 'q');
    expect(find.text('确定'), findsOneWidget);
    expect(tester.widget(neighbor), same(originalKey));
  });

  testWidgets('portrait keyboard supports digit row, swipe, and full width reset', (tester) async {
    tester.view.physicalSize = const Size(320, 660);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    bridge._onStartInputView!(
      const EditorState(),
      const ImeSettings(handMode: ImeHandMode.right, numberRow: true),
      false, false,
    );
    await tester.pumpWidget(MaterialApp(
      home: Align(alignment: Alignment.bottomCenter, child: KeyboardShell(controller: controller)),
    ));
    await tester.tap(find.byKey(const ValueKey('digit_5')));
    await tester.pump();
    await tester.drag(find.text('Q'), const Offset(0, -35));
    await tester.pumpAndSettle();
    expect(bridge.committedTexts, ['5', '1']);
    expect(controller.composingRaw, isEmpty);
    await controller.toggleLayoutMode();
    await tester.pumpAndSettle();
    expect(find.text('ABC'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hand_expand')));
    await tester.pumpAndSettle();
    expect(controller.settings.handMode, ImeHandMode.full);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long press forgets only personal ranking', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Align(alignment: Alignment.bottomCenter, child: KeyboardShell(controller: controller)),
    ));
    for (final letter in 'shi'.split('')) {
      await controller.onCharacterKey(letter);
    }
    await controller.selectCandidate(controller.candidates.firstWhere((item) => item.text == '事'));
    for (final letter in 'shi'.split('')) {
      await controller.onCharacterKey(letter);
    }
    await tester.pumpAndSettle();
    expect(controller.candidates.first.text, '事');
    await tester.longPress(find.text('事'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('forget_confirm')));
    await tester.pumpAndSettle();
    expect(controller.composingRaw, 'shi');
    expect(controller.candidates.first.text, '是');
    expect(controller.candidates.any((item) => item.text == '事'), isTrue);
    expect(bridge.committedTexts, ['事']);
  });

  testWidgets('KeyboardShell types Pinyin, selects candidate, and switches panels', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyboardShell(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();

    // Tap 'n' and 'i' keys via Listener (tap performs pointer down/up).
    await tester.tap(find.text('N'));
    await tester.pump();
    await tester.tap(find.text('I'));
    await tester.pump();

    expect(controller.composingDisplay, 'ni');
    expect(find.text('你'), findsOneWidget);

    await tester.tap(find.text('你'));
    await tester.pump();
    expect(bridge.committedTexts, ['你']);
    expect(controller.isComposing, isFalse);

    // Switch to symbols panel and back.
    await tester.tap(find.text('符'));
    await tester.pump();
    expect(find.text('ABC'), findsOneWidget);

    await tester.tap(find.text('ABC'));
    await tester.pump();
    expect(find.text('空格'), findsOneWidget);

    // Switch to Emoji panel and select an emoji.
    await tester.tap(find.byIcon(Icons.emoji_emotions_outlined));
    await tester.pump();
    expect(find.text('😀'), findsOneWidget);
    await tester.tap(find.text('😀'));
    await tester.pump();
    expect(bridge.committedTexts.last, '😀');

    await tester.tap(find.text('返回'));
    await tester.pump();

    // Verify Dark theme renders cleanly with zero layout overflow.
    bridge.triggerTheme(true);
    await tester.pump();
    expect(controller.isDarkTheme, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all keys in Rows 3 and 4 have uniform full-slot height', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyboardShell(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();

    double keyHeight(Finder inner) {
      final button = find.ancestor(of: inner, matching: find.byType(KeyButton));
      expect(button, findsOneWidget);
      return tester.getSize(button).height;
    }

    final separatorH = keyHeight(find.text('分词'));
    final zH = keyHeight(find.text('Z'));
    final backspaceH = keyHeight(find.byIcon(Icons.backspace_outlined));

    expect(separatorH, greaterThanOrEqualTo(40));
    expect(separatorH, closeTo(zH, 0.01));
    expect(backspaceH, closeTo(zH, 0.01));

    final symH = keyHeight(find.text('符'));
    final commaH = keyHeight(find.text('，'));
    final languageH = keyHeight(find.text('中/英'));
    final spaceH = keyHeight(find.text('空格'));
    final periodH = keyHeight(find.text('。'));
    final enterH = keyHeight(find.text('换行'));

    for (final h in [symH, commaH, languageH, spaceH, periodH, enterH]) {
      expect(h, closeTo(symH, 0.01));
      expect(h, closeTo(zH, 1.0));
    }
  });

  testWidgets('Pinyin clipboard shortcut opens popup with URL icon, tabs, and commits item', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    await controller.initialize();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyboardShell(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('pinyin_clipboard_shortcut')));
    await tester.pump();

    expect(find.text('剪贴板'), findsOneWidget);
    expect(find.text('常用语'), findsOneWidget);
    expect(find.text('设置'), findsOneWidget);
    expect(find.text('清除全部'), findsOneWidget);
    expect(find.byIcon(Icons.link_rounded), findsOneWidget);
    expect(find.text('https://city-frame.app.work/demo'), findsOneWidget);

    // Switch to phrases tab and back.
    await tester.tap(find.text('常用语'));
    await tester.pump();
    expect(find.text('好的，收到！'), findsOneWidget);
    expect(find.text('管理常用语'), findsOneWidget);

    await tester.tap(find.text('剪贴板'));
    await tester.pump();

    // Tap clipboard item to paste & close popup.
    await tester.tap(find.text('9787040671506'));
    await tester.pump();
    expect(bridge.committedTexts, ['9787040671506']);
    expect(controller.clipboardPopupOpen, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nine-key board decodes digits into Pinyin and toggles back to 26-key', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyboardShell(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();

    final layoutSwitch = find.byKey(const ValueKey('toolbar_layout_switch'));
    await tester.tap(layoutSwitch);
    await tester.pumpAndSettle();

    expect(controller.layout, KeyboardLayout.zhNineKey);
    expect(find.text('ABC'), findsOneWidget);
    expect(find.text('DEF'), findsOneWidget);
    expect(find.text('WXYZ'), findsOneWidget);
    expect(find.text('空格'), findsOneWidget);

    for (final letters in ['MNO', 'GHI', 'GHI', 'ABC', 'MNO']) {
      await tester.tap(find.text(letters));
      await tester.pump();
    }
    expect(controller.composingDisplay, "ni'hao");
    expect(find.text('你好'), findsOneWidget);

    await tester.tap(find.text('你好'));
    await tester.pump();
    expect(bridge.committedTexts, ['你好']);

    // Long-pressing a digit cap types the digit itself.
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('ABC')),
    );
    await tester.pump(const Duration(milliseconds: 420));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(bridge.committedTexts.last, '2');

    await tester.tap(layoutSwitch);
    await tester.pumpAndSettle();
    expect(controller.layout, KeyboardLayout.zhQwerty);
    expect(find.text('Q'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('T9 hold selects one letter or digit on release and cancels cleanly', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));

    final strip = find.byKey(const ValueKey('nine_key_choices'));
    Future<TestGesture> hold(String letters) async {
      final finger = await tester.startGesture(tester.getCenter(find.text(letters)));
      await tester.pump(const Duration(milliseconds: 379));
      expect(strip, findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(tester.getRect(strip).left, greaterThanOrEqualTo(0));
      expect(tester.getRect(strip).right, lessThanOrEqualTo(320));
      return finger;
    }

    final drag = await hold('JKL');
    final labels = find.descendant(of: strip, matching: find.byType(Text));
    expect(tester.widgetList<Text>(labels).map((t) => t.data).join(), 'JKL5jkl');
    await drag.moveBy(const Offset(-56, 0));
    await tester.pump();
    await drag.moveBy(const Offset(112, 0));
    await tester.pump();
    expect(bridge.committedTexts, isEmpty);
    await drag.up();
    await tester.pump();
    expect(strip, findsNothing);
    expect(bridge.committedTexts, ['k']);

    final left = await hold('PQRS');
    await left.moveBy(const Offset(-80, 0));
    await left.up();
    await tester.pump();
    final right = await hold('WXYZ');
    await right.moveBy(const Offset(80, 0));
    await right.up();
    await tester.pump();
    expect(bridge.committedTexts, ['k', 'P', 'z']);

    final direct = await hold('DEF');
    final letter = find.descendant(of: strip, matching: find.text('E'));
    await direct.moveTo(tester.getCenter(letter));
    await direct.up();
    await tester.pump();
    expect(bridge.committedTexts.last, 'E');

    final cancel = await hold('GHI');
    await cancel.moveBy(const Offset(-30, 0));
    await cancel.cancel();
    await tester.pump();
    expect(strip, findsNothing);
    final digit = await hold('ABC');
    await digit.moveBy(const Offset(7, 0));
    await digit.up();
    await tester.pumpAndSettle();
    expect(bridge.committedTexts, ['k', 'P', 'z', 'E', '2']);
    expect(controller.composingRaw, isEmpty);
  });

  testWidgets('T9 slide commits with the draft and stops on layout change', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));

    for (final digit in '23744'.split('')) {
      await controller.onNineKeyDigit(digit);
    }
    await tester.pump();
    final key = tester.getCenter(find.text('JKL'));
    final first = await tester.startGesture(key);
    await tester.pump(const Duration(milliseconds: 380));
    await first.moveBy(const Offset(-28, 0));
    await tester.pump();
    expect(controller.composingRaw, '23744');
    expect(bridge.committedTexts, isEmpty);
    await first.up();
    await tester.pumpAndSettle();
    expect(bridge.committedTexts, ['测试L']);
    expect(controller.composingRaw, isEmpty);

    final second = await tester.startGesture(key);
    await tester.pump(const Duration(milliseconds: 380));
    await second.moveBy(const Offset(28, 0));
    await controller.toggleLanguage();
    await second.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nine_key_choices')), findsNothing);
    expect(bridge.committedTexts, ['测试L']);
  });

  testWidgets('nine-key board finds 奉化 for fenghua and filters via syllable rail', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    await tester.runAsync(() => controller.warmUpPinyinDictionary());
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyboardShell(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();

    // Type `fenghua` (`3364482` -> DEF, DEF, MNO, GHI, GHI, TUV, ABC).
    for (final letters in ['DEF', 'DEF', 'MNO', 'GHI', 'GHI', 'TUV', 'ABC']) {
      await tester.tap(find.text(letters));
      await tester.pump();
    }

    expect(controller.composingDisplay, "feng'hua");
    expect(find.text('奉化'), findsOneWidget);
    expect(find.byKey(const ValueKey('nine_key_syllable_rail')), findsOneWidget);

    // Filter to `deng` via the left syllable rail, then back to `feng`.
    final rail = find.byKey(const ValueKey('nine_key_syllable_rail'));
    await tester.tap(find.descendant(of: rail, matching: find.text('deng')));
    await tester.pump();
    expect(controller.t9LockedSyllable, 'deng');
    expect(find.text('奉化'), findsNothing);

    await tester.tap(find.descendant(of: rail, matching: find.text('feng')));
    await tester.pump();
    expect(controller.t9LockedSyllable, 'feng');
    expect(find.text('奉化'), findsOneWidget);

    await tester.tap(find.text('奉化'));
    await tester.pump();
    expect(bridge.committedTexts, ['奉化']);
    expect(controller.isComposing, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nine-key rail lets an then jian select 按键', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await tester.runAsync(() => controller.warmUpPinyinDictionary());
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: KeyboardShell(controller: controller),
        ),
      ),
    ));
    for (final digit in t9DigitsOf('anjian').split('')) {
      await tester.tap(find.text(kT9DigitLetters[digit]!));
      await tester.pump();
    }
    final rail = find.byKey(const ValueKey('nine_key_syllable_rail'));
    expect(find.text('按键').hitTestable(), findsOneWidget);
    for (final syllable in ['an', 'jian']) {
      final option = find.descendant(of: rail, matching: find.text(syllable));
      expect(option.hitTestable(), findsOneWidget);
      await tester.tap(option);
      await tester.pump();
    }
    expect(controller.composingDisplay, "an'jian");
    expect(bridge.committedTexts, isEmpty);
    await tester.tap(find.byKey(const ValueKey('expand_candidates')));
    await tester.pumpAndSettle();
    final panel = find.byType(ExpandedCandidateGrid);
    Finder choice(String text) => find.descendant(of: panel, matching: find.text(text));
    await tester.tap(choice('jian'));
    await tester.pump();
    expect(controller.t9LockedSyllable, 'an');
    await tester.tap(choice('jian'));
    await tester.pump();
    expect(controller.t9LockedSyllable, "an'jian");
    await tester.tap(choice('按键'));
    await tester.pump();
    expect(bridge.committedTexts, ['按键']);
    expect(controller.isComposing, isFalse);
  });

  testWidgets('nine-key ceshi offers ce and every first-key initial', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await tester.runAsync(controller.warmUpPinyinDictionary);
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));
    for (final digit in '23744'.split('')) {
      await tester.tap(find.text(kT9DigitLetters[digit]!));
      await tester.pump();
    }

    final rail = find.byKey(const ValueKey('nine_key_syllable_rail'));
    Finder option(String text) =>
        find.descendant(of: rail, matching: find.text(text));
    expect(find.text("ce'shi'"), findsOneWidget);
    expect(controller.composingDisplay, "ce'shi");
    expect(controller.candidates.first.text, '测试');
    expect(controller.t9LeadingSyllables, ['ce', 'a', 'b', 'c']);
    for (final reading in ['ce', 'a', 'b', 'c']) {
      expect(option(reading).hitTestable(), findsOneWidget);
      await tester.tap(option(reading));
      await tester.pumpAndSettle();
      expect(controller.t9LockedSyllable, reading);
      expect(controller.candidates, isNotEmpty);
      expect(controller.candidates.map((c) => c.pinyinKey), everyElement(startsWith(reading)));
      if (reading == 'b' || reading == 'c') {
        expect(controller.candidates.map((c) => c.consumedLength), everyElement(1));
      }
      await tester.tap(option(reading));
      await tester.pumpAndSettle();
      expect(controller.t9LockedSyllable, isNull);
    }
    expect(bridge.committedTexts, isEmpty);
    await tester.tap(find.text('测试'));
    await tester.pumpAndSettle();
    expect(bridge.committedTexts, ['测试']);
  });

  testWidgets('nine-key jianpin rail lets cs select initials', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);
    await tester.runAsync(controller.warmUpPinyinDictionary);
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    await tester.pumpWidget(MaterialApp(
      home: Align(
        alignment: Alignment.bottomCenter,
        child: KeyboardShell(controller: controller),
      ),
    ));
    for (final digit in '27'.split('')) {
      await tester.tap(find.text(kT9DigitLetters[digit]!));
      await tester.pump();
    }

    final rail = find.byKey(const ValueKey('nine_key_syllable_rail'));
    Finder option(String text) => find.descendant(of: rail, matching: find.text(text));
    for (final initial in ['a', 'b', 'c']) {
      expect(option(initial).hitTestable(), findsOneWidget);
    }
    await tester.tap(option('c'));
    await tester.pump();
    expect(controller.t9LockedSyllable, 'c');
    expect(option('s').hitTestable(), findsOneWidget);
    await tester.tap(option('s'));
    await tester.pump();
    expect(controller.t9LockedSyllable, "c's");
    await tester.tap(option('s'));
    await tester.pump();
    expect(controller.t9LockedSyllable, 'c');
    await tester.tap(option('s'));
    await tester.pump();
    expect(controller.candidates.map((item) => item.text), contains('测试'));
    await tester.tap(find.text('测试'));
    await tester.pump();
    expect(bridge.committedTexts, ['测试']);
  });

  testWidgets('expanded T9 panel can close after filtering to few candidates', (tester) async {
    final controller = ImeController(bridge: _WidgetFakeBridge());
    addTearDown(controller.dispose);
    await tester.runAsync(controller.warmUpPinyinDictionary);
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    for (final digit in t9DigitsOf('gei').split('')) {
      await controller.onNineKeyDigit(digit);
    }
    await tester.pumpWidget(MaterialApp(
      home: Align(child: KeyboardShell(controller: controller)),
    ));
    final toggle = find.byKey(const ValueKey('expand_candidates'));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final panel = find.byType(ExpandedCandidateGrid);
    await tester.tap(find.descendant(of: panel, matching: find.text('gei')));
    await tester.pumpAndSettle();
    expect(controller.candidates.length, lessThanOrEqualTo(5));
    expect(controller.t9LockedSyllable, 'gei');
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
    expect(controller.composingDisplay, 'gei');
    expect(find.byKey(const ValueKey('nine_key_syllable_rail')), findsOneWidget);
  });

  testWidgets('candidate bar resets scroll offset to 0 after partial candidate selection (kuluo -> 库洛)', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    await tester.runAsync(() => controller.warmUpPinyinDictionary());
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyboardShell(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();

    // Type `kuluo` (`58586` -> JKL, TUV, JKL, TUV, MNO).
    for (final letters in ['JKL', 'TUV', 'JKL', 'TUV', 'MNO']) {
      await tester.tap(find.text(letters));
      await tester.pump();
    }

    final barList = find.byWidgetPredicate(
      (w) => w is ListView && w.scrollDirection == Axis.horizontal,
    );
    expect(barList, findsOneWidget);

    // Scroll horizontally until `库` is visible and tap it.
    await tester.scrollUntilVisible(
      find.text('库'),
      120,
      scrollable: find.descendant(
        of: barList,
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();

    final beforeState = tester.state<ScrollableState>(
      find.descendant(of: barList, matching: find.byType(Scrollable)),
    );
    expect(beforeState.position.pixels, greaterThan(0));

    await tester.tap(find.text('库'));
    await tester.pumpAndSettle();

    expect(bridge.committedTexts, ['库']);
    expect(controller.composingRaw, '586');

    // Candidate bar must be back at offset 0.0 for the remaining `luo` digits.
    final afterState = tester.state<ScrollableState>(
      find.descendant(of: barList, matching: find.byType(Scrollable)),
    );
    expect(afterState.position.pixels, 0.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom clipboard bar appears when enabled, hides toolbar icon, and toggles left/right popups', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    await controller.initialize();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyboardShell(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();

    // Pinyin mode uses one clipboard shortcut beside the keyboard switcher.
    expect(find.byKey(const ValueKey('pinyin_clipboard_shortcut')), findsOneWidget);
    expect(find.byKey(const ValueKey('bottom_clipboard_bar')), findsNothing);

    // Enable bottom clipboard bar via settings update.
    bridge._onStartInputView?.call(
      const EditorState(),
      const ImeSettings(bottomClipboardBarEnabled: true),
      false,
      false,
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('pinyin_clipboard_shortcut')), findsNothing);
    expect(find.byKey(const ValueKey('bottom_clipboard_bar')), findsOneWidget);
    expect(bridge.lastHeightDp, 338);
    await tester.tap(find.byKey(const ValueKey('bottom_clipboard_left')));
    await tester.pump();
    expect(controller.clipboardPopupOpen, isTrue);
    expect(controller.clipboardAnchorRight, isFalse);
    await tester.tap(find.byKey(const ValueKey('bottom_clipboard_right')));
    await tester.pump();
    expect(controller.clipboardPopupOpen, isTrue);
    expect(controller.clipboardAnchorRight, isTrue);

    await tester.tap(find.byKey(const ValueKey('bottom_clipboard_right')));
    await tester.pump();
    expect(controller.clipboardPopupOpen, isFalse);

    // Top toolbar settings button opens settings directly.
    await tester.tap(find.byKey(const ValueKey('toolbar_settings')));
    await tester.pump();
    expect(bridge.openSettingsCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ImeKeyboardApp syncs MaterialApp themeMode and renders edge preview bubbles', (tester) async {
    final bridge = _WidgetFakeBridge();

    await tester.pumpWidget(ImeKeyboardApp(bridge: bridge));
    await tester.pump();

    expect(
      Theme.of(tester.element(find.byType(KeyboardShell))).brightness,
      Brightness.light,
    );

    for (final (keyLabel, alternate) in [('Q', '1'), ('P', '0')]) {
      final gesture = await tester.startGesture(
        tester.getCenter(find.text(keyLabel)),
      );
      await tester.pump(const Duration(milliseconds: 380));
      expect(find.text(keyLabel), findsOneWidget);
      expect(find.text(alternate), findsNWidgets(2));
      await gesture.up();
      await tester.pump();
      expect(find.text(alternate), findsOneWidget);
    }

    bridge.triggerTheme(true);
    await tester.pump();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      Theme.of(tester.element(find.byType(KeyboardShell))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('feedback is immediate, previews wait for long press, and space scrubs', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyboardShell(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();

    // 1. Immediate press-down feedback without double-firing on release.
    final qCenter = tester.getCenter(find.text('Q'));
    final downGesture = await tester.startGesture(qCenter);
    await tester.pump();
    expect(bridge.feedbacks, [ImeFeedbackType.standard]);
    expect(find.text('Q'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 379));
    expect(find.text('1'), findsOneWidget);
    expect(bridge.committedTexts, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(bridge.feedbacks, [
      ImeFeedbackType.standard,
      ImeFeedbackType.longPress,
    ]);
    expect(bridge.committedTexts, ['1']);
    // '1' appears both as centered hint and in the floating preview bubble.
    expect(find.text('1'), findsNWidgets(2));

    await downGesture.up();
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    await tester.pumpAndSettle();
    // No duplicate feedback fired on release.
    expect(bridge.feedbacks, [
      ImeFeedbackType.standard,
      ImeFeedbackType.longPress,
    ]);

    // 2. Backspace & Enter dispatch their own distinct feedback types on down.
    bridge.feedbacks.clear();
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pump();
    await tester.tap(find.text('换行'));
    await tester.pumpAndSettle();
    expect(bridge.feedbacks, [
      ImeFeedbackType.delete,
      ImeFeedbackType.enter,
    ]);

    // 3. Horizontal scrub on spacebar shows cursor label and fires cursorTick feedback.
    bridge.feedbacks.clear();
    final spaceCenter = tester.getCenter(find.text('空格'));
    final scrubGesture = await tester.startGesture(spaceCenter);
    await tester.pump();
    expect(bridge.feedbacks, [ImeFeedbackType.space]);

    await scrubGesture.moveBy(const Offset(24, 0));
    await tester.pump();
    expect(find.text('滑动光标'), findsOneWidget);

    await scrubGesture.moveBy(const Offset(18, 0));
    await tester.pump();
    expect(bridge.moveCursorTotal, greaterThan(0));
    expect(bridge.feedbacks, contains(ImeFeedbackType.cursorTick));

    await scrubGesture.up();
    await tester.pumpAndSettle();
    expect(find.text('空格'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('toolbar skin panel switches skins and renders all boards cleanly', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    await controller.initialize();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyboardShell(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();

    // Open inline skin panel from toolbar.
    await tester.tap(find.byKey(const ValueKey('toolbar_skin')));
    await tester.pumpAndSettle();
    expect(controller.layout, KeyboardLayout.skinPicker);
    expect(find.byKey(const ValueKey('ime_skin_classic')), findsOneWidget);
    expect(find.byKey(const ValueKey('ime_skin_pixel')), findsOneWidget);
    expect(find.byKey(const ValueKey('ime_skin_yahei')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ime_skin_yahei')));
    await tester.pumpAndSettle();
    expect(controller.settings.skin, ImeSkin.yahei);
    expect(controller.theme.keyBorderRadius, 4.5);

    // Switch to pixel skin and dark theme mode from the skin panel.
    await tester.tap(find.byKey(const ValueKey('ime_skin_pixel')));
    await tester.pumpAndSettle();
    expect(controller.settings.skin, ImeSkin.pixel);
    expect(controller.theme.isPixel, isTrue);

    await tester.tap(find.byKey(const ValueKey('ime_theme_dark')));
    await tester.pumpAndSettle();
    expect(controller.isDarkTheme, isTrue);

    // Return to the pixel keyboard and verify typing, 9-key and clipboard.
    await tester.tap(find.byKey(const ValueKey('skin_panel_back')));
    await tester.pumpAndSettle();
    expect(controller.layout, KeyboardLayout.zhQwerty);

    final gesture = await tester.startGesture(tester.getCenter(find.text('N')));
    await tester.pump();
    expect(find.text('N'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.composingDisplay, 'n');

    await tester.tap(find.text('I'));
    await tester.pumpAndSettle();
    expect(find.text('你'), findsOneWidget);
    await tester.tap(find.text('你'));
    await tester.pumpAndSettle();
    expect(bridge.committedTexts, ['你']);

    // Switch to 9-key and clipboard popup in pixel skin.
    await controller.setLayoutMode(ImeLayoutMode.nineKey);
    await tester.pumpAndSettle();
    expect(find.text('ABC'), findsOneWidget);

    await controller.toggleClipboardPopup(anchorRight: true);
    await tester.pumpAndSettle();
    expect(find.text('剪贴板'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('private session hides key preview bubbles and shows incognito indicator', (tester) async {
    final bridge = _WidgetFakeBridge();
    final controller = ImeController(bridge: bridge);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyboardShell(controller: controller),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('private_session_dot')), findsNothing);

    bridge._onStartInputView?.call(
      const EditorState(isPassword: true),
      const ImeSettings(keyPreviewEnabled: true),
      false,
      false,
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('private_session_dot')), findsOneWidget);

    final gesture = await tester.startGesture(tester.getCenter(find.text('q')));
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.text('q'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    await gesture.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
