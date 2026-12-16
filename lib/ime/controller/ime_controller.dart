import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../shared/ime_models.dart';
import '../../shared/ime_settings.dart';
import '../bridge/ime_bridge.dart';
import '../pinyin/pinyin_engine.dart';
import '../pinyin/pinyin_syllables.dart';
import '../ui/ime_theme.dart';

enum KeyboardLayout {
  zhQwerty,
  zhNineKey,
  enQwerty,
  symbols1,
  symbols2,
  numpad,
  emoji,
  editTools,
  skinPicker,
}

enum ShiftMode {
  off,
  once,
  capsLock,
}

enum ClipboardTab {
  clipboard,
  phrases,
}

class ImeController extends ChangeNotifier {
  static const _maxComposingLength = 64;

  ImeController({
    required this._bridge,
    PinyinEngine? pinyinEngine,
  }) : _pinyinEngine = pinyinEngine ?? PinyinEngine() {
    _bridge.setHandlers(
      onStartInput: _handleStartInput,
      onStartInputView: _handleStartInputView,
      onFinishInputView: _handleFinishInputView,
      onSelectionReset: _handleSelectionReset,
      onSettingsChanged: _handleSettingsChanged,
      onConfigChanged: _handleConfigChanged,
      onClipboardUpdated: _handleClipboardUpdated,
      onTypingMemoryUpdated: _handleTypingMemoryUpdated,
    );
  }

  final ImeBridge _bridge;
  final PinyinEngine _pinyinEngine;

  ImeSettings _settings = const ImeSettings();
  ImeLanguage _lastDefaultLanguage = ImeLanguage.zh;
  ImeLanguage _primaryLanguage = ImeLanguage.zh;
  EditorState _editor = const EditorState();
  KeyboardLayout _layout = KeyboardLayout.zhQwerty;
  ShiftMode _shiftMode = ShiftMode.off;
  DateTime _lastShiftTap = DateTime.fromMillisecondsSinceEpoch(0);

  bool _isDarkSystem = false;
  bool _isLandscape = false;
  bool _candidatesExpanded = false;
  bool _clipboardPopupOpen = false;
  bool _clipboardError = false;
  bool _clipboardAnchorRight = true;
  ClipboardTab _clipboardTab = ClipboardTab.clipboard;
  bool _isDisposed = false;
  int _session = 0;

  String _composingRaw = '';
  String _composingDisplay = '';
  List<PinyinCandidate> _candidates = const [];
  PinyinCandidate? _forgetTarget;
  int _candidateRevision = 0;
  List<String> _t9SyllableKeys = const [];
  String? _t9LockedSyllable;
  List<ClipboardItem> _clipboardItems = const [];
  List<QuickPhrase> _phrases = const [];
  final List<PinyinCandidate> _sessionSelections = [];
  String? _lastCommittedWord;
  String? _sessionContextWord;
  bool _hostHasComposing = false;

  static const List<String> _defaultRecentEmojis = [
    '😀', '😂', '❤️', '👍', '🙏', '🔥', '🎉', '😊',
    '🤔', '😭', '🥰', '✨', '👌', '😎', '🥳', '💯',
  ];

  final List<String> _recentEmojis = List<String>.of(_defaultRecentEmojis);

  ImeSettings get settings => _settings;
  ImeLanguage get primaryLanguage => _primaryLanguage;
  EditorState get editor => _editor;
  KeyboardLayout get layout => _layout;
  ShiftMode get shiftMode => _shiftMode;
  bool get isDarkSystem => _isDarkSystem;
  bool get isLandscape => _isLandscape;
  bool get candidatesExpanded => _candidatesExpanded;
  bool get clipboardPopupOpen => _clipboardPopupOpen;
  bool get clipboardError => _clipboardError;
  bool get clipboardAnchorRight => _clipboardAnchorRight;
  ClipboardTab get clipboardTab => _clipboardTab;
  List<ClipboardItem> get clipboardItems => List.unmodifiable(_clipboardItems);
  List<QuickPhrase> get phrases => List.unmodifiable(_phrases);
  String get composingRaw => _composingRaw;
  String get composingDisplay => _composingDisplay;
  List<PinyinCandidate> get candidates => _candidates;
  PinyinCandidate? get forgetTarget => _forgetTarget;
  int get candidateRevision => _candidateRevision;
  List<String> get t9SyllableKeys => _t9SyllableKeys;
  List<String> get t9LeadingSyllables => List.unmodifiable(
    _t9SyllableKeys.map((key) => key.split("'").last),
  );
  String? get t9LockedSyllable => _t9LockedSyllable;
  List<String> get recentEmojis =>
      _canLearnTyping ? List.unmodifiable(_recentEmojis) : _defaultRecentEmojis;
  PinyinEngine get pinyinEngine => _pinyinEngine;

