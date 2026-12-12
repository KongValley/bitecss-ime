import 'package:flutter/foundation.dart';

enum ImeHeightMode {
  compact('compact', '紧凑'),
  normal('normal', '标准'),
  tall('tall', '舒适');

  const ImeHeightMode(this.id, this.label);

  final String id;
  final String label;

  static ImeHeightMode fromId(String? value) {
    return ImeHeightMode.values.firstWhere(
      (mode) => mode.id == value,
      orElse: () => ImeHeightMode.normal,
    );
  }
}

enum ImeThemeMode {
  system('system', '跟随系统'),
  light('light', '浅色'),
  dark('dark', '深色');

  const ImeThemeMode(this.id, this.label);

  final String id;
  final String label;

  static ImeThemeMode fromId(String? value) {
    return ImeThemeMode.values.firstWhere(
      (mode) => mode.id == value,
      orElse: () => ImeThemeMode.system,
    );
  }
}

/// Visual skin applied to the keyboard surface.
enum ImeSkin {
  classic('classic', '极简经典', '圆润键帽 · 柔和阴影'),
  pixel('pixel', '复古像素', '8-bit 边框 · 立体键帽');

  const ImeSkin(this.id, this.label, this.subtitle);

  final String id;
  final String label;
  final String subtitle;

  static ImeSkin fromId(String? value) {
    return ImeSkin.values.firstWhere(
      (skin) => skin.id == value,
      orElse: () => ImeSkin.classic,
    );
  }
}

enum ImeLanguage {
  zh('zh', '中文拼音'),
  en('en', '英文键盘');

  const ImeLanguage(this.id, this.label);

  final String id;
  final String label;

  static ImeLanguage fromId(String? value) {
    return ImeLanguage.values.firstWhere(
      (lang) => lang.id == value,
      orElse: () => ImeLanguage.zh,
    );
  }
}

/// Pinyin board used in Chinese mode.
enum ImeLayoutMode {
  qwerty('qwerty', '26 键'),
  nineKey('nineKey', '9 键');

  const ImeLayoutMode(this.id, this.label);

  final String id;
  final String label;

  static ImeLayoutMode fromId(String? value) {
    return ImeLayoutMode.values.firstWhere(
      (mode) => mode.id == value,
      orElse: () => ImeLayoutMode.qwerty,
    );
  }
}

enum ImeHapticStrength {
  light('light', '轻柔'),
  medium('medium', '标准'),
  strong('strong', '强劲');

  const ImeHapticStrength(this.id, this.label);

  final String id;
  final String label;

  static ImeHapticStrength fromId(String? value) {
    return ImeHapticStrength.values.firstWhere(
      (level) => level.id == value,
      orElse: () => ImeHapticStrength.medium,
    );
  }
}

enum ImeHandMode {
  full('全宽'),
  left('左手'),
  right('右手');

  const ImeHandMode(this.label);
  final String label;
}

@immutable
class ImeSettings {
  const ImeSettings({
    this.heightMode = ImeHeightMode.normal,
    this.hapticEnabled = true,
    this.hapticStrength = ImeHapticStrength.medium,
    this.soundEnabled = true,
    this.keyAnimationEnabled = true,
    this.keyPreviewEnabled = true,
    this.themeMode = ImeThemeMode.system,
    this.skin = ImeSkin.classic,
    this.defaultLanguage = ImeLanguage.zh,
    this.layoutMode = ImeLayoutMode.qwerty,
    this.clipboardEnabled = true,
    this.bottomClipboardBarEnabled = false,
    this.typingMemoryEnabled = true,
    this.hideComposingText = true,
    this.secureWindowEnabled = true,
    this.blockAccessibilityScrape = true,
    this.incognitoMode = false,
    this.handMode = ImeHandMode.full,
    this.heightOffset = 0,
    this.numberRow = false,
    this.expireClipboard = false,
  });

