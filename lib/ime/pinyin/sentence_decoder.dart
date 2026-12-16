import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'anime_game_phrases.dart';
import 'character_model.dart';
import 'pinyin_data.dart';
import 't9.dart';

typedef ScoredSentence = ({String key, String text, double score});
typedef WordBoost = int Function(String key, String text, String? previous);
typedef _Word = ({String key, String text, double score, String tag});

/// Word positions in the decoder count digits, while the draft also counts
/// typed separators. Check each reading before pruning competing word paths.
class T9ReadingConstraints {
  final _locked = <int, String>{};
  final _boundaries = <int>{};

  T9ReadingConstraints(String input, String? lockedKey) {
    var offset = 0;
    for (final syllable in lockedKey?.split("'") ?? const <String>[]) {
      _locked[offset] = syllable;
      offset += syllable.length;
    }
    for (var i = 0; i < input.length; i++) {
      if (input[i] == "'") _boundaries.add(i - _boundaries.length);
    }
  }

  bool accepts(int start, String key) {
    var offset = start;
    for (final syllable in key.split("'")) {
      final locked = _locked[offset];
      if (locked != null && locked != syllable) return false;
      final end = offset + syllable.length;
      if (_boundaries.any((pos) => offset < pos && pos < end)) return false;
      offset = end;
    }
    return true;
  }

  int rawLength(int digits) =>
      digits + _boundaries.where((pos) => pos <= digits).length;
}

class SentenceDecoder {
  static const _beamWidth = 4;
  final CharacterModel _model;
  final _letters = <String, List<_Word>>{};
  final _digits = <String, List<_Word>>{};
  int _maxLength = 0;

  SentenceDecoder(List<int> compressed, this._model) {
    final curated = {
      for (final words in kTier1PinyinPhrases.values) ...words,
      for (final words in kAnimeGamePhrases.values) ...words,
    };
    final metadata = <String, ({int count, String tag})>{};
    final data = utf8.decode(gzip.decode(compressed));
    for (final line in const LineSplitter().convert(data)) {
      final fields = line.split(' ');
      final text = fields[1];
      final count = int.parse(fields[2]);
      final tag = fields.length > 3 ? fields[3] : '';
      if (text.length == 1 || curated.contains(text)) {
        metadata[text] = (count: count, tag: tag);
      } else {
        _index(fields[0], text, log(count) - 16.0, tag);
      }
    }
    for (final entry in kTier1PinyinChars.entries) {
      final chars = entry.value.split('');
      for (var index = 0; index < min(chars.length, 5); index++) {
        final text = chars[index];
        final info = metadata[text];
        final frequency = (info?.count ?? 0).clamp(200, 600000);
        // The corpus counts all readings together. Avoid assigning the
        // frequency of particles like le to their much rarer readings.
        final reading = _dominantReading[text];
        final rare = reading != null && reading != entry.key;
        final score = log(frequency) - 17.0 - 0.45 * index - (rare ? 5 : 0);
        final tag = text == '家' ? 'n' : info?.tag ?? '';
        _index(entry.key, text, score, rare ? '' : tag);
      }
    }
    for (final entry in kTier1PinyinPhrases.entries) {
      for (final word in entry.value.indexed) {
        final info = metadata[word.$2];
        final frequency = max(info?.count ?? 0, 2400);
        final score = log(frequency) - 14.4 - 0.5 * word.$1;
        _index(entry.key, word.$2, score, info?.tag ?? '');
      }
    }
    for (final entry in kAnimeGamePhrases.entries) {
      for (final text in entry.value) {
        final info = metadata[text];
        // Short names often share a reading with everyday words. Retain
        // corpus frequencies and give longer, distinctive titles more weight.
        final score = text.length == 2
            ? log(info?.count ?? 400) - 16.0
            : log(max(info?.count ?? 0, 2400)) - 14.4;
        _index(entry.key, text, score, info?.tag ?? 'n');
      }
    }
    for (final dictionary in [_letters, _digits]) {
      for (final matches in dictionary.values) {
        if (matches.length > 1) {
          matches.sort((a, b) => b.score.compareTo(a.score));
        }
      }
    }
  }

  void _index(String key, String text, double score, String tag) {
    final letters = key.replaceAll("'", '');
    // Balance multi-character entries against a chain of common singletons.
    final word = (
      key: key,
      text: text,
      score: text.length > 1 ? score + 1 : score,
      tag: tag,
    );
    (_letters[letters] ??= []).add(word);
    (_digits[t9DigitsOf(letters)] ??= []).add(word);
    _maxLength = max(_maxLength, letters.length);
  }

