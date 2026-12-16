import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pinyin/pinyin.dart';

import '../../shared/ime_models.dart';
import 'anime_game_phrases.dart';
import 'character_model.dart';
import 'pinyin_data.dart';
import 'pinyin_syllables.dart';
import 'sentence_decoder.dart';
import 't9.dart';

@immutable
class PinyinCandidate {
  const PinyinCandidate({
    required this.text,
    required this.consumedLength,
    required this.pinyinKey,
    this.isPhrase = false,
  });

  final String text;
  final int consumedLength;
  final String pinyinKey;
  final bool isPhrase;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PinyinCandidate &&
            other.text == text &&
            other.consumedLength == consumedLength &&
            other.pinyinKey == pinyinKey &&
            other.isPhrase == isPhrase;
  }

  @override
  int get hashCode => Object.hash(text, consumedLength, pinyinKey, isPhrase);
}

typedef _PhraseMatch = ({String key, String word});

class _FullDictionaryPayload {
  const _FullDictionaryPayload({
    required this.decoder,
    required this.tier2Chars,
    required this.tier2Phrases,
    required this.commonTier2PhraseKeys,
  });

  final Map<String, List<String>> tier2Chars;
  final Map<String, List<String>> tier2Phrases;
  final Set<String> commonTier2PhraseKeys;
  final SentenceDecoder decoder;
}

/// Ranked result of decoding a T9 digit string.
class T9DecodeResult {
  const T9DecodeResult({
    required this.display,
    required this.candidates,
    this.leadingSyllables = const [],
    this.lockedKey,
    this.nextSyllables = const [],
  });

  /// Best Pinyin segmentation, e.g. `ni'hao`. Falls back to the raw digits
  /// when the digit string cannot be segmented.
  final String display;

  /// Candidates whose `consumedLength` is measured in raw input characters
  /// (digits plus any explicit `'` syllable separators).
  final List<PinyinCandidate> candidates;

  /// Valid leading Pinyin syllables matching the start of the digit string,
  /// ordered from most likely to least likely so the 9-key sidebar can let the
  /// user lock a specific syllable (e.g. `feng` vs `deng`).
  final List<String> leadingSyllables;

  /// The still-valid part of the selected reading after edits, e.g. an'jian.
  final String? lockedKey;
  final List<String> nextSyllables;
}

class PinyinEngine {
  PinyinEngine() {
    _buildInitialIndexes();
  }

  static const int maxMemoryEntries = 1000;
  static const int maxBigramEntries = 500;

  // Direct lookup keeps long titles reachable even when the T9 beam drops
  // their first syllables. Share the read-only indexes across keyboards.
  static final _topicPhrases = _TopicPhraseIndex(kAnimeGamePhrases);

  final Map<String, List<String>> _tier2Chars = {};
  final Map<String, List<String>> _tier2Phrases = {};
  final Set<String> _commonTier2PhraseKeys = {};
  final Map<String, List<_PhraseEntry>> _prefixPhraseIndex = {};
  final Map<String, List<_PhraseEntry>> _initialPhraseIndex = {};
  final Map<String, List<_PhraseEntry>> _spellingIndex = {};

  final Map<String, TypingMemoryEntry> _memoryEntries = {};
  final Map<String, List<String>> _userPhrasesByKey = {};
  final Map<String, List<_PhraseEntry>> _userPrefixPhraseIndex = {};
  final Map<String, List<_PhraseEntry>> _userInitialPhraseIndex = {};
  final Map<String, List<_PhraseEntry>> _userT9PhraseIndex = {};
  final Map<String, Map<String, TypingBigramEntry>> _bigrams = {};
  final _phraseScores = _PhraseScores();
  final _personalScores = _PhraseScores();

  ({String digits, int width, Map<int, List<_T9BeamState>> frontiers})? _t9Prefix;

  void clearT9Prefix() => _t9Prefix = null;

  bool memoryEnabled = true;
  int _lastTimestamp = 0;

  bool _isWarmedUp = false;
  SentenceDecoder? _decoder;
  Future<void>? _warmUpFuture;

  bool get isWarmedUp => _isWarmedUp;

  bool hasLearned(PinyinCandidate candidate) => memoryEnabled &&
      _memoryEntries.containsKey('${candidate.pinyinKey}|${candidate.text}');

  bool get _hasActiveMemory =>
      memoryEnabled && (_memoryEntries.isNotEmpty || _bigrams.isNotEmpty);

