import 'dart:convert';
import 'dart:io';

import 'package:android_ime_flutter/ime/pinyin/pinyin_syllables.dart';
import 'package:pinyin/pinyin.dart';

Future<void> main(List<String> arguments) async {
  if (arguments.length != 2) {
    throw ArgumentError(
      'Usage: dart run tool/build_lexicon.dart dict.txt LICENSE',
    );
  }
  final words = StringBuffer();
  final hanzi = RegExp(r'^[\u4e00-\u9fa5]{1,4}$');
  var count = 0;
  for (final line in await File(arguments.first).readAsLines()) {
    final fields = line.split(' ');
    if (fields.length != 3 || !hanzi.hasMatch(fields.first)) continue;
    final word = fields.first;
    final frequency = int.parse(fields[1]);
    if (frequency < (word.length == 1 ? 500 : 40)) continue;
    final key = PinyinHelper.getPinyinE(
      word,
      separator: "'",
    ).replaceAll('ü', 'v');
    final parts = key.split("'");
    if (parts.length != word.length ||
        !parts.every(kValidPinyinSyllables.contains)) {
      continue;
    }
    // Keep place names distinct for province/city and city/district pairs.
    final tag = fields[2] == 'ns' ? 'ns' : fields[2][0];
    words.writeln('$key $word $frequency $tag');
    count++;
  }
  await Directory('assets/dict').create(recursive: true);
  await File(arguments.last).copy('assets/dict/jieba-LICENSE.txt');
  final data = gzip.encode(utf8.encode(words.toString()));
  await File('assets/dict/words.gz').writeAsBytes(data);
  stdout.writeln('$count entries, ${data.length} compressed bytes');
}