  // A prefix may use a different syllable split than the main segmentation.
  // Match actual input positions so selecting it keeps the correct remainder.
  Iterable<ScoredSentence> phrases(
    String raw, {
    required bool nineKey,
    bool prefixes = false,
    T9ReadingConstraints? constraints,
  }) sync* {
    final dictionary = nineKey ? _digits : _letters;
    final longest = prefixes ? min(_maxLength, raw.length - 1) : raw.length;
    final shortest = prefixes ? 2 : raw.length;
    for (var end = longest; end >= shortest; end--) {
      final matches = dictionary[raw.substring(0, end)];
      if (matches == null) continue;
      var emitted = 0;
      for (final word in matches) {
        if (word.text.length < 2) continue;
        if (constraints != null && !constraints.accepts(0, word.key)) continue;
        yield (text: word.text, key: word.key, score: word.score);
        if (++emitted == _beamWidth) break;
      }
    }
  }

  static const _dominantReading = {
    '了': 'le',
    '着': 'zhe',
    '的': 'de',
    '还': 'hai',
    '都': 'dou',
    '和': 'he',
    '个': 'ge',
    '得': 'de',
    '没': 'mei',
    '这': 'zhe',
    '说': 'shuo',
    '那': 'na',
    '为': 'wei',
    '给': 'gei',
  };

  // Coarse Jieba tags: noun, verb, adjective, adverb, time, numeral,
  // classifier, pronoun, location. Keep these weaker than learned pairs.
  static double _transition(_Path prior, _Word word) {
    if (prior.tag == 'ns' && word.tag == 'ns') return 3;
    final previous = prior.tag == 'ns' ? 'n' : prior.tag;
    // An ordinal marker normally precedes a number or a counted unit.
    if (prior.last == '第') return word.tag == 'm' ? 3 : -3;
    switch (word.text) {
      case '了':
        if (previous == 'v' || previous == 'a') return 1;
        return prior.text.isEmpty ? -3 : 0;
      case '着':
        return previous == 'v' ? 2 : -2;
      case '的':
        return previous == 'a' || previous == 'r' ? 2 : 0.5;
      case '地':
        if (word.key == 'de') {
          return previous == 'd' || previous == 'a' ? 2 : -2;
        }
        return prior.text.isEmpty ? -2 : 0;
      case '们':
        return previous == 'n' || previous == 'r' ? 2 : -2;
    }
    if (word.tag == 'q' &&
        previous != 'm' &&
        prior.last != '这' &&
        prior.last != '那') {
      return -1;
    }
    if (prior.text.isEmpty && word.tag == 'm' && word.text.length > 1) {
      if (word.text.startsWith('第')) return 0;
      return -1.5;
    }
    if (previous == 't' && word.tag == 'm' && word.text.endsWith('点')) {
      return 3;
    }
    return _tagScores[previous]?[word.tag == 'ns' ? 'n' : word.tag] ?? 0;
  }

  static const _tagScores = <String, Map<String, double>>{
    'm': {'q': 2.5},
    'q': {'n': 0.8},
    'a': {'n': 0.8},
    'd': {'v': 0.8, 'n': -1},
    'r': {'v': 0.8},
    'n': {'v': 0.4, 'a': 0.4, 'd': 0.4, 'f': 0.8},
    't': {'v': 0.4, 'a': 0.4, 'd': 0.4, 'f': 0.8},
    'p': {'p': -1},
  };

  static const _particles = {'吗', '吧', '了', '啊', '呀'};
  static const _continuations = <String, Set<String>>{
    '我': {'想', '要', '去', '先', '在', '把', '能', '可以', '现在', '已经', '收到'},
    '你': {'好', '想', '要', '去', '在', '把', '有', '有空', '可以'},
    '可以': {'帮', '去', '用', '把', '先', '在', '选择', '通过'},
    '我们': {'一起', '明天', '现在', '先', '去'},
    '到': {'家', '学校', '公司', '车站', '时候', '这里', '那里'},
    '去': {'上班', '学校', '公司', '超市', '医院', '吃饭', '看看'},
    '请': {'问', '等', '等一下', '帮', '稍等', '注意'},
    '吃': {'饭', '过', '什么', '完', '点'},
    '吃过': {'饭', '早饭', '午饭', '晚饭', '了', '吗'},
    '先': {'去', '走', '看看', '回家', '回去', '把', '到'},
    '给': {'我', '你', '他', '她', '大家'},
    '发给': {'我', '你', '他', '她', '大家'},
    '几点': {'见', '到', '走', '去', '出发', '开会', '回去'},
    '明天': {'早上', '上午', '晚上', '下午', '几点', '见'},
    '晚上': {'见', '好', '去', '吃饭'},
    '在': {'家', '公司', '学校', '地铁', '上班', '开会'},
    '地铁': {'站', '里', '上', '口'},
  };

