import 'package:flutter/services.dart';

import '../../shared/ime_models.dart';
import '../../shared/ime_settings.dart';

typedef StartInputCallback = void Function(EditorState editor);
typedef StartInputViewCallback = void Function(
  EditorState editor,
  ImeSettings settings,
  bool isDarkTheme,
  bool isLandscape,
);
typedef ConfigChangedCallback = void Function(bool isDarkTheme, bool isLandscape);
typedef SettingsChangedCallback = void Function(ImeSettings settings);
typedef ClipboardUpdatedCallback = void Function(ClipboardSnapshot snapshot);
typedef TypingMemoryUpdatedCallback = void Function(
  TypingMemorySnapshot snapshot,
);

abstract class ImeBridge {
  void setHandlers({
    StartInputCallback? onStartInput,
    StartInputViewCallback? onStartInputView,
    VoidCallback? onFinishInputView,
    VoidCallback? onSelectionReset,
    SettingsChangedCallback? onSettingsChanged,
    ConfigChangedCallback? onConfigChanged,
    ClipboardUpdatedCallback? onClipboardUpdated,
    TypingMemoryUpdatedCallback? onTypingMemoryUpdated,
  });

  Future<bool> commitText(String text, {int newCursorPosition = 1});
  Future<void> setComposingText(String text, {int newCursorPosition = 1});
  Future<void> finishComposingText();
  Future<void> deleteSurroundingText({int beforeLength = 1, int afterLength = 0});
  Future<void> performEnterAction();
  Future<void> moveCursor(int delta);
  Future<void> contextMenuAction(String action);
  Future<void> hideKeyboard();
  Future<void> showInputMethodPicker();
  Future<void> switchToNextInputMethod();
  Future<void> keyFeedback(ImeFeedbackType type);
  Future<void> hapticFeedback();
  Future<void> updateKeyboardHeight(double heightDp);
  Future<void> updateSystemBarColor(int colorArgb, {required bool isDark});
  Future<ImeSettings> getSettings();
  Future<ImeSettings> saveSettings(ImeSettings settings);
  Future<ClipboardSnapshot> getClipboardData();
  Future<ClipboardSnapshot> deleteClipboardItem(String id);
  Future<ClipboardSnapshot> togglePinClipboardItem(String id);
  Future<ClipboardSnapshot> clearClipboardHistory();
  Future<ClipboardSnapshot> addPhrase(String text);
  Future<ClipboardSnapshot> deletePhrase(String id);
  Future<ClipboardSnapshot> togglePinPhrase(String id);
  Future<TypingMemorySnapshot> getTypingMemory();
  Future<void> recordTypingSelection({
    required String pinyinKey,
    required String text,
    bool isUserPhrase = false,
    String? previousText,
    int? timestampMs,
  });
  Future<void> recordRecentEmoji(String emoji);
  Future<TypingMemorySnapshot> deleteTypingMemoryEntry({
    required String pinyinKey,
    required String text,
  });
  Future<TypingMemorySnapshot> clearTypingMemory();
  Future<void> openSettings();
}

class MethodChannelImeBridge implements ImeBridge {
  MethodChannelImeBridge({
    MethodChannel? channel,
  }) : _channel = channel ?? const MethodChannel('android_ime_flutter/ime') {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  final MethodChannel _channel;
  int? _sessionId;

  StartInputCallback? _onStartInput;
  StartInputViewCallback? _onStartInputView;
  VoidCallback? _onFinishInputView;
  VoidCallback? _onSelectionReset;
  SettingsChangedCallback? _onSettingsChanged;
  ConfigChangedCallback? _onConfigChanged;
  ClipboardUpdatedCallback? _onClipboardUpdated;
  TypingMemoryUpdatedCallback? _onTypingMemoryUpdated;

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
    _onStartInput = onStartInput;
    _onStartInputView = onStartInputView;
    _onFinishInputView = onFinishInputView;
    _onSelectionReset = onSelectionReset;
    _onSettingsChanged = onSettingsChanged;
    _onConfigChanged = onConfigChanged;
    _onClipboardUpdated = onClipboardUpdated;
    _onTypingMemoryUpdated = onTypingMemoryUpdated;
  }