  bool get isChineseMode => !_editor.prefersEnglish && _primaryLanguage == ImeLanguage.zh;
  bool get isPinyinBoard =>
      _layout == KeyboardLayout.zhQwerty || _layout == KeyboardLayout.zhNineKey;
  bool get usePinyinToolbar => isPinyinBoard && _settings.skin == ImeSkin.classic;
  bool get showPinyinShortcuts => usePinyinToolbar && !_isLandscape &&
      !_settings.bottomClipboardBarEnabled;
  bool get isComposing => _composingRaw.isNotEmpty;
  bool get isPrivateSession =>
      _settings.incognitoMode || _editor.isPrivateField;
  bool get shouldShowKeyPreview =>
      _settings.keyPreviewEnabled && !isPrivateSession;
  bool get shouldSyncComposingToHost =>
      !_settings.hideComposingText && !isPrivateSession;
  bool get _canLearnTyping =>
      _settings.typingMemoryEnabled && !isPrivateSession;

  bool get isDarkTheme => switch (_settings.themeMode) {
        ImeThemeMode.system => _isDarkSystem,
        ImeThemeMode.light => false,
        ImeThemeMode.dark => true,
      };

  ImeKeyboardTheme get theme => ImeKeyboardTheme.resolve(
        skin: _settings.skin,
        isDark: isDarkTheme,
      );

  double get keyboardHeightDp {
    final height = _settings.keyboardHeightDp(isLandscape: _isLandscape);
    if (showPinyinShortcuts) {
      return height + ImeSettings.bottomClipboardBarHeightDp(isLandscape: false);
    }
    return height;
  }

  Future<void> initialize() async {
    try {
      final loaded = await _bridge.getSettings();
      if (_isDisposed) return;
      if (_session == 0) _applySettings(loaded, syncLanguageFromDefault: true);
    } catch (_) {}
    try {
      final memory = await _bridge.getTypingMemory();
      if (_isDisposed) return;
      _applyTypingMemory(memory);
      if (isComposing) _updatePinyinState();
    } catch (_) {}
    try {
      final snapshot = await _bridge.getClipboardData();
      if (_isDisposed) return;
      _applyClipboardSnapshot(snapshot);
    } catch (_) {}
    if (_isDisposed) return;
    _syncNativeMetrics();
    notifyListeners();
  }

  Future<void> warmUpPinyinDictionary() async {
    await _pinyinEngine.warmUpFullDictionary();
    if (!_isDisposed && isComposing) {
      _updatePinyinState();
      notifyListeners();
    }
  }

  void _resetSession() {
    _session++;
    _clipboardPopupOpen = false;
    _lastCommittedWord = null;
    _clearComposingLocal();
  }

  void _handleStartInput(EditorState editor) {
    _resetSession();
    _editor = editor;
    _pinyinEngine.memoryEnabled = _canLearnTyping;
    _applyLayoutForEditor(editor);
    notifyListeners();
  }

  void _handleStartInputView(
    EditorState editor,
    ImeSettings settings,
    bool isDarkTheme,
    bool isLandscape,
  ) {
    _editor = editor;
    _isDarkSystem = isDarkTheme;
    _isLandscape = isLandscape;
    _resetSession();
    _applySettings(settings, syncLanguageFromDefault: false);
    _applyLayoutForEditor(editor);
    _syncNativeMetrics();
    notifyListeners();
  }

  void _handleFinishInputView() {
    _resetSession();
    notifyListeners();
  }

  void _handleSelectionReset() {
    _session++;
    _lastCommittedWord = null;
    if (_composingRaw.isEmpty && !_candidatesExpanded && _sessionSelections.isEmpty) return;
    _clearComposingLocal();
    notifyListeners();
  }

  void _handleSettingsChanged(ImeSettings settings) {
    final couldLearn = _canLearnTyping;
    _applySettings(settings, syncLanguageFromDefault: false);
    if (couldLearn != _canLearnTyping) {
      _pinyinEngine.clearT9Prefix();
      _session++;
      _lastCommittedWord = null;
      _sessionSelections.clear();
      _sessionContextWord = null;
      if (isComposing) _updatePinyinState();
    }
    if (_hostHasComposing && !shouldSyncComposingToHost) {
      unawaited(_syncComposingToHost());
    }
    _syncNativeMetrics();
    notifyListeners();
  }

