import 'dart:async';

import 'package:android_ime_flutter/ime/bridge/ime_bridge.dart';
import 'package:android_ime_flutter/ime/controller/ime_controller.dart';
import 'package:android_ime_flutter/ime/ui/ime_theme.dart';
import 'package:android_ime_flutter/shared/ime_models.dart';
import 'package:android_ime_flutter/shared/ime_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeImeBridge implements ImeBridge {
  final List<String> committedTexts = [];
  Completer<bool>? pendingCommit;
  bool failClipboardDelete = false;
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
  TypingMemoryUpdatedCallback? onTypingMemoryUpdated;

  TypingMemorySnapshot storedTypingMemory = const TypingMemorySnapshot();
  final List<
    ({String pinyinKey, String text, bool isUserPhrase, String? previousText})
  >
  recordedSelections = [];
  final List<String> recordedEmojis = [];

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
    TypingMemoryUpdatedCallback? onTypingMemoryUpdated,
  }) {
    this.onStartInput = onStartInput;
    this.onStartInputView = onStartInputView;
    this.onFinishInputView = onFinishInputView;
    this.onSelectionReset = onSelectionReset;
    this.onSettingsChanged = onSettingsChanged;
    this.onConfigChanged = onConfigChanged;
    this.onClipboardUpdated = onClipboardUpdated;
    this.onTypingMemoryUpdated = onTypingMemoryUpdated;
  }

  @override
  Future<bool> commitText(String text, {int newCursorPosition = 1}) async {
    committedTexts.add(text);
    return pendingCommit?.future ?? Future.value(true);
  }

  @override
  Future<void> setComposingText(
    String text, {
    int newCursorPosition = 1,
  }) async {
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
  Future<void> updateSystemBarColor(
    int colorArgb, {
    required bool isDark,
  }) async {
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
    if (failClipboardDelete) throw StateError('Storage unavailable');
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
  Future<TypingMemorySnapshot> getTypingMemory() async => storedTypingMemory;

  @override
  Future<void> recordTypingSelection({
    required String pinyinKey,
    required String text,
    bool isUserPhrase = false,
    String? previousText,
    int? timestampMs,
  }) async {
    recordedSelections.add((
      pinyinKey: pinyinKey,
      text: text,
      isUserPhrase: isUserPhrase,
      previousText: previousText,
    ));
  }

  @override
  Future<void> recordRecentEmoji(String emoji) async {
    recordedEmojis.add(emoji);
  }

  @override
  Future<TypingMemorySnapshot> deleteTypingMemoryEntry({
    required String pinyinKey,
    required String text,
  }) async {
    final id = '$pinyinKey|$text';
    storedTypingMemory = TypingMemorySnapshot(
      entries: storedTypingMemory.entries.where((e) => e.id != id).toList(),
      bigrams: storedTypingMemory.bigrams,
      recentEmojis: storedTypingMemory.recentEmojis,
    );
    return storedTypingMemory;
  }

  @override
  Future<TypingMemorySnapshot> clearTypingMemory() async {
    storedTypingMemory = const TypingMemorySnapshot();
    return storedTypingMemory;
  }

  @override
  Future<void> openSettings() async {
    openSettingsCalls += 1;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

    Future<void> typePinyin(String text) async {
      for (final letter in text.split('')) {
        await controller.onCharacterKey(letter);
      }
    }

    test(
      'slow commit preserves the next keystroke and delays learning',
      () async {
        await typePinyin('nihao');
        final gate = bridge.pendingCommit = Completer<bool>();
        final pending = controller.onSpace();
        expect(bridge.recordedSelections, isEmpty);
        await typePinyin('m');
        gate.complete(true);
        await pending;
        expect(controller.composingRaw, 'm');
        expect(bridge.committedTexts, ['你好']);
        expect(bridge.recordedSelections.single.text, '你好');
      },
    );

    test('old partial commit cannot repopulate a password field', () async {
      await typePinyin('nihaoma');
      final gate = bridge.pendingCommit = Completer<bool>();
      final pending = controller.selectCandidate(
        controller.candidates.firstWhere((word) => word.text == '你好'),
      );
      bridge.onStartInputView!(
        const EditorState(isPassword: true),
        const ImeSettings(),
        false,
        false,
      );
      gate.complete(true);
      await pending;
      expect(controller.composingRaw, isEmpty);
      expect(controller.candidates, isEmpty);
      expect(bridge.recordedSelections, isEmpty);
    });

    test('rejected commit retains draft and never learns', () async {
      await typePinyin('nihao');
      bridge.pendingCommit = Completer<bool>()..complete(false);
      await controller.onSpace();
      expect(controller.composingRaw, 'nihao');
      expect(bridge.recordedSelections, isEmpty);
    });

    test('two quick spaces commit a candidate and a space in order', () async {
      await typePinyin('nihao');
      final gate = bridge.pendingCommit = Completer<bool>();
      final first = controller.onSpace();
      final second = controller.onSpace();
      gate.complete(true);
      await Future.wait([first, second]);
      expect(bridge.committedTexts, ['你好', ' ']);
      expect(bridge.recordedSelections.single.text, '你好');
      expect(controller.isComposing, isFalse);
    });

    test('T9 remains active when memory reloads over a symbol panel', () async {
      await controller.toggleLayoutMode();
      for (final digit in '64426'.split('')) {
        await controller.onNineKeyDigit(digit);
      }
      controller.openSymbols();
      bridge.onTypingMemoryUpdated!(const TypingMemorySnapshot());
      await controller.onDirectTextKey('！');
      expect(bridge.committedTexts, ['你好！']);
    });

    test(
      'punctuation preserves unmatched letters and T9 switches as pinyin',
      () async {
        await typePinyin('nihaoabc');
        await controller.onDirectTextKey('，');
        expect(bridge.committedTexts.join(), '你好abc，');
        await controller.toggleLayoutMode();
        for (final digit in '64426'.split('')) {
          await controller.onNineKeyDigit(digit);
        }
        await controller.toggleLanguage();
        expect(bridge.committedTexts.last, 'nihao');
        bridge.onSettingsChanged!(
          controller.settings.copyWith(skin: ImeSkin.pixel),
        );
        expect(controller.layout, KeyboardLayout.enQwerty);
      },
    );

    test('private fields isolate previous words and recent emojis', () async {
      bridge.onTypingMemoryUpdated!(
        const TypingMemorySnapshot(
          entries: [
            TypingMemoryEntry(
              pinyinKey: "wang'xiao'ming",
              text: '王小明',
              count: 10,
              lastUsed: 1000,
              isUserPhrase: true,
            ),
          ],
          recentEmojis: ['🚀'],
        ),
      );
      bridge.onSettingsChanged!(const ImeSettings(incognitoMode: true));
      await typePinyin('wangxiaoming');
      expect(controller.pinyinEngine.memoryEnabled, isFalse);
      expect(controller.recentEmojis, isNot(contains('🚀')));
      bridge.onSettingsChanged!(const ImeSettings());
      expect(controller.candidates.first.text, '王小明');
      expect(controller.recentEmojis.first, '🚀');
    });

    test('composes Chinese Pinyin and commits primary candidate on Space without leaking draft by default', () async {
      for (final ch in ['n', 'i', 'h', 'a', 'o']) {
        await controller.onCharacterKey(ch);
      }
      expect(controller.isComposing, isTrue);
      expect(controller.composingDisplay, "ni'hao");
      // Default hideComposingText=true keeps uncommitted Pinyin out of host apps.
      expect(bridge.composingTexts, isEmpty);
      expect(controller.candidates.first.text, '你好');

      await controller.onSpace();
      expect(bridge.committedTexts, ['你好']);
      expect(controller.isComposing, isFalse);
    });

    test(
      'partial candidate commit leaves remaining Pinyin composing',
      () async {
        for (final ch in ['n', 'i', 'h', 'a', 'o', 'm', 'a']) {
          await controller.onCharacterKey(ch);
        }
        final nihao = controller.candidates.firstWhere((c) => c.text == '你好');
        await controller.selectCandidate(nihao);

        expect(bridge.committedTexts, ['你好']);
        expect(controller.composingRaw, 'ma');
        expect(controller.composingDisplay, 'ma');
        expect(bridge.composingTexts, isEmpty);
      },
    );

    test('inline composing syncs to host when hideComposingText is disabled', () async {
      bridge.onSettingsChanged?.call(
        const ImeSettings(hideComposingText: false),
      );
      for (final ch in ['n', 'i', 'h', 'a', 'o']) {
        await controller.onCharacterKey(ch);
      }
      expect(bridge.composingTexts.last, "ni'hao");

      // Backspacing to empty clears host composing text when inline sync is on.
      for (var i = 0; i < 5; i++) {
        await controller.onBackspace();
      }
      expect(controller.isComposing, isFalse);
      expect(bridge.committedTexts.last, '');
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

    test(
      'Backspace deletes Pinyin buffer first, then surrounding text',
      () async {
        await controller.onCharacterKey('n');
        await controller.onCharacterKey('i');
        await controller.onBackspace();
        expect(controller.composingRaw, 'n');
        expect(bridge.deleteCount, 0);

        await controller.onBackspace();
        expect(controller.isComposing, isFalse);
        // With default anti-leak composing, cancelling draft sends zero host edits.
        expect(bridge.committedTexts, isEmpty);
        expect(bridge.deleteCount, 0);

        await controller.onBackspace();
        expect(bridge.deleteCount, 1);
      },
    );

    test(
      'English mode supports single Shift and double-tap Caps Lock',
      () async {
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
      },
    );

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

    test('failed clipboard deletion preserves data and allows retry', () async {
      await controller.toggleClipboardPopup(anchorRight: true);
      bridge.failClipboardDelete = true;
      await controller.deleteClipboardItem('c1');
      expect(controller.clipboardError, isTrue);
      expect(controller.clipboardItems.first.id, 'c1');
      bridge.failClipboardDelete = false;
      await controller.reloadClipboard();
      expect(controller.clipboardError, isFalse);
      await controller.deleteClipboardItem('c1');
      expect(controller.clipboardItems.single.id, 'c2');
    });

    test(
      'manages clipboard popup anchor, pin, favorite, clear, and paste',
      () async {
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
        await controller.clearClipboardHistory();
        expect(controller.clipboardItems.first.id, 'c2');

        // Save to phrase and commit.
        await controller.saveLatestClipToPhrase();
        expect(controller.phrases.first.text, '目前请假同学：刘念、叶克');

        await controller.commitClipboardEntry('目前请假同学：刘念、叶克');
        expect(bridge.committedTexts.last, '目前请假同学：刘念、叶克');
        expect(controller.clipboardPopupOpen, isFalse);
      },
    );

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
      expect(bridge.composingTexts, isEmpty);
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

    test(
      'nine-key Enter commits the decoded Pinyin when no candidate matches',
      () async {
        await controller.setLayoutMode(ImeLayoutMode.nineKey);
        await controller.onNineKeyDigit('2');
        await controller.onNineKeyDigit('3');
        expect(controller.composingDisplay, 'ce');
        await controller.onEnter();
        expect(bridge.committedTexts, ['ce']);
        expect(bridge.enterActions, 0);
      },
    );

    test(
      'nine-key syllable lock, separator, and clearComposing work smoothly',
      () async {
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
      },
    );

    test('nine-key keeps jian locked after committing 按 separately', () async {
      await controller.setLayoutMode(ImeLayoutMode.nineKey);
      for (final digit in "26'5426".split('')) {
        if (digit == "'") {
          await controller.onNineKeySeparator();
        } else {
          await controller.onNineKeyDigit(digit);
        }
      }
      await controller.toggleT9LockedSyllable('an');
      expect(controller.t9LeadingSyllables, contains('jian'));
      await controller.toggleT9LockedSyllable('jian');
      expect(controller.t9LockedSyllable, "an'jian");
      expect(controller.candidates.first.text, '按键');
      await controller.selectCandidate(
        controller.candidates.firstWhere((c) => c.text == '按'),
      );
      expect(controller.composingRaw, '5426');
      expect(controller.t9LockedSyllable, 'jian');
      await controller.selectCandidate(
        controller.candidates.firstWhere((c) => c.text == '键'),
      );
      expect(bridge.committedTexts, ['按', '键']);
      expect(controller.t9LockedSyllable, isNull);
    });

    test('nine-key can select c before typing s and keep it after deletion', () async {
      await controller.setLayoutMode(ImeLayoutMode.nineKey);
      await controller.onNineKeyDigit('2');
      expect(controller.t9LeadingSyllables, containsAll(['a', 'b', 'c']));
      await controller.toggleT9LockedSyllable('c');
      expect(controller.candidates, isNotEmpty);
      expect(controller.candidates.every((c) => c.pinyinKey.startsWith('c')), isTrue);
      await controller.onNineKeyDigit('7');
      await controller.toggleT9LockedSyllable('s');
      expect(controller.t9LockedSyllable, "c's");
      await controller.onBackspace();
      expect(controller.t9LockedSyllable, 'c');
      await controller.onNineKeySeparator();
      await controller.onNineKeyDigit('7');
      expect(controller.t9SyllableKeys, contains("c's"));
      await controller.toggleT9LockedSyllable('s');
      await controller.selectCandidate(
        controller.candidates.firstWhere((c) => c.text == '测试'),
      );
      expect(bridge.committedTexts, ['测试']);
      expect(controller.isComposing, isFalse);
    });

    test('nine-key backspace keeps the valid prefix of repeated locks', () async {
      await controller.setLayoutMode(ImeLayoutMode.nineKey);
      for (final digit in '6262'.split('')) {
        await controller.onNineKeyDigit(digit);
      }
      await controller.toggleT9LockedSyllable('ma');
      expect(controller.t9SyllableKeys, contains("ma'ma"));
      await controller.toggleT9LockedSyllable("ma'ma");
      expect(controller.t9LockedSyllable, "ma'ma");
      await controller.onBackspace();
      expect(controller.t9LockedSyllable, 'ma');
      await controller.onNineKeyDigit('2');
      expect(controller.t9SyllableKeys, contains("ma'ma"));
    });

    test('portrait sizing and one-hand preferences round trip', () {
      const settings = ImeSettings(
        handMode: ImeHandMode.right,
        heightOffset: 12,
        numberRow: true,
        expireClipboard: true,
      );
      expect(ImeSettings.fromMap(settings.toMap()), settings);
      expect(settings.keyboardHeightDp(isLandscape: false), 352);
      expect(settings.keyboardHeightDp(isLandscape: true), 256);
      expect(ImeSettings.fromMap({'heightOffset': 500}).heightOffset, 36);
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
        typingMemoryEnabled: false,
        hideComposingText: false,
        secureWindowEnabled: false,
        blockAccessibilityScrape: false,
        incognitoMode: true,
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
      expect(restored.typingMemoryEnabled, isFalse);
      expect(restored.hideComposingText, isFalse);
      expect(restored.secureWindowEnabled, isFalse);
      expect(restored.blockAccessibilityScrape, isFalse);
      expect(restored.incognitoMode, isTrue);
      expect(ImeSettings.fromMap({'skin': 'yahei'}).skin, ImeSkin.yahei);
      expect(
        restored.keyboardHeightDp(isLandscape: false),
        const ImeSettings().keyboardHeightDp(isLandscape: false) + 40,
      );
      expect(
        restored.keyboardHeightDp(isLandscape: true),
        const ImeSettings().keyboardHeightDp(isLandscape: true) + 34,
      );
    });

    test(
      'setSkin and setThemeMode update resolved theme, system bar, and persist',
      () async {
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

        await controller.setSkin(ImeSkin.yahei);
        expect(controller.settings.skin, ImeSkin.yahei);
        expect(controller.theme.keyBorderRadius, 4.5);
        expect(controller.theme.backdrop, ImeKeyboardTheme.yaheiDark.backdrop);
        expect(bridge.savedSettings.skin, ImeSkin.yahei);

        controller.openSkinPanel();
        expect(controller.layout, KeyboardLayout.skinPicker);
        controller.openSkinPanel();
        expect(controller.layout, KeyboardLayout.zhQwerty);
      },
    );

    test('learns multi-step custom phrases, context bigrams, and persists recent emojis', () async {
      // Load pre-existing typing memory on initialize.
      bridge.storedTypingMemory = const TypingMemorySnapshot(
        entries: [
          TypingMemoryEntry(
            pinyinKey: 'shi',
            text: '事',
            count: 3,
            lastUsed: 1000,
          ),
        ],
        recentEmojis: ['🚀'],
      );
      await controller.initialize();
      expect(controller.recentEmojis.first, '🚀');

      for (final ch in 'shi'.split('')) {
        await controller.onCharacterKey(ch);
      }
      expect(controller.candidates.first.text, '事');
      await controller.clearComposing();

      // Compose an unlisted name `王小明` char-by-char -> learns custom phrase.
      for (final ch in 'wangxiaoming'.split('')) {
        await controller.onCharacterKey(ch);
      }
      await controller.selectCandidate(
        controller.candidates.firstWhere((c) => c.text == '王'),
      );
      await controller.selectCandidate(
        controller.candidates.firstWhere((c) => c.text == '小'),
      );
      await controller.selectCandidate(
        controller.candidates.firstWhere((c) => c.text == '明'),
      );
      expect(
        bridge.recordedSelections.any(
          (r) =>
              r.pinyinKey == "wang'xiao'ming" &&
              r.text == '王小明' &&
              r.isUserPhrase,
        ),
        isTrue,
      );

      // Re-typing `wangxiaoming` immediately surfaces `王小明` at #1.
      for (final ch in 'wangxiaoming'.split('')) {
        await controller.onCharacterKey(ch);
      }
      expect(controller.candidates.first.text, '王小明');
      await controller.clearComposing();

      // Contextual bigram: commit `吃` then select `饭`.
      for (final ch in 'chi'.split('')) {
        await controller.onCharacterKey(ch);
      }
      await controller.selectCandidate(
        controller.candidates.firstWhere((c) => c.text == '吃'),
      );
      for (final ch in 'fan'.split('')) {
        await controller.onCharacterKey(ch);
      }
      await controller.selectCandidate(
        controller.candidates.firstWhere((c) => c.text == '饭'),
      );
      expect(bridge.recordedSelections.last.previousText, '吃');

      // Next time after `吃`, `fan` ranks `饭` at #1.
      for (final ch in 'chi'.split('')) {
        await controller.onCharacterKey(ch);
      }
      await controller.selectCandidate(
        controller.candidates.firstWhere((c) => c.text == '吃'),
      );
      for (final ch in 'fan'.split('')) {
        await controller.onCharacterKey(ch);
      }
      expect(controller.candidates.first.text, '饭');
      await controller.clearComposing();

      // Selecting an emoji persists it.
      await controller.onEmojiSelected('🎯');
      expect(controller.recentEmojis.first, '🎯');
      expect(bridge.recordedEmojis, ['🎯']);

      // External memory clear (from Companion App) resets engine & recent emojis.
      bridge.onTypingMemoryUpdated?.call(const TypingMemorySnapshot());
      for (final ch in 'wangxiaoming'.split('')) {
        await controller.onCharacterKey(ch);
      }
      expect(controller.candidates.first.text, isNot('王小明'));
      expect(controller.recentEmojis.first, '😀');
    });

    test('never records typing memory in password fields or when disabled in settings', () async {
      // Disable typing memory via settings.
      bridge.onSettingsChanged?.call(
        const ImeSettings(typingMemoryEnabled: false),
      );
      for (final ch in 'shi'.split('')) {
        await controller.onCharacterKey(ch);
      }
      final shiAlt = controller.candidates.firstWhere((c) => c.text == '事');
      await controller.selectCandidate(shiAlt);
      await controller.onEmojiSelected('🌟');
      expect(bridge.recordedSelections, isEmpty);
      expect(bridge.recordedEmojis, isEmpty);

      // Re-enable memory, but enter a password field -> still never records,
      // suppresses key preview and composing sync.
      bridge.onStartInputView?.call(
        const EditorState(isPassword: true),
        const ImeSettings(typingMemoryEnabled: true, hideComposingText: false),
        false,
        false,
      );
      expect(controller.isPrivateSession, isTrue);
      expect(controller.shouldShowKeyPreview, isFalse);
      expect(controller.shouldSyncComposingToHost, isFalse);
      await controller.onEmojiSelected('🔐');
      expect(bridge.recordedEmojis, isEmpty);

      // IME_FLAG_NO_PERSONALIZED_LEARNING also enforces private session.
      bridge.onStartInputView?.call(
        const EditorState(noPersonalizedLearning: true),
        const ImeSettings(typingMemoryEnabled: true, hideComposingText: false),
        false,
        false,
      );
      expect(controller.isPrivateSession, isTrue);
      expect(controller.shouldShowKeyPreview, isFalse);
      expect(controller.shouldSyncComposingToHost, isFalse);
      for (final ch in 'shi'.split('')) {
        await controller.onCharacterKey(ch);
      }
      expect(bridge.composingTexts, isEmpty);
      await controller.onSpace();
      expect(bridge.recordedSelections, isEmpty);

      // Manual incognito mode also blocks learning, preview, and composing sync.
      bridge.onStartInputView?.call(
        const EditorState(),
        const ImeSettings(
          typingMemoryEnabled: true,
          hideComposingText: false,
          incognitoMode: true,
        ),
        false,
        false,
      );
      expect(controller.isPrivateSession, isTrue);
      expect(controller.shouldShowKeyPreview, isFalse);
      expect(controller.shouldSyncComposingToHost, isFalse);
      for (final ch in 'nihao'.split('')) {
        await controller.onCharacterKey(ch);
      }
      expect(bridge.composingTexts, isEmpty);
      await controller.onSpace();
      expect(bridge.recordedSelections, isEmpty);
    });
  });
}