  Future<Object?> _handleMethodCall(MethodCall call) async {
    final args = call.arguments as Map<Object?, Object?>?;
    if (call.method == 'onStartInput' || call.method == 'onStartInputView') {
      _sessionId = args?['sessionId'] as int?;
    } else if (call.method == 'onFinishInputView') {
      _sessionId = null;
    }
    switch (call.method) {
      case 'onStartInput':
        _onStartInput?.call(EditorState.fromMap(args));
      case 'onStartInputView':
        final editor = EditorState.fromMap(args);
        final settings =
            ImeSettings.fromMap(args?['settings'] as Map<Object?, Object?>?);
        final isDark = (args?['isDarkTheme'] as bool?) ?? false;
        final isLandscape = (args?['isLandscape'] as bool?) ?? false;
        _onStartInputView?.call(editor, settings, isDark, isLandscape);
        final clipboardMap = args?['clipboard'] as Map<Object?, Object?>?;
        if (clipboardMap != null) {
          _onClipboardUpdated?.call(ClipboardSnapshot.fromMap(clipboardMap));
        }
      case 'onFinishInputView':
        _onFinishInputView?.call();
      case 'onSelectionReset':
        _onSelectionReset?.call();
      case 'onSettingsChanged':
        _onSettingsChanged?.call(ImeSettings.fromMap(args));
      case 'onConfigChanged':
        final isDark = (args?['isDarkTheme'] as bool?) ?? false;
        final isLandscape = (args?['isLandscape'] as bool?) ?? false;
        _onConfigChanged?.call(isDark, isLandscape);
      case 'onClipboardUpdated':
        _onClipboardUpdated?.call(ClipboardSnapshot.fromMap(args));
      case 'onTypingMemoryUpdated':
        _onTypingMemoryUpdated?.call(TypingMemorySnapshot.fromMap(args));
    }
    return null;
  }

  @override
  Future<bool> commitText(String text, {int newCursorPosition = 1}) async {
    try {
      return await _channel.invokeMethod<bool>('commitText', {
        'sessionId': _sessionId,
        'text': text,
        'newCursorPosition': newCursorPosition,
      }) ?? false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> setComposingText(String text, {int newCursorPosition = 1}) {
    return _channel.invokeMethod<void>('setComposingText', {
      'sessionId': _sessionId,
      'text': text,
      'newCursorPosition': newCursorPosition,
    });
  }

  @override
  Future<void> finishComposingText() {
    return _channel.invokeMethod<void>('finishComposingText', {'sessionId': _sessionId});
  }

  @override
  Future<void> deleteSurroundingText({
    int beforeLength = 1,
    int afterLength = 0,
  }) {
    return _channel.invokeMethod<void>('deleteSurroundingText', {
      'sessionId': _sessionId,
      'beforeLength': beforeLength,
      'afterLength': afterLength,
    });
  }

  @override
  Future<void> performEnterAction() {
    return _channel.invokeMethod<void>('performEnterAction', {'sessionId': _sessionId});
  }

  @override
  Future<void> moveCursor(int delta) {
    return _channel.invokeMethod<void>('moveCursor', {'delta': delta, 'sessionId': _sessionId});
  }

  @override
  Future<void> contextMenuAction(String action) {
    return _channel.invokeMethod<void>('contextMenuAction', {'action': action, 'sessionId': _sessionId});
  }

  @override
  Future<void> hideKeyboard() {
    return _channel.invokeMethod<void>('hideKeyboard');
  }

  @override
  Future<void> showInputMethodPicker() {
    return _channel.invokeMethod<void>('showInputMethodPicker');
  }

  @override
  Future<void> switchToNextInputMethod() {
    return _channel.invokeMethod<void>('switchToNextInputMethod');
  }

  @override
  Future<void> keyFeedback(ImeFeedbackType type) {
    return _channel.invokeMethod<void>('keyFeedback', {'type': type.id});
  }

  @override
  Future<void> hapticFeedback() {
    return keyFeedback(ImeFeedbackType.standard);
  }

  @override
  Future<void> updateKeyboardHeight(double heightDp) {
    return _channel.invokeMethod<void>('updateKeyboardHeight', {
      'heightDp': heightDp,
    });
  }

  @override
  Future<void> updateSystemBarColor(int colorArgb, {required bool isDark}) {
    return _channel.invokeMethod<void>('updateSystemBarColor', {
      'color': colorArgb,
      'isDark': isDark,
    });
  }

  @override
  Future<ImeSettings> getSettings() async {
    final map = await _channel.invokeMapMethod<Object?, Object?>('getSettings');
    return ImeSettings.fromMap(map);
  }

  @override
  Future<ImeSettings> saveSettings(ImeSettings settings) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      'saveSettings',
      settings.toMap(),
    );
    return ImeSettings.fromMap(map);
  }

