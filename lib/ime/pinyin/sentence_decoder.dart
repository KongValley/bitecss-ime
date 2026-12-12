import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'pinyin_data.dart';
import 't9.dart';

typedef ScoredSentence = ({String key, String text, double score});
typedef WordBoost = int Function(String key, String text, String? previous);

class SentenceDecoder {
  final _letters = <String, List<ScoredSentence>>{};
  final _digits = <String, List<ScoredSentence>>{};
  int _maxLength = 0;

  SentenceDecoder(List<int> compressed) {
    final counts = <String, int>{};
    final pronunciations = <String, String>{};
    final data = utf8.decode(gzip.decode(compressed));
    for (final line in const LineSplitter().convert(data)) {
      final fields = line.split(' ');
      counts[fields[1]] = int.parse(fields[2]);
      pronunciations[fields[1]] = fields[0];
    }
    for (final entry in kTier1PinyinChars.entries) {
      final chars = entry.value.split('');
      for (var index = 0; index < min(chars.length, 5); index++) {
        final text = chars[index];
        final frequency = (counts[text] ?? 0).clamp(200, 120000);
        final score = log(frequency) - 15.5 - 0.65 * index;
        _index(entry.key, text, score);
      }
    }
    for (final entry in kTier1PinyinPhrases.entries) {
      for (final word in entry.value.indexed) {
        final frequency = max(counts[word.$2] ?? 0, 2400);
        _index(entry.key, word.$2, log(frequency) - 12.0 - word.$1);
        pronunciations.remove(word.$2);
      }
    }
    for (final entry in pronunciations.entries) {
      if (entry.key.length == 1) continue;
      _index(entry.value, entry.key, log(counts[entry.key]!) - 15.5);
    }
  }

  void _index(String key, String text, double score) {
    final letters = key.replaceAll("'", '');
    final word = (key: key, text: text, score: score);
    (_letters[letters] ??= []).add(word);
    (_digits[t9DigitsOf(letters)] ??= []).add(word);
    _maxLength = max(_maxLength, letters.length);
  }

  static const _particles = {'吗', '吧', '了', '啊', '呀'};
  static const _continuations = <String, Set<String>>{
    '我': {'想', '要', '去', '先', '在', '把', '能', '可以', '现在', '已经'},
    '你': {'好', '想', '要', '去', '在', '把', '有', '有空', '可以'},
    '我们': {'一起', '明天', '现在', '先', '去'},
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
    String? context,
    WordBoost? boost,
  }) {
    final dictionary = nineKey ? _digits : _letters;
    final paths = List.generate(raw.length + 1, (_) => <_Path>[]);
    paths.first.add(_Path('', '', context, 0));
    for (var start = 0; start < raw.length; start++) {
      final frontier = paths[start];
      if (frontier.isEmpty) continue;
      final limit = min(start + _maxLength, raw.length);
      for (var end = start + 1; end <= limit; end++) {
        final matches = dictionary[raw.substring(start, end)];
        if (matches == null) continue;
        for (final word in matches) {
          final particle =
              _particles.contains(word.text) ||
              (word.text == '呢' && word.key == 'ne');
          final positionScore = particle
              ? (end == raw.length ? 3.0 : -1.0)
              : 0.0;
          for (final prior in frontier) {
            final learned = boost?.call(word.key, word.text, prior.last) ?? 0;
            final pair =
                _continuations[prior.last]?.contains(word.text) ?? false;
            final score =
                prior.score +
                word.score +
                positionScore +
                (pair ? 4.0 : 0.0) +
                min(6.0, learned * 0.25);
            final next = paths[end];
            if (next.length == 4 && next.last.score >= score) continue;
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
              _Path(key, text, word.text, score),
            );
            if (next.length > 4) next.removeLast();
          }
        }
      }
    }
    return [
      for (final path in paths.last)
        (text: path.text, key: path.key, score: path.score),
    ];
  }
}

class _Path {
  const _Path(this.key, this.text, this.last, this.score);
  final String key;
  final String text;
  final String? last;
  final double score;
}