  void _handleConfigChanged(bool isDarkTheme, bool isLandscape) {
    _isDarkSystem = isDarkTheme;
    _isLandscape = isLandscape;
    _syncNativeMetrics();
    notifyListeners();
  }

  void _handleClipboardUpdated(ClipboardSnapshot snapshot) {
    _applyClipboardSnapshot(snapshot);
    notifyListeners();
  }

  void _handleTypingMemoryUpdated(TypingMemorySnapshot snapshot) {
    _applyTypingMemory(snapshot);
    if (_composingRaw.isNotEmpty) {
      _updatePinyinState();
    }
    notifyListeners();
  }

  void _applyClipboardSnapshot(ClipboardSnapshot snapshot) {
    _clipboardError = false;
    _clipboardItems = snapshot.clipboardItems;
    _phrases = snapshot.phrases;
  }

  void _applyTypingMemory(TypingMemorySnapshot snapshot) {
    _pinyinEngine.loadTypingMemory(snapshot);
    _recentEmojis
      ..clear()
      ..addAll(snapshot.recentEmojis);
    for (final emoji in _defaultRecentEmojis) {
      if (_recentEmojis.length >= 24) break;
      if (!_recentEmojis.contains(emoji)) {
        _recentEmojis.add(emoji);
      }
    }
  }

  void _applySettings(
    ImeSettings settings, {
    required bool syncLanguageFromDefault,
  }) {
    final defaultLangChanged =
        settings.defaultLanguage != _lastDefaultLanguage;
    final layoutModeChanged = settings.layoutMode != _settings.layoutMode;
    _settings = settings;
    _pinyinEngine.memoryEnabled = _canLearnTyping;
    if (syncLanguageFromDefault || defaultLangChanged) {
      _lastDefaultLanguage = settings.defaultLanguage;
      _primaryLanguage = settings.defaultLanguage;
      if (_isPrimaryLayout) {
        _layout = _primaryLayout();
      }
    } else if (layoutModeChanged &&
        (_layout == KeyboardLayout.zhQwerty ||
            _layout == KeyboardLayout.zhNineKey)) {
      _layout = _primaryLayout();
    }
  }

  bool get _isPrimaryLayout =>
      _layout == KeyboardLayout.zhQwerty ||
      _layout == KeyboardLayout.zhNineKey ||
      _layout == KeyboardLayout.enQwerty;

  /// Board for the current language and the saved 26 / 9-key preference.
  KeyboardLayout _primaryLayout() {
    if (_editor.prefersEnglish || _primaryLanguage != ImeLanguage.zh) {
      return KeyboardLayout.enQwerty;
    }
    return _settings.layoutMode == ImeLayoutMode.nineKey
        ? KeyboardLayout.zhNineKey
        : KeyboardLayout.zhQwerty;
  }

  void _applyLayoutForEditor(EditorState editor) {
    if (editor.isNumber) {
      _layout = KeyboardLayout.numpad;
      _shiftMode = ShiftMode.off;
    } else {
      _layout = _primaryLayout();
      _shiftMode = _layout == KeyboardLayout.enQwerty && editor.autoCap
          ? (editor.isPassword ? ShiftMode.off : ShiftMode.once)
          : ShiftMode.off;
    }
  }

  void _syncNativeMetrics() {
    unawaited(_bridge.updateKeyboardHeight(keyboardHeightDp));
    unawaited(
      _bridge.updateSystemBarColor(
        theme.backdrop.toARGB32(),
        isDark: isDarkTheme,
      ),
    );
  }

  void triggerKeyFeedback(ImeFeedbackType type) {
    final wantsHaptic = _settings.hapticEnabled;
    final wantsSound =
        _settings.soundEnabled && type != ImeFeedbackType.cursorTick;
    if (wantsHaptic || wantsSound) {
      unawaited(_bridge.keyFeedback(type));
    }
  }

  void _triggerFeedbackIfNeeded(bool enabled, ImeFeedbackType type) {
    if (enabled) {
      triggerKeyFeedback(type);
    }
  }

  void _clearComposingLocal({bool resetSelections = true}) {
    _pinyinEngine.clearT9Prefix();
    _forgetTarget = null;
    _composingRaw = '';
    _composingDisplay = '';
    _candidates = const [];
    _candidateRevision += 1;
    _t9SyllableKeys = const [];
    _t9LockedSyllable = null;
    _candidatesExpanded = false;
    if (resetSelections) {
      _sessionSelections.clear();
      _sessionContextWord = null;
    }
    _hostHasComposing = false;
  }