  @override
  Future<ClipboardSnapshot> getClipboardData() async {
    final map =
        await _channel.invokeMapMethod<Object?, Object?>('getClipboardData');
    return ClipboardSnapshot.fromMap(map);
  }

  @override
  Future<ClipboardSnapshot> deleteClipboardItem(String id) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      'deleteClipboardItem',
      {'id': id},
    );
    return ClipboardSnapshot.fromMap(map);
  }

  @override
  Future<ClipboardSnapshot> togglePinClipboardItem(String id) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      'togglePinClipboardItem',
      {'id': id},
    );
    return ClipboardSnapshot.fromMap(map);
  }

  @override
  Future<ClipboardSnapshot> clearClipboardHistory() async {
    final map = await _channel
        .invokeMapMethod<Object?, Object?>('clearClipboardHistory');
    return ClipboardSnapshot.fromMap(map);
  }

  @override
  Future<ClipboardSnapshot> addPhrase(String text) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      'addPhrase',
      {'text': text},
    );
    return ClipboardSnapshot.fromMap(map);
  }

  @override
  Future<ClipboardSnapshot> deletePhrase(String id) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      'deletePhrase',
      {'id': id},
    );
    return ClipboardSnapshot.fromMap(map);
  }

  @override
  Future<ClipboardSnapshot> togglePinPhrase(String id) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      'togglePinPhrase',
      {'id': id},
    );
    return ClipboardSnapshot.fromMap(map);
  }

  @override
  Future<TypingMemorySnapshot> getTypingMemory() async {
    final map =
        await _channel.invokeMapMethod<Object?, Object?>('getTypingMemory');
    return TypingMemorySnapshot.fromMap(map);
  }

  @override
  Future<void> recordTypingSelection({
    required String pinyinKey,
    required String text,
    bool isUserPhrase = false,
    String? previousText,
    int? timestampMs,
  }) {
    return _channel.invokeMethod<void>('recordTypingSelection', {
      'sessionId': _sessionId,
      'pinyinKey': pinyinKey,
      'text': text,
      'isUserPhrase': isUserPhrase,
      'previousText': ?previousText,
      'timestampMs': ?timestampMs,
    });
  }

  @override
  Future<void> recordRecentEmoji(String emoji) {
    return _channel.invokeMethod<void>('recordRecentEmoji', {'emoji': emoji, 'sessionId': _sessionId});
  }

  @override
  Future<TypingMemorySnapshot> deleteTypingMemoryEntry({
    required String pinyinKey,
    required String text,
  }) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      'deleteTypingMemoryEntry',
      {
        'pinyinKey': pinyinKey,
        'text': text,
      },
    );
    return TypingMemorySnapshot.fromMap(map);
  }

  @override
  Future<TypingMemorySnapshot> clearTypingMemory() async {
    final map =
        await _channel.invokeMapMethod<Object?, Object?>('clearTypingMemory');
    return TypingMemorySnapshot.fromMap(map);
  }

  @override
  Future<void> openSettings() {
    return _channel.invokeMethod<void>('openSettings');
  }
}