  int _nextTimestamp(int? timestampMs) {
    if (timestampMs != null && timestampMs > 0) {
      if (timestampMs > _lastTimestamp) {
        _lastTimestamp = timestampMs;
      }
      return timestampMs;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    _lastTimestamp = now > _lastTimestamp ? now : _lastTimestamp + 1;
    return _lastTimestamp;
  }

  void _buildInitialIndexes() {
    for (final entry in kTier1PinyinPhrases.entries) {
      _indexPhrase(entry.key, entry.value);
    }
  }

  void _indexPhrase(String key, List<String> words) {
    final parts = key.split("'");
    if (parts.isEmpty) return;
    if (parts.length <= 4) _phraseScores.add(parts, 2.1);

    final firstPrefix = parts.first.substring(0, 1);
    final entry = _PhraseEntry(key: key, syllables: parts, words: words);
    _prefixPhraseIndex.putIfAbsent(firstPrefix, () => []).add(entry);
    entry.indexInitials(_initialPhraseIndex);
    if (parts.length >= 2 && parts.length <= 4) {
      final spellings = <String>{parts.join()};
      for (var mask = 1; mask < (1 << parts.length) - 1; mask++) {
        spellings.add([
          for (final part in parts.indexed)
            (mask & (1 << part.$1)) == 0 ? part.$2 : part.$2[0],
        ].join());
      }
      for (final part in parts.indexed) {
        if (part.$2.startsWith(RegExp('^[zcs]h'))) {
          final variant = [...parts];
          variant[part.$1] = part.$2.replaceFirst('h', '');
          spellings.add(variant.join());
        }
      }
      for (final spelling in spellings) {
        (_spellingIndex[spelling] ??= []).add(entry);
      }
    }
  }

  /// Lazily builds Tier-2 full-Unicode character and phrase fallback maps
  /// inside a background isolate using `package:pinyin` so startup stays <1ms.
  Future<void> warmUpFullDictionary() {
    if (_isWarmedUp) return Future.value();
    return _warmUpFuture ??= _runWarmUp();
  }

  Future<void> _runWarmUp() async {
    final words = Uint8List.sublistView(
      await rootBundle.load('assets/dict/words.gz'),
    );
    final context = Uint8List.sublistView(
      await rootBundle.load('assets/dict/context.gz'),
    );
    final payload = await Isolate.run(() => _buildTier2Payload(words, context));
    clearT9Prefix();
    _decoder = payload.decoder;
    _tier2Chars
      ..clear()
      ..addAll(payload.tier2Chars);
    _tier2Phrases
      ..clear()
      ..addAll(payload.tier2Phrases);
    _commonTier2PhraseKeys
      ..clear()
      ..addAll(payload.commonTier2PhraseKeys);
    for (final key in _commonTier2PhraseKeys) {
      _phraseScores.add(key.split("'"), 0.25);
    }
    _isWarmedUp = true;
  }

  static _FullDictionaryPayload _buildTier2Payload(
    List<int> words,
    List<int> context,
  ) {
    final tier1Sets = <String, Set<String>>{};
    for (final entry in kTier1PinyinChars.entries) {
      tier1Sets[entry.key] = entry.value.split('').toSet();
    }

    final tier2Chars = <String, List<String>>{};
    final pinyinMap = PinyinResource.getPinyinResource();
    for (final entry in pinyinMap.entries) {
      final char = entry.key;
      final runes = char.runes;
      if (runes.length != 1) continue;
      final code = runes.first;
      // Restrict to standard CJK Unified Ideographs block.
      if (code < 0x4E00 || code > 0x9FA5) continue;

      final syllables = PinyinHelper.convertWithoutTone(entry.value);
      for (final rawSyllable in syllables) {
        final syllable = rawSyllable.trim().toLowerCase();
        if (!kValidPinyinSyllables.contains(syllable)) continue;
        if (tier1Sets[syllable]?.contains(char) ?? false) continue;
        tier2Chars.putIfAbsent(syllable, () => []).add(char);
      }
    }

    // Rank fallback characters before applying the result limit. Unicode
    // order can otherwise put common characters beyond the last visible slot.
    final model = CharacterModel(context);
    for (final characters in tier2Chars.values) {
      characters.sort(model.compareCharacters);
    }

    final tier2Phrases = <String, List<String>>{};
    final phraseMap = PinyinResource.getPhraseResource();
    for (final entry in phraseMap.entries) {
      final word = entry.key;
      final runeCount = word.runes.length;
      if (runeCount < 2 || runeCount > 4) continue;
      var allCjk = true;
      for (final r in word.runes) {
        if (r < 0x4E00 || r > 0x9FA5) {
          allCjk = false;
          break;
        }
      }
      if (!allCjk) continue;

      final rawSyllables = entry.value.split(',');
      if (rawSyllables.length != runeCount) continue;
      final normalized = <String>[];
      var valid = true;
      for (final raw in rawSyllables) {
        final converted = PinyinHelper.convertWithoutTone(raw.trim());
        if (converted.isEmpty) {
          valid = false;
          break;
        }
        final syl = converted.first.trim().toLowerCase();
        if (!kValidPinyinSyllables.contains(syl)) {
          valid = false;
          break;
        }
        normalized.add(syl);
      }
      if (!valid) continue;

      final key = normalized.join("'");
      final existingTier1 = kTier1PinyinPhrases[key];
      if (existingTier1 != null && existingTier1.contains(word)) continue;
      final list = tier2Phrases.putIfAbsent(key, () => []);
      if (list.length < 24 && !list.contains(word)) {
        list.add(word);
      }
    }

    // Rank Tier-2 phrases by character frequency so common words always precede
    // archaic polyphone entries in both 26-key and 9-key modes.
    final commonTier2PhraseKeys = <String>{};
    for (final entry in tier2Phrases.entries) {
      final syllables = entry.key.split("'");
      final list = entry.value;
      if (list.length > 1) {
        list.sort(
          (a, b) => _staticWordRank(a, syllables)
              .compareTo(_staticWordRank(b, syllables)),
        );
      }
      if (list.length > 16) {
        list.removeRange(16, list.length);
      }
      if (list.isNotEmpty && _isCommonPhraseWord(list.first, syllables)) {
        commonTier2PhraseKeys.add(entry.key);
      }
    }

    return _FullDictionaryPayload(
      decoder: SentenceDecoder(words, model),
      tier2Chars: tier2Chars,
      tier2Phrases: tier2Phrases,
      commonTier2PhraseKeys: commonTier2PhraseKeys,
    );
  }

  static int _staticWordRank(String word, List<String> syllables) {
    var rank = 0;
    final chars = word.split('');
    for (var i = 0; i < chars.length && i < syllables.length; i++) {
      final list = kTier1PinyinChars[syllables[i]];
      final index = list == null ? -1 : list.indexOf(chars[i]);
      rank += index < 0 ? 30 : index;
    }
    return rank;
  }

  static bool _isCommonPhraseWord(String word, List<String> syllables) {
    final chars = word.split('');
    if (chars.length != syllables.length) return false;
    var totalRank = 0;
    for (var i = 0; i < chars.length; i++) {
      final list = kTier1PinyinChars[syllables[i]];
      if (list == null) return false;
      final index = list.indexOf(chars[i]);
      if (index < 0) return false;
      totalRank += index;
    }
    return totalRank <= chars.length * 6;
  }

  void loadTypingMemory(TypingMemorySnapshot snapshot) {
    _memoryEntries.clear();
    _bigrams.clear();
    var maxTs = _lastTimestamp;

    for (final entry in snapshot.entries) {
      final cleanKey = entry.pinyinKey.trim().toLowerCase();
      final cleanText = entry.text.trim();
      if (cleanKey.isEmpty || cleanText.isEmpty) continue;
      final normalized = entry.copyWith(
        pinyinKey: cleanKey,
        text: cleanText,
        count: entry.count < 1 ? 1 : entry.count,
      );
      _memoryEntries[normalized.id] = normalized;
      if (normalized.lastUsed > maxTs) maxTs = normalized.lastUsed;
    }

    for (final bigram in snapshot.bigrams) {
      final prev = bigram.prevText.trim();
      final next = bigram.nextText.trim();
      if (!_isValidBigramToken(prev) || !_isValidBigramToken(next)) continue;
      final normalized = bigram.copyWith(
        prevText: prev,
        nextText: next,
        count: bigram.count < 1 ? 1 : bigram.count,
      );
      _bigrams.putIfAbsent(prev, () => {})[next] = normalized;
      if (normalized.lastUsed > maxTs) maxTs = normalized.lastUsed;
    }

    _lastTimestamp = maxTs;
    _trimMemoryEntries();
    _trimBigramEntries();
    _rebuildUserPhraseIndexes();
  }

  TypingMemorySnapshot exportTypingMemory({
    List<String> recentEmojis = const [],
  }) {
    final entries = _memoryEntries.values.toList()
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        if (byCount != 0) return byCount;
        return b.lastUsed.compareTo(a.lastUsed);
      });
    final bigrams = <TypingBigramEntry>[
      for (final map in _bigrams.values) ...map.values,
    ]..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        if (byCount != 0) return byCount;
        return b.lastUsed.compareTo(a.lastUsed);
      });
    return TypingMemorySnapshot(
      entries: List.unmodifiable(entries),
      bigrams: List.unmodifiable(bigrams),
      recentEmojis: List.unmodifiable(recentEmojis),
    );
  }

  void clearTypingMemory() {
    _memoryEntries.clear();
    _bigrams.clear();
    _clearUserPhraseIndexes();
  }

  void removeMemoryEntry(String pinyinKey, String text) {
    final cleanKey = pinyinKey.trim().toLowerCase();
    final cleanText = text.trim();
    if (cleanKey.isEmpty || cleanText.isEmpty) return;
    final removed = _memoryEntries.remove('$cleanKey|$cleanText');
    if (removed == null) return;
    if (removed.isUserPhrase) {
      _rebuildUserPhraseIndexes();
    }
    final stillHasText = _memoryEntries.values.any((e) => e.text == cleanText);
    if (!stillHasText) {
      _bigrams.remove(cleanText);
      for (final map in _bigrams.values) {
        map.remove(cleanText);
      }
      _bigrams.removeWhere((_, map) => map.isEmpty);
    }
  }

  TypingMemoryEntry? recordSelection(
    PinyinCandidate candidate, {
    int? timestampMs,
    String? previousText,
  }) {
    if (!memoryEnabled) return null;
    final cleanKey = candidate.pinyinKey.trim().toLowerCase();
    final cleanText = candidate.text.trim();
    if (cleanKey.isEmpty || cleanText.isEmpty) return null;

    final now = _nextTimestamp(timestampMs);
    final id = '$cleanKey|$cleanText';
    final existing = _memoryEntries[id];
    final shouldBeUserPhrase = (existing?.isUserPhrase ?? false) ||
        (_isEligibleCustomPhrase(cleanKey, cleanText) &&
            !_existsInBuiltInPhrases(cleanKey, cleanText));

    final updated = TypingMemoryEntry(
      pinyinKey: cleanKey,
      text: cleanText,
      count: (existing?.count ?? 0) + 1,
      lastUsed: now,
      isUserPhrase: shouldBeUserPhrase,
    );
    _memoryEntries[id] = updated;
    if (updated.isUserPhrase && (existing == null || !existing.isUserPhrase)) {
      _indexUserPhrase(cleanKey, cleanText);
    }
    if (_memoryEntries.length > maxMemoryEntries) {
      _trimMemoryEntries();
      _rebuildUserPhraseIndexes();
    }

    if (previousText != null && previousText.isNotEmpty) {
      recordBigram(previousText, cleanText, timestampMs: now);
    }
    return updated;
  }

  /// Records a multi-syllable phrase formed by selecting consecutive segments
  /// within a single composing session (e.g. `王` + `小` + `明` -> `王小明`).
  TypingMemoryEntry? recordUserPhrase(
    String pinyinKey,
    String text, {
    int? timestampMs,
    String? previousText,
  }) {
    if (!memoryEnabled) return null;
    final cleanKey = pinyinKey.trim().toLowerCase();
    final cleanText = text.trim();
    if (!_isEligibleCustomPhrase(cleanKey, cleanText)) return null;

    final now = _nextTimestamp(timestampMs);
    final id = '$cleanKey|$cleanText';
    final existing = _memoryEntries[id];
    final isCustom = (existing?.isUserPhrase ?? false) ||
        !_existsInBuiltInPhrases(cleanKey, cleanText);

    final updated = TypingMemoryEntry(
      pinyinKey: cleanKey,
      text: cleanText,
      count: (existing?.count ?? 0) + 1,
      lastUsed: now,
      isUserPhrase: isCustom,
    );
    _memoryEntries[id] = updated;
    if (updated.isUserPhrase && (existing == null || !existing.isUserPhrase)) {
      _indexUserPhrase(cleanKey, cleanText);
    }
    if (_memoryEntries.length > maxMemoryEntries) {
      _trimMemoryEntries();
      _rebuildUserPhraseIndexes();
    }

    if (previousText != null && previousText.isNotEmpty) {
      recordBigram(previousText, cleanText, timestampMs: now);
    }
    return updated;
  }

  void recordBigram(
    String prevText,
    String nextText, {
    int? timestampMs,
  }) {
    if (!memoryEnabled) return;
    final prev = prevText.trim();
    final next = nextText.trim();
    if (!_isValidBigramToken(prev) || !_isValidBigramToken(next)) return;

    final now = _nextTimestamp(timestampMs);
    final bucket = _bigrams.putIfAbsent(prev, () => {});
    final existing = bucket[next];
    bucket[next] = TypingBigramEntry(
      prevText: prev,
      nextText: next,
      count: (existing?.count ?? 0) + 1,
      lastUsed: now,
    );
    _trimBigramEntries();
  }

  bool _existsInBuiltInPhrases(String key, String word) {
    if (kAnimeGamePhrases[key]?.contains(word) ?? false) return true;
    final tier1 = kTier1PinyinPhrases[key];
    if (tier1 != null && tier1.contains(word)) return true;
    final tier2 = _tier2Phrases[key];
    if (tier2 != null && tier2.contains(word)) return true;
    return false;
  }

  static bool _isEligibleCustomPhrase(String key, String text) {
    final parts = key.split("'");
    if (parts.length < 2 || parts.length > 8) return false;
    for (final syl in parts) {
      if (!kValidPinyinSyllables.contains(syl)) return false;
    }
    final runes = text.runes.toList();
    if (runes.length != parts.length) return false;
    for (final code in runes) {
      if (code < 0x4E00 || code > 0x9FA5) return false;
    }
    return true;
  }

  static bool _isValidBigramToken(String token) {
    if (token.isEmpty) return false;
    final runes = token.runes.toList();
    if (runes.isEmpty || runes.length > 4) return false;
    for (final code in runes) {
      if (code < 0x4E00 || code > 0x9FA5) return false;
    }
    return true;
  }

  void _clearUserPhraseIndexes() {
    clearT9Prefix();
    _personalScores.clear();
    _userPhrasesByKey.clear();
    _userPrefixPhraseIndex.clear();
    _userInitialPhraseIndex.clear();
    _userT9PhraseIndex.clear();
  }

  void _rebuildUserPhraseIndexes() {
    _clearUserPhraseIndexes();
    for (final entry in _memoryEntries.values) {
      if (entry.isUserPhrase &&
          _isEligibleCustomPhrase(entry.pinyinKey, entry.text)) {
        _indexUserPhrase(entry.pinyinKey, entry.text);
      }
    }
  }

  void _indexUserPhrase(String key, String word) {
    final list = _userPhrasesByKey.putIfAbsent(key, () => []);
    if (list.contains(word)) return;
    list.add(word);

    // Only register index pointers once per distinct key (pointing at the live
    // mutable list in `_userPhrasesByKey[key]`).
    if (list.length > 1) return;

    final parts = key.split("'");
    if (parts.length < 2) return;
    final firstPrefix = parts.first.substring(0, 1);
    final entry = _PhraseEntry(key: key, syllables: parts, words: list);
    _userPrefixPhraseIndex.putIfAbsent(firstPrefix, () => []).add(entry);
    entry.indexInitials(_userInitialPhraseIndex);
    final digits = t9DigitsOf(parts.join());
    _userT9PhraseIndex.putIfAbsent(digits, () => []).add(entry);
    if (parts.length <= 6) {
      clearT9Prefix();
      _personalScores.add(parts, 2.3);
    }
  }

  void _trimMemoryEntries() {
    if (_memoryEntries.length <= maxMemoryEntries) return;
    final sorted = _memoryEntries.values.toList()
      ..sort((a, b) {
        final scoreA = a.count * 10 + (a.isUserPhrase ? 20 : 0);
        final scoreB = b.count * 10 + (b.isUserPhrase ? 20 : 0);
        if (scoreA != scoreB) return scoreB.compareTo(scoreA);
        return b.lastUsed.compareTo(a.lastUsed);
      });
    _memoryEntries
      ..clear()
      ..addEntries(
        sorted.take(maxMemoryEntries).map((e) => MapEntry(e.id, e)),
      );
  }

  void _trimBigramEntries() {
    var total = 0;
    for (final map in _bigrams.values) {
      total += map.length;
    }
    if (total <= maxBigramEntries) return;
    final all = <TypingBigramEntry>[
      for (final map in _bigrams.values) ...map.values,
    ]..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        if (byCount != 0) return byCount;
        return b.lastUsed.compareTo(a.lastUsed);
      });
    _bigrams.clear();
    for (final entry in all.take(maxBigramEntries)) {
      _bigrams.putIfAbsent(entry.prevText, () => {})[entry.nextText] = entry;
    }
  }

  int _candidateMemoryScore(
    String key,
    String text, {
    String? contextWord,
  }) {
    if (!memoryEnabled) return 0;
    final entry = _memoryEntries['$key|$text'];
    final freqScore = (entry?.count ?? 0) * 10;
    final bigramCount = (contextWord != null && contextWord.isNotEmpty)
        ? (_bigrams[contextWord]?[text]?.count ?? 0)
        : 0;
    return freqScore + bigramCount * 15;
  }

  int _candidateLastUsed(
    String key,
    String text, {
    String? contextWord,
  }) {
    if (!memoryEnabled) return 0;
    final entryTs = _memoryEntries['$key|$text']?.lastUsed ?? 0;
    final bigramTs = (contextWord != null && contextWord.isNotEmpty)
        ? (_bigrams[contextWord]?[text]?.lastUsed ?? 0)
        : 0;
    return entryTs >= bigramTs ? entryTs : bigramTs;
  }

  List<PinyinCandidate> query(
    String rawInput, {
    int maxResults = 60,
    String? contextWord,
  }) {
    final normalized = rawInput.toLowerCase();
    // Phrase indexes also contain digit keys, which belong to decodeT9.
    if (normalized.isEmpty || kT9DigitLetters.containsKey(normalized[0])) {
      return const [];
    }
    final splits = generateAlternativeSegmentations(normalized);
    if (splits.first.syllables.isEmpty) return const [];

    return _querySegmentations(
      splits,
      input: normalized,
      initialEntries: _initialEntries(normalized),
      maxResults: maxResults,
      contextWord: contextWord,
    );
  }

  /// Decodes a T9 digit string (`2`-`9`, optionally containing explicit `'`
  /// syllable separators) into its best Pinyin segmentation and ranked Hanzi
  /// candidates whose `consumedLength` counts raw input characters.
  ///
  /// [lockedSyllable] accepts one or more apostrophe-separated syllables.
  /// Keep both first-syllable alternatives and choices after the locked prefix.
  T9DecodeResult decodeT9(
    String digits, {
    String? lockedSyllable,
    int maxResults = 100,
    String? contextWord,
  }) {
    final normalized = _normalizeT9Input(digits);
    if (normalized.isEmpty) {
      return const T9DecodeResult(display: '', candidates: []);
    }

    final locked = _t9LockedState(normalized, lockedSyllable);
    final effectiveLock =
        locked.syllables.isEmpty ? null : locked.syllables.join("'");
    final lockEnd = _t9SkipSeparators(normalized, locked.ends.lastOrNull ?? 0);
    final digitsOnly = normalized.replaceAll("'", '');
    // Keep prefixes for the rail even if the digits also spell a shorter
    // word. For example, 997 can be y'y's or the start of w'z'r'y.
    final possibleInitials = _initialEntries(digitsOnly);
    final initialLock = _matchInitials(
      possibleInitials,
      digitsOnly.length,
      lockedSyllable,
    );
    final complete = _completeInitials(
      initialLock?.entries ?? possibleInitials,
      digitsOnly.length,
    );
    // Only suggest longer titles for a locked prefix without a whole word.
    final initialEntries = complete.isEmpty && initialLock != null
        ? initialLock.entries
        : complete;
    if (initialLock != null && initialLock.length > locked.syllables.length) {
      final candidates = _lookupJianpin(
        initialEntries,
        inputLength: normalized.length,
        maxResults: maxResults,
        contextWord: contextWord,
      );
      final best = candidates.firstOrNull?.pinyinKey ?? initialEntries.first.key;
      final parts = best.split("'").take(digitsOnly.length);
      return T9DecodeResult(
        display: parts.map((part) => part[0]).join("'"),
        lockedKey: initialLock.key,
        leadingSyllables: _collectT9LeadingSyllables(normalized, const []),
        nextSyllables: initialLock.length < digitsOnly.length
            ? _initialOptions(initialLock.entries, initialLock.length)
            : const [],
        candidates: candidates,
      );
    }

    // A standalone initial can still select a character when the entire
    // digit string has no matching abbreviation. Leave the suffix for later.
    if (effectiveLock == null && lockedSyllable != null) {
      final initial = lockedSyllable.split("'").first;
      if (kT9LetterToDigit[initial] == normalized[0] &&
          kValidPinyinPrefixes.contains(initial)) {
        final tail = normalized.substring(_t9SkipSeparators(normalized, 1));
        final rest = generateT9Segmentations(tail, maxResults: 1, beamWidth: 16);
        final partial = PinyinSegmentResult(
          syllables: [initial],
          endIndices: const [1],
          hasTrailingPartial: true,
          hasUnrecognizedTail: false,
        );
        return T9DecodeResult(
          display: tail.isEmpty
              ? initial
              : "$initial'${rest.firstOrNull?.displayText ?? tail}",
          lockedKey: initial,
          leadingSyllables: _collectT9LeadingSyllables(normalized, const []),
          candidates: _querySegmentations(
            [partial],
            input: normalized[0],
            t9: true,
            maxResults: maxResults,
            contextWord: contextWord,
          ),
        );
      }
    }

    // A warm decoder independently searches words for continuous input.
    final continuous = normalized.length > 12 &&
        _decoder != null &&
        effectiveLock == null &&
        !normalized.contains("'");
    final compact = normalized.length > 20 || continuous;
    final unlockedSegmentations = generateT9Segmentations(
      normalized,
      beamWidth: continuous ? 8 : (compact ? 16 : 96),
      maxResults: compact ? 10 : 24,
    );
    List<PinyinSegmentResult> segmentations;
    if (effectiveLock != null) {
      segmentations = _searchT9(
        normalized,
        locked,
        beamWidth: compact ? 16 : 96,
        maxResults: compact ? 10 : 24,
      );
      if (segmentations.isEmpty) {
        segmentations = [
          PinyinSegmentResult(
            syllables: List.unmodifiable(locked.syllables),
            endIndices: List.unmodifiable(locked.ends),
            hasTrailingPartial: false,
            hasUnrecognizedTail: lockEnd < normalized.length,
          ),
        ];
      }
    } else {
      segmentations = unlockedSegmentations;
    }

    // A narrow beam can prune a name before its final syllable earns the
    // personal phrase bonus. Restore exact paths before ranking candidates.
    if (memoryEnabled && _userT9PhraseIndex.isNotEmpty) {
      final matches = _userT9PhraseIndex[digitsOnly];
      if (matches != null) {
        segmentations = _includeLearnedT9Paths(
          normalized,
          effectiveLock,
          matches,
          segmentations,
          contextWord,
        );
      }
    }

    final leadingSyllables = _collectT9LeadingSyllables(
      normalized,
      effectiveLock == null ? segmentations : unlockedSegmentations,
    );
    if (segmentations.isEmpty) {
      final jianpin = _lookupJianpin(
        initialEntries,
        inputLength: normalized.length,
        maxResults: maxResults,
        contextWord: contextWord,
      );
      return T9DecodeResult(
        display: jianpin.firstOrNull?.pinyinKey ?? normalized,
        candidates: jianpin,
        leadingSyllables: leadingSyllables,
      );
    }

    final primary = segmentations.first;
    final candidates = _querySegmentations(
      segmentations,
      input: normalized,
      lockedSyllable: effectiveLock,
      initialEntries: initialEntries,
      t9: true,
      maxResults: maxResults,
      contextWord: contextWord,
    );
    final next = effectiveLock != null && lockEnd < normalized.length
        ? _collectT9LeadingSyllables(
            normalized.substring(lockEnd),
            segmentations,
            syllableIndex: locked.syllables.length,
          )
        : <String>[];
    // A, E and O are both syllables and initials. Allow either until the
    // user disambiguates them (a → q, or a → a full syllable).
    if (initialLock != null && initialLock.key == effectiveLock) {
      if (initialLock.length < digitsOnly.length) {
        final options = _initialOptions(initialLock.entries, initialLock.length);
        for (final initial in options) {
          if (!next.contains(initial)) next.add(initial);
        }
      } else {
        final seen = candidates.map((c) => c.text).toSet();
        final words = _lookupJianpin(
          initialEntries,
          inputLength: normalized.length,
          maxResults: maxResults,
          contextWord: contextWord,
        );
        candidates.insertAll(0, words.where((c) => seen.add(c.text)));
        if (maxResults >= 0 && candidates.length > maxResults) {
          candidates.length = maxResults;
        }
      }
    }

    var display = primary.hasUnrecognizedTail &&
            primary.endIndices.isNotEmpty &&
            primary.endIndices.last < normalized.length
        ? "${primary.displayText}'${normalized.substring(primary.endIndices.last)}"
        : primary.displayText;

    final first = candidates.firstOrNull;
    if (first != null &&
        first.isPhrase &&
        first.consumedLength == normalized.length) {
      final parts = first.pinyinKey.split("'");
      final full = t9DigitsOf(parts.join()) == digitsOnly;
      if (full || parts.length == digitsOnly.length) {
        display = first.pinyinKey;
        // The top phrase can come from outside the segmentation beam. Keep
        // its next reading visible on the rail, including after a lock.
        final options = effectiveLock == null ? leadingSyllables : next;
        final index = locked.syllables.length;
        if (index < parts.length) {
          final preferred = full ? parts[index] : parts[index][0];
          if (options.remove(preferred)) options.insert(0, preferred);
        }
      }
    }

    return T9DecodeResult(
      display: display,
      candidates: candidates,
      leadingSyllables: leadingSyllables,
      lockedKey: effectiveLock,
      nextSyllables: next,
    );
  }

  List<PinyinSegmentResult> _includeLearnedT9Paths(
    String raw,
    String? lock,
    List<_PhraseEntry> matches,
    List<PinyinSegmentResult> segmentations,
    String? contextWord,
  ) {
    final exact = <String, PinyinSegmentResult>{};
    for (final entry in matches) {
      if (!entry.matchesLock(lock)) continue;
      final ends = entry.matchBoundaries(raw);
      if (ends == null) continue;
      exact[entry.key] = PinyinSegmentResult(
        syllables: entry.syllables,
        endIndices: ends,
        hasTrailingPartial: false,
        hasUnrecognizedTail: false,
      );
    }
    if (exact.isEmpty) return segmentations;
    final paths = exact.values.toList();
    if (paths.length > 1) {
      final scores = <String, ({int score, int lastUsed})>{};
      for (final key in exact.keys) {
        final best = _sortByFrequency(
          key,
          _userPhrasesByKey[key]!,
          contextWord: contextWord,
        ).first;
        scores[key] = (
          score: _candidateMemoryScore(key, best, contextWord: contextWord),
          lastUsed: _candidateLastUsed(key, best, contextWord: contextWord),
        );
      }
      paths.sort((a, b) {
        final left = scores[a.key]!;
        final right = scores[b.key]!;
        final order = right.score.compareTo(left.score);
        return order != 0 ? order : right.lastUsed.compareTo(left.lastUsed);
      });
    }
    return [
      ...paths,
      for (final seg in segmentations)
        if (!exact.containsKey(seg.key)) seg,
    ];
  }

  List<_PhraseEntry> _initialEntries(String input) {
    if (input.length < 2) return const [];
    final personal = memoryEnabled ? _userInitialPhraseIndex[input] : null;
    final common = _initialPhraseIndex[input];
    final topics = _topicPhrases.initials[input];
    if (personal == null && topics == null) return common ?? const [];
    return [...?personal, ...?common, ...?topics];
  }

  List<_PhraseEntry> _completeInitials(List<_PhraseEntry> entries, int length) {
    if (entries.isEmpty) return const [];
    return entries.where((entry) => entry.syllables.length == length).toList();
  }

  ({String key, int length, List<_PhraseEntry> entries})? _matchInitials(
    List<_PhraseEntry> entries,
    int digitCount,
    String? lock,
  ) {
    if (entries.isEmpty || lock == null) return null;
    final parts = lock.split("'");
    if (parts.any((part) => part.length != 1)) return null;
    var matches = entries;
    var length = 0;
    for (final part in parts) {
      if (length == digitCount) break;
      final filtered = matches.where((e) => e.syllables[length][0] == part).toList();
      if (filtered.isEmpty) break;
      matches = filtered;
      length++;
    }
    if (length == 0) return null;
    return (key: parts.take(length).join("'"), length: length, entries: matches);
  }

  List<String> _initialOptions(List<_PhraseEntry> entries, int index) {
    if (entries.isEmpty || index >= entries.first.syllables.length) {
      return const [];
    }
    return {for (final entry in entries) entry.syllables[index][0]}.toList();
  }

  List<PinyinCandidate> _lookupJianpin(
    List<_PhraseEntry> entries, {
    required int inputLength,
    required int maxResults,
    String? contextWord,
  }) {
    if (entries.isEmpty) return const [];
    return _rankPhrases(
      [for (final entry in entries) ...entry.matches],
      inputLength: inputLength,
      maxResults: maxResults,
      contextWord: contextWord,
    );
  }

  // Rank before deduplication and truncation. A learned word can share its
  // spelling with a common word or match several readings of the same digits.
  List<PinyinCandidate> _rankPhrases(
    List<_PhraseMatch> matches, {
    required int inputLength,
    required int maxResults,
    String? contextWord,
  }) {
    final results = <PinyinCandidate>[];
    if (matches.isEmpty) return results;
    final ranked = _rankByMemory(matches, (match) => match, contextWord);
    final seen = <String>{};
    for (final match in ranked) {
      if (results.length >= maxResults) break;
      if (!seen.add(match.word)) continue;
      results.add(PinyinCandidate(
        text: match.word,
        consumedLength: inputLength,
        pinyinKey: match.key,
        isPhrase: true,
      ));
    }
    return results;
  }

  static String _normalizeT9Input(String raw) {
    final buffer = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      final ch = raw[i];
      if ((ch.codeUnitAt(0) >= 0x32 && ch.codeUnitAt(0) <= 0x39)) {
        buffer.write(ch);
      } else if (ch == "'" && buffer.isNotEmpty) {
        final current = buffer.toString();
        if (!current.endsWith("'")) {
          buffer.write(ch);
        }
      }
    }
    return buffer.toString();
  }

  static int _t9SkipSeparators(String input, int pos) {
    var cursor = pos;
    while (cursor < input.length && input[cursor] == "'") {
      cursor++;
    }
    return cursor;
  }

  _T9BeamState _t9LockedState(String raw, String? key) {
    var state = _T9BeamState.empty;
    if (key == null) return state;
    var start = 0;
    for (final syllable in key.split("'")) {
      if (!kValidPinyinSyllables.contains(syllable) ||
          !raw.startsWith(t9DigitsOf(syllable), start)) {
        break;
      }
      final end = start + syllable.length;
      state = _t9Extend(state, syllable, end);
      start = _t9SkipSeparators(raw, end);
    }
    return state;
  }

  List<String> _collectT9LeadingSyllables(
    String raw,
    List<PinyinSegmentResult> segmentations, {
    int syllableIndex = 0,
  }) {
    final result = <String>[];
    final seen = <String>{};

    for (final seg in segmentations) {
      if (seg.syllables.length <= syllableIndex) continue;
      final first = seg.syllables[syllableIndex];
      if (kValidPinyinSyllables.contains(first) && seen.add(first)) {
        result.add(first);
      }
    }

    final sepIndex = raw.indexOf("'");
    final firstChunk = sepIndex >= 0 ? raw.substring(0, sepIndex) : raw;
    final maxLen = firstChunk.length < 6 ? firstChunk.length : 6;
    for (var len = maxLen; len >= 1; len--) {
      final prefix = firstChunk.substring(0, len);
      final matches = kT9SyllablesByDigits[prefix];
      if (matches == null) continue;
      for (final syl in matches) {
        if (syl.length == len && seen.add(syl)) {
          result.add(syl);
        }
      }
    }

    // Offer every usable letter on the first key after complete readings,
    // even if no dictionary phrase has these digits as its initials.
    if (syllableIndex == 0) {
      for (final letter in kT9DigitLetters[raw[0]]!.toLowerCase().split('')) {
        if (kValidPinyinPrefixes.contains(letter) && seen.add(letter)) {
          result.add(letter);
        }
      }
    }
    return result;
  }

  /// Enumerates the best Pinyin segmentations of a T9 digit string.
  ///
  /// A beam search walks the digits left to right. Every syllable carries a
  /// steep penalty so minimum-syllable splits dominate, frequent syllables get
  /// a small tie-breaking prior, and 2-4 syllable dictionary phrases earn a
  /// bonus (strong for curated Tier-1 phrases, tie-breaking only for Tier-2).
  /// Only the final syllable may stay partial (e.g. `644` -> `ni` + `h`).
  List<PinyinSegmentResult> generateT9Segmentations(
    String digits, {
    String? lockedSyllable,
    int maxResults = 24,
    int beamWidth = 96,
  }) => _searchT9(
    digits,
    _t9LockedState(digits, lockedSyllable),
    maxResults: maxResults,
    beamWidth: beamWidth,
  );

  List<PinyinSegmentResult> _searchT9(
    String digits,
    _T9BeamState initial, {
    required int maxResults,
    required int beamWidth,
  }) {
    final n = digits.length;
    if (n == 0) return const [];

    final hasLock = initial.syllables.isNotEmpty;
    final first = _t9SkipSeparators(digits, initial.ends.lastOrNull ?? 0);
    final frontiers = <int, List<_T9BeamState>>{first: [initial]};
    var nextEnd = first + 1;

    // Only full syllables can be extended. Keep the last six boundaries of
    // the current draft (the longest syllable), never ranked candidates.
    final reusable = memoryEnabled && !hasLock && !digits.contains("'");
    final previous = _t9Prefix;
    if (reusable &&
        previous != null &&
        previous.width == beamWidth &&
        previous.digits.length + 1 == n &&
        digits.startsWith(previous.digits)) {
      frontiers.addAll(previous.frontiers);
      nextEnd = n;
    }

    var finals = first == n && hasLock ? [initial] : <_T9BeamState>[];
    for (var end = nextEnd; end <= n; end++) {
      if (digits[end - 1] == "'") continue;
      final after = _t9SkipSeparators(digits, end);
      final states = <_T9BeamState>[];
      final earliest = end - 6 > first ? end - 6 : first;
      for (var pos = earliest; pos < end; pos++) {
        final frontier = frontiers[pos];
        if (frontier == null) continue;
        final matches = kT9SyllablesByDigits[digits.substring(pos, end)];
        if (matches == null) continue;
        final length = end - pos;
        final partials = <String>{};
        var fullTaken = 0;
        for (final syllable in matches) {
          if (syllable.length == length) {
            if (fullTaken >= 16) continue;
            fullTaken++;
            for (final state in frontier) {
              states.add(_t9Extend(state, syllable, end));
            }
          } else if (end == n && partials.length < 12) {
            final partial = syllable.substring(0, length);
            if (!partials.add(partial)) continue;
            final completions = t9CompletionsOf(partial).take(8).toList();
            for (final state in frontier) {
              states.add(_t9ExtendPartial(state, partial, end, completions));
            }
          }
        }
      }
      if (states.isEmpty) continue;
      states.sort(_compareT9States);
      if (after == n) {
        finals = states;
      } else {
        frontiers[after] = states.length > beamWidth
            ? states.sublist(0, beamWidth)
            : states;
      }
    }

    if (reusable) {
      frontiers.removeWhere((pos, _) => pos <= n - 6);
      frontiers[n] = finals
          .where((state) => !state.trailingPartial)
          .take(beamWidth)
          .toList();
      _t9Prefix = (digits: digits, width: beamWidth, frontiers: frontiers);
    }
    if (finals.isEmpty) return const [];
    final results = <PinyinSegmentResult>[];
    final seenKeys = <String>{};
    for (final state in finals) {
      if (results.length >= maxResults) break;
      if (!seenKeys.add(state.syllables.join("'"))) continue;
      results.add(
        PinyinSegmentResult(
          syllables: List.unmodifiable(state.syllables),
          endIndices: List.unmodifiable(state.ends),
          hasTrailingPartial: state.trailingPartial,
          hasUnrecognizedTail: false,
        ),
      );
    }
    return results;
  }

  double _t9SyllablePrior(String syllable) {
    final rank = kT9SyllablePriority[syllable] ?? kT9UncommonRank;
    if (rank >= kCommonHanzi.length) return 0.0;
    return 0.5 * (1.0 - rank / kCommonHanzi.length);
  }

  _T9BeamState _t9Extend(_T9BeamState state, String syllable, int end) {
    final syllables = [...state.syllables, syllable];
    return _T9BeamState(
      syllables: syllables,
      ends: [...state.ends, end],
      score: state.score -
          4.0 +
          _t9SyllablePrior(syllable) +
          _t9PhraseBonus(state.syllables, syllable),
    );
  }

  _T9BeamState _t9ExtendPartial(
    _T9BeamState state,
    String partial,
    int end,
    List<String> completions,
  ) {
    // A completion phrase still needs more digits, so it earns a reduced
    // bonus and never outweighs a clean full-syllable segmentation.
    var bonus = 0.0;
    for (final completion in completions) {
      final value = _t9PhraseBonus(state.syllables, completion);
      if (value > bonus) bonus = value;
    }
    final completionBonus = bonus >= 4.0 ? bonus * 0.45 : bonus * 0.2;
    return _T9BeamState(
      syllables: [...state.syllables, partial],
      ends: [...state.ends, end],
      score: state.score - 5.5 + completionBonus,
      trailingPartial: true,
    );
  }

  bool _hasUserPhraseForKey(String key) {
    if (!memoryEnabled) return false;
    final list = _userPhrasesByKey[key];
    return list != null && list.isNotEmpty;
  }

  double _t9PhraseBonus(List<String> previous, String last) {
    if (previous.isEmpty) return 0;
    final score = _phraseScores.lookup(previous, last);
    if (!memoryEnabled || _userPhrasesByKey.isEmpty) return score;
    final personal = _personalScores.lookup(previous, last);
    return personal > score ? personal : score;
  }

  /// Tier-2 phrases ranked by character frequency proxy (pre-sorted during
  /// warm-up, with user-frequency boosts applied), capped to avoid crowding
  /// the 9-key candidate bar.
  List<String> _t9RankedTier2Phrases(
    String key, {
    int limit = 3,
    String? contextWord,
  }) {
    final tier2 = _tier2Phrases[key];
    if (tier2 == null || tier2.isEmpty) return const [];
    return _sortByFrequency(key, tier2, contextWord: contextWord)
        .take(limit)
        .toList();
  }

  List<PinyinCandidate> _querySegmentations(
    List<PinyinSegmentResult> segmentations, {
    required String input,
    String? lockedSyllable,
    List<_PhraseEntry> initialEntries = const [],
    bool t9 = false,
    int maxResults = 60,
    String? contextWord,
  }) {
    final inputLength = input.length;
    final separated = input.contains("'");
    final letters = t9 && separated ? input.replaceAll("'", '') : input;
    final constraints = t9 && (lockedSyllable != null || separated)
        ? T9ReadingConstraints(input, lockedSyllable)
        : null;
    int consumedLength(String key) {
      final length = key.replaceAll("'", '').length;
      return constraints?.rawLength(length) ?? length;
    }

    final primary = segmentations.first;
    final primarySyllableCount = primary.syllables.length;
    final exactTopics = _topicPhrases.match(input, lockedSyllable);
    final decoder = separated && !t9 ? null : _decoder;

    // 1. Full spellings across all valid segmentations. Dictionary order
    // breaks ties when two words have the same personal score.
    final exact = <_PhraseMatch>[];
    void collect(String key, Iterable<String>? words) {
      if (words == null) return;
      for (final word in words) {
        exact.add((key: key, word: word));
      }
    }

    for (final seg in segmentations) {
      if (seg.hasTrailingPartial || seg.hasUnrecognizedTail) continue;
      final key = seg.key;
      // Keep one T9 reading with many personal variants from filling the bar.
      final personal = memoryEnabled ? _userPhrasesByKey[key] : null;
      if (t9 && personal != null && personal.length > 8) {
        final sorted = _sortByFrequency(key, personal, contextWord: contextWord);
        collect(key, sorted.take(8));
      } else {
        collect(key, personal);
      }
      collect(key, kTier1PinyinPhrases[key]);
      final tier2 = _tier2Phrases[key];
      if (tier2 == null) continue;
      if (!t9 && exactTopics == null) {
        collect(key, tier2);
      } else if (_hasActiveMemory) {
        for (final word in tier2) {
          if (_candidateMemoryScore(key, word, contextWord: contextWord) > 0) {
            exact.add((key: key, word: word));
          }
        }
      }
    }
    final hasTier1ExactMatch = t9 && exact.isNotEmpty;
    if (exactTopics != null) {
      // Keep frequent homophones (关于 / 关羽) ahead of short names unless
      // the user explicitly chose a reading or entered syllable boundaries.
      final common = exactTopics.first.syllables.length == 2 && decoder != null
          ? decoder.phrases(letters, nineKey: t9, constraints: constraints).toList()
          : const <ScoredSentence>[];
      final preferredCount = constraints == null ? 2 : 0;
      exact.addAll([
        for (final word in common.take(preferredCount))
          (key: word.key, word: word.text),
        for (final entry in exactTopics) ...entry.matches,
        for (final word in common.skip(preferredCount))
          (key: word.key, word: word.text),
      ]);
    }
    final results = _rankPhrases(
      exact,
      inputLength: inputLength,
      maxResults: maxResults,
      contextWord: contextWord,
    );
    if (results.length >= maxResults) return results;
    final seenTexts = results.map((candidate) => candidate.text).toSet();

    void addCandidate(PinyinCandidate candidate) {
      if (results.length < maxResults && seenTexts.add(candidate.text)) {
        results.add(candidate);
      }
    }

    final abbreviations = constraints == null
        ? _lookupJianpin(
            initialEntries,
            inputLength: inputLength,
            maxResults: maxResults,
            contextWord: contextWord,
          )
        : const <PinyinCandidate>[];
    if (t9 &&
        exact.isEmpty &&
        primarySyllableCount >= 2 &&
        (letters.length >= 3 || primary.hasTrailingPartial)) {
      final head = letters.length == 2 ? abbreviations : abbreviations.take(8);
      for (final candidate in head) {
        addCandidate(candidate);
      }
    }

    // 2. Limit T9 fallbacks to splits no more fragmented than the primary one.
    if (t9 || exactTopics != null) {
      for (final seg in segmentations) {
        if (seg.hasTrailingPartial || seg.hasUnrecognizedTail) continue;
        if (t9 && seg.syllables.length > primarySyllableCount) continue;
        final words = t9
            ? _t9RankedTier2Phrases(seg.key, contextWord: contextWord)
            : _sortByFrequency(
                seg.key,
                _tier2Phrases[seg.key] ?? const [],
                contextWord: contextWord,
              );
        for (final word in words) {
          addCandidate(PinyinCandidate(
            text: word,
            consumedLength: inputLength,
            pinyinKey: seg.key,
            isPhrase: true,
          ));
        }
      }
    }
    var hasSentences = false;
    if (decoder != null &&
        exactTopics == null &&
        !hasTier1ExactMatch &&
        !kTier1PinyinPhrases.containsKey(primary.key) &&
        !_hasUserPhraseForKey(primary.key) &&
        primarySyllableCount >= 2 &&
        !primary.hasUnrecognizedTail &&
        (!primary.hasTrailingPartial || (t9 && primarySyllableCount >= 3))) {
      final sentences = primarySyllableCount == 2
          ? decoder.phrases(letters, nineKey: t9, constraints: constraints)
          : decoder.decode(
              letters,
              nineKey: t9,
              constraints: constraints,
              includePrefixes: primarySyllableCount >= 5,
              context: memoryEnabled ? contextWord : null,
              boost: _hasActiveMemory
                  ? (key, text, previous) =>
                      _candidateMemoryScore(key, text, contextWord: previous)
                  : null,
            );
      for (final sentence in sentences) {
        hasSentences = true;
        addCandidate(PinyinCandidate(
          text: sentence.text,
          consumedLength: consumedLength(sentence.key),
          pinyinKey: sentence.key,
          isPhrase: true,
        ));
        // Keep the leading word next to short compositions for partial picks.
        if (results.length == 1 && sentence.text.length <= 4) {
          final parts = sentence.key.split("'");
          for (var length = parts.length - 1; length >= 2; length--) {
            final key = parts.take(length).join("'");
            final prefix = sentence.text.substring(0, length);
            if (!(kTier1PinyinPhrases[key]?.contains(prefix) ?? false)) continue;
            addCandidate(PinyinCandidate(
              text: prefix,
              consumedLength: consumedLength(key),
              pinyinKey: key,
              isPhrase: true,
            ));
            break;
          }
        }
      }
    }
    if (t9) {
      if (exactTopics == null &&
          !hasTier1ExactMatch &&
          (!hasSentences || (memoryEnabled && _userPhrasesByKey.isNotEmpty)) &&
          primarySyllableCount >= 2 &&
          !primary.hasTrailingPartial &&
          !primary.hasUnrecognizedTail &&
          (results.isEmpty || primarySyllableCount >= 3)) {
        final fullSegs = <PinyinSegmentResult>[
          for (final seg in segmentations)
            if (!seg.hasTrailingPartial &&
                !seg.hasUnrecognizedTail &&
                seg.syllables.length == primarySyllableCount)
              seg,
        ];
        final coverages = [
          for (final seg in fullSegs) _tier1CoverageCount(seg.syllables),
        ];
        final bestCoverage = coverages.isEmpty
            ? 0
            : coverages.reduce((a, b) => a > b ? a : b);
        var composedCount = 0;
        for (var i = 0; i < fullSegs.length && composedCount < 4; i++) {
          if (bestCoverage >= 2 && coverages[i] < bestCoverage) continue;
          final seg = fullSegs[i];
          final composed = _composeSentence(
            seg.syllables,
            contextWord: contextWord,
          );
          if (composed != null && composed.isNotEmpty) {
            addCandidate(
              PinyinCandidate(
                text: composed,
                consumedLength: inputLength,
                pinyinKey: seg.key,
                isPhrase: true,
              ),
            );
            composedCount++;
          }
        }
      }
    } else if (exactTopics == null &&
        !kTier1PinyinPhrases.containsKey(primary.key) &&
        !_hasUserPhraseForKey(primary.key) &&
        primary.syllables.length >= 2 &&
        !primary.hasTrailingPartial &&
        !primary.hasUnrecognizedTail) {
      final composed = _composeSentence(
        primary.syllables,
        contextWord: contextWord,
      );
      if (composed != null && composed.isNotEmpty) {
        addCandidate(
          PinyinCandidate(
            text: composed,
            consumedLength: inputLength,
            pinyinKey: primary.key,
            isPhrase: true,
          ),
        );
      }
    }

    // 3. Prefix phrase matches when typing an incomplete trailing syllable (e.g. `nih` -> `你好`).
    for (final seg in segmentations) {
      if (seg.syllables.length < 2 || !seg.hasTrailingPartial) continue;
      if (t9 &&
          (!primary.hasTrailingPartial ||
              seg.syllables.length > primarySyllableCount)) {
        continue;
      }
      final prefixMatches = _lookupPrefixPhrases(
        seg.syllables,
        contextWord: contextWord,
      );
      for (final match in (t9 ? prefixMatches.take(10) : prefixMatches)) {
        addCandidate(
          PinyinCandidate(
            text: match.word,
            consumedLength: inputLength,
            pinyinKey: match.key,
            isPhrase: true,
          ),
        );
      }
    }

    // 4. When initials spell a complete syllable (fan → 菲奥娜), leave the
    // first few positions for its most common single characters below.
    final singleSyllable = kValidPinyinSyllables.contains(letters);
    if (!t9 && !singleSyllable) {
      for (final candidate in abbreviations) {
        addCandidate(candidate);
      }
    }

    if (!t9 && letters.length >= 3 && !separated && !singleSyllable &&
        !kTier1PinyinPhrases.containsKey(primary.key)) {
      final matches = <_PhraseEntry>{...?_spellingIndex[letters]};
      if (matches.isEmpty && primary.hasUnrecognizedTail && letters.length >= 4) {
        for (var index = 1; index < letters.length; index++) {
          final swapped = letters.replaceRange(
            index - 1, index + 1, '${letters[index]}${letters[index - 1]}',
          );
          for (final entry in _spellingIndex[swapped] ?? const <_PhraseEntry>[]) {
            if (entry.syllables.join() == swapped) matches.add(entry);
          }
        }
      }
      for (final entry in matches.take(4)) {
        addCandidate(PinyinCandidate(
          text: entry.words.first,
          consumedLength: inputLength,
          pinyinKey: entry.key,
          isPhrase: true,
        ));
      }
    }

    // 5. Partial prefix phrases from leading syllables (e.g. `shurufa` -> `输入`
    // consuming `shuru`, `nihaoma` -> `你好` consuming `nihao`).
    // Prefer user phrases and curated Tier-1 prefix phrases first, then common
    // Tier-2 prefixes on the primary segmentation so rare entries never intrude.
    final minPrefixConsumed =
        t9 && primary.endIndices.isNotEmpty ? primary.endIndices.first : 0;
    for (final seg in segmentations) {
      if (seg.syllables.length < 2) continue;
      if (t9 && seg.syllables.length > primarySyllableCount) continue;
      // User phrases are capped at eight syllables. Built-in phrases are shorter.
      final maxPrefix = (seg.syllables.length - 1).clamp(0, 8);
      for (var len = maxPrefix; len >= 2; len--) {
        final subKey = seg.syllables.sublist(0, len).join("'");
        final consumed = seg.endIndices[len - 1];
        if (t9 && consumed < minPrefixConsumed) continue;
        final userPrefix = memoryEnabled ? _userPhrasesByKey[subKey] : null;
        final tier1 = kTier1PinyinPhrases[subKey];
        if ((userPrefix != null && userPrefix.isNotEmpty) ||
            (tier1 != null && tier1.isNotEmpty)) {
          final merged = <String>[...?userPrefix, ...?tier1];
          final sorted = _sortByFrequency(
            subKey,
            merged,
            contextWord: contextWord,
          );
          for (final word in (t9 ? sorted.take(6) : sorted)) {
            addCandidate(
              PinyinCandidate(
                text: word,
                consumedLength: consumed,
                pinyinKey: subKey,
                isPhrase: true,
              ),
            );
          }
        }
        if (identical(seg, primary) && _commonTier2PhraseKeys.contains(subKey)) {
          for (final word in _t9RankedTier2Phrases(
            subKey,
            limit: 2,
            contextWord: contextWord,
          )) {
            addCandidate(
              PinyinCandidate(
                text: word,
                consumedLength: consumed,
                pinyinKey: subKey,
                isPhrase: true,
              ),
            );
          }
        }
      }
    }

    if (decoder != null && primarySyllableCount >= 3) {
      for (final phrase in decoder.phrases(
        letters,
        nineKey: t9,
        prefixes: true,
        constraints: constraints,
      )) {
        addCandidate(PinyinCandidate(
          text: phrase.text,
          consumedLength: consumedLength(phrase.key),
          pinyinKey: phrase.key,
          isPhrase: true,
        ));
      }
    }

    // 6. Single-syllable Hanzi candidates for the leading syllable.
    if (results.length >= maxResults) return results;
    final leadingEntries = <({String syllable, int end})>[];
    final seenFirstSyllables = <String>{};
    for (final seg in segmentations) {
      final firstSyllable = seg.syllables.first;
      if (!kValidPinyinSyllables.contains(firstSyllable)) continue;
      if (!seenFirstSyllables.add(firstSyllable)) continue;
      leadingEntries.add((syllable: firstSyllable, end: seg.endIndices.first));
    }

    if (t9) {
      final sortedTier1ByEntry = <List<String>>[];
      for (final entry in leadingEntries) {
        final tier1 = _lookupTier1SingleChars(entry.syllable);
        final tier2 = _tier2Chars[entry.syllable] ?? const <String>[];
        final boostedTier2 = !_hasActiveMemory
            ? const <String>[]
            : [
                for (final ch in tier2)
                  if (_candidateMemoryScore(
                        entry.syllable,
                        ch,
                        contextWord: contextWord,
                      ) >
                      0)
                    ch,
              ];
        sortedTier1ByEntry.add(
          boostedTier2.isEmpty
              ? _sortByFrequency(
                  entry.syllable,
                  tier1,
                  contextWord: contextWord,
                )
              : _sortByFrequency(
                  entry.syllable,
                  [...tier1, ...boostedTier2],
                  contextWord: contextWord,
                ),
        );
      }

      if (leadingEntries.length > 1) {
        // Group leading syllables by whether they match the primary leading
        // syllable's length so full-span competing syllables (e.g. `deng` and
        // `feng` for `3364`) finish their Tier-1 characters before shorter
        // prefixes (`de`, `e`, `fen`), while still interleaving the top 6 of
        // each competing full-span syllable (e.g. `jian`/`jiao`/`lian`/`liao`).
        final primaryEnd = leadingEntries.first.end;
        final fullSpanIndices = <int>[];
        final otherIndices = <int>[];
        for (var i = 0; i < leadingEntries.length; i++) {
          if (leadingEntries[i].end >= primaryEnd) {
            fullSpanIndices.add(i);
          } else {
            otherIndices.add(i);
          }
        }

        // Promote user-preferred characters across competing full-span syllables
        // so selecting e.g. `奉` for `3364` puts `奉` at #1 on the next `3364`.
        if (_hasActiveMemory) {
          final boostedFullSpan = <({
            String text,
            int end,
            String syllable,
            int score,
            int lastUsed,
          })>[];
          for (final i in fullSpanIndices) {
            final entry = leadingEntries[i];
            for (final ch in sortedTier1ByEntry[i]) {
              final score = _candidateMemoryScore(
                entry.syllable,
                ch,
                contextWord: contextWord,
              );
              if (score <= 0) break;
              boostedFullSpan.add((
                text: ch,
                end: entry.end,
                syllable: entry.syllable,
                score: score,
                lastUsed: _candidateLastUsed(
                  entry.syllable,
                  ch,
                  contextWord: contextWord,
                ),
              ));
            }
          }
          if (boostedFullSpan.isNotEmpty) {
            boostedFullSpan.sort((a, b) {
              final byScore = b.score.compareTo(a.score);
              if (byScore != 0) return byScore;
              return b.lastUsed.compareTo(a.lastUsed);
            });
            for (final item in boostedFullSpan) {
              addCandidate(
                PinyinCandidate(
                  text: item.text,
                  consumedLength: item.end,
                  pinyinKey: item.syllable,
                ),
              );
            }
          }
        }

        const headCount = 6;
        void emitGroup(List<int> indices) {
          for (final i in indices) {
            final entry = leadingEntries[i];
            for (final ch in sortedTier1ByEntry[i].take(headCount)) {
              addCandidate(
                PinyinCandidate(
                  text: ch,
                  consumedLength: entry.end,
                  pinyinKey: entry.syllable,
                ),
              );
            }
          }
          for (final i in indices) {
            final entry = leadingEntries[i];
            for (final ch in sortedTier1ByEntry[i].skip(headCount)) {
              addCandidate(
                PinyinCandidate(
                  text: ch,
                  consumedLength: entry.end,
                  pinyinKey: entry.syllable,
                ),
              );
            }
          }
        }

        emitGroup(fullSpanIndices);
        emitGroup(otherIndices);
      } else if (leadingEntries.length == 1) {
        final entry = leadingEntries.first;
        for (final ch in sortedTier1ByEntry.first) {
          addCandidate(
            PinyinCandidate(
              text: ch,
              consumedLength: entry.end,
              pinyinKey: entry.syllable,
            ),
          );
        }
      }

      // Preserve the leading characters (64 → 你) while allowing ambiguous
      // abbreviations (64 → 漫画) to be selected without a reading lock.
      for (final candidate in abbreviations) {
        addCandidate(candidate);
      }

      // Pass 3: Remaining Tier-2 single characters after all Tier-1 characters.
      for (final entry in leadingEntries) {
        final tier2 = _tier2Chars[entry.syllable];
        if (tier2 == null || tier2.isEmpty) continue;
        for (final ch in tier2) {
          if (results.length >= maxResults) return results;
          addCandidate(
            PinyinCandidate(
              text: ch,
              consumedLength: entry.end,
              pinyinKey: entry.syllable,
            ),
          );
        }
      }
    } else {
      // For 26-key single-syllable inputs that also split into a 2-syllable
      // Tier-1/user phrase (e.g. `xian` -> `西安`, `qie` -> `企鹅`, `jie` -> `饥饿`),
      // surface those phrases right after the top 3 single characters so users
      // do not have to type an explicit apostrophe.
      final splitPhrases = primarySyllableCount == 1 &&
              !primary.hasTrailingPartial &&
              !primary.hasUnrecognizedTail &&
              !letters.contains("'") &&
              letters.length >= 3
          ? _lookupSingleSyllableTwoSplitPhrases(
              letters,
              contextWord: contextWord,
            )
          : const <_PhraseMatch>[];

      for (var entryIdx = 0; entryIdx < leadingEntries.length; entryIdx++) {
        final entry = leadingEntries[entryIdx];
        final chars = _sortByFrequency(
          entry.syllable,
          _lookupSingleChars(entry.syllable),
          contextWord: contextWord,
        );
        if (entryIdx == 0 &&
            (splitPhrases.isNotEmpty ||
                (singleSyllable && abbreviations.isNotEmpty))) {
          for (final ch in chars.take(3)) {
            addCandidate(
              PinyinCandidate(
                text: ch,
                consumedLength: entry.end,
                pinyinKey: entry.syllable,
              ),
            );
          }
          for (final phrase in splitPhrases) {
            addCandidate(
              PinyinCandidate(
                text: phrase.word,
                consumedLength: inputLength,
                pinyinKey: phrase.key,
                isPhrase: true,
              ),
            );
          }
          for (final candidate in abbreviations) {
            addCandidate(candidate);
          }
          for (final ch in chars.skip(3)) {
            addCandidate(
              PinyinCandidate(
                text: ch,
                consumedLength: entry.end,
                pinyinKey: entry.syllable,
              ),
            );
          }
        } else {
          for (final ch in chars) {
            addCandidate(
              PinyinCandidate(
                text: ch,
                consumedLength: entry.end,
                pinyinKey: entry.syllable,
              ),
            );
          }
        }
      }
    }

    // 7. Trailing partial syllable fallback (only when the entire input is a
    // single incomplete syllable).
    if (results.length >= maxResults) return results;
    if (t9) {
      final seenPartials = <String>{};
      for (final seg in segmentations) {
        if (seg.syllables.length != 1 || !seg.hasTrailingPartial) continue;
        final partial = seg.syllables.first;
        if (!seenPartials.add(partial)) continue;
        for (final syllable in t9CompletionsOf(partial).take(14)) {
          for (final ch in _sortByFrequency(
            syllable,
            _lookupTier1SingleChars(syllable),
            contextWord: contextWord,
          ).take(3)) {
            addCandidate(
              PinyinCandidate(
                text: ch,
                consumedLength: inputLength,
                pinyinKey: syllable,
              ),
            );
          }
        }
      }
    } else if (primary.syllables.length == 1 &&
        (primary.hasTrailingPartial || primary.hasUnrecognizedTail)) {
      final firstSyllable = primary.syllables.first;
      final firstEnd = primary.endIndices.first;
      final matchingSyllables = kValidPinyinSyllables
          .where((s) => s.startsWith(firstSyllable))
          .toList()
        ..sort((a, b) => a.length.compareTo(b.length));
      for (final syl in matchingSyllables) {
        if (results.length >= maxResults) break;
        final chars = _sortByFrequency(
          syl,
          _lookupSingleChars(syl),
          contextWord: contextWord,
        );
        for (final ch in chars.take(6)) {
          addCandidate(
            PinyinCandidate(
              text: ch,
              consumedLength: firstEnd,
              pinyinKey: syl,
            ),
          );
        }
      }
    }

    return results;
  }

  List<String> _lookupTier1SingleChars(String syllable) {
    final t1Raw = kTier1PinyinChars[syllable];
    return t1Raw == null ? const <String>[] : t1Raw.split('');
  }

  List<String> _lookupSingleChars(String syllable) {
    final t1 = _lookupTier1SingleChars(syllable);
    final t2 = _tier2Chars[syllable];
    if (t2 == null || t2.isEmpty) return t1;
    if (t1.isEmpty) return t2;
    return [...t1, ...t2];
  }

  List<_PhraseMatch> _lookupSingleSyllableTwoSplitPhrases(
    String letters, {
    String? contextWord,
  }) {
    final matches = <_PhraseMatch>[];
    final seen = <String>{};
    for (var split = 1; split < letters.length; split++) {
      final left = letters.substring(0, split);
      final right = letters.substring(split);
      if (!kValidPinyinSyllables.contains(left) ||
          !kValidPinyinSyllables.contains(right)) {
        continue;
      }
      final key = "$left'$right";
      final user = memoryEnabled ? _userPhrasesByKey[key] : null;
      final tier1 = kTier1PinyinPhrases[key];
      if ((user == null || user.isEmpty) && (tier1 == null || tier1.isEmpty)) {
        continue;
      }
      final words = <String>[...?user, ...?tier1];
      for (final word in _sortByFrequency(
        key,
        words,
        contextWord: contextWord,
      )) {
        if (seen.add(word)) {
          matches.add((key: key, word: word));
        }
      }
    }
    return matches;
  }

  /// Counts how many syllables of [syllables] are covered by greedy user or
  /// Tier-1 phrases, used to filter out gibberish competing T9 sentence
  /// compositions when a clean composition exists.
  int _tier1CoverageCount(List<String> syllables) {
    var covered = 0;
    var idx = 0;
    while (idx < syllables.length) {
      var matchedLen = 0;
      final maxLen = (syllables.length - idx).clamp(1, 6);
      for (var len = maxLen; len >= 2; len--) {
        final subKey = syllables.sublist(idx, idx + len).join("'");
        if (_hasUserPhraseForKey(subKey) ||
            (len <= 4 && kTier1PinyinPhrases.containsKey(subKey))) {
          matchedLen = len;
          break;
        }
      }
      if (matchedLen >= 2) {
        covered += matchedLen;
        idx += matchedLen;
      } else {
        idx += 1;
      }
    }
    return covered;
  }

  String? _composeSentence(
    List<String> syllables, {
    String? contextWord,
  }) {
    final buffer = StringBuffer();
    var idx = 0;
    var prevToken = contextWord;
    while (idx < syllables.length) {
      String? matchedText;
      var matchedLen = 0;
      if (memoryEnabled && _userPhrasesByKey.isNotEmpty) {
        final userMaxLen = (syllables.length - idx).clamp(1, 6);
        for (var len = userMaxLen; len >= 2; len--) {
          final subKey = syllables.sublist(idx, idx + len).join("'");
          final userWords = _userPhrasesByKey[subKey];
          if (userWords != null && userWords.isNotEmpty) {
            matchedText = _sortByFrequency(
              subKey,
              userWords,
              contextWord: prevToken,
            ).first;
            matchedLen = len;
            break;
          }
        }
      }
      final maxLen = (syllables.length - idx).clamp(1, 4);
      // Prefer curated Tier-1 phrases over Tier-2 fallbacks during sentence composition.
      if (matchedText == null) {
        for (var len = maxLen; len >= 2; len--) {
          final subKey = syllables.sublist(idx, idx + len).join("'");
          final tier1 = kTier1PinyinPhrases[subKey];
          if (tier1 != null && tier1.isNotEmpty) {
            matchedText = _sortByFrequency(
              subKey,
              tier1,
              contextWord: prevToken,
            ).first;
            matchedLen = len;
            break;
          }
        }
      }
      if (matchedText == null) {
        for (var len = maxLen; len >= 2; len--) {
          final subKey = syllables.sublist(idx, idx + len).join("'");
          if (!_commonTier2PhraseKeys.contains(subKey)) continue;
          final tier2 = _tier2Phrases[subKey];
          if (tier2 != null && tier2.isNotEmpty) {
            matchedText = _sortByFrequency(
              subKey,
              tier2,
              contextWord: prevToken,
            ).first;
            matchedLen = len;
            break;
          }
        }
      }
      if (matchedText != null) {
        buffer.write(matchedText);
        prevToken = matchedText;
        idx += matchedLen;
      } else {
        final syl = syllables[idx];
        final chars = _lookupSingleChars(syl);
        if (chars.isEmpty) return null;
        final chosen = _sortByFrequency(
          syl,
          chars,
          contextWord: prevToken,
        ).first;
        buffer.write(chosen);
        prevToken = chosen;
        idx += 1;
      }
    }
    return buffer.toString();
  }

  List<_PhraseMatch> _lookupPrefixPhrases(
    List<String> syllables, {
    String? contextWord,
  }) {
    final firstPrefix = syllables.first.substring(0, 1);
    final userEntries =
        memoryEnabled ? _userPrefixPhraseIndex[firstPrefix] : null;
    final builtInEntries = _prefixPhraseIndex[firstPrefix];
    if ((userEntries == null || userEntries.isEmpty) &&
        (builtInEntries == null || builtInEntries.isEmpty)) {
      return const [];
    }

    final matches = <_PhraseMatch>[];
    final seenWords = <String>{};

    void collect(List<_PhraseEntry>? entries) {
      if (entries == null) return;
      for (final entry in entries) {
        if (entry.syllables.length != syllables.length) continue;
        var matched = true;
        for (var i = 0; i < syllables.length - 1; i++) {
          if (entry.syllables[i] != syllables[i]) {
            matched = false;
            break;
          }
        }
        if (!matched) continue;
        if (!entry.syllables.last.startsWith(syllables.last)) continue;

        for (final word in _sortByFrequency(
          entry.key,
          entry.words,
          contextWord: contextWord,
        )) {
          if (seenWords.add(word)) {
            matches.add((key: entry.key, word: word));
          }
        }
      }
    }

    collect(userEntries);
    collect(builtInEntries);
    return matches;
  }

  List<String> _sortByFrequency(
    String key,
    List<String> items, {
    String? contextWord,
  }) {
    return _rankByMemory(items, (word) => (key: key, word: word), contextWord);
  }

  List<T> _rankByMemory<T>(
    List<T> items,
    _PhraseMatch Function(T) identify,
    String? contextWord,
  ) {
    if (!_hasActiveMemory || items.length <= 1) return items;
    final preferred = <({int index, int score, int lastUsed})>[];
    final rest = <T>[];
    for (final (index, item) in items.indexed) {
      final (:key, :word) = identify(item);
      final score = _candidateMemoryScore(key, word, contextWord: contextWord);
      if (score == 0) {
        rest.add(item);
        continue;
      }
      preferred.add((
        index: index,
        score: score,
        lastUsed: _candidateLastUsed(key, word, contextWord: contextWord),
      ));
    }
    if (preferred.isEmpty) return items;
    preferred.sort((a, b) {
      final frequency = b.score.compareTo(a.score);
      if (frequency != 0) return frequency;
      final recency = b.lastUsed.compareTo(a.lastUsed);
      return recency != 0 ? recency : a.index.compareTo(b.index);
    });
    return [for (final item in preferred) items[item.index], ...rest];
  }
}

