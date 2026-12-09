import 'package:flutter/foundation.dart';

enum ImeFeedbackType {
  standard('standard'),
  delete('delete'),
  space('space'),
  enter('return'),
  function('function'),
  longPress('longPress'),
  cursorTick('cursorTick');

  const ImeFeedbackType(this.id);

  final String id;
}

enum ImeActionType {
  newline('newline', '换行'),
  done('done', '完成'),
  search('search', '搜索'),
  send('send', '发送'),
  next('next', '下一项'),
  go('go', '前往'),
  previous('previous', '上一项');

  const ImeActionType(this.id, this.zhLabel);

  final String id;
  final String zhLabel;

  String get enLabel => switch (this) {
        ImeActionType.newline => 'return',
        ImeActionType.done => 'done',
        ImeActionType.search => 'search',
        ImeActionType.send => 'send',
        ImeActionType.next => 'next',
        ImeActionType.go => 'go',
        ImeActionType.previous => 'prev',
      };

  static ImeActionType fromId(String? value) {
    return ImeActionType.values.firstWhere(
      (action) => action.id == value,
      orElse: () => ImeActionType.newline,
    );
  }
}

@immutable
class EditorState {
  const EditorState({
    this.isPassword = false,
    this.isNumber = false,
    this.isEmail = false,
    this.isUri = false,
    this.isMultiline = false,
    this.autoCap = false,
    this.imeAction = ImeActionType.newline,
  });

  final bool isPassword;
  final bool isNumber;
  final bool isEmail;
  final bool isUri;
  final bool isMultiline;
  final bool autoCap;
  final ImeActionType imeAction;

  bool get prefersEnglish => isPassword || isEmail || isUri;

  factory EditorState.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const EditorState();
    return EditorState(
      isPassword: (map['isPassword'] as bool?) ?? false,
      isNumber: (map['isNumber'] as bool?) ?? false,
      isEmail: (map['isEmail'] as bool?) ?? false,
      isUri: (map['isUri'] as bool?) ?? false,
      isMultiline: (map['isMultiline'] as bool?) ?? false,
      autoCap: (map['autoCap'] as bool?) ?? false,
      imeAction: ImeActionType.fromId(map['imeAction'] as String?),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is EditorState &&
            other.isPassword == isPassword &&
            other.isNumber == isNumber &&
            other.isEmail == isEmail &&
            other.isUri == isUri &&
            other.isMultiline == isMultiline &&
            other.autoCap == autoCap &&
            other.imeAction == imeAction;
  }

  @override
  int get hashCode => Object.hash(
        isPassword,
        isNumber,
        isEmail,
        isUri,
        isMultiline,
        autoCap,
        imeAction,
      );
}

@immutable
class ImeStatus {
  const ImeStatus({
    this.isEnabled = false,
    this.isSelected = false,
    this.imeId = '',
  });

  final bool isEnabled;
  final bool isSelected;
  final String imeId;

  factory ImeStatus.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const ImeStatus();
    return ImeStatus(
      isEnabled: (map['isEnabled'] as bool?) ?? false,
      isSelected: (map['isSelected'] as bool?) ?? false,
      imeId: (map['imeId'] as String?) ?? '',
    );
  }
}

final RegExp _urlPattern = RegExp(r'^https?://\S+', caseSensitive: false);

@immutable
class ClipboardItem {
  const ClipboardItem({
    required this.id,
    required this.text,
    this.timestamp = 0,
    this.pinned = false,
  });

  final String id;
  final String text;
  final int timestamp;
  final bool pinned;

  bool get isUrl => _urlPattern.hasMatch(text.trim());

  factory ClipboardItem.fromMap(Map<Object?, Object?> map) {
    return ClipboardItem(
      id: (map['id'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
      pinned: (map['pinned'] as bool?) ?? false,
    );
  }

  ClipboardItem copyWith({
    String? id,
    String? text,
    int? timestamp,
    bool? pinned,
  }) {
    return ClipboardItem(
      id: id ?? this.id,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      pinned: pinned ?? this.pinned,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ClipboardItem &&
            other.id == id &&
            other.text == text &&
            other.timestamp == timestamp &&
            other.pinned == pinned;
  }

  @override
  int get hashCode => Object.hash(id, text, timestamp, pinned);
}

@immutable
class QuickPhrase {
  const QuickPhrase({
    required this.id,
    required this.text,
    this.timestamp = 0,
    this.pinned = false,
  });

  final String id;
  final String text;
  final int timestamp;
  final bool pinned;

  bool get isUrl => _urlPattern.hasMatch(text.trim());

  factory QuickPhrase.fromMap(Map<Object?, Object?> map) {
    return QuickPhrase(
      id: (map['id'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
      pinned: (map['pinned'] as bool?) ?? false,
    );
  }

  QuickPhrase copyWith({
    String? id,
    String? text,
    int? timestamp,
    bool? pinned,
  }) {
    return QuickPhrase(
      id: id ?? this.id,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      pinned: pinned ?? this.pinned,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is QuickPhrase &&
            other.id == id &&
            other.text == text &&
            other.timestamp == timestamp &&
            other.pinned == pinned;
  }

  @override
  int get hashCode => Object.hash(id, text, timestamp, pinned);
}

@immutable
class ClipboardSnapshot {
  const ClipboardSnapshot({
    this.clipboardItems = const [],
    this.phrases = const [],
  });

  final List<ClipboardItem> clipboardItems;
  final List<QuickPhrase> phrases;

  factory ClipboardSnapshot.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const ClipboardSnapshot();
    final rawClips = map['clipboardItems'] as List<Object?>? ?? const [];
    final rawPhrases = map['phrases'] as List<Object?>? ?? const [];
    return ClipboardSnapshot(
      clipboardItems: [
        for (final item in rawClips)
          if (item is Map<Object?, Object?>) ClipboardItem.fromMap(item),
      ],
      phrases: [
        for (final item in rawPhrases)
          if (item is Map<Object?, Object?>) QuickPhrase.fromMap(item),
      ],
    );
  }
}
