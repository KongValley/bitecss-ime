import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ime/ui/skin_panel.dart';
import '../shared/ime_models.dart';
import '../shared/ime_palette.dart';
import '../shared/ime_settings.dart';

abstract class CompanionAppBridge {
  Future<ImeStatus> getImeStatus();
  Future<void> openImeSettings();
  Future<void> showImePicker();
  Future<ImeSettings> getSettings();
  Future<ImeSettings> saveSettings(ImeSettings settings);

  /// Registers a callback for settings changed elsewhere, for example the
  /// 26 / 9-key switch on the keyboard. Pass `null` to unregister.
  void setSettingsChangedHandler(ValueChanged<ImeSettings>? handler);
  void setTypingMemoryUpdatedHandler(
    ValueChanged<TypingMemorySnapshot>? handler,
  );
  Future<void> previewFeedback(ImeFeedbackType type);
  Future<ClipboardSnapshot> getClipboardData();
  Future<ClipboardSnapshot> addPhrase(String text);
  Future<ClipboardSnapshot> deletePhrase(String id);
  Future<ClipboardSnapshot> togglePinPhrase(String id);
  Future<ClipboardSnapshot> deleteClipboardItem(String id);
  Future<ClipboardSnapshot> clearClipboardHistory();
  Future<TypingMemorySnapshot> getTypingMemory();
  Future<TypingMemorySnapshot> deleteTypingMemoryEntry({
    required String pinyinKey,
    required String text,
  });
  Future<TypingMemorySnapshot> clearTypingMemory();
}

class MethodChannelCompanionAppBridge implements CompanionAppBridge {
  MethodChannelCompanionAppBridge({
    MethodChannel? channel,
  }) : _channel = channel ?? const MethodChannel('android_ime_flutter/app');

  final MethodChannel _channel;

  @override
  Future<ImeStatus> getImeStatus() async {
    final map = await _channel.invokeMapMethod<Object?, Object?>('getImeStatus');
    return ImeStatus.fromMap(map);
  }

  @override
  Future<void> openImeSettings() {
    return _channel.invokeMethod<void>('openImeSettings');
  }