class _PhraseEntry {
  const _PhraseEntry({
    required this.key,
    required this.syllables,
    required this.words,
  });

  final String key;
  final List<String> syllables;
  final List<String> words;

  Iterable<_PhraseMatch> get matches =>
      words.map((word) => (key: key, word: word));

  void indexInitials(Map<String, List<_PhraseEntry>> index) {
    if (syllables.length < 2) return;
    final initials = syllables.map((part) => part[0]).join();
    (index[initials] ??= []).add(this);
    final digits = t9DigitsOf(initials);
    for (var end = 2; end <= digits.length; end++) {
      (index[digits.substring(0, end)] ??= []).add(this);
    }
  }

  bool matchesLock(String? lock) =>
      lock == null || key == lock || key.startsWith("$lock'");

  // The index already matched the input without separators. Any explicit
  // separator must fall between syllables, including after a locked reading.
  List<int>? matchBoundaries(String raw) {
    final ends = <int>[];
    var start = 0;
    for (final syllable in syllables) {
      final end = start + syllable.length;
      if (end > raw.length || raw.substring(start, end).contains("'")) {
        return null;
      }
      ends.add(end);
      start = PinyinEngine._t9SkipSeparators(raw, end);
    }
    return start == raw.length ? ends : null;
  }
}

class _TopicPhraseIndex {
  final full = <String, List<_PhraseEntry>>{};
  final initials = <String, List<_PhraseEntry>>{};