  List<ScoredSentence> decode(
    String raw, {
    required bool nineKey,
    T9ReadingConstraints? constraints,
    String? context,
    WordBoost? boost,
    bool includePrefixes = false,
  }) {
    final dictionary = nineKey ? _digits : _letters;
    // Skip partial spellings and dead ends before scoring any paths. A word
    // may only end where the remaining suffix also has a complete parse.
    final suffixes = List.generate(raw.length, (_) => <(int, List<_Word>)>[]);
    for (var start = raw.length - 1; start >= 0; start--) {
      final limit = min(start + _maxLength, raw.length);
      for (var end = start + 1; end <= limit; end++) {
        if (end < raw.length && suffixes[end].isEmpty) continue;
        final matches = dictionary[raw.substring(start, end)];
        if (matches == null) continue;
        final valid = constraints == null
            ? matches
            : matches.where((word) => constraints.accepts(start, word.key)).toList();
        if (valid.isNotEmpty) suffixes[start].add((end, valid));
      }
    }
    if (raw.isEmpty || suffixes.first.isEmpty) return const [];
    // Short queries rely on the curated conversational ranking. Give the
    // statistical model more influence as contextual evidence accumulates.
    final languageWeight = ((raw.length - 11) / 9).clamp(0.11, 0.9);
    final paths = List.generate(raw.length + 1, (_) => <_Path>[]);
    final history = context == null
        ? CharacterModel.start
        : _model
              .extend(
                CharacterModel.start,
                context.substring(max(0, context.length - 3)),
                finalWord: false,
              )
              .history;
    paths.first.add(_Path('', '', context, '', 0, history));
    for (var start = 0; start < raw.length; start++) {
      final frontier = paths[start];
      if (frontier.isEmpty) continue;
      final initial = start == 0 && (context == null || context.isEmpty);
      final weight = initial ? languageWeight * 0.75 : languageWeight;
      for (final (end, matches) in suffixes[start]) {
        final next = paths[end];
        // Keep one extra alternative at the end only. Intermediate positions
        // dominate work on long input, especially with ambiguous T9 digits.
        final width = end == raw.length ? _beamWidth + 1 : _beamWidth;
        for (final word in matches) {
          final particle =
              end == raw.length &&
              ((_particles.contains(word.text) && word.key != 'liao') ||
                  (word.text == '呢' && word.key == 'ne'));
          final positionScore = particle ? 3.0 : 0.0;
          for (final prior in frontier) {
            var score = prior.score + word.score + positionScore;
            if (prior.continuations?.contains(word.text) ?? false) {
              score += 4;
            }
            if (boost != null) {
              score += min(6.0, boost(word.key, word.text, prior.last) * 0.25);
            }
            score += _transition(prior, word);
            // Skip the character trie when even a perfect language score
            // cannot enter the beam. Include the terminal character.
            if (next.length == width) {
              final upperBound = CharacterModel.maxScore(
                word.text.length,
                finalWord: end == raw.length,
              );
              if (next.last.score >= score + upperBound * weight) continue;
            }
            final language = _model.extend(
              prior.history,
              word.text,
              finalWord: end == raw.length,
            );
            score += language.score * weight;
            if (next.length == width && next.last.score >= score) continue;
            final text = prior.text + word.text;
            final duplicate = next.indexWhere((path) => path.text == text);
            if (duplicate >= 0) {
              if (next[duplicate].score >= score) continue;
              next.removeAt(duplicate);
            }
            final key = start == 0 ? word.key : "${prior.key}'${word.key}";
            final index = next.indexWhere((path) => path.score < score);
            next.insert(
              index < 0 ? next.length : index,
              _Path(
                key,
                text,
                word.text,
                word.tag,
                score,
                language.history,
                prior,
              ),
            );
            if (next.length > width) next.removeLast();
          }
        }
      }
    }
    final results = [
      for (final path in paths.last)
        (text: path.text, key: path.key, score: path.score),
    ];
    // Offer complete word boundaries from the leading sentence. This lets a
    // user accept its correct beginning and fix only the ambiguous suffix.
    if (includePrefixes && paths.last.isNotEmpty) {
      var prefix = paths.last.first.previous;
      while (prefix != null && prefix.text.length >= 3) {
        results.add((text: prefix.text, key: prefix.key, score: prefix.score));
        prefix = prefix.previous;
      }
    }
    return results;
  }
}

class _Path {
  _Path(
    this.key,
    this.text,
    this.last,
    this.tag,
    this.score,
    this.history, [
    this.previous,
  ]) : continuations = SentenceDecoder._continuations[last];
  final String key;
  final String text;
  final String? last;
  final String tag;
  final CharacterHistory history;
  final _Path? previous;
  final Set<String>? continuations;
  final double score;
}