  @override
  Future<void> showImePicker() {
    return _channel.invokeMethod<void>('showImePicker');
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

  ValueChanged<ImeSettings>? _settingsChangedHandler;
  ValueChanged<TypingMemorySnapshot>? _typingMemoryUpdatedHandler;

  void _syncMethodCallHandler() {
    final active =
        _settingsChangedHandler != null || _typingMemoryUpdatedHandler != null;
    _channel.setMethodCallHandler(active ? _handleMethodCall : null);
  }

  @override
  void setSettingsChangedHandler(ValueChanged<ImeSettings>? handler) {
    _settingsChangedHandler = handler;
    _syncMethodCallHandler();
  }

  @override
  void setTypingMemoryUpdatedHandler(
    ValueChanged<TypingMemorySnapshot>? handler,
  ) {
    _typingMemoryUpdatedHandler = handler;
    _syncMethodCallHandler();
  }

  Future<void> _handleMethodCall(MethodCall call) async {
    final map = call.arguments as Map<Object?, Object?>?;
    switch (call.method) {
      case 'onSettingsChanged':
        _settingsChangedHandler?.call(ImeSettings.fromMap(map));
      case 'onTypingMemoryUpdated':
        _typingMemoryUpdatedHandler?.call(TypingMemorySnapshot.fromMap(map));
    }
  }

  @override
  Future<void> previewFeedback(ImeFeedbackType type) {
    return _channel.invokeMethod<void>('previewFeedback', {'type': type.id});
  }

  @override
  Future<ClipboardSnapshot> getClipboardData() async {
    final map =
        await _channel.invokeMapMethod<Object?, Object?>('getClipboardData');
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
  Future<ClipboardSnapshot> deleteClipboardItem(String id) async {
    final map = await _channel.invokeMapMethod<Object?, Object?>(
      'deleteClipboardItem',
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
  Future<TypingMemorySnapshot> getTypingMemory() async {
    final map =
        await _channel.invokeMapMethod<Object?, Object?>('getTypingMemory');
    return TypingMemorySnapshot.fromMap(map);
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
}

/// Settings app shipped next to the keyboard.
class CompanionApp extends StatelessWidget {
  const CompanionApp({
    super.key,
    this.bridge,
    this.themeMode = ThemeMode.system,
  });

  final CompanionAppBridge? bridge;
  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'bitecss-ime',
      debugShowCheckedModeBanner: false,
      theme: buildCompanionTheme(Brightness.light),
      darkTheme: buildCompanionTheme(Brightness.dark),
      themeMode: themeMode,
      home: CompanionHomePage(
        bridge: bridge ?? MethodChannelCompanionAppBridge(),
      ),
    );
  }
}

/// Theme of the settings app, built from the same [ImePalette] as the
/// keyboard: a quiet neutral backdrop, soft cards with a hairline border and
/// a single blue accent for the active state and the primary action.
ThemeData buildCompanionTheme(Brightness brightness) {
  final palette = ImePalette.of(brightness);
  final scheme = ColorScheme.fromSeed(
    seedColor: palette.accent,
    brightness: brightness,
  ).copyWith(
    primary: palette.accent,
    onPrimary: palette.onAccent,
    primaryContainer: palette.accentSoft,
    onPrimaryContainer: palette.onAccentSoft,
    surface: palette.surface,
    onSurface: palette.text,
    onSurfaceVariant: palette.textSecondary,
    error: palette.danger,
    outlineVariant: palette.textSecondary.withValues(alpha: 0.22),
  );
  final fieldRadius = BorderRadius.circular(14);

  // Button labels derive from the theme's own `labelLarge` so they keep its
  // font family and metrics instead of replacing them.
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
  );
  final buttonTextStyle =
      base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600);

  return base.copyWith(
    scaffoldBackgroundColor: palette.backdrop,
    dividerTheme: DividerThemeData(
      color: palette.border,
      thickness: 1,
      space: 1,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: palette.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: palette.border, width: 0.8),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.onAccent
            : palette.surface,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.accent
            : palette.surfaceMuted,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : palette.textSecondary.withValues(alpha: 0.35),
      ),
      trackOutlineWidth: const WidgetStatePropertyAll(1),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surfaceMuted,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      labelStyle: TextStyle(color: palette.textSecondary, fontSize: 14),
      floatingLabelStyle: TextStyle(
        color: palette.accent,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: TextStyle(
        color: palette.textSecondary.withValues(alpha: 0.75),
        fontSize: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: palette.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: BorderSide(color: palette.danger, width: 1.2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.accent,
        foregroundColor: palette.onAccent,
        disabledBackgroundColor: palette.surfaceMuted,
        disabledForegroundColor: palette.textSecondary.withValues(alpha: 0.55),
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: buttonTextStyle,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: palette.accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: buttonTextStyle,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

class CompanionHomePage extends StatefulWidget {
  const CompanionHomePage({
    super.key,
    required this.bridge,
  });

  final CompanionAppBridge bridge;

  @override
  State<CompanionHomePage> createState() => _CompanionHomePageState();
}

class _CompanionHomePageState extends State<CompanionHomePage>
    with WidgetsBindingObserver {
  ImeStatus _status = const ImeStatus();
  ImeSettings _settings = const ImeSettings();
  ClipboardSnapshot _clipboard = const ClipboardSnapshot();
  TypingMemorySnapshot _typingMemory = const TypingMemorySnapshot();
  bool _loading = true;
  bool _clipboardUnavailable = false;
  bool _memoryUnavailable = false;
  bool _showHistory = false;
  bool _showUserPhrasesOnly = false;

  final TextEditingController _generalController = TextEditingController();
  final TextEditingController _multilineController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _numberController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _phraseInputController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.bridge.setSettingsChangedHandler(_onSettingsChanged);
    widget.bridge.setTypingMemoryUpdatedHandler(_onTypingMemoryUpdated);
    unawaited(_refreshAll());
  }

  @override
  void dispose() {
    widget.bridge.setSettingsChangedHandler(null);
    widget.bridge.setTypingMemoryUpdatedHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    _generalController.dispose();
    _multilineController.dispose();
    _searchController.dispose();
    _numberController.dispose();
    _passwordController.dispose();
    _phraseInputController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshStatus());
      unawaited(_refreshSettings());
      unawaited(_refreshClipboard());
      unawaited(_refreshTypingMemory());
    }
  }

  Future<void> _refreshAll({bool showSpinner = false}) async {
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
      });
    }
    await Future.wait([
      _refreshStatus(),
      _refreshSettings(),
      _refreshClipboard(),
      _refreshTypingMemory(),
    ]);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _refreshStatus() async {
    try {
      final status = await widget.bridge.getImeStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
      });
    } catch (_) {
      // Ignore outside Android.
    }
  }

  Future<void> _refreshSettings() async {
    try {
      final settings = await widget.bridge.getSettings();
      if (!mounted) return;
      setState(() {
        _settings = settings;
      });
    } catch (_) {
      // Ignore outside Android.
    }
  }

  Future<void> _refreshClipboard() async {
    try {
      final data = await widget.bridge.getClipboardData();
      if (!mounted) return;
      setState(() {
        _clipboardUnavailable = false;
        _clipboard = data;
      });
    } catch (_) {
      if (mounted) setState(() => _clipboardUnavailable = true);
    }
  }

  Future<void> _refreshTypingMemory() async {
    try {
      final data = await widget.bridge.getTypingMemory();
      if (!mounted) return;
      _onTypingMemoryUpdated(data);
    } catch (_) {
      if (mounted) setState(() => _memoryUnavailable = true);
    }
  }

  Future<void> _mutateTypingMemory(
    Future<TypingMemorySnapshot> Function() action, {
    String? snackMessage,
  }) async {
    try {
      final next = await action();
      if (!mounted) return;
      _onTypingMemoryUpdated(next);
      if (snackMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(snackMessage)),
        );
      }
    } catch (_) {
      _showStorageError();
    }
  }

  void _showStorageError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('本地数据暂时不可用，请稍后重试')),
    );
  }

  void _onTypingMemoryUpdated(TypingMemorySnapshot next) {
    if (!mounted) return;
    setState(() {
      _memoryUnavailable = false;
      _typingMemory = next;
    });
  }

  Future<bool> _mutateClipboard(
    Future<ClipboardSnapshot> Function() action,
  ) async {
    try {
      final next = await action();
      if (!mounted) return false;
      setState(() {
        _clipboardUnavailable = false;
        _clipboard = next;
      });
      return true;
    } catch (_) {
      _showStorageError();
      return false;
    }
  }

  Future<void> _addPhraseFromInput() async {
    final text = _phraseInputController.text.trim();
    if (text.isEmpty) return;
    final saved = await _mutateClipboard(() => widget.bridge.addPhrase(text));
    if (mounted && saved && _phraseInputController.text.trim() == text) {
      _phraseInputController.clear();
    }
  }

  Future<void> _updateSettings(
    ImeSettings next, {
    ImeFeedbackType? previewType,
  }) async {
    final previous = _settings;
    setState(() {
      _settings = next;
    });
    try {
      final saved = await widget.bridge.saveSettings(next);
      if (!mounted) return;
      setState(() {
        _settings = saved;
      });
      if (saved.expireClipboard && saved.expireClipboard != previous.expireClipboard) {
        await _refreshClipboard();
      }
      if (previewType != null) {
        unawaited(widget.bridge.previewFeedback(previewType));
      }
    } catch (_) {
      if (mounted) setState(() => _settings = previous);
      _showStorageError();
    }
  }

  /// Settings changed on the keyboard side (for example the 26 / 9-key
  /// switch). Only the local copy is updated; nothing is saved back.
  void _onSettingsChanged(ImeSettings next) {
    if (!mounted) return;
    setState(() {
      _settings = next;
    });
  }

  void _clearSandbox() {
    _generalController.clear();
    _multilineController.clear();
    _searchController.clear();
    _numberController.clear();
    _passwordController.clear();
  }

  ButtonStyle _tonalStyle(ImePalette palette) {
    return FilledButton.styleFrom(
      backgroundColor: palette.accentSoft,
      foregroundColor: palette.onAccentSoft,
      disabledBackgroundColor: palette.surfaceMuted,
      disabledForegroundColor: palette.textSecondary.withValues(alpha: 0.55),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = ImePalette.of(Theme.of(context).brightness);
    return Scaffold(
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
            children: [
              _buildHeader(palette),
              const SizedBox(height: 16),
              _buildStatusCard(palette),
              const SizedBox(height: 22),
              _buildLayoutSection(palette),
              const SizedBox(height: 22),
              _buildAppearanceSection(palette),
              const SizedBox(height: 22),
              _buildPrivacyGuardSection(palette),
              const SizedBox(height: 22),
              _buildTypingMemorySection(palette),
              const SizedBox(height: 22),
              _buildFeedbackSection(palette),
              const SizedBox(height: 22),
              _buildClipboardSection(palette),
              const SizedBox(height: 22),
              _buildSandboxSection(palette),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ImePalette palette) {
    final ready = _status.isEnabled && _status.isSelected;
    final subtitle = ready
        ? '已启用，并设为当前输入法'
        : (_status.isEnabled ? '已启用，还差最后一步' : '尚未启用，按下方两步完成设置');
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.accent, palette.accentPressed],
            ),
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: palette.accent.withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Icon(
            Icons.keyboard_alt_rounded,
            color: palette.onAccent,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'bitecss-ime',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _IconAction(
          icon: Icons.refresh_rounded,
          tooltip: '刷新状态',
          onTap: () => _refreshAll(showSpinner: true),
          palette: palette,
        ),
      ],
    );
  }

  Widget _buildStatusCard(ImePalette palette) {
    final ready = _status.isEnabled && _status.isSelected;
    return _SurfaceCard(
      key: const ValueKey('section_status'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _StatusBadge(ready: ready, palette: palette),
              const Spacer(),
              if (_loading)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: palette.accent,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (ready)
            Text(
              '键盘随时可用。下方可调整布局、皮肤、主题与反馈；布局和皮肤也能在键盘工具栏直接切换。',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.5,
                color: palette.textSecondary,
              ),
            )
          else ...[
            _StepRow(
              index: 1,
              done: _status.isEnabled,
              title: '在系统设置中开启“bitecss-ime”',
              palette: palette,
            ),
            const SizedBox(height: 10),
            _StepRow(
              index: 2,
              done: _status.isSelected,
              title: '切换为当前系统默认输入法',
              palette: palette,
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: _tonalStyle(palette),
                  onPressed: () => widget.bridge.openImeSettings(),
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: const Text('系统设置'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  onPressed: _status.isEnabled
                      ? () => widget.bridge.showImePicker()
                      : null,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: const Text('选择输入法'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLayoutSection(ImePalette palette) {
    return _Section(
      key: const ValueKey('section_layout'),
      title: '键盘布局',
      caption: '9 键用于中文拼音，英文始终使用 26 键。也可以在键盘工具栏直接切换，选择会被记住。',
      child: Row(
        children: [
          for (final mode in ImeLayoutMode.values) ...[
            if (mode != ImeLayoutMode.values.first) const SizedBox(width: 12),
            Expanded(
              child: _LayoutOption(
                key: ValueKey('layout_${mode.id}'),
                mode: mode,
                selected: _settings.layoutMode == mode,
                palette: palette,
                onTap: () => _updateSettings(
                  _settings.copyWith(layoutMode: mode),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAppearanceSection(ImePalette palette) {
    final previewDark = switch (_settings.themeMode) {
      ImeThemeMode.dark => true,
      ImeThemeMode.light => false,
      ImeThemeMode.system => Theme.of(context).brightness == Brightness.dark,
    };
    return _Section(
      key: const ValueKey('section_appearance'),
      title: '外观与输入',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FieldLabel('键盘皮肤'),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final skin in ImeSkin.values) ...[
                if (skin != ImeSkin.values.first) const SizedBox(width: 12),
                Expanded(
                  child: _SkinOption(
                    key: ValueKey('skin_${skin.id}'),
                    skin: skin,
                    selected: _settings.skin == skin,
                    previewDark: previewDark,
                    palette: palette,
                    onTap: () => _updateSettings(
                      _settings.copyWith(skin: skin),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          const _FieldLabel('键盘主题'),
          const SizedBox(height: 8),
          _ImeSegmented<ImeThemeMode>(
            name: 'theme',
            values: ImeThemeMode.values,
            selected: _settings.themeMode,
            labelOf: (mode) => mode.label,
            keyOf: (mode) => mode.id,
            onChanged: (mode) => _updateSettings(
              _settings.copyWith(themeMode: mode),
            ),
          ),
          const SizedBox(height: 16),
          const _FieldLabel('键盘高度'),
          const SizedBox(height: 8),
          _ImeSegmented<ImeHeightMode>(
            name: 'height',
            values: ImeHeightMode.values,
            selected: _settings.heightMode,
            labelOf: (mode) => mode.label,
            keyOf: (mode) => mode.id,
            onChanged: (mode) => _updateSettings(
              _settings.copyWith(heightMode: mode),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const _FieldLabel('竖屏微调'),
              Expanded(
                child: Slider(
                  key: const ValueKey('height_offset'),
                  min: -24,
                  max: 36,
                  divisions: 10,
                  value: _settings.heightOffset.toDouble(),
                  onChanged: (value) => setState(() {
                    _settings = _settings.copyWith(heightOffset: value.round());
                  }),
                  onChangeEnd: (value) => _updateSettings(
                    _settings.copyWith(heightOffset: value.round()),
                  ),
                ),
              ),
              Text('${_settings.heightOffset > 0 ? '+' : ''}${_settings.heightOffset} dp'),
            ],
          ),
          const SizedBox(height: 12),
          const _FieldLabel('竖屏单手模式'),
          const SizedBox(height: 8),
          _ImeSegmented<ImeHandMode>(
            name: 'hand',
            values: ImeHandMode.values,
            selected: _settings.handMode,
            labelOf: (mode) => mode.label,
            keyOf: (mode) => mode.name,
            onChanged: (mode) => _updateSettings(_settings.copyWith(handMode: mode)),
          ),
          const SizedBox(height: 12),
          _SwitchRow(
            name: 'number_row',
            title: '独立数字行',
            subtitle: '竖屏时显示数字行。26 键首行上滑也可输入数字',
            value: _settings.numberRow,
            onChanged: (value) => _updateSettings(_settings.copyWith(numberRow: value)),
          ),
          const SizedBox(height: 16),
          const _FieldLabel('默认输入模式'),
          const SizedBox(height: 8),
          _ImeSegmented<ImeLanguage>(
            name: 'language',
            values: ImeLanguage.values,
            selected: _settings.defaultLanguage,
            labelOf: (lang) => lang.label,
            keyOf: (lang) => lang.id,
            onChanged: (lang) => _updateSettings(
              _settings.copyWith(defaultLanguage: lang),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyGuardSection(ImePalette palette) {
    return _Section(
      key: const ValueKey('section_privacy_guard'),
      title: '隐私与防窃取防护',
      caption: '拼音在本机处理，发布版不申请网络权限。词频和剪贴板通过 Android Keystore 加密保存。密码框和无痕模式会暂停学习与按键预览。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _SecurityPill(
                icon: kReleaseMode ? Icons.wifi_off_rounded : Icons.build_outlined,
                label: kReleaseMode ? '零网络权限' : '调试用网络权限',
                palette: palette,
              ),
              _SecurityPill(
                icon: Icons.enhanced_encryption_outlined,
                label: 'AES-256 加密',
                palette: palette,
              ),
              _SecurityPill(
                icon: Icons.cloud_off_rounded,
                label: '禁用云备份',
                palette: palette,
              ),
              _SecurityPill(
                icon: Icons.shield_outlined,
                label: '防触摸劫持',
                palette: palette,
              ),
            ],
          ),
          const SizedBox(height: 10),
          const _Hairline(),
          _SwitchRow(
            name: 'hide_composing',
            title: '防应用窃取未上屏草稿',
            subtitle: '未确认拼音仅留在键盘候选栏，不向目标应用发送预编辑内容',
            value: _settings.hideComposingText,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(hideComposingText: value),
            ),
          ),
          const _Hairline(),
          _SwitchRow(
            name: 'secure_window',
            title: '防截屏录屏与悬浮窗覆盖',
            subtitle: '启用 FLAG_SECURE 并隐藏其他应用悬浮窗，防止窃屏与覆盖监听',
            value: _settings.secureWindowEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(secureWindowEnabled: value),
            ),
          ),
          const _Hairline(),
          _SwitchRow(
            name: 'block_accessibility',
            title: '阻止无障碍服务读取键盘',
            subtitle: '屏蔽第三方无障碍监听按键与候选词（使用读屏时可关闭）',
            value: _settings.blockAccessibilityScrape,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(blockAccessibilityScrape: value),
            ),
          ),
          const _Hairline(),
          _SwitchRow(
            name: 'incognito',
            title: '全局无痕输入模式',
            subtitle: '暂停学习和剪贴板记录，隐藏个人候选、最近表情和按键预览',
            value: _settings.incognitoMode,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(incognitoMode: value),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingMemorySection(ImePalette palette) {
    final allEntries = _typingMemory.entries;
    final visibleEntries = (_showUserPhrasesOnly
            ? allEntries.where((entry) => entry.isUserPhrase)
            : allEntries)
        .take(12)
        .toList();

    return _Section(
      key: const ValueKey('section_typing_memory'),
      title: '打字偏好记忆',
      caption: '偏好仅保存在本机。长按已学习的候选词可以删除记忆，内置词仍可使用。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SwitchRow(
            name: 'typing_memory',
            title: '智能记忆打字偏好',
            subtitle: '自动记住高频候选词、连续自造词、上下文联想与常用表情',
            value: _settings.typingMemoryEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(typingMemoryEnabled: value),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MemoryStatTile(
                  label: '记忆词条',
                  value: '${allEntries.length}',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MemoryStatTile(
                  label: '自造词',
                  value: '${_typingMemory.userPhraseCount}',
                  palette: palette,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MemoryStatTile(
                  label: '联想词对',
                  value: '${_typingMemory.bigrams.length}',
                  palette: palette,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _ImeSegmented<bool>(
            name: 'memory',
            values: const [false, true],
            selected: _showUserPhrasesOnly,
            labelOf: (phrasesOnly) => phrasesOnly
                ? '自造词 ${_typingMemory.userPhraseCount}'
                : '高频词 ${allEntries.length}',
            keyOf: (phrasesOnly) => phrasesOnly ? 'phrases' : 'all',
            onChanged: (phrasesOnly) {
              setState(() {
                _showUserPhrasesOnly = phrasesOnly;
              });
            },
          ),
          const SizedBox(height: 10),
          if (_memoryUnavailable)
            TextButton(
              onPressed: _refreshTypingMemory,
              child: const Text('无法读取打字记忆，点按重试'),
            )
          else if (visibleEntries.isEmpty)
            _EmptyHint(
              _showUserPhrasesOnly
                  ? '还没有自造词，连续选字组成新词后会自动记住'
                  : '还没有打字偏好记录，正常输入选词后会自动学习',
            )
          else
            for (final entry in visibleEntries)
              _MemoryEntryRow(
                key: ValueKey('memory_entry_${entry.id}'),
                entry: entry,
                palette: palette,
                onDelete: () => _mutateTypingMemory(
                  () => widget.bridge.deleteTypingMemoryEntry(
                    pinyinKey: entry.pinyinKey,
                    text: entry.text,
                  ),
                ),
              ),
          if (!_memoryUnavailable && !_typingMemory.isEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const ValueKey('memory_clear_all'),
                onPressed: () => _mutateTypingMemory(
                  widget.bridge.clearTypingMemory,
                  snackMessage: '已清空打字偏好记忆',
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('清空记忆数据'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFeedbackSection(ImePalette palette) {
    return _Section(
      key: const ValueKey('section_feedback'),
      title: '反馈与动效',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SwitchRow(
            name: 'haptic',
            title: '按键震动反馈',
            subtitle: '按下即触发差异化触觉反馈',
            value: _settings.hapticEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(hapticEnabled: value),
              previewType: value ? ImeFeedbackType.standard : null,
            ),
          ),
          if (_settings.hapticEnabled) ...[
            const SizedBox(height: 6),
            const _FieldLabel('震动强度'),
            const SizedBox(height: 8),
            _ImeSegmented<ImeHapticStrength>(
              name: 'haptic',
              values: ImeHapticStrength.values,
              selected: _settings.hapticStrength,
              labelOf: (level) => level.label,
              keyOf: (level) => level.id,
              onChanged: (level) => _updateSettings(
                _settings.copyWith(hapticStrength: level),
                previewType: ImeFeedbackType.standard,
              ),
            ),
            const SizedBox(height: 10),
          ],
          const _Hairline(),
          _SwitchRow(
            name: 'sound',
            title: '按键声音反馈',
            subtitle: '使用系统按键音，区分字符、删除、空格与回车',
            value: _settings.soundEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(soundEnabled: value),
              previewType: value ? ImeFeedbackType.standard : null,
            ),
          ),
          const _Hairline(),
          _SwitchRow(
            name: 'animation',
            title: '按键按压动效',
            subtitle: '触点光晕波纹、键帽弹性下沉与气泡动画',
            value: _settings.keyAnimationEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(keyAnimationEnabled: value),
            ),
          ),
          const _Hairline(),
          _SwitchRow(
            name: 'preview',
            title: '按键放大预览气泡',
            subtitle: '长按预览备选字符，九宫格可左右滑动选择大小写字母或数字',
            value: _settings.keyPreviewEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(keyPreviewEnabled: value),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClipboardSection(ImePalette palette) {
    final phrases = _clipboard.phrases;
    final clips = _clipboard.clipboardItems;
    return _Section(
      key: const ValueKey('section_clipboard'),
      title: '剪贴板与常用语',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SwitchRow(
            name: 'clipboard',
            title: '自动记录剪贴板历史',
            subtitle: '仅记录新复制的文本，跳过疑似验证码、密钥和超长内容',
            value: _settings.clipboardEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(clipboardEnabled: value),
            ),
          ),
          const _Hairline(),
          _SwitchRow(
            name: 'expire_clipboard',
            title: '自动清理剪贴板',
            subtitle: '开启后，读取时删除超过 24 小时的未置顶记录，保留常用语',
            value: _settings.expireClipboard,
            onChanged: (value) => _updateSettings(_settings.copyWith(expireClipboard: value)),
          ),
          const _Hairline(),
          _SwitchRow(
            name: 'bottom_clipboard_bar',
            title: '底部双侧剪贴板',
            subtitle: '开启后可从键盘底部左侧或右侧打开剪贴板',
            value: _settings.bottomClipboardBarEnabled,
            onChanged: (value) => _updateSettings(
              _settings.copyWith(bottomClipboardBarEnabled: value),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _phraseInputController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addPhraseFromInput(),
                  decoration: const InputDecoration(
                    hintText: '添加常用语，如地址或回复',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _addPhraseFromInput,
                child: const Text('添加'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _ImeSegmented<bool>(
            name: 'clip',
            values: const [false, true],
            selected: _showHistory,
            labelOf: (history) =>
                history ? '剪贴板 ${clips.length}' : '常用语 ${phrases.length}',
            keyOf: (history) => history ? 'history' : 'phrases',
            onChanged: (history) {
              setState(() {
                _showHistory = history;
              });
            },
          ),
          const SizedBox(height: 10),
          if (_clipboardUnavailable)
            TextButton(
              onPressed: _refreshClipboard,
              child: const Text('无法读取剪贴板和常用语，点按重试'),
            )
          else if (_showHistory) ...[
            if (clips.isEmpty)
              const _EmptyHint('暂无剪贴板记录')
            else ...[
              for (final clip in clips)
                _ItemRow(
                  key: ValueKey('clip_${clip.id}'),
                  icon: clip.isUrl ? Icons.link_rounded : Icons.notes_rounded,
                  text: clip.text,
                  palette: palette,
                  actions: [
                    _MiniIconButton(
                      key: ValueKey('clip_delete_${clip.id}'),
                      icon: Icons.delete_outline_rounded,
                      tooltip: '删除',
                      color: palette.danger,
                      onTap: () => _mutateClipboard(
                        () => widget.bridge.deleteClipboardItem(clip.id),
                      ),
                    ),
                  ],
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: clips.any((clip) => !clip.pinned)
                      ? () => _mutateClipboard(widget.bridge.clearClipboardHistory)
                      : null,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: Text(clips.any((clip) => clip.pinned)
                      ? '清除未置顶记录'
                      : '清除历史'),
                ),
              ),
            ],
          ] else ...[
            if (phrases.isEmpty)
              const _EmptyHint('还没有常用语，在上方添加常用回复、地址或链接')
            else
              for (final phrase in phrases)
                _ItemRow(
                  key: ValueKey('phrase_${phrase.id}'),
                  icon: phrase.pinned
                      ? Icons.push_pin_rounded
                      : Icons.chat_bubble_outline_rounded,
                  iconColor:
                      phrase.pinned ? palette.accent : palette.textSecondary,
                  text: phrase.text,
                  palette: palette,
                  actions: [
                    _MiniIconButton(
                      key: ValueKey('phrase_pin_${phrase.id}'),
                      icon: phrase.pinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      tooltip: phrase.pinned ? '取消置顶' : '置顶',
                      color: phrase.pinned
                          ? palette.accent
                          : palette.textSecondary,
                      onTap: () => _mutateClipboard(
                        () => widget.bridge.togglePinPhrase(phrase.id),
                      ),
                    ),
                    _MiniIconButton(
                      key: ValueKey('phrase_delete_${phrase.id}'),
                      icon: Icons.delete_outline_rounded,
                      tooltip: '删除',
                      color: palette.danger,
                      onTap: () => _mutateClipboard(
                        () => widget.bridge.deletePhrase(phrase.id),
                      ),
                    ),
                  ],
                ),
          ],
        ],
      ),
    );
  }

  Widget _buildSandboxSection(ImePalette palette) {
    return _Section(
      key: const ValueKey('section_sandbox'),
      title: '输入测试区',
      caption: '在这里试用键盘：26 键、9 键、候选、剪贴板与表情面板。',
      trailing: TextButton(
        onPressed: _clearSandbox,
        child: const Text('清空'),
      ),
      child: Column(
        children: [
          TextField(
            controller: _generalController,
            decoration: const InputDecoration(
              labelText: '中英文测试框',
              hintText: '试试 nihao，或 9 键输入 64426',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _multilineController,
            maxLines: 3,
            minLines: 2,
            decoration: const InputDecoration(
              labelText: '多行文本测试框',
              hintText: '支持回车换行与空格滑动光标',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('触发搜索动作：$value')),
              );
            },
            decoration: const InputDecoration(
              labelText: '搜索动作测试',
              hintText: '键盘右下角会显示“搜索”',
              prefixIcon: Icon(Icons.search_rounded, size: 20),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _numberController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: '数字键盘',
                    hintText: '数字九宫格',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: '密码框',
                    hintText: '自动英文',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Raised card: surface colour, wide radius and a hairline border.
class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = ImePalette.of(Theme.of(context).brightness);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border, width: 0.8),
      ),
      child: child,
    );
  }
}

/// Section title, card and an optional caption underneath.
class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.title,
    required this.child,
    this.caption,
    this.trailing,
  });

  final String title;
  final String? caption;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = ImePalette.of(Theme.of(context).brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: palette.text,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
        _SurfaceCard(child: child),
        if (caption != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              caption!,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: palette.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = ImePalette.of(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: palette.textSecondary,
        ),
      ),
    );
  }
}

/// Single-choice control: a muted track with an accent pill on the active
/// option, matching the keyboard's chips.
class _ImeSegmented<T> extends StatelessWidget {
  const _ImeSegmented({
    required this.name,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.keyOf,
    required this.onChanged,
  });

  final String name;
  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final String Function(T value) keyOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = ImePalette.of(Theme.of(context).brightness);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final value in values)
            Expanded(
              child: _SegmentTile(
                key: ValueKey('seg_${name}_${keyOf(value)}'),
                label: labelOf(value),
                selected: value == selected,
                palette: palette,
                onTap: () => onChanged(value),
              ),
            ),
        ],
      ),
    );
  }
}

class _SegmentTile extends StatelessWidget {
  const _SegmentTile({
    super.key,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final ImePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // An animated default text style replaces the ambient one instead of
    // merging with it, so the base style has to be folded in explicitly.
    final baseStyle = DefaultTextStyle.of(context).style;
    return Semantics(
      button: true,
      selected: selected,
      child: Stack(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            height: 38,
            decoration: BoxDecoration(
              color: selected ? palette.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: palette.accent.withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: onTap,
              splashColor: selected
                  ? palette.onAccent.withValues(alpha: 0.16)
                  : palette.accent.withValues(alpha: 0.10),
              child: SizedBox(
                height: 38,
                child: Center(
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    style: baseStyle.merge(
                      TextStyle(
                        fontSize: 13.5,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected
                            ? palette.onAccent
                            : palette.textSecondary,
                      ),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.name,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String name;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = ImePalette.of(Theme.of(context).brightness);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('switch_$name'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: palette.text,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Divider(height: 1),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.done,
    required this.title,
    required this.palette,
  });

  final int index;
  final bool done;
  final String title;
  final ImePalette palette;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: done ? palette.success : palette.surfaceMuted,
            shape: BoxShape.circle,
          ),
          child: done
              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
              : Center(
                  child: Text(
                    '$index',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: done ? palette.textSecondary : palette.text,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.ready, required this.palette});

  final bool ready;
  final ImePalette palette;

  @override
  Widget build(BuildContext context) {
    final color = ready ? palette.success : palette.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            ready ? '已就绪' : '待启用',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Skin choice card with a live mini keyboard preview.
class _SkinOption extends StatelessWidget {
  const _SkinOption({
    super.key,
    required this.skin,
    required this.selected,
    required this.previewDark,
    required this.palette,
    required this.onTap,
  });

  final ImeSkin skin;
  final bool selected;
  final bool previewDark;
  final ImePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${skin.label} ${skin.subtitle}',
      child: Material(
        color: selected
            ? palette.accentSoft.withValues(alpha: 0.6)
            : palette.surfaceMuted.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? palette.accent : palette.border,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              children: [
                SizedBox(
                  height: 62,
                  child: Center(
                    child: MiniSkinPreview(
                      skin: skin,
                      isDark: previewDark,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        skin.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color:
                              selected ? palette.onAccentSoft : palette.text,
                        ),
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: 5),
                      Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: palette.accent,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  skin.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.textSecondary,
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

/// Layout choice: a mini keyboard drawing with the active one outlined in
/// the accent colour.
class _LayoutOption extends StatelessWidget {
  const _LayoutOption({
    super.key,
    required this.mode,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final ImeLayoutMode mode;
  final bool selected;
  final ImePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isNineKey = mode == ImeLayoutMode.nineKey;
    return Semantics(
      button: true,
      selected: selected,
      label: '${mode.label} ${isNineKey ? '中文拼音专用' : '中英文通用'}',
      child: Material(
        color: selected
            ? palette.accentSoft.withValues(alpha: 0.6)
            : palette.surfaceMuted.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? palette.accent : palette.border,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              children: [
                SizedBox(
                  height: 62,
                  child: Center(
                    child: isNineKey
                        ? _MiniNineKey(palette: palette)
                        : _MiniQwerty(palette: palette),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      mode.label,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color:
                            selected ? palette.onAccentSoft : palette.text,
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: 5),
                      Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: palette.accent,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  isNineKey ? '中文拼音专用' : '中英文通用',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.textSecondary,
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

class _MiniQwerty extends StatelessWidget {
  const _MiniQwerty({required this.palette});

  final ImePalette palette;

  @override
  Widget build(BuildContext context) {
    final cap = BoxDecoration(
      color: palette.surface,
      borderRadius: BorderRadius.circular(2.5),
      border: Border.all(color: palette.border, width: 0.6),
    );
    // Caps are 10 flex units wide, so a half-key indent is 5 and a 1.5-key
    // indent is 15; every row then spans the same 100 units.
    Widget keyCap() => Expanded(
          flex: 10,
          child: Container(
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 1.2),
            decoration: cap,
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [for (var i = 0; i < 10; i++) keyCap()]),
        const SizedBox(height: 4),
        Row(
          children: [
            const Spacer(flex: 5),
            for (var i = 0; i < 9; i++) keyCap(),
            const Spacer(flex: 5),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Spacer(flex: 15),
            for (var i = 0; i < 7; i++) keyCap(),
            const Spacer(flex: 15),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const Spacer(flex: 30),
            Expanded(
              flex: 40,
              child: Container(
                height: 7,
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
            ),
            const Spacer(flex: 30),
          ],
        ),
      ],
    );
  }
}

class _MiniNineKey extends StatelessWidget {
  const _MiniNineKey({required this.palette});

  final ImePalette palette;

  @override
  Widget build(BuildContext context) {
    final cap = BoxDecoration(
      color: palette.surface,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: palette.border, width: 0.6),
    );
    final functionCap = BoxDecoration(
      color: palette.textSecondary.withValues(alpha: 0.28),
      borderRadius: BorderRadius.circular(2.5),
    );
    Widget keyCap() => Expanded(
          child: Container(
            height: 13,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: cap,
          ),
        );
    Widget functionKey() => Expanded(
          child: Container(
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: functionCap,
          ),
        );
    return SizedBox(
      width: 64,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [keyCap(), keyCap(), keyCap()]),
          const SizedBox(height: 4),
          Row(children: [keyCap(), keyCap(), keyCap()]),
          const SizedBox(height: 4),
          Row(children: [keyCap(), keyCap(), keyCap()]),
          const SizedBox(height: 4),
          Row(
            children: [
              functionKey(),
              Expanded(
                flex: 2,
                child: Container(
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: palette.accent,
                    borderRadius: BorderRadius.circular(2.5),
                  ),
                ),
              ),
              functionKey(),
            ],
          ),
        ],
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.palette,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final ImePalette palette;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: palette.border, width: 0.8),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: palette.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _MiniIconButton extends StatelessWidget {
  const _MiniIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon),
      iconSize: 18,
      color: color,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.all(0),
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    super.key,
    required this.icon,
    required this.text,
    required this.palette,
    required this.actions,
    this.iconColor,
  });

  final IconData icon;
  final Color? iconColor;
  final String text;
  final ImePalette palette;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 5, 5, 5),
      decoration: BoxDecoration(
        color: palette.surfaceMuted.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor ?? palette.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14.5, color: palette.text),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

class _SecurityPill extends StatelessWidget {
  const _SecurityPill({
    required this.icon,
    required this.label,
    required this.palette,
  });

  final IconData icon;
  final String label;
  final ImePalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: palette.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: palette.success),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: palette.success,
            ),
          ),
        ],
      ),
    );
  }
}

class _MemoryStatTile extends StatelessWidget {
  const _MemoryStatTile({
    required this.label,
    required this.value,
    required this.palette,
  });

  final String label;
  final String value;
  final ImePalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surfaceMuted.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: palette.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MemoryEntryRow extends StatelessWidget {
  const _MemoryEntryRow({
    super.key,
    required this.entry,
    required this.palette,
    required this.onDelete,
  });

  final TypingMemoryEntry entry;
  final ImePalette palette;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 7, 5, 7),
      decoration: BoxDecoration(
        color: palette.surfaceMuted.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            entry.isUserPhrase
                ? Icons.auto_awesome_rounded
                : Icons.history_rounded,
            size: 18,
            color: entry.isUserPhrase ? palette.accent : palette.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: palette.text,
                        ),
                      ),
                    ),
                    if (entry.isUserPhrase) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: palette.accentSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '自造词',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: palette.onAccentSoft,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  '${entry.pinyinKey} · ${entry.count} 次',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          _MiniIconButton(
            key: ValueKey('memory_delete_${entry.id}'),
            icon: Icons.delete_outline_rounded,
            tooltip: '删除',
            color: palette.danger,
            onTap: onDelete,
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = ImePalette.of(Theme.of(context).brightness);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      decoration: BoxDecoration(
        color: palette.surfaceMuted.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          height: 1.4,
          color: palette.textSecondary,
        ),
      ),
    );
  }
}