  Future<void> _syncComposingToHost() async {
    if (!shouldSyncComposingToHost) {
      if (_hostHasComposing) {
        _hostHasComposing = false;
        await _bridge.commitText('');
      }
      return;
    }
    _hostHasComposing = _composingDisplay.isNotEmpty;
    await _bridge.setComposingText(_composingDisplay);
  }

  Future<void> _refreshDraft() {
    _updatePinyinState();
    final sync = _syncComposingToHost();
    notifyListeners();
    return sync;
  }

  void _updatePinyinState() {
    _forgetTarget = null;
    _candidateRevision += 1;
    if (_composingRaw.isEmpty) {
      _composingDisplay = '';
      _candidates = const [];
      _t9SyllableKeys = const [];
      _t9LockedSyllable = null;
      _candidatesExpanded = false;
      return;
    }
    final contextWord = _canLearnTyping
        ? (_sessionSelections.isEmpty
            ? _lastCommittedWord
            : _sessionSelections.last.text)
        : null;
    if (_settings.layoutMode == ImeLayoutMode.nineKey) {
      final decoded = _pinyinEngine.decodeT9(
        _composingRaw,
        lockedSyllable: _t9LockedSyllable,
        contextWord: contextWord,
      );
      _composingDisplay =
          decoded.display.isNotEmpty ? decoded.display : _composingRaw;
      _candidates = decoded.candidates;
      _t9LockedSyllable = decoded.lockedKey;
      _t9SyllableKeys = _syllableOptions(decoded);
      return;
    }
    _t9SyllableKeys = const [];
    _t9LockedSyllable = null;
    _candidates = _pinyinEngine.query(
      _composingRaw,
      contextWord: contextWord,
    );
    final first = _candidates.firstOrNull;
    if (first != null &&
        first.isPhrase &&
        first.consumedLength == _composingRaw.length &&
        first.pinyinKey.replaceAll("'", '') == _composingRaw.replaceAll("'", '')) {
      _composingDisplay = first.pinyinKey;
    } else {
      final display = segmentPinyin(_composingRaw).displayText;
      _composingDisplay = display.isNotEmpty ? display : _composingRaw;
    }
  }

  void _persistSelection(
    TypingMemoryEntry entry, {
    String? previousText,
  }) {
    unawaited(
      _bridge
          .recordTypingSelection(
            pinyinKey: entry.pinyinKey,
            text: entry.text,
            isUserPhrase: entry.isUserPhrase,
            previousText: previousText,
            timestampMs: entry.lastUsed,
          )
          .catchError((_) {}),
    );
  }

  void _learnCandidateSelection(
    PinyinCandidate candidate, {
    required bool completesSession,
  }) {
    if (!_canLearnTyping) {
      if (completesSession) {
        _lastCommittedWord = null;
        _sessionSelections.clear();
        _sessionContextWord = null;
      }
      return;
    }

    if (_sessionSelections.isEmpty) {
      _sessionContextWord = _lastCommittedWord;
    }

    if (completesSession) {
      if (_sessionSelections.isEmpty) {
        final prev = _sessionContextWord;
        final recorded = _pinyinEngine.recordSelection(
          candidate,
          previousText: prev,
        );
        if (recorded != null) {
          _persistSelection(recorded, previousText: prev);
        }
        _lastCommittedWord = candidate.text;
      } else {
        _sessionSelections.add(candidate);
        final individual = _pinyinEngine.recordSelection(candidate);
        if (individual != null) {
          _persistSelection(individual);
        }
        final combinedKey =
            _sessionSelections.map((c) => c.pinyinKey).join("'");
        final combinedText = _sessionSelections.map((c) => c.text).join();
        final prev = _sessionContextWord;
        final learnedPhrase = _pinyinEngine.recordUserPhrase(
          combinedKey,
          combinedText,
          previousText: prev,
        );
        if (learnedPhrase != null) {
          _persistSelection(learnedPhrase, previousText: prev);
        }
        _lastCommittedWord = combinedText;
      }
      _sessionSelections.clear();
      _sessionContextWord = null;
      return;
    }

    _sessionSelections.add(candidate);
    final recorded = _pinyinEngine.recordSelection(candidate);
    if (recorded != null) {
      _persistSelection(recorded);
    }
  }

  /// Letters committed when the raw buffer is flushed without a candidate.
  String get _composingFallbackText => _settings.layoutMode == ImeLayoutMode.nineKey
      ? _composingDisplay.replaceAll("'", '')
      : _composingRaw.replaceAll("'", '');

