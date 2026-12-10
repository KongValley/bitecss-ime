import 'package:android_ime_flutter/ime/bridge/ime_bridge.dart';
import 'package:android_ime_flutter/ime/controller/ime_controller.dart';
import 'package:android_ime_flutter/shared/ime_models.dart';
import 'package:android_ime_flutter/shared/ime_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeImeBridge implements ImeBridge {
  final List<String> committedTexts = [];
  final List<String> composingTexts = [];
  int deleteCount = 0;
  int enterActions = 0;
  int moveCursorTotal = 0;
  int hideCalls = 0;
  int pickerCalls = 0;
  int nextImeCalls = 0;
  final List<String> contextActions = [];
  final List<ImeFeedbackType> feedbacks = [];
  double? lastHeightDp;
  int? lastBarColor;

  StartInputCallback? onStartInput;
  StartInputViewCallback? onStartInputView;
  VoidCallback? onFinishInputView;
  VoidCallback? onSelectionReset;
  SettingsChangedCallback? onSettingsChanged;
  ConfigChangedCallback? onConfigChanged;
  ClipboardUpdatedCallback? onClipboardUpdated;

  List<ClipboardItem> storedClips = [
    const ClipboardItem(id: 'c1', text: 'https://city-frame.app.work/demo'),
    const ClipboardItem(id: 'c2', text: '目前请假同学：刘念、叶克'),
  ];
  List<QuickPhrase> storedPhrases = [
    const QuickPhrase(id: 'p1', text: '好的，收到！'),
  ];
  int openSettingsCalls = 0;

  @override
  void setHandlers({
    StartInputCallback? onStartInput,
    StartInputViewCallback? onStartInputView,
    VoidCallback? onFinishInputView,
    VoidCallback? onSelectionReset,
    SettingsChangedCallback? onSettingsChanged,
    ConfigChangedCallback? onConfigChanged,
    ClipboardUpdatedCallback? onClipboardUpdated,
  }) {
    this.onStartInput = onStartInput;
    this.onStartInputView = onStartInputView;
    this.onFinishInputView = onFinishInputView;
    this.onSelectionReset = onSelectionReset;
    this.onSettingsChanged = onSettingsChanged;
    this.onConfigChanged = onConfigChanged;
    this.onClipboardUpdated = onClipboardUpdated;
  }

  @override
  Future<void> commitText(String text, {int newCursorPosition = 1}) async {
    committedTexts.add(text);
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
  }) async {
    deleteCount += beforeLength;
  }

  @override
  Future<void> performEnterAction() async {
    enterActions += 1;
  }

  @override
  Future<void> moveCursor(int delta) async {
    moveCursorTotal += delta;
  }

  @override
  Future<void> contextMenuAction(String action) async {
    contextActions.add(action);
  }

  @override
  Future<void> hideKeyboard() async {
    hideCalls += 1;
  }

  @override
  Future<void> showInputMethodPicker() async {
    pickerCalls += 1;
  }

  @override
  Future<void> switchToNextInputMethod() async {
    nextImeCalls += 1;
  }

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
  Future<void> updateSystemBarColor(int colorArgb, {required bool isDark}) async {
    lastBarColor = colorArgb;
  }

  @override
  Future<ImeSettings> getSettings() async => const ImeSettings();

  ImeSettings savedSettings = const ImeSettings();
  int saveSettingsCalls = 0;

  @override
  Future<ImeSettings> saveSettings(ImeSettings settings) async {
    saveSettingsCalls += 1;
    savedSettings = settings;
    return settings;
  }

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
    final hasUnpinned = storedClips.any((e) => !e.pinned);
    storedClips = hasUnpinned
        ? storedClips.where((e) => e.pinned).toList()
        : [];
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
  Future<void> openSettings() async {
    openSettingsCalls += 1;
  }
}