  final ImeHeightMode heightMode;
  final bool hapticEnabled;
  final ImeHapticStrength hapticStrength;
  final bool soundEnabled;
  final bool keyAnimationEnabled;
  final bool keyPreviewEnabled;
  final ImeThemeMode themeMode;
  final ImeSkin skin;
  final ImeLanguage defaultLanguage;
  final ImeLayoutMode layoutMode;
  final bool clipboardEnabled;
  final bool bottomClipboardBarEnabled;
  final bool typingMemoryEnabled;
  final bool hideComposingText;
  final bool secureWindowEnabled;
  final bool blockAccessibilityScrape;
  final bool incognitoMode;
  final ImeHandMode handMode;
  final int heightOffset;
  final bool numberRow;
  final bool expireClipboard;

  factory ImeSettings.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const ImeSettings();
    return ImeSettings(
      heightMode: ImeHeightMode.fromId(map['heightMode'] as String?),
      hapticEnabled: (map['hapticEnabled'] as bool?) ?? true,
      hapticStrength: ImeHapticStrength.fromId(map['hapticStrength'] as String?),
      soundEnabled: (map['soundEnabled'] as bool?) ?? true,
      keyAnimationEnabled: (map['keyAnimationEnabled'] as bool?) ?? true,
      keyPreviewEnabled: (map['keyPreviewEnabled'] as bool?) ?? true,
      themeMode: ImeThemeMode.fromId(map['themeMode'] as String?),
      skin: ImeSkin.fromId(map['skin'] as String?),
      defaultLanguage: ImeLanguage.fromId(map['defaultLanguage'] as String?),
      layoutMode: ImeLayoutMode.fromId(map['layoutMode'] as String?),
      clipboardEnabled: (map['clipboardEnabled'] as bool?) ?? true,
      bottomClipboardBarEnabled:
          (map['bottomClipboardBarEnabled'] as bool?) ?? false,
      typingMemoryEnabled: (map['typingMemoryEnabled'] as bool?) ?? true,
      hideComposingText: (map['hideComposingText'] as bool?) ?? true,
      secureWindowEnabled: (map['secureWindowEnabled'] as bool?) ?? true,
      blockAccessibilityScrape:
          (map['blockAccessibilityScrape'] as bool?) ?? true,
      incognitoMode: (map['incognitoMode'] as bool?) ?? false,
      handMode: ImeHandMode.values.firstWhere(
        (mode) => mode.name == map['handMode'],
        orElse: () => ImeHandMode.full,
      ),
      heightOffset: ((map['heightOffset'] as int?) ?? 0).clamp(-24, 36),
      numberRow: map['numberRow'] == true,
      expireClipboard: map['expireClipboard'] == true,
    );
  }

  Map<String, Object> toMap() => {
        'heightMode': heightMode.id,
        'hapticEnabled': hapticEnabled,
        'hapticStrength': hapticStrength.id,
        'soundEnabled': soundEnabled,
        'keyAnimationEnabled': keyAnimationEnabled,
        'keyPreviewEnabled': keyPreviewEnabled,
        'themeMode': themeMode.id,
        'skin': skin.id,
        'defaultLanguage': defaultLanguage.id,
        'layoutMode': layoutMode.id,
        'clipboardEnabled': clipboardEnabled,
        'bottomClipboardBarEnabled': bottomClipboardBarEnabled,
        'typingMemoryEnabled': typingMemoryEnabled,
        'hideComposingText': hideComposingText,
        'secureWindowEnabled': secureWindowEnabled,
        'blockAccessibilityScrape': blockAccessibilityScrape,
        'incognitoMode': incognitoMode,
        'handMode': handMode.name,
        'heightOffset': heightOffset,
        'numberRow': numberRow,
        'expireClipboard': expireClipboard,
      };

  static double bottomClipboardBarHeightDp({required bool isLandscape}) =>
      isLandscape ? 34 : 40;

  double keyboardHeightDp({required bool isLandscape}) {
    final extraBottom = bottomClipboardBarEnabled
        ? bottomClipboardBarHeightDp(isLandscape: isLandscape)
        : 0.0;
    if (isLandscape) {
      return switch (heightMode) {
        ImeHeightMode.compact => 236,
        ImeHeightMode.normal => 256,
        ImeHeightMode.tall => 276,
      } +
          extraBottom;
    }
    return switch (heightMode) {
      ImeHeightMode.compact => 274,
      ImeHeightMode.normal => 298,
      ImeHeightMode.tall => 326,
    } +
        extraBottom + heightOffset.clamp(-24, 36) + (numberRow ? 42 : 0);
  }

  ImeSettings copyWith({
    ImeHeightMode? heightMode,
    bool? hapticEnabled,
    ImeHapticStrength? hapticStrength,
    bool? soundEnabled,
    bool? keyAnimationEnabled,
    bool? keyPreviewEnabled,
    ImeThemeMode? themeMode,
    ImeSkin? skin,
    ImeLanguage? defaultLanguage,
    ImeLayoutMode? layoutMode,
    bool? clipboardEnabled,
    bool? bottomClipboardBarEnabled,
    bool? typingMemoryEnabled,
    bool? hideComposingText,
    bool? secureWindowEnabled,
    bool? blockAccessibilityScrape,
    bool? incognitoMode,
    ImeHandMode? handMode,
    int? heightOffset,
    bool? numberRow,
    bool? expireClipboard,
  }) {
    return ImeSettings(
      heightMode: heightMode ?? this.heightMode,
      hapticEnabled: hapticEnabled ?? this.hapticEnabled,
      hapticStrength: hapticStrength ?? this.hapticStrength,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      keyAnimationEnabled: keyAnimationEnabled ?? this.keyAnimationEnabled,
      keyPreviewEnabled: keyPreviewEnabled ?? this.keyPreviewEnabled,
      themeMode: themeMode ?? this.themeMode,
      skin: skin ?? this.skin,
      defaultLanguage: defaultLanguage ?? this.defaultLanguage,
      layoutMode: layoutMode ?? this.layoutMode,
      clipboardEnabled: clipboardEnabled ?? this.clipboardEnabled,
      bottomClipboardBarEnabled:
          bottomClipboardBarEnabled ?? this.bottomClipboardBarEnabled,
      typingMemoryEnabled: typingMemoryEnabled ?? this.typingMemoryEnabled,
      hideComposingText: hideComposingText ?? this.hideComposingText,
      secureWindowEnabled: secureWindowEnabled ?? this.secureWindowEnabled,
      blockAccessibilityScrape:
          blockAccessibilityScrape ?? this.blockAccessibilityScrape,
      incognitoMode: incognitoMode ?? this.incognitoMode,
      handMode: handMode ?? this.handMode,
      heightOffset: heightOffset ?? this.heightOffset,
      numberRow: numberRow ?? this.numberRow,
      expireClipboard: expireClipboard ?? this.expireClipboard,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ImeSettings &&
            other.heightMode == heightMode &&
            other.hapticEnabled == hapticEnabled &&
            other.hapticStrength == hapticStrength &&
            other.soundEnabled == soundEnabled &&
            other.keyAnimationEnabled == keyAnimationEnabled &&
            other.keyPreviewEnabled == keyPreviewEnabled &&
            other.themeMode == themeMode &&
            other.skin == skin &&
            other.defaultLanguage == defaultLanguage &&
            other.layoutMode == layoutMode &&
            other.clipboardEnabled == clipboardEnabled &&
            other.bottomClipboardBarEnabled == bottomClipboardBarEnabled &&
            other.typingMemoryEnabled == typingMemoryEnabled &&
            other.hideComposingText == hideComposingText &&
            other.secureWindowEnabled == secureWindowEnabled &&
            other.blockAccessibilityScrape == blockAccessibilityScrape &&
            other.incognitoMode == incognitoMode &&
            other.handMode == handMode &&
            other.heightOffset == heightOffset &&
            other.numberRow == numberRow &&
            other.expireClipboard == expireClipboard;
  }

  @override
  int get hashCode => Object.hashAll([
        heightMode,
        hapticEnabled,
        hapticStrength,
        soundEnabled,
        keyAnimationEnabled,
        keyPreviewEnabled,
        themeMode,
        skin,
        defaultLanguage,
        layoutMode,
        clipboardEnabled,
        bottomClipboardBarEnabled,
        typingMemoryEnabled,
        hideComposingText,
        secureWindowEnabled,
        blockAccessibilityScrape,
        incognitoMode,
        handMode,
        heightOffset,
        numberRow,
        expireClipboard,
      ]);
}