  List<_PhraseEntry>? match(String input, String? lock) {
    final separated = input.contains("'");
    final entries = full[separated ? input.replaceAll("'", '') : input];
    if (entries == null || (!separated && lock == null)) return entries;
    final valid = [
      for (final entry in entries)
        if (entry.matchesLock(lock) &&
            (!separated || entry.matchBoundaries(input) != null))
          entry,
    ];
    return valid.isEmpty ? null : valid;
  }

  _TopicPhraseIndex(Map<String, List<String>> phrases) {
    for (final phrase in phrases.entries) {
      final parts = phrase.key.split("'");
      final entry = _PhraseEntry(
        key: phrase.key,
        syllables: parts,
        words: phrase.value,
      );
      final spelling = parts.join();
      (full[spelling] ??= []).add(entry);
      (full[t9DigitsOf(spelling)] ??= []).add(entry);
      entry.indexInitials(initials);
    }
  }
}

class _PhraseScores {
  final _next = <String, _PhraseScores>{};
  double _score = 0;

  void clear() => _next.clear();

  void add(List<String> parts, double weight) {
    var node = this;
    for (final syllable in parts.reversed) {
      node = node._next.putIfAbsent(syllable, _PhraseScores.new);
    }
    final score = weight * parts.length;
    if (score > node._score) node._score = score;
  }

  double lookup(List<String> previous, String last) {
    var node = _next[last];
    var best = 0.0;
    for (var index = previous.length - 1; index >= 0 && node != null; index--) {
      node = node._next[previous[index]];
      if (node != null && node._score > best) best = node._score;
    }
    return best;
  }
}

class _T9BeamState {
  static const empty = _T9BeamState(syllables: [], ends: [], score: 0);

  const _T9BeamState({
    required this.syllables,
    required this.ends,
    required this.score,
    this.trailingPartial = false,
  });

  final List<String> syllables;
  final List<int> ends;
  final double score;
  final bool trailingPartial;
}

int _compareT9States(_T9BeamState a, _T9BeamState b) {
  final byScore = b.score.compareTo(a.score);
  if (byScore != 0) return byScore;
  final length = a.syllables.length < b.syllables.length
      ? a.syllables.length
      : b.syllables.length;
  for (var index = 0; index < length; index++) {
    final order = a.syllables[index].compareTo(b.syllables[index]);
    if (order != 0) return order;
  }
  return a.syllables.length.compareTo(b.syllables.length);
}
