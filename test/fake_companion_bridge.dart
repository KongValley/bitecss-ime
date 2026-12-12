import 'package:android_ime_flutter/app/companion_app.dart';
import 'package:android_ime_flutter/shared/ime_models.dart';
import 'package:android_ime_flutter/shared/ime_settings.dart';
import 'package:flutter/foundation.dart';

/// In-memory stand-in for the Android side of the settings app.
class FakeCompanionBridge implements CompanionAppBridge {
  bool storageUnavailable = false;

  FakeCompanionBridge({
    this.status = const ImeStatus(isEnabled: true, isSelected: true),
    this.settings = const ImeSettings(),
    this.clipboard = sampleClipboard,
    this.typingMemory = sampleTypingMemory,
  });

  static const sampleTypingMemory = TypingMemorySnapshot(
    entries: [
      TypingMemoryEntry(
        pinyinKey: "wang'xiao'ming",
        text: '王小明',
        count: 5,
        lastUsed: 3000,
        isUserPhrase: true,
      ),
      TypingMemoryEntry(
        pinyinKey: "feng'hua",
        text: '奉化',
        count: 4,
        lastUsed: 2000,
      ),
      TypingMemoryEntry(
        pinyinKey: "ku'luo",
        text: '库洛',
        count: 3,
        lastUsed: 1500,
        isUserPhrase: true,
      ),
    ],
    bigrams: [
      TypingBigramEntry(
        prevText: '去',
        nextText: '奉化',
        count: 2,
        lastUsed: 2000,
      ),
    ],
    recentEmojis: ['🔥', '🎉'],
  );

  static const sampleClipboard = ClipboardSnapshot(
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
      QuickPhrase(id: 'p3', text: '公司地址：望京 SOHO T2 座 16 层', pinned: true),
    ],
  );

  ImeStatus status;
  ImeSettings settings;
  ClipboardSnapshot clipboard;
  TypingMemorySnapshot typingMemory;

  final List<ImeSettings> savedSettings = [];
  final List<ImeFeedbackType> feedback = [];
  final List<String> addedPhrases = [];
  final List<String> deletedPhrases = [];
  final List<String> pinnedPhrases = [];
  final List<String> deletedClips = [];
  final List<String> deletedMemoryIds = [];
  int clearedHistory = 0;
  int clearedTypingMemory = 0;
  int openedImeSettings = 0;
  int pickerShown = 0;

  @override
  Future<ImeStatus> getImeStatus() async => status;

  @override
  Future<void> openImeSettings() async {
    openedImeSettings++;
  }

  @override
  Future<void> showImePicker() async {
    pickerShown++;
  }

  @override
  Future<ImeSettings> getSettings() async => settings;

  @override
  Future<ImeSettings> saveSettings(ImeSettings next) async {
    savedSettings.add(next);
    settings = next;
    return settings;
  }

  ValueChanged<ImeSettings>? _settingsChangedHandler;
  ValueChanged<TypingMemorySnapshot>? _typingMemoryUpdatedHandler;

  @override
  void setSettingsChangedHandler(ValueChanged<ImeSettings>? handler) {
    _settingsChangedHandler = handler;
  }

  @override
  void setTypingMemoryUpdatedHandler(
    ValueChanged<TypingMemorySnapshot>? handler,
  ) {
    _typingMemoryUpdatedHandler = handler;
  }

  /// Simulates a settings change made on the keyboard.
  void emitSettings(ImeSettings next) {
    settings = next;
    _settingsChangedHandler?.call(next);
  }

  /// Simulates a typing memory update produced while typing on the keyboard.
  void emitTypingMemory(TypingMemorySnapshot next) {
    typingMemory = next;
    _typingMemoryUpdatedHandler?.call(next);
  }

  @override
  Future<void> previewFeedback(ImeFeedbackType type) async {
    feedback.add(type);
  }

  @override
  Future<ClipboardSnapshot> getClipboardData() async {
    if (storageUnavailable) throw StateError('Storage unavailable');
    return clipboard;
  }

  @override
  Future<ClipboardSnapshot> addPhrase(String text) async {
    if (storageUnavailable) throw StateError('Storage unavailable');
    addedPhrases.add(text);
    clipboard = ClipboardSnapshot(
      clipboardItems: clipboard.clipboardItems,
      phrases: [
        ...clipboard.phrases,
        QuickPhrase(id: 'new${clipboard.phrases.length}', text: text),
      ],
    );
    return clipboard;
  }

  @override
  Future<ClipboardSnapshot> deletePhrase(String id) async {
    deletedPhrases.add(id);
    clipboard = ClipboardSnapshot(
      clipboardItems: clipboard.clipboardItems,
      phrases: clipboard.phrases.where((phrase) => phrase.id != id).toList(),
    );
    return clipboard;
  }

  @override
  Future<ClipboardSnapshot> togglePinPhrase(String id) async {
    pinnedPhrases.add(id);
    clipboard = ClipboardSnapshot(
      clipboardItems: clipboard.clipboardItems,
      phrases: [
        for (final phrase in clipboard.phrases)
          if (phrase.id == id)
            phrase.copyWith(pinned: !phrase.pinned)
          else
            phrase,
      ],
    );
    return clipboard;
  }

  @override
  Future<ClipboardSnapshot> deleteClipboardItem(String id) async {
    deletedClips.add(id);
    clipboard = ClipboardSnapshot(
      clipboardItems:
          clipboard.clipboardItems.where((clip) => clip.id != id).toList(),
      phrases: clipboard.phrases,
    );
    return clipboard;
  }

  @override
  Future<ClipboardSnapshot> clearClipboardHistory() async {
    clearedHistory++;
    clipboard = ClipboardSnapshot(
      clipboardItems: clipboard.clipboardItems.where((item) => item.pinned).toList(),
      phrases: clipboard.phrases,
    );
    return clipboard;
  }

  @override
  Future<TypingMemorySnapshot> getTypingMemory() async {
    if (storageUnavailable) throw StateError('Storage unavailable');
    return typingMemory;
  }

  @override
  Future<TypingMemorySnapshot> deleteTypingMemoryEntry({
    required String pinyinKey,
    required String text,
  }) async {
    final id = '$pinyinKey|$text';
    deletedMemoryIds.add(id);
    typingMemory = TypingMemorySnapshot(
      entries: typingMemory.entries.where((e) => e.id != id).toList(),
      bigrams: typingMemory.bigrams,
      recentEmojis: typingMemory.recentEmojis,
    );
    return typingMemory;
  }

  @override
  Future<TypingMemorySnapshot> clearTypingMemory() async {
    clearedTypingMemory++;
    typingMemory = const TypingMemorySnapshot();
    return typingMemory;
  }
}
