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
    this.noPersonalizedLearning = false,
    this.imeAction = ImeActionType.newline,
  });

  final bool isPassword;
  final bool isNumber;
  final bool isEmail;
  final bool isUri;
  final bool isMultiline;
  final bool autoCap;
  final bool noPersonalizedLearning;
  final ImeActionType imeAction;

  bool get prefersEnglish => isPassword || isEmail || isUri;
  bool get isPrivateField => isPassword || noPersonalizedLearning;

  factory EditorState.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const EditorState();
    return EditorState(
      isPassword: (map['isPassword'] as bool?) ?? false,
      isNumber: (map['isNumber'] as bool?) ?? false,
      isEmail: (map['isEmail'] as bool?) ?? false,
      isUri: (map['isUri'] as bool?) ?? false,
      isMultiline: (map['isMultiline'] as bool?) ?? false,
      autoCap: (map['autoCap'] as bool?) ?? false,
      noPersonalizedLearning: (map['noPersonalizedLearning'] as bool?) ?? false,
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
            other.noPersonalizedLearning == noPersonalizedLearning &&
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
        noPersonalizedLearning,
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

@immutable
class TypingMemoryEntry {
  const TypingMemoryEntry({
    required this.pinyinKey,
    required this.text,
    this.count = 1,
    this.lastUsed = 0,
    this.isUserPhrase = false,
  });

  final String pinyinKey;
  final String text;
  final int count;
  final int lastUsed;
  final bool isUserPhrase;

  String get id => '$pinyinKey|$text';

  factory TypingMemoryEntry.fromMap(Map<Object?, Object?> map) {
    return TypingMemoryEntry(
      pinyinKey: (map['pinyinKey'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      count: (map['count'] as num?)?.toInt() ?? 1,
      lastUsed: (map['lastUsed'] as num?)?.toInt() ?? 0,
      isUserPhrase: (map['isUserPhrase'] as bool?) ?? false,
    );
  }

  Map<String, Object> toMap() => {
        'pinyinKey': pinyinKey,
        'text': text,
        'count': count,
        'lastUsed': lastUsed,
        'isUserPhrase': isUserPhrase,
      };

  TypingMemoryEntry copyWith({
    String? pinyinKey,
    String? text,
    int? count,
    int? lastUsed,
    bool? isUserPhrase,
  }) {
    return TypingMemoryEntry(
      pinyinKey: pinyinKey ?? this.pinyinKey,
      text: text ?? this.text,
      count: count ?? this.count,
      lastUsed: lastUsed ?? this.lastUsed,
      isUserPhrase: isUserPhrase ?? this.isUserPhrase,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TypingMemoryEntry &&
            other.pinyinKey == pinyinKey &&
            other.text == text &&
            other.count == count &&
            other.lastUsed == lastUsed &&
            other.isUserPhrase == isUserPhrase;
  }

  @override
  int get hashCode => Object.hash(pinyinKey, text, count, lastUsed, isUserPhrase);
}

@immutable
class TypingBigramEntry {
  const TypingBigramEntry({
    required this.prevText,
    required this.nextText,
    this.count = 1,
    this.lastUsed = 0,
  });

  final String prevText;
  final String nextText;
  final int count;
  final int lastUsed;

  String get id => '$prevText|$nextText';

  factory TypingBigramEntry.fromMap(Map<Object?, Object?> map) {
    return TypingBigramEntry(
      prevText: (map['prevText'] as String?) ?? '',
      nextText: (map['nextText'] as String?) ?? '',
      count: (map['count'] as num?)?.toInt() ?? 1,
      lastUsed: (map['lastUsed'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, Object> toMap() => {
        'prevText': prevText,
        'nextText': nextText,
        'count': count,
        'lastUsed': lastUsed,
      };

  TypingBigramEntry copyWith({
    String? prevText,
    String? nextText,
    int? count,
    int? lastUsed,
  }) {
    return TypingBigramEntry(
      prevText: prevText ?? this.prevText,
      nextText: nextText ?? this.nextText,
      count: count ?? this.count,
      lastUsed: lastUsed ?? this.lastUsed,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TypingBigramEntry &&
            other.prevText == prevText &&
            other.nextText == nextText &&
            other.count == count &&
            other.lastUsed == lastUsed;
  }

  @override
  int get hashCode => Object.hash(prevText, nextText, count, lastUsed);
}

@immutable
class TypingMemorySnapshot {
  const TypingMemorySnapshot({
    this.entries = const [],
    this.bigrams = const [],
    this.recentEmojis = const [],
  });

  final List<TypingMemoryEntry> entries;
  final List<TypingBigramEntry> bigrams;
  final List<String> recentEmojis;

  int get userPhraseCount => entries.where((entry) => entry.isUserPhrase).length;

  int get totalSelectionCount =>
      entries.fold<int>(0, (sum, entry) => sum + entry.count);

  bool get isEmpty =>
      entries.isEmpty && bigrams.isEmpty && recentEmojis.isEmpty;

  factory TypingMemorySnapshot.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const TypingMemorySnapshot();
    final rawEntries = map['entries'] as List<Object?>? ?? const [];
    final rawBigrams = map['bigrams'] as List<Object?>? ?? const [];
    final rawEmojis = map['recentEmojis'] as List<Object?>? ?? const [];
    return TypingMemorySnapshot(
      entries: [
        for (final item in rawEntries)
          if (item is Map<Object?, Object?>)
            TypingMemoryEntry.fromMap(item),
      ].where((e) => e.pinyinKey.isNotEmpty && e.text.isNotEmpty).toList(),
      bigrams: [
        for (final item in rawBigrams)
          if (item is Map<Object?, Object?>)
            TypingBigramEntry.fromMap(item),
      ].where((b) => b.prevText.isNotEmpty && b.nextText.isNotEmpty).toList(),
      recentEmojis: [
        for (final item in rawEmojis)
          if (item is String && item.isNotEmpty) item,
      ],
    );
  }

  Map<String, Object> toMap() => {
        'entries': [for (final entry in entries) entry.toMap()],
        'bigrams': [for (final bigram in bigrams) bigram.toMap()],
        'recentEmojis': recentEmojis,
      };

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TypingMemorySnapshot &&
            listEquals(other.entries, entries) &&
            listEquals(other.bigrams, bigrams) &&
            listEquals(other.recentEmojis, recentEmojis);
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(entries),
        Object.hashAll(bigrams),
        Object.hashAll(recentEmojis),
      );
}