  Future<bool> _submitDraft({
    PinyinCandidate? selection,
    String suffix = '',
    bool asPinyin = false,
  }) async {
    final session = _session;
    final raw = _composingRaw;
    if (raw.isEmpty && suffix.isEmpty) return true;
    final candidate = asPinyin ? null : selection ?? _candidates.firstOrNull;
    final lock = _t9LockedSyllable;
    final hadHostDraft = _hostHasComposing;
    final tail = candidate == null
        ? ''
        : raw.substring(candidate.consumedLength).replaceFirst(RegExp("^'+"), '');
    final remaining = selection == null ? '' : tail;
    final unmatched = selection == null ? tail.replaceAll("'", '') : '';
    final text = '${candidate?.text ?? _composingFallbackText}$unmatched$suffix';
    if (remaining.isEmpty) {
      _clearComposingLocal(resetSelections: candidate == null);
    } else {
      _composingRaw = remaining;
      final selectedKey = candidate!.pinyinKey;
      _t9LockedSyllable = lock != null && lock.startsWith("$selectedKey'")
          ? lock.substring(selectedKey.length + 1)
          : null;
      _candidatesExpanded = false;
      _hostHasComposing = false;
      _updatePinyinState();
    }
    final revision = _candidateRevision;
    final result = _bridge.commitText(text);
    notifyListeners();
    final accepted = await result;
    if (_isDisposed || session != _session) return false;
    if (!accepted) {
      if (raw.isNotEmpty && revision == _candidateRevision) {
        _composingRaw = raw;
        _t9LockedSyllable = lock;
        _hostHasComposing = hadHostDraft;
        _updatePinyinState();
        notifyListeners();
      }
      return false;
    }
    if (candidate != null) {
      _learnCandidateSelection(candidate, completesSession: remaining.isEmpty);
    }
    if (suffix.isNotEmpty || asPinyin || unmatched.isNotEmpty) {
      _lastCommittedWord = null;
    }
    if (remaining.isNotEmpty && revision == _candidateRevision) {
      await _refreshDraft();
    }
    return !_isDisposed && session == _session;
  }

  Future<void> onCharacterKey(
    String lowerChar, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.standard);

    if (_layout == KeyboardLayout.zhQwerty) {
      if (_shiftMode != ShiftMode.off) {
        if (_shiftMode == ShiftMode.once) {
          _shiftMode = ShiftMode.off;
        }
        await _submitDraft(suffix: lowerChar.toUpperCase());
        return;
      }

      if (_composingRaw.length >= _maxComposingLength) return;
      if (lowerChar == "'") {
        if (_composingRaw.isNotEmpty && !_composingRaw.endsWith("'")) {
          _composingRaw = '$_composingRaw\'';
          await _refreshDraft();
        }
        return;
      }

      _composingRaw = '$_composingRaw$lowerChar';
      await _refreshDraft();
      return;
    }

