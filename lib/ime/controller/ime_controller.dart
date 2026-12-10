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
  bool _clipboardAnchorRight = true;
  ClipboardTab _clipboardTab = ClipboardTab.clipboard;
  bool _isDisposed = false;

  String _composingRaw = '';
  String _composingDisplay = '';
  List<PinyinCandidate> _candidates = const [];
  int _candidateRevision = 0;
  List<String> _t9LeadingSyllables = const [];
  String? _t9LockedSyllable;
  List<ClipboardItem> _clipboardItems = const [];
  List<QuickPhrase> _phrases = const [];

  final List<String> _recentEmojis = [
    '😀', '😂', '❤️', '👍', '🙏', '🔥', '🎉', '😊',
    '🤔', '😭', '🥰', '✨', '👌', '😎', '🥳', '💯',
  ];

  ImeSettings get settings => _settings;
  ImeLanguage get primaryLanguage => _primaryLanguage;
  EditorState get editor => _editor;
  KeyboardLayout get layout => _layout;
  ShiftMode get shiftMode => _shiftMode;
  bool get isDarkSystem => _isDarkSystem;
  bool get isLandscape => _isLandscape;
  bool get candidatesExpanded => _candidatesExpanded;
  bool get clipboardPopupOpen => _clipboardPopupOpen;
  bool get clipboardAnchorRight => _clipboardAnchorRight;
  ClipboardTab get clipboardTab => _clipboardTab;
  List<ClipboardItem> get clipboardItems => List.unmodifiable(_clipboardItems);
  List<QuickPhrase> get phrases => List.unmodifiable(_phrases);
  String get composingRaw => _composingRaw;
  String get composingDisplay => _composingDisplay;
  List<PinyinCandidate> get candidates => _candidates;
  int get candidateRevision => _candidateRevision;
  List<String> get t9LeadingSyllables => List.unmodifiable(_t9LeadingSyllables);
  String? get t9LockedSyllable => _t9LockedSyllable;
  List<String> get recentEmojis => List.unmodifiable(_recentEmojis);
  PinyinEngine get pinyinEngine => _pinyinEngine;

  bool get isChineseMode => _primaryLanguage == ImeLanguage.zh;
  bool get isComposing => _composingRaw.isNotEmpty;

  bool get isDarkTheme => switch (_settings.themeMode) {
        ImeThemeMode.system => _isDarkSystem,
        ImeThemeMode.light => false,
        ImeThemeMode.dark => true,
      };

  ImeKeyboardTheme get theme => ImeKeyboardTheme.resolve(
        skin: _settings.skin,
        isDark: isDarkTheme,
      );

  double get keyboardHeightDp =>
      _settings.keyboardHeightDp(isLandscape: _isLandscape);

  Future<void> initialize() async {
    try {
      final loaded = await _bridge.getSettings();
      _applySettings(loaded, syncLanguageFromDefault: true);
      final snapshot = await _bridge.getClipboardData();
      _applyClipboardSnapshot(snapshot);
    } catch (_) {
      // Tests or headless environments may skip native calls.
    }
    _syncNativeMetrics();
    notifyListeners();
  }

  Future<void> warmUpPinyinDictionary() => _pinyinEngine.warmUpFullDictionary();

  void _handleStartInput(EditorState editor) {
    _editor = editor;
    _clearComposingLocal();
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
    _clearComposingLocal();
    _applySettings(settings, syncLanguageFromDefault: false);
    _applyLayoutForEditor(editor);
    _syncNativeMetrics();
    notifyListeners();
  }

  void _handleFinishInputView() {
    _clipboardPopupOpen = false;
    _clearComposingLocal();
    notifyListeners();
  }

  void _handleSelectionReset() {
    if (_composingRaw.isEmpty && !_candidatesExpanded) return;
    _clearComposingLocal();
    notifyListeners();
  }

  void _handleSettingsChanged(ImeSettings settings) {
    _applySettings(settings, syncLanguageFromDefault: true);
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

  void _applyClipboardSnapshot(ClipboardSnapshot snapshot) {
    _clipboardItems = snapshot.clipboardItems;
    _phrases = snapshot.phrases;
  }

  void _applySettings(
    ImeSettings settings, {
    required bool syncLanguageFromDefault,
  }) {
    final defaultLangChanged =
        settings.defaultLanguage != _lastDefaultLanguage;
    final layoutModeChanged = settings.layoutMode != _settings.layoutMode;
    _settings = settings;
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

  void _clearComposingLocal() {
    _composingRaw = '';
    _composingDisplay = '';
    _candidates = const [];
    _candidateRevision += 1;
    _t9LeadingSyllables = const [];
    _t9LockedSyllable = null;
    _candidatesExpanded = false;
  }

  void _updatePinyinState() {
    _candidateRevision += 1;
    if (_composingRaw.isEmpty) {
      _composingDisplay = '';
      _candidates = const [];
      _t9LeadingSyllables = const [];
      _t9LockedSyllable = null;
      _candidatesExpanded = false;
      return;
    }
    if (_layout == KeyboardLayout.zhNineKey) {
      final decoded = _pinyinEngine.decodeT9(
        _composingRaw,
        lockedSyllable: _t9LockedSyllable,
      );
      _composingDisplay =
          decoded.display.isNotEmpty ? decoded.display : _composingRaw;
      _candidates = decoded.candidates;
      _t9LeadingSyllables = decoded.leadingSyllables;
      if (_t9LockedSyllable != null &&
          !_t9LeadingSyllables.contains(_t9LockedSyllable)) {
        _t9LockedSyllable = null;
      }
      return;
    }
    _t9LeadingSyllables = const [];
    _t9LockedSyllable = null;
    final seg = segmentPinyin(_composingRaw);
    _composingDisplay =
        seg.displayText.isNotEmpty ? seg.displayText : _composingRaw;
    _candidates = _pinyinEngine.query(_composingRaw);
  }

  /// Letters committed when the raw buffer is flushed without a candidate.
  String get _composingFallbackText => _layout == KeyboardLayout.zhNineKey
      ? _composingDisplay.replaceAll("'", '')
      : _composingRaw.replaceAll("'", '');

  Future<void> _commitPendingComposingIfNeeded() async {
    if (_composingRaw.isEmpty) return;
    final text =
        _candidates.isNotEmpty ? _candidates.first.text : _composingFallbackText;
    _clearComposingLocal();
    await _bridge.commitText(text);
  }

  Future<void> onCharacterKey(
    String lowerChar, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.standard);

    if (_layout == KeyboardLayout.zhQwerty) {
      if (_shiftMode != ShiftMode.off) {
        await _commitPendingComposingIfNeeded();
        await _bridge.commitText(lowerChar.toUpperCase());
        if (_shiftMode == ShiftMode.once) {
          _shiftMode = ShiftMode.off;
        }
        notifyListeners();
        return;
      }

      if (lowerChar == "'") {
        if (_composingRaw.isNotEmpty && !_composingRaw.endsWith("'")) {
          _composingRaw = '$_composingRaw\'';
          _updatePinyinState();
          await _bridge.setComposingText(_composingDisplay);
          notifyListeners();
        }
        return;
      }

      if (_composingRaw.length >= 32) return;
      _composingRaw = '$_composingRaw$lowerChar';
      _updatePinyinState();
      await _bridge.setComposingText(_composingDisplay);
      notifyListeners();
      return;
    }

    // English QWERTY input.
    final output =
        _shiftMode == ShiftMode.off ? lowerChar : lowerChar.toUpperCase();
    if (_shiftMode == ShiftMode.once) {
      _shiftMode = ShiftMode.off;
    }
    await _bridge.commitText(output);
    notifyListeners();
  }

  Future<void> onDirectTextKey(
    String text, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.standard);
    await _commitPendingComposingIfNeeded();
    await _bridge.commitText(text);
    notifyListeners();
  }

  Future<void> onBackspace({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.delete);
    if (_composingRaw.isNotEmpty) {
      _composingRaw = _composingRaw.substring(0, _composingRaw.length - 1);
      if (_composingRaw.isEmpty) {
        _clearComposingLocal();
        await _bridge.commitText('');
      } else {
        _updatePinyinState();
        await _bridge.setComposingText(_composingDisplay);
      }
      notifyListeners();
      return;
    }
    await _bridge.deleteSurroundingText(beforeLength: 1, afterLength: 0);
  }

  Future<void> onSpace({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.space);
    if (_composingRaw.isNotEmpty) {
      if (_candidates.isNotEmpty) {
        await selectCandidate(_candidates.first, triggerFeedback: false);
      } else {
        final raw = _composingFallbackText;
        _clearComposingLocal();
        await _bridge.commitText(raw);
        notifyListeners();
      }
      return;
    }
    await _bridge.commitText(' ');
  }

  Future<void> onEnter({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.enter);
    if (_composingRaw.isNotEmpty) {
      final raw = _composingFallbackText;
      _clearComposingLocal();
      await _bridge.commitText(raw);
      notifyListeners();
      return;
    }
    await _bridge.performEnterAction();
  }

  Future<void> selectCandidate(
    PinyinCandidate candidate, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _pinyinEngine.recordSelection(candidate);

    var remaining = candidate.consumedLength < _composingRaw.length
        ? _composingRaw.substring(candidate.consumedLength)
        : '';
    while (remaining.startsWith("'")) {
      remaining = remaining.substring(1);
    }

    await _bridge.commitText(candidate.text);
    if (remaining.isEmpty) {
      _clearComposingLocal();
    } else {
      _composingRaw = remaining;
      _t9LockedSyllable = null;
      _candidatesExpanded = false;
      _updatePinyinState();
      await _bridge.setComposingText(_composingDisplay);
    }
    notifyListeners();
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
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    if (_composingRaw.isNotEmpty) {
      final raw = _composingRaw.replaceAll("'", '');
      _clearComposingLocal();
      await _bridge.commitText(raw);
    }
    _primaryLanguage =
        _primaryLanguage == ImeLanguage.zh ? ImeLanguage.en : ImeLanguage.zh;
    _shiftMode = ShiftMode.off;
    _layout = _primaryLayout();
    notifyListeners();
  }

  /// Appends a T9 digit typed on the 9-key Pinyin board.
  Future<void> onNineKeyDigit(
    String digit, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.standard);
    if (_layout != KeyboardLayout.zhNineKey) return;
    if (_composingRaw.length >= 20) return;
    _composingRaw = '$_composingRaw$digit';
    _updatePinyinState();
    await _bridge.setComposingText(_composingDisplay);
    notifyListeners();
  }

  /// Inserts an explicit syllable separator (`'`) on the 9-key board.
  Future<void> onNineKeySeparator({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.standard);
    if (_layout != KeyboardLayout.zhNineKey) return;
    if (_composingRaw.isEmpty || _composingRaw.endsWith("'")) return;
    if (_composingRaw.length >= 20) return;
    _composingRaw = "$_composingRaw'";
    _updatePinyinState();
    await _bridge.setComposingText(_composingDisplay);
    notifyListeners();
  }

  /// Locks or unlocks a leading Pinyin syllable filter on the 9-key board
  /// (e.g. choosing `feng` over `deng` for digits `3364...`).
  Future<void> toggleT9LockedSyllable(
    String syllable, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    if (_layout != KeyboardLayout.zhNineKey || _composingRaw.isEmpty) return;
    _t9LockedSyllable = _t9LockedSyllable == syllable ? null : syllable;
    _updatePinyinState();
    await _bridge.setComposingText(_composingDisplay);
    notifyListeners();
  }

  /// Clears the entire composing buffer (used by the 9-key `重输` key).
  Future<void> clearComposing({bool triggerFeedback = true}) async {
    if (_composingRaw.isEmpty) return;
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.delete);
    _clearComposingLocal();
    await _bridge.commitText('');
    notifyListeners();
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
    await _commitPendingComposingIfNeeded();
    _settings = _settings.copyWith(layoutMode: mode);
    _candidatesExpanded = false;
    if (_layout == KeyboardLayout.zhQwerty ||
        _layout == KeyboardLayout.zhNineKey) {
      _layout = _primaryLayout();
    }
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

  void openSymbols({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = false;
    _layout = KeyboardLayout.symbols1;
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
    notifyListeners();
  }

  void openEditTools({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = false;
    _layout = _layout == KeyboardLayout.editTools
        ? _primaryLayout()
        : KeyboardLayout.editTools;
    notifyListeners();
  }

  void openSkinPanel({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = false;
    _layout = _layout == KeyboardLayout.skinPicker
        ? _primaryLayout()
        : KeyboardLayout.skinPicker;
    notifyListeners();
  }

  void returnToPrimaryKeyboard({bool triggerFeedback = true}) {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    _candidatesExpanded = false;
    _layout = _editor.isNumber
        ? KeyboardLayout.numpad
        : _primaryLayout();
    notifyListeners();
  }

  Future<void> onEmojiSelected(String emoji) async {
    triggerKeyFeedback(ImeFeedbackType.standard);
    await _commitPendingComposingIfNeeded();
    _recentEmojis.remove(emoji);
    _recentEmojis.insert(0, emoji);
    if (_recentEmojis.length > 24) {
      _recentEmojis.removeRange(24, _recentEmojis.length);
    }
    await _bridge.commitText(emoji);
    notifyListeners();
  }

  Future<void> moveCursor(int delta, {bool triggerFeedback = true}) async {
    if (_composingRaw.isNotEmpty || delta == 0) return;
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.cursorTick);
    await _bridge.moveCursor(delta);
  }

  Future<void> performEditMenuAction(
    String action, {
    bool triggerFeedback = true,
  }) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    await _commitPendingComposingIfNeeded();
    await _bridge.contextMenuAction(action);
    notifyListeners();
  }

  Future<void> hideKeyboard({bool triggerFeedback = true}) async {
    _triggerFeedbackIfNeeded(triggerFeedback, ImeFeedbackType.function);
    await _commitPendingComposingIfNeeded();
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
    notifyListeners();
    try {
      final snapshot = await _bridge.getClipboardData();
      if (!_isDisposed) {
        _applyClipboardSnapshot(snapshot);
        notifyListeners();
      }
    } catch (_) {
      // Ignore if test bridge omits clipboard data.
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
    await _commitPendingComposingIfNeeded();
    _clipboardPopupOpen = false;
    await _bridge.commitText(text);
    notifyListeners();
  }

  Future<void> deleteClipboardItem(String id) async {
    triggerKeyFeedback(ImeFeedbackType.delete);
    _clipboardItems = _clipboardItems.where((item) => item.id != id).toList();
    notifyListeners();
    try {
      final snapshot = await _bridge.deleteClipboardItem(id);
      if (!_isDisposed) {
        _applyClipboardSnapshot(snapshot);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> togglePinClipboardItem(String id) async {
    triggerKeyFeedback(ImeFeedbackType.function);
    final updated = _clipboardItems
        .map((item) => item.id == id ? item.copyWith(pinned: !item.pinned) : item)
        .toList();
    _clipboardItems = [
      ...updated.where((item) => item.pinned),
      ...updated.where((item) => !item.pinned),
    ];
    notifyListeners();
    try {
      final snapshot = await _bridge.togglePinClipboardItem(id);
      if (!_isDisposed) {
        _applyClipboardSnapshot(snapshot);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> clearClipboardHistory() async {
    triggerKeyFeedback(ImeFeedbackType.delete);
    final hasUnpinned = _clipboardItems.any((item) => !item.pinned);
    _clipboardItems = hasUnpinned
        ? _clipboardItems.where((item) => item.pinned).toList()
        : const [];
    notifyListeners();
    try {
      final snapshot = await _bridge.clearClipboardHistory();
      if (!_isDisposed) {
        _applyClipboardSnapshot(snapshot);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> saveClipboardToPhrase(String text) async {
    triggerKeyFeedback(ImeFeedbackType.function);
    final clean = text.trim();
    if (clean.isEmpty) return;
    try {
      final snapshot = await _bridge.addPhrase(clean);
      if (!_isDisposed) {
        _applyClipboardSnapshot(snapshot);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> saveLatestClipToPhrase() async {
    if (_clipboardItems.isEmpty) return;
    await saveClipboardToPhrase(_clipboardItems.first.text);
  }

  Future<void> deletePhrase(String id) async {
    triggerKeyFeedback(ImeFeedbackType.delete);
    _phrases = _phrases.where((item) => item.id != id).toList();
    notifyListeners();
    try {
      final snapshot = await _bridge.deletePhrase(id);
      if (!_isDisposed) {
        _applyClipboardSnapshot(snapshot);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> togglePinPhrase(String id) async {
    triggerKeyFeedback(ImeFeedbackType.function);
    final updated = _phrases
        .map((item) => item.id == id ? item.copyWith(pinned: !item.pinned) : item)
        .toList();
    _phrases = [
      ...updated.where((item) => item.pinned),
      ...updated.where((item) => !item.pinned),
    ];
    notifyListeners();
    try {
      final snapshot = await _bridge.togglePinPhrase(id);
      if (!_isDisposed) {
        _applyClipboardSnapshot(snapshot);
        notifyListeners();
      }
    } catch (_) {}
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
      super.dispose();
    }
  }
}
