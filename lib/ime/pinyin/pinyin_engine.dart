import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pinyin/pinyin.dart';

import '../../shared/ime_models.dart';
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
}

class PinyinEngine {
  PinyinEngine() {
    _buildInitialIndexes();
  }

  static const int maxMemoryEntries = 1000;
  static const int maxBigramEntries = 500;

  final Map<String, List<String>> _tier2Chars = {};
  final Map<String, List<String>> _tier2Phrases = {};
  final Set<String> _commonTier2PhraseKeys = {};
  final Map<String, List<_PhraseEntry>> _prefixPhraseIndex = {};
  final Map<String, List<_PhraseEntry>> _initialPhraseIndex = {};
  final Map<String, List<_PhraseEntry>> _spellingIndex = {};
  final Map<String, List<_PhraseEntry>> _t9InitialPhraseIndex = {};

  final Map<String, TypingMemoryEntry> _memoryEntries = {};
  final Map<String, List<String>> _userPhrasesByKey = {};
  final Map<String, List<_PhraseEntry>> _userPrefixPhraseIndex = {};
  final Map<String, List<_PhraseEntry>> _userInitialPhraseIndex = {};
  final Map<String, List<_PhraseEntry>> _userT9InitialPhraseIndex = {};
  final Map<String, Map<String, TypingBigramEntry>> _bigrams = {};
  final _phraseScores = _PhraseScores();
  final _personalScores = _PhraseScores();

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
    final initials = parts.map((p) => p.substring(0, 1)).join();