    // English QWERTY input.
    _lastCommittedWord = null;
    final output =
        _shiftMode == ShiftMode.off ? lowerChar : lowerChar.toUpperCase();
    final resetShift = _shiftMode == ShiftMode.once;
    if (resetShift) {
      _shiftMode = ShiftMode.off;
    }
    final commit = _bridge.commitText(output);
    if (resetShift) notifyListeners();
    await commit;
  }

  Future<void> onDirectTextKey(
    String text, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.standard);
    await _submitDraft(suffix: text);
  }

  Future<void> onBackspace({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.delete);
    if (_composingRaw.isNotEmpty) {
      _composingRaw = _composingRaw.substring(0, _composingRaw.length - 1);
      if (_composingRaw.isEmpty) {
        final hadHostComposing = _hostHasComposing;
        _clearComposingLocal();
        notifyListeners();
        if (hadHostComposing) {
          await _bridge.commitText('');
        }
      } else {
        await _refreshDraft();
      }
      return;
    }
    _lastCommittedWord = null;
    await _bridge.deleteSurroundingText(beforeLength: 1, afterLength: 0);
  }

  Future<void> onSpace({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.space);
    if (_composingRaw.isNotEmpty) {
      if (_candidates.isNotEmpty) {
        await selectCandidate(_candidates.first, triggerFeedback: false);
      } else {
        await _submitDraft(asPinyin: true);
      }
      return;
    }
    _lastCommittedWord = null;
    await _bridge.commitText(' ');
  }

  Future<void> onEnter({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.enter);
    _lastCommittedWord = null;
    if (_composingRaw.isNotEmpty) {
      await _submitDraft(asPinyin: true);
      return;
    }
    await _bridge.performEnterAction();
  }

  Future<void> selectCandidate(
    PinyinCandidate candidate, {
    bool triggerFeedback = true,
  }) async {
    if (!isComposing || !_candidates.contains(candidate)) return;
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    await _submitDraft(selection: candidate);
  }

  void onShiftPressed({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    final now = DateTime.now();
    final isDoubleTap =
        now.difference(_lastShiftTap) <= const Duration(milliseconds: 350);
    _lastShiftTap = now;

    if (_shiftMode == ShiftMode.capsLock) {
      _shiftMode = ShiftMode.off;
    } else if (_shiftMode == ShiftMode.once && isDoubleTap) {
      _shiftMode = ShiftMode.capsLock;
    } else if (_shiftMode == ShiftMode.once) {
      _shiftMode = ShiftMode.off;
    } else {
      _shiftMode = ShiftMode.once;
    }
    notifyListeners();
  }

  Future<void> toggleLanguage({bool triggerFeedback = true}) async {
    if (_editor.prefersEnglish || _editor.isNumber) return;
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _lastCommittedWord = null;
    if (isComposing && !await _submitDraft(asPinyin: true)) return;
    _primaryLanguage =
        _primaryLanguage == ImeLanguage.zh ? ImeLanguage.en : ImeLanguage.zh;
    _shiftMode = ShiftMode.off;
    _layout = _primaryLayout();
    _syncNativeMetrics();
    notifyListeners();
  }

  /// Appends a T9 digit typed on the 9-key Pinyin board.
  Future<void> onNineKeyDigit(
    String digit, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.standard);
    if (_layout != KeyboardLayout.zhNineKey) return;
    if (_composingRaw.length >= _maxComposingLength) return;
    _composingRaw = '$_composingRaw$digit';
    await _refreshDraft();
  }

  /// Inserts an explicit syllable separator (`'`) on the 9-key board.
  Future<void> onNineKeySeparator({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.standard);
    if (_layout != KeyboardLayout.zhNineKey) return;
    if (_composingRaw.isEmpty || _composingRaw.endsWith("'")) return;
    if (_composingRaw.length >= _maxComposingLength) return;
    _composingRaw = "$_composingRaw'";
    await _refreshDraft();
  }

  // Full keys distinguish undoing a lock from adding a repeated syllable.
  List<String> _syllableOptions(T9DecodeResult decoded) {
    final lock = decoded.lockedKey;
    if (lock == null) return List.unmodifiable(decoded.leadingSyllables);
    final next = decoded.nextSyllables.map((syllable) => "$lock'$syllable");
    if (lock.length == 1 && !kValidPinyinSyllables.contains(lock)) {
      return List.unmodifiable([
        lock,
        ...next,
        ...decoded.leadingSyllables.where(
          (s) => s != lock && !decoded.nextSyllables.contains(s),
        ),
      ]);
    }
    // Keep a quick switch between competing first readings (feng / deng).
    final alternatives = lock.contains("'")
        ? const <String>[]
        : decoded.leadingSyllables.where(
            (s) => s != lock && !decoded.nextSyllables.contains(s),
          );
    return List.unmodifiable([
      lock,
      ...next.take(1),
      ...alternatives.take(1),
      ...next.skip(1),
      ...alternatives.skip(1),
    ]);
  }

  /// Tap the highlighted reading to undo just the last selected syllable.
  Future<void> toggleT9LockedSyllable(
    String syllable, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    if (_layout != KeyboardLayout.zhNineKey || _composingRaw.isEmpty) return;
    final lock = _t9LockedSyllable;
    if (lock != null && lock == syllable) {
      final separator = lock.lastIndexOf("'");
      _t9LockedSyllable = separator < 0 ? null : lock.substring(0, separator);
    } else if (lock != null && _t9SyllableKeys.contains("$lock'$syllable")) {
      _t9LockedSyllable = "$lock'$syllable";
    } else if (_t9SyllableKeys.contains(syllable)) {
      _t9LockedSyllable = syllable;
    } else {
      return;
    }
    await _refreshDraft();
  }

  /// Clears the entire composing buffer (used by the 9-key `清除` key).
  Future<void> clearComposing({bool triggerFeedback = true}) async {
    if (_composingRaw.isEmpty) return;
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.delete);
    _lastCommittedWord = null;
    final hadHostComposing = _hostHasComposing;
    _clearComposingLocal();
    notifyListeners();
    if (hadHostComposing) {
      await _bridge.commitText('');
    }
  }

  /// Switches between the 26-key and 9-key Pinyin boards and remembers it.
  Future<void> toggleLayoutMode({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    return setLayoutMode(
      _settings.layoutMode == ImeLayoutMode.nineKey
          ? ImeLayoutMode.qwerty
          : ImeLayoutMode.nineKey,
      triggerFeedback: false,
    );
  }

  Future<void> setLayoutMode(
    ImeLayoutMode mode, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    if (_settings.layoutMode == mode) return;
    if (isComposing && !await _submitDraft()) return;
    _settings = _settings.copyWith(layoutMode: mode);
    _candidatesExpanded = false;
    if (_layout == KeyboardLayout.zhQwerty ||
        _layout == KeyboardLayout.zhNineKey) {
      _layout = _primaryLayout();
    }
    _syncNativeMetrics();
    notifyListeners();
    try {
      await _bridge.saveSettings(_settings);
    } catch (_) {
      // Headless or test bridges may not persist settings.
    }
  }

  /// Switches the keyboard visual skin and persists the selection.
  Future<void> setSkin(
    ImeSkin skin, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    if (_settings.skin == skin) return;
    _settings = _settings.copyWith(skin: skin);
    _syncNativeMetrics();
    notifyListeners();
    try {
      await _bridge.saveSettings(_settings);
    } catch (_) {
      // Headless or test bridges may not persist settings.
    }
  }

  /// Switches the keyboard theme brightness mode and persists the selection.
  Future<void> setThemeMode(
    ImeThemeMode mode, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    if (_settings.themeMode == mode) return;
    _settings = _settings.copyWith(themeMode: mode);
    _syncNativeMetrics();
    notifyListeners();
    try {
      await _bridge.saveSettings(_settings);
    } catch (_) {
      // Headless or test bridges may not persist settings.
    }
  }

  void toggleCandidatesExpanded({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = !_candidatesExpanded;
    notifyListeners();
  }

  Future<void> restoreFullWidth() async {
    final next = _settings.copyWith(handMode: ImeHandMode.full);
    try {
      final saved = await _bridge.saveSettings(next);
      if (_isDisposed) return;
      _applySettings(saved, syncLanguageFromDefault: false);
      notifyListeners();
    } catch (_) {
      return;
    }
  }

  bool canForget(PinyinCandidate candidate) =>
      _canLearnTyping && _pinyinEngine.hasLearned(candidate);

  void requestForget(PinyinCandidate? candidate) {
    if (candidate != null && !canForget(candidate)) return;
    _forgetTarget = candidate;
    notifyListeners();
  }

  Future<bool> forgetCandidate(PinyinCandidate candidate) async {
    if (!canForget(candidate) || !_candidates.contains(candidate)) return false;
    try {
      final snapshot = await _bridge.deleteTypingMemoryEntry(
        pinyinKey: candidate.pinyinKey,
        text: candidate.text,
      );
      if (_isDisposed) return false;
      _handleTypingMemoryUpdated(snapshot);
      return true;
    } catch (_) {
      return false;
    }
  }

  void openNumpad({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = false;
    _layout = KeyboardLayout.numpad;
    _syncNativeMetrics();
    notifyListeners();
  }

  void openSymbols({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = false;
    _layout = KeyboardLayout.symbols1;
    _syncNativeMetrics();
    notifyListeners();
  }

  void toggleSymbolsPage({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _layout = _layout == KeyboardLayout.symbols1
        ? KeyboardLayout.symbols2
        : KeyboardLayout.symbols1;
    notifyListeners();
  }

  void openEmojiPanel({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = false;
    _layout = _layout == KeyboardLayout.emoji
        ? _primaryLayout()
        : KeyboardLayout.emoji;
    _syncNativeMetrics();
    notifyListeners();
  }

  void openEditTools({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = false;
    _layout = _layout == KeyboardLayout.editTools
        ? _primaryLayout()
        : KeyboardLayout.editTools;
    _syncNativeMetrics();
    notifyListeners();
  }

  void openSkinPanel({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = false;
    _layout = _layout == KeyboardLayout.skinPicker
        ? _primaryLayout()
        : KeyboardLayout.skinPicker;
    _syncNativeMetrics();
    notifyListeners();
  }

  void returnToPrimaryKeyboard({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = false;
    _layout = _editor.isNumber
        ? KeyboardLayout.numpad
        : _primaryLayout();
    _syncNativeMetrics();
    notifyListeners();
  }

  Future<void> onEmojiSelected(String emoji) async {
    triggerKeyFeedback(ImeFeedbackType.standard);
    if (!await _submitDraft(suffix: emoji)) return;
    if (_canLearnTyping) {
      _recentEmojis.remove(emoji);
      _recentEmojis.insert(0, emoji);
      if (_recentEmojis.length > 24) {
        _recentEmojis.removeRange(24, _recentEmojis.length);
      }
      unawaited(_bridge.recordRecentEmoji(emoji).catchError((_) {}));
    }
    notifyListeners();
  }

  Future<void> moveCursor(int delta, {bool triggerFeedback = true}) async {
    if (_composingRaw.isNotEmpty || delta == 0) return;
    _lastCommittedWord = null;
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.cursorTick);
    await _bridge.moveCursor(delta);
  }

  Future<void> performEditMenuAction(
    String action, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    if (isComposing && !await _submitDraft()) return;
    _lastCommittedWord = null;
    await _bridge.contextMenuAction(action);
  }

  Future<void> hideKeyboard({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    if (isComposing && !await _submitDraft()) return;
    await _bridge.hideKeyboard();
  }

  Future<void> showInputMethodPicker({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.longPress);
    await _bridge.showInputMethodPicker();
  }

  Future<void> switchToNextInputMethod({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    await _bridge.switchToNextInputMethod();
  }

  Future<void> toggleClipboardPopup({required bool anchorRight}) async {
    triggerKeyFeedback(ImeFeedbackType.function);
    if (_clipboardPopupOpen && _clipboardAnchorRight == anchorRight) {
      _clipboardPopupOpen = false;
      notifyListeners();
      return;
    }
    _clipboardAnchorRight = anchorRight;
    _clipboardPopupOpen = true;
    if (_settings.expireClipboard) _clipboardItems = const [];
    notifyListeners();
    await reloadClipboard();
  }

  Future<void> reloadClipboard() => _updateClipboard(_bridge.getClipboardData);

  Future<void> _updateClipboard(
    Future<ClipboardSnapshot> Function() operation,
  ) async {
    try {
      final snapshot = await operation();
      if (!_isDisposed) _handleClipboardUpdated(snapshot);
    } catch (_) {
      if (_isDisposed) return;
      _clipboardError = true;
      notifyListeners();
    }
  }

  void closeClipboardPopup() {
    if (!_clipboardPopupOpen) return;
    _clipboardPopupOpen = false;
    notifyListeners();
  }

  void setClipboardTab(ClipboardTab tab) {
    if (_clipboardTab == tab) return;
    triggerKeyFeedback(ImeFeedbackType.function);
    _clipboardTab = tab;
    notifyListeners();
  }

  Future<void> commitClipboardEntry(String text) async {
    triggerKeyFeedback(ImeFeedbackType.standard);
    _clipboardPopupOpen = false;
    await _submitDraft(suffix: text);
  }

  Future<void> deleteClipboardItem(String id) {
    triggerKeyFeedback(ImeFeedbackType.delete);
    return _updateClipboard(() => _bridge.deleteClipboardItem(id));
  }

  Future<void> togglePinClipboardItem(String id) {
    triggerKeyFeedback(ImeFeedbackType.function);
    return _updateClipboard(() => _bridge.togglePinClipboardItem(id));
  }

  Future<void> clearClipboardHistory() async {
    if (!_clipboardItems.any((item) => !item.pinned)) return;
    triggerKeyFeedback(ImeFeedbackType.delete);
    await _updateClipboard(_bridge.clearClipboardHistory);
  }

  Future<void> saveClipboardToPhrase(String text) async {
    triggerKeyFeedback(ImeFeedbackType.function);
    final clean = text.trim();
    if (clean.isEmpty) return;
    await _updateClipboard(() => _bridge.addPhrase(clean));
  }

  Future<void> saveLatestClipToPhrase() async {
    if (_clipboardItems.isEmpty) return;
    await saveClipboardToPhrase(_clipboardItems.first.text);
  }

  Future<void> deletePhrase(String id) {
    triggerKeyFeedback(ImeFeedbackType.delete);
    return _updateClipboard(() => _bridge.deletePhrase(id));
  }

  Future<void> togglePinPhrase(String id) {
    triggerKeyFeedback(ImeFeedbackType.function);
    return _updateClipboard(() => _bridge.togglePinPhrase(id));
  }

  Future<void> openSettingsFromIme() async {
    triggerKeyFeedback(ImeFeedbackType.function);
    _clipboardPopupOpen = false;
    notifyListeners();
    await _bridge.openSettings();
  }

  @override
  void dispose() {
    if (!_isDisposed) {
      _isDisposed = true;
      _bridge.setHandlers();
      super.dispose();
    }
  }
}