void main() {
  group('ImeController', () {
    late _FakeImeBridge bridge;
    late ImeController controller;

    setUp(() {
      bridge = _FakeImeBridge();
      controller = ImeController(bridge: bridge);
    });

    tearDown(() {
      controller.dispose();
    });

    test('composes Chinese Pinyin and commits primary candidate on Space', () async {
      for (final ch in ['n', 'i', 'h', 'a', 'o']) {
        await controller.onCharacterKey(ch);
      }
      expect(controller.isComposing, isTrue);
      expect(controller.composingDisplay, "ni'hao");
      expect(bridge.composingTexts.last, "ni'hao");
      expect(controller.candidates.first.text, '你好');

      await controller.onSpace();
      expect(bridge.committedTexts, ['你好']);
      expect(controller.isComposing, isFalse);
    });

    test('partial candidate commit leaves remaining Pinyin composing', () async {
      for (final ch in ['n', 'i', 'h', 'a', 'o', 'm', 'a']) {
        await controller.onCharacterKey(ch);
      }
      final nihao = controller.candidates.firstWhere((c) => c.text == '你好');
      await controller.selectCandidate(nihao);

      expect(bridge.committedTexts, ['你好']);
      expect(controller.composingRaw, 'ma');
      expect(controller.composingDisplay, 'ma');
      expect(bridge.composingTexts.last, 'ma');
    });

    test('Enter commits raw Pinyin when composing and triggers editor action when idle', () async {
      await controller.onCharacterKey('f');
      await controller.onCharacterKey('l');
      await controller.onEnter();
      expect(bridge.committedTexts, ['fl']);
      expect(bridge.enterActions, 0);
      expect(controller.isComposing, isFalse);

      await controller.onEnter();
      expect(bridge.enterActions, 1);
    });

    test('Backspace deletes Pinyin buffer first, then surrounding text', () async {
      await controller.onCharacterKey('n');
      await controller.onCharacterKey('i');
      await controller.onBackspace();
      expect(controller.composingRaw, 'n');
      expect(bridge.deleteCount, 0);

      await controller.onBackspace();
      expect(controller.isComposing, isFalse);
      expect(bridge.committedTexts.last, '');
      expect(bridge.deleteCount, 0);

      await controller.onBackspace();
      expect(bridge.deleteCount, 1);
    });

    test('English mode supports single Shift and double-tap Caps Lock', () async {
      await controller.toggleLanguage();
      expect(controller.layout, KeyboardLayout.enQwerty);

      controller.onShiftPressed();
      expect(controller.shiftMode, ShiftMode.once);
      await controller.onCharacterKey('h');
      expect(bridge.committedTexts.last, 'H');
      expect(controller.shiftMode, ShiftMode.off);

      controller.onShiftPressed();
      controller.onShiftPressed();
      expect(controller.shiftMode, ShiftMode.capsLock);
      await controller.onCharacterKey('i');
      await controller.onCharacterKey('m');
      expect(bridge.committedTexts.sublist(1), ['I', 'M']);
      expect(controller.shiftMode, ShiftMode.capsLock);
    });

    test('auto-switches layout for number and password fields and resets on selection change', () async {
      bridge.onStartInputView?.call(
        const EditorState(isNumber: true),
        const ImeSettings(),
        false,
        false,
      );
      expect(controller.layout, KeyboardLayout.numpad);

      bridge.onStartInputView?.call(
        const EditorState(isPassword: true),
        const ImeSettings(),
        true,
        false,
      );
      expect(controller.layout, KeyboardLayout.enQwerty);
      expect(controller.isDarkTheme, isTrue);

      bridge.onStartInputView?.call(
        const EditorState(),
        const ImeSettings(),
        false,
        false,
      );
      expect(controller.layout, KeyboardLayout.zhQwerty);
      await controller.onCharacterKey('n');
      expect(controller.isComposing, isTrue);

      bridge.onSelectionReset?.call();
      expect(controller.isComposing, isFalse);
    });

    test('manages clipboard popup anchor, pin, favorite, clear, and paste', () async {
      await controller.initialize();
      expect(controller.clipboardItems.length, 2);
      expect(controller.clipboardItems.first.isUrl, isTrue);

      await controller.toggleClipboardPopup(anchorRight: false);
      expect(controller.clipboardPopupOpen, isTrue);
      expect(controller.clipboardAnchorRight, isFalse);

      // Tapping opposite button switches anchor side instead of closing.
      await controller.toggleClipboardPopup(anchorRight: true);
      expect(controller.clipboardPopupOpen, isTrue);
      expect(controller.clipboardAnchorRight, isTrue);

      // Pin second item -> moves to top and survives first clear.
      await controller.togglePinClipboardItem('c2');
      expect(controller.clipboardItems.first.id, 'c2');
      await controller.clearClipboardHistory();
      expect(controller.clipboardItems.length, 1);
      expect(controller.clipboardItems.first.id, 'c2');

      // Save to phrase and commit.
      await controller.saveLatestClipToPhrase();
      expect(controller.phrases.first.text, '目前请假同学：刘念、叶克');

      await controller.commitClipboardEntry('目前请假同学：刘念、叶克');
      expect(bridge.committedTexts.last, '目前请假同学：刘念、叶克');
      expect(controller.clipboardPopupOpen, isFalse);
    });

    test('dispatches differentiated feedback types and respects sound/haptic settings', () async {
      await controller.onCharacterKey('a');
      await controller.onSpace();
      await controller.onBackspace();
      await controller.onEnter();
      controller.onShiftPressed();
      await controller.moveCursor(1);

      expect(bridge.feedbacks, [
        ImeFeedbackType.standard,
        ImeFeedbackType.space,
        ImeFeedbackType.delete,
        ImeFeedbackType.enter,
        ImeFeedbackType.function,
        ImeFeedbackType.cursorTick,
      ]);

      // Disable haptic, keep sound enabled: cursorTick stays silent while others fire.
      bridge.feedbacks.clear();
      bridge.onSettingsChanged?.call(
        const ImeSettings(hapticEnabled: false, soundEnabled: true),
      );
      await controller.moveCursor(1);
      await controller.onBackspace();
      expect(bridge.feedbacks, [ImeFeedbackType.delete]);

      // Disable both haptic and sound: no bridge feedback calls.
      bridge.feedbacks.clear();
      bridge.onSettingsChanged?.call(
        const ImeSettings(hapticEnabled: false, soundEnabled: false),
      );
      await controller.onCharacterKey('b');
      await controller.onEnter();
      expect(bridge.feedbacks, isEmpty);
    });

    test('nine-key layout composes Pinyin from digits and persists the mode', () async {
      await controller.setLayoutMode(ImeLayoutMode.nineKey);
      expect(controller.layout, KeyboardLayout.zhNineKey);
      expect(bridge.savedSettings.layoutMode, ImeLayoutMode.nineKey);

      for (final digit in ['6', '4', '4', '2', '6']) {
        await controller.onNineKeyDigit(digit);
      }
      expect(controller.isComposing, isTrue);
      expect(controller.composingDisplay, "ni'hao");
      expect(bridge.composingTexts.last, "ni'hao");
      expect(controller.candidates.first.text, '你好');

      await controller.onSpace();
      expect(bridge.committedTexts, ['你好']);
      expect(controller.isComposing, isFalse);

      // Selecting a phrase that covers only part of the digits keeps the rest.
      for (final digit in ['6', '4', '4', '2', '6', '6', '2', '6']) {
        await controller.onNineKeyDigit(digit);
      }
      final nihao = controller.candidates.firstWhere((c) => c.text == '你好');
      await controller.selectCandidate(nihao);
      expect(bridge.committedTexts.last, '你好');
      expect(controller.composingRaw, '626');
      expect(controller.isComposing, isTrue);

      // Backspace removes one digit at a time.
      await controller.onBackspace();
      expect(controller.composingRaw, '62');
    });

    test('layout mode toggles between 26-key and 9-key and keeps English on QWERTY', () async {
      await controller.toggleLayoutMode();
      expect(controller.layout, KeyboardLayout.zhNineKey);
      expect(bridge.saveSettingsCalls, 1);

      await controller.toggleLanguage();
      expect(controller.layout, KeyboardLayout.enQwerty);

      await controller.toggleLanguage();
      expect(controller.layout, KeyboardLayout.zhNineKey);

      await controller.toggleLayoutMode();
      expect(controller.layout, KeyboardLayout.zhQwerty);
      expect(bridge.savedSettings.layoutMode, ImeLayoutMode.qwerty);
      expect(bridge.saveSettingsCalls, 2);
    });

    test('nine-key Enter commits the decoded Pinyin when no candidate matches', () async {
      await controller.setLayoutMode(ImeLayoutMode.nineKey);
      await controller.onNineKeyDigit('2');
      await controller.onNineKeyDigit('3');
      expect(controller.composingDisplay, 'ce');
      await controller.onEnter();
      expect(bridge.committedTexts, ['ce']);
      expect(bridge.enterActions, 0);
    });

    test('nine-key syllable lock, separator, and clearComposing work smoothly', () async {
      await controller.warmUpPinyinDictionary();
      await controller.setLayoutMode(ImeLayoutMode.nineKey);

      for (final digit in '3364482'.split('')) {
        await controller.onNineKeyDigit(digit);
      }
      expect(controller.composingDisplay, "feng'hua");
      expect(controller.candidates.first.text, '奉化');
      expect(controller.t9LeadingSyllables, containsAll(['feng', 'deng']));

      // Lock `deng` -> filters out `奉化` and switches display to `deng'hua`.
      await controller.toggleT9LockedSyllable('deng');
      expect(controller.t9LockedSyllable, 'deng');
      expect(controller.composingDisplay, "deng'hua");
      expect(controller.candidates.any((c) => c.text == '奉化'), isFalse);

      // Switch lock to `feng` -> `奉化` returns immediately.
      await controller.toggleT9LockedSyllable('feng');
      expect(controller.t9LockedSyllable, 'feng');
      expect(controller.candidates.first.text, '奉化');

      // Clear composing resets digits and syllable lock.
      await controller.clearComposing();
      expect(controller.isComposing, isFalse);
      expect(controller.t9LockedSyllable, isNull);
      expect(controller.t9LeadingSyllables, isEmpty);
    });

    test('ImeSettings serializes and restores feedback and skin fields', () {
      const original = ImeSettings(
        layoutMode: ImeLayoutMode.nineKey,
        skin: ImeSkin.pixel,
        themeMode: ImeThemeMode.dark,
        hapticEnabled: true,
        hapticStrength: ImeHapticStrength.strong,
        soundEnabled: false,
        keyAnimationEnabled: false,
        keyPreviewEnabled: true,
        bottomClipboardBarEnabled: true,
      );
      final restored = ImeSettings.fromMap(original.toMap());
      expect(restored, original);
      expect(restored.skin, ImeSkin.pixel);
      expect(restored.themeMode, ImeThemeMode.dark);
      expect(restored.hapticStrength, ImeHapticStrength.strong);
      expect(restored.soundEnabled, isFalse);
      expect(restored.keyAnimationEnabled, isFalse);
      expect(restored.layoutMode, ImeLayoutMode.nineKey);
      expect(restored.bottomClipboardBarEnabled, isTrue);
      expect(
        restored.keyboardHeightDp(isLandscape: false),
        const ImeSettings().keyboardHeightDp(isLandscape: false) + 40,
      );
      expect(
        restored.keyboardHeightDp(isLandscape: true),
        const ImeSettings().keyboardHeightDp(isLandscape: true) + 34,
      );
    });

    test('setSkin and setThemeMode update resolved theme, system bar, and persist', () async {
      expect(controller.settings.skin, ImeSkin.classic);
      expect(controller.theme.isPixel, isFalse);

      await controller.setSkin(ImeSkin.pixel);
      expect(controller.settings.skin, ImeSkin.pixel);
      expect(controller.theme.isPixel, isTrue);
      expect(controller.theme.keyBorderRadius, 0);
      expect(bridge.savedSettings.skin, ImeSkin.pixel);
      expect(bridge.lastBarColor, controller.theme.backdrop.toARGB32());

      await controller.setThemeMode(ImeThemeMode.dark);
      expect(controller.isDarkTheme, isTrue);
      expect(controller.theme.isPixel, isTrue);
      expect(bridge.savedSettings.themeMode, ImeThemeMode.dark);
      expect(bridge.lastBarColor, controller.theme.backdrop.toARGB32());

      controller.openSkinPanel();
      expect(controller.layout, KeyboardLayout.skinPicker);
      controller.openSkinPanel();
      expect(controller.layout, KeyboardLayout.zhQwerty);
    });
  });
}