    final entry = _PhraseEntry(key: key, syllables: parts, words: words);
    _prefixPhraseIndex.putIfAbsent(firstPrefix, () => []).add(entry);
    _initialPhraseIndex.putIfAbsent(initials, () => []).add(entry);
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
      final t9Initials = t9DigitsOf(initials);
      if (t9Initials.isNotEmpty) {
        _t9InitialPhraseIndex.putIfAbsent(t9Initials, () => []).add(entry);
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
    final data = await rootBundle.load('assets/dict/words.gz');
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final payload = await Isolate.run(() => _buildTier2Payload(bytes));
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

  static _FullDictionaryPayload _buildTier2Payload(List<int> bytes) {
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
      decoder: SentenceDecoder(bytes),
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
    _personalScores.clear();
    _userPhrasesByKey.clear();
    _userPrefixPhraseIndex.clear();
    _userInitialPhraseIndex.clear();
    _userT9InitialPhraseIndex.clear();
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
    final initials = parts.map((p) => p.substring(0, 1)).join();
    final entry = _PhraseEntry(key: key, syllables: parts, words: list);
    _userPrefixPhraseIndex.putIfAbsent(firstPrefix, () => []).add(entry);
    if (parts.length <= 6) {
      _personalScores.add(parts, 2.3);
      _userInitialPhraseIndex.putIfAbsent(initials, () => []).add(entry);
    }
    if (parts.length <= 4) {
      final t9Initials = t9DigitsOf(initials);
      if (t9Initials.isNotEmpty) {
        _userT9InitialPhraseIndex.putIfAbsent(t9Initials, () => []).add(entry);
      }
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
    if (normalized.isEmpty) return const [];
    final splits = generateAlternativeSegmentations(normalized);
    if (splits.first.syllables.isEmpty) return const [];

    return _querySegmentations(
      splits,
      inputLength: normalized.length,
      letters: normalized,
      maxResults: maxResults,
      contextWord: contextWord,
    );
  }

  /// Decodes a T9 digit string (`2`-`9`, optionally containing explicit `'`
  /// syllable separators) into its best Pinyin segmentation and ranked Hanzi
  /// candidates whose `consumedLength` counts raw input characters.
  ///
  /// When [lockedSyllable] is provided and matches a leading prefix of the
  /// first digit chunk, decoding is constrained to start with that syllable
  /// while [T9DecodeResult.leadingSyllables] still exposes all valid leading
  /// options so the user can switch or unlock.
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

    final unlockedSegmentations = generateT9Segmentations(normalized);
    final leadingSyllables = _collectT9LeadingSyllables(
      normalized,
      unlockedSegmentations,
    );

    final effectiveLock = _validateLockedT9Syllable(normalized, lockedSyllable);
    List<PinyinSegmentResult> segmentations;
    if (effectiveLock != null) {
      segmentations = generateT9Segmentations(
        normalized,
        lockedSyllable: effectiveLock,
      );
      if (segmentations.isEmpty) {
        final lockEnd = _t9SkipSeparators(normalized, effectiveLock.length);
        segmentations = [
          PinyinSegmentResult(
            syllables: List.unmodifiable([effectiveLock]),
            endIndices: List.unmodifiable([lockEnd]),
            hasTrailingPartial: false,
            hasUnrecognizedTail: lockEnd < normalized.length,
          ),
        ];
      }
    } else {
      segmentations = unlockedSegmentations;
    }

    if (segmentations.isEmpty) {
      // Fall back to 9-key initial-letter abbreviations (简拼, e.g. `773` -> `输入法`,
      // `976` -> `为什么`) when the digits cannot form full syllables.
      final jianpinCandidates = effectiveLock == null &&
              !normalized.contains("'") &&
              normalized.length >= 2 &&
              normalized.length <= 4
          ? _lookupT9Jianpin(
              normalized,
              maxResults: maxResults,
              contextWord: contextWord,
            )
          : const <PinyinCandidate>[];
      return T9DecodeResult(
        display: jianpinCandidates.isNotEmpty
            ? jianpinCandidates.first.pinyinKey
            : normalized,
        candidates: jianpinCandidates,
        leadingSyllables: leadingSyllables,
      );
    }

    final primary = segmentations.first;
    final candidates = _querySegmentations(
      segmentations,
      inputLength: normalized.length,
      letters: effectiveLock == null && !normalized.contains("'")
          ? normalized
          : '',
      t9: true,
      maxResults: maxResults,
      contextWord: contextWord,
    );

    var display = primary.hasUnrecognizedTail &&
            primary.endIndices.isNotEmpty &&
            primary.endIndices.last < normalized.length
        ? "${primary.displayText}'${normalized.substring(primary.endIndices.last)}"
        : primary.displayText;

    if (candidates.isNotEmpty &&
        candidates.first.isPhrase &&
        candidates.first.consumedLength == normalized.length &&
        candidates.first.pinyinKey != display &&
        (candidates.first.pinyinKey.split("'").length == normalized.length ||
            t9DigitsOf(candidates.first.pinyinKey.replaceAll("'", '')) == normalized) &&
        !kTier1PinyinPhrases.containsKey(primary.key) &&
        !_hasUserPhraseForKey(primary.key)) {
      display = candidates.first.pinyinKey;
    }

    return T9DecodeResult(
      display: display,
      candidates: candidates,
      leadingSyllables: leadingSyllables,
    );
  }

  List<PinyinCandidate> _lookupT9Jianpin(
    String digits, {
    int maxResults = 12,
    String? contextWord,
  }) {
    final userEntries = memoryEnabled ? _userT9InitialPhraseIndex[digits] : null;
    final builtInEntries = _t9InitialPhraseIndex[digits];
    if ((userEntries == null || userEntries.isEmpty) &&
        (builtInEntries == null || builtInEntries.isEmpty)) {
      return const [];
    }
    final results = <PinyinCandidate>[];
    final seen = <String>{};
    void collect(List<_PhraseEntry>? entries) {
      if (entries == null) return;
      for (final entry in entries) {
        for (final word in _sortByFrequency(
          entry.key,
          entry.words,
          contextWord: contextWord,
        )) {
          if (results.length >= maxResults) return;
          if (seen.add(word)) {
            results.add(
              PinyinCandidate(
                text: word,
                consumedLength: digits.length,
                pinyinKey: entry.key,
                isPhrase: true,
              ),
            );
          }
        }
      }
    }

    collect(userEntries);
    collect(builtInEntries);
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

  static String? _validateLockedT9Syllable(String raw, String? locked) {
    if (locked == null || locked.isEmpty) return null;
    if (!kValidPinyinSyllables.contains(locked)) return null;
    final digits = t9DigitsOf(locked);
    if (digits.isEmpty) return null;
    final sepIndex = raw.indexOf("'");
    final firstChunk = sepIndex >= 0 ? raw.substring(0, sepIndex) : raw;
    if (firstChunk.length < digits.length) return null;
    if (!firstChunk.startsWith(digits)) return null;
    return locked;
  }

  List<String> _collectT9LeadingSyllables(
    String raw,
    List<PinyinSegmentResult> segmentations,
  ) {
    final result = <String>[];
    final seen = <String>{};

    for (final seg in segmentations) {
      if (seg.syllables.isEmpty) continue;
      final first = seg.syllables.first;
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
  }) {
    final n = digits.length;
    if (n == 0) return const [];

    final byPosition = <int, List<_T9BeamState>>{};
    final finals = <_T9BeamState>[];

    final validLock = _validateLockedT9Syllable(digits, lockedSyllable);
    if (validLock != null) {
      final endAfterLock = _t9SkipSeparators(digits, validLock.length);
      final initial = _t9Extend(
        const _T9BeamState(syllables: [], ends: [], score: 0),
        validLock,
        validLock.length,
      );
      if (endAfterLock == n) {
        finals.add(initial);
      } else {
        byPosition[endAfterLock] = [initial];
      }
    } else {
      byPosition[_t9SkipSeparators(digits, 0)] = [
        const _T9BeamState(syllables: [], ends: [], score: 0),
      ];
    }

    for (var pos = 0; pos < n; pos++) {
      final states = byPosition.remove(pos);
      if (states == null || states.isEmpty) continue;
      if (digits[pos] == "'") {
        final nextPos = _t9SkipSeparators(digits, pos);
        if (nextPos == n) {
          finals.addAll(states);
        } else {
          (byPosition[nextPos] ??= []).addAll(states);
        }
        continue;
      }

      states.sort(_compareT9States);
      final frontier =
          states.length > beamWidth ? states.sublist(0, beamWidth) : states;
      final remaining = n - pos;
      final maxLen = remaining < 6 ? remaining : 6;

      for (var len = 1; len <= maxLen; len++) {
        final nextPos = pos + len;
        if (digits[nextPos - 1] == "'") break;
        final matches = kT9SyllablesByDigits[digits.substring(pos, nextPos)];
        if (matches == null) continue;
        final afterSep = _t9SkipSeparators(digits, nextPos);
        final reachesEnd = afterSep == n;
        final hasSeparatorAfter = afterSep > nextPos;
        final seenPartials = <String>{};
        var fullTaken = 0;
        var partialTaken = 0;

        for (final syllable in matches) {
          if (syllable.length == len) {
            if (fullTaken >= 16) continue;
            fullTaken++;
            for (final state in frontier) {
              final next = _t9Extend(state, syllable, nextPos);
              if (reachesEnd) {
                finals.add(next);
              } else {
                (byPosition[afterSep] ??= []).add(next);
              }
            }
          } else if (reachesEnd && !hasSeparatorAfter && partialTaken < 12) {
            final partial = syllable.substring(0, len);
            if (!seenPartials.add(partial)) continue;
            partialTaken++;
            for (final state in frontier) {
              finals.add(_t9ExtendPartial(state, partial, nextPos));
            }
          }
        }
      }
    }

    if (finals.isEmpty) return const [];
    finals.sort(_compareT9States);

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

  _T9BeamState _t9ExtendPartial(_T9BeamState state, String partial, int end) {
    // A completion phrase still needs more digits, so it earns a reduced
    // bonus and never outweighs a clean full-syllable segmentation.
    var bonus = 0.0;
    for (final completion in t9CompletionsOf(partial).take(8)) {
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
    required int inputLength,
    required String letters,
    bool t9 = false,
    int maxResults = 60,
    String? contextWord,
  }) {
    final results = <PinyinCandidate>[];
    final seenTexts = <String>{};

    void addCandidate(PinyinCandidate candidate) {
      if (results.length >= maxResults) return;
      if (seenTexts.add(candidate.text)) {
        results.add(candidate);
      }
    }

    final primary = segmentations.first;
    final primarySyllableCount = primary.syllables.length;
    var hasTier1ExactMatch = false;

    // 1. Exact full-input phrase matches across valid segmentations.
    if (t9) {
      // 1a. User-learned phrases, curated Tier-1 phrases, and user-boosted
      // Tier-2 phrases first across all full segmentations.
      for (final seg in segmentations) {
        if (seg.hasTrailingPartial || seg.hasUnrecognizedTail) continue;
        final userWords = memoryEnabled ? _userPhrasesByKey[seg.key] : null;
        final tier1 = kTier1PinyinPhrases[seg.key];
        final tier2 = _tier2Phrases[seg.key];
        final boostedTier2 = (_hasActiveMemory && tier2 != null)
            ? [
                for (final word in tier2)
                  if (_candidateMemoryScore(
                        seg.key,
                        word,
                        contextWord: contextWord,
                      ) >
                      0)
                    word,
              ]
            : const <String>[];
        if ((userWords == null || userWords.isEmpty) &&
            (tier1 == null || tier1.isEmpty) &&
            boostedTier2.isEmpty) {
          continue;
        }
        hasTier1ExactMatch = true;
        final combined = <String>[
          ...?userWords,
          ...?tier1,
          ...boostedTier2,
        ];
        final unique = <String>[];
        final seenKeyWords = <String>{};
        for (final word in combined) {
          if (seenKeyWords.add(word)) unique.add(word);
        }
        for (final word in _sortByFrequency(
          seg.key,
          unique,
          contextWord: contextWord,
        ).take(8)) {
          addCandidate(
            PinyinCandidate(
              text: word,
              consumedLength: inputLength,
              pinyinKey: seg.key,
              isPhrase: true,
            ),
          );
        }
      }
      // 1b. For 3-4 digit T9 inputs with no Tier-1 full phrase and >=2
      // syllables (e.g. `293` `bzd` -> `不知道`, `698` `mwt` -> `没问题`),
      // surface curated T9 jianpin phrases ahead of obscure Tier-2 entries.
      if (!hasTier1ExactMatch &&
          primarySyllableCount >= 2 &&
          letters.length >= 3 &&
          letters.length <= 4) {
        for (final candidate in _lookupT9Jianpin(
          letters,
          maxResults: 8,
          contextWord: contextWord,
        )) {
          addCandidate(candidate);
        }
      }
      // 1c. Tier-2 fallback phrases only for segmentations no more fragmented
      // than the primary split (so e.g. `e'e` never outranks 1-syllable `de`).
      for (final seg in segmentations) {
        if (seg.hasTrailingPartial || seg.hasUnrecognizedTail) continue;
        if (seg.syllables.length > primarySyllableCount) continue;
        for (final word in _t9RankedTier2Phrases(
          seg.key,
          contextWord: contextWord,
        )) {
          addCandidate(
            PinyinCandidate(
              text: word,
              consumedLength: inputLength,
              pinyinKey: seg.key,
              isPhrase: true,
            ),
          );
        }
      }
    } else {
      for (final seg in segmentations) {
        if (seg.hasTrailingPartial || seg.hasUnrecognizedTail) continue;
        final words = _lookupExactPhrases(seg.key);
        if (words.isEmpty) continue;
        for (final word in _sortByFrequency(
          seg.key,
          words,
          contextWord: contextWord,
        )) {
          addCandidate(
            PinyinCandidate(
              text: word,
              consumedLength: inputLength,
              pinyinKey: seg.key,
              isPhrase: true,
            ),
          );
        }
      }
    }

    if (_decoder != null &&
        letters.isNotEmpty &&
        !letters.contains("'") &&
        !hasTier1ExactMatch &&
        !kTier1PinyinPhrases.containsKey(primary.key) &&
        !_hasUserPhraseForKey(primary.key) &&
        primarySyllableCount >= 3 &&
        !primary.hasUnrecognizedTail &&
        !primary.hasTrailingPartial) {
      final sentences = _decoder!.decode(
        letters,
        nineKey: t9,
        context: contextWord,
        boost: _hasActiveMemory
            ? (key, text, previous) =>
                _candidateMemoryScore(key, text, contextWord: previous)
            : null,
      );
      for (final sentence in sentences.take(1)) {
        addCandidate(PinyinCandidate(
          text: sentence.text,
          consumedLength: inputLength,
          pinyinKey: sentence.key,
          isPhrase: true,
        ));
      }
    }
    if (t9) {
      if (!hasTier1ExactMatch &&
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
    } else if (!kTier1PinyinPhrases.containsKey(primary.key) &&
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

    // 4. Initial-letter abbreviation matches (简拼, e.g. `nh` -> `你好`, `zg` -> `中国`).
    if (!t9 &&
        letters.length >= 2 &&
        letters.length <= 6 &&
        !letters.contains("'") &&
        !kValidPinyinSyllables.contains(letters)) {
      if (memoryEnabled) {
        final userInitialEntries = _userInitialPhraseIndex[letters];
        if (userInitialEntries != null) {
          for (final entry in userInitialEntries) {
            for (final word in _sortByFrequency(
              entry.key,
              entry.words,
              contextWord: contextWord,
            )) {
              addCandidate(
                PinyinCandidate(
                  text: word,
                  consumedLength: inputLength,
                  pinyinKey: entry.key,
                  isPhrase: true,
                ),
              );
            }
          }
        }
      }
      if (letters.length <= 4) {
        final initialEntries = _initialPhraseIndex[letters];
        if (initialEntries != null) {
          for (final entry in initialEntries) {
            for (final word in _sortByFrequency(
              entry.key,
              entry.words,
              contextWord: contextWord,
            )) {
              addCandidate(
                PinyinCandidate(
                  text: word,
                  consumedLength: inputLength,
                  pinyinKey: entry.key,
                  isPhrase: true,
                ),
              );
            }
          }
        }
      }
    }

    if (!t9 && letters.length >= 3 && !letters.contains("'") &&
        !kValidPinyinSyllables.contains(letters) &&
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
      for (var len = seg.syllables.length - 1; len >= 2; len--) {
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

    // 6. Single-syllable Hanzi candidates for the leading syllable.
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

      // Pass 3: Remaining Tier-2 single characters after all Tier-1 characters.
      for (final entry in leadingEntries) {
        final tier2 = _tier2Chars[entry.syllable];
        if (tier2 == null || tier2.isEmpty) continue;
        for (final ch in tier2) {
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
          : const <({String key, String word})>[];

      for (var entryIdx = 0; entryIdx < leadingEntries.length; entryIdx++) {
        final entry = leadingEntries[entryIdx];
        final chars = _sortByFrequency(
          entry.syllable,
          _lookupSingleChars(entry.syllable),
          contextWord: contextWord,
        );
        if (entryIdx == 0 && splitPhrases.isNotEmpty) {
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

  List<String> _lookupExactPhrases(String key) {
    final user = memoryEnabled ? _userPhrasesByKey[key] : null;
    final t1 = kTier1PinyinPhrases[key];
    final t2 = _tier2Phrases[key];
    if (user == null && t1 == null && t2 == null) return const [];
    if (user == null && t2 == null) return t1!;
    if (user == null && t1 == null) return t2!;
    final merged = <String>[...?user, ...?t1, ...?t2];
    if (user == null) return merged;
    final seen = <String>{};
    return [
      for (final word in merged)
        if (seen.add(word)) word,
    ];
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

  List<({String key, String word})> _lookupSingleSyllableTwoSplitPhrases(
    String letters, {
    String? contextWord,
  }) {
    final matches = <({String key, String word})>[];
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

  List<({String key, String word})> _lookupPrefixPhrases(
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

    final matches = <({String key, String word})>[];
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
    if (!_hasActiveMemory || items.length <= 1) return items;
    final hasAnyBoost = items.any(
      (item) => _candidateMemoryScore(key, item, contextWord: contextWord) > 0,
    );
    if (!hasAnyBoost) return items;

    final indexed = items.asMap().entries.toList();
    indexed.sort((a, b) {
      final scoreA =
          _candidateMemoryScore(key, a.value, contextWord: contextWord);
      final scoreB =
          _candidateMemoryScore(key, b.value, contextWord: contextWord);
      if (scoreA != scoreB) return scoreB.compareTo(scoreA);
      if (scoreA > 0) {
        final tsA = _candidateLastUsed(key, a.value, contextWord: contextWord);
        final tsB = _candidateLastUsed(key, b.value, contextWord: contextWord);
        if (tsA != tsB) return tsB.compareTo(tsA);
      }
      return a.key.compareTo(b.key);
    });
    return [for (final e in indexed) e.value];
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
