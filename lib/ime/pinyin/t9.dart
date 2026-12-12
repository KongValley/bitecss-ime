import 'pinyin_data.dart';
import 'pinyin_syllables.dart';

/// T9 (九宫格) letter → digit mapping shared by the 9-key board and decoder.
const Map<String, String> kT9LetterToDigit = {
  'a': '2', 'b': '2', 'c': '2',
  'd': '3', 'e': '3', 'f': '3',
  'g': '4', 'h': '4', 'i': '4',
  'j': '5', 'k': '5', 'l': '5',
  'm': '6', 'n': '6', 'o': '6',
  'p': '7', 'q': '7', 'r': '7', 's': '7',
  't': '8', 'u': '8', 'v': '8',
  'w': '9', 'x': '9', 'y': '9', 'z': '9',
};

/// Letters printed on each 9-key digit cap.
const Map<String, String> kT9DigitLetters = {
  '2': 'ABC',
  '3': 'DEF',
  '4': 'GHI',
  '5': 'JKL',
  '6': 'MNO',
  '7': 'PQRS',
  '8': 'TUV',
  '9': 'WXYZ',
};

/// High-frequency Hanzi, most frequent first. A syllable whose leading Tier-1
/// character appears here is preferred when several syllables share the same
/// T9 digit string.
const String kCommonHanzi =
    '的一是不了我人在他有这个上们来到时大地为子中你说生国年着就那和要她出也得里后自以会家可下而过天去能对小多然于心学么之都好看起发当没成只如事把还用第样道想作种开美总从无情己面最女但现前些所同日手又行意动方期它头经长儿回位分爱老因很给名法间斯知世什两次使身者被高已亲其进此话常与活正感见明问力理尔点文几定本公特做外孩相西果走将月十实向声车全信重三机工物气每并别真打太新比才便夫再书部水像眼等体却加电主界门利海受听表德少克代员许先口由死安写性马光白或住难望教命花结乐色更拉东神记处让母父应直字场平报友关放至张认接告军笑院叫价数科怎料决传师观清今切病始段落政治精离服验惊希查站简述助历需究绝讲织装影算护领球技势准备城器远养房觉害食角般室须血况斤较皮谈客底园河湖草树猫狗鸟鱼雨风雪云雷春夏秋冬早晚午夜今昨哥姐弟妹叔姨爷奶姑舅姓啥哪谁吗呢吧啊哦嗯哈嘿喂哇呀啦嘛';

/// Rank assigned to syllables whose leading character is not in [kCommonHanzi].
const int kT9UncommonRank = 1 << 20;

/// Returns the T9 digit string of [letters], or an empty string when a
/// character has no digit mapping.
String t9DigitsOf(String letters) {
  final buffer = StringBuffer();
  for (var i = 0; i < letters.length; i++) {
    final digit = kT9LetterToDigit[letters[i]];
    if (digit == null) return '';
    buffer.write(digit);
  }
  return buffer.toString();
}

/// Syllable → frequency rank (lower is more frequent).
final Map<String, int> kT9SyllablePriority = _buildT9SyllablePriority();

Map<String, int> _buildT9SyllablePriority() {
  final ranks = <String, int>{};
  for (var i = 0; i < kCommonHanzi.length; i++) {
    ranks.putIfAbsent(kCommonHanzi[i], () => i);
  }
  final result = <String, int>{};
  for (final syllable in kValidPinyinSyllables) {
    final chars = kTier1PinyinChars[syllable];
    final lead = (chars == null || chars.isEmpty) ? null : chars[0];
    result[syllable] = ranks[lead] ?? kT9UncommonRank;
  }
  return Map.unmodifiable(result);
}

/// Every digit prefix → syllables whose T9 encoding starts with it, most
/// frequent first. A syllable whose length equals the prefix is a complete
/// match; longer ones only match as a trailing partial syllable.
final Map<String, List<String>> kT9SyllablesByDigits = _buildT9SyllableIndex();

Map<String, List<String>> _buildT9SyllableIndex() {
  final index = <String, List<String>>{};
  for (final syllable in kValidPinyinSyllables) {
    final digits = t9DigitsOf(syllable);
    for (var i = 1; i <= digits.length; i++) {
      index.putIfAbsent(digits.substring(0, i), () => []).add(syllable);
    }
  }
  for (final list in index.values) {
    list.sort((a, b) {
      final pa = kT9SyllablePriority[a] ?? kT9UncommonRank;
      final pb = kT9SyllablePriority[b] ?? kT9UncommonRank;
      if (pa != pb) return pa.compareTo(pb);
      if (a.length != b.length) return a.length.compareTo(b.length);
      return a.compareTo(b);
    });
  }
  return Map.unmodifiable(index);
}

final _completions = <String, List<String>>{};

List<String> t9CompletionsOf(String partialLetters) {
  if (!kValidPinyinPrefixes.contains(partialLetters)) return const [];
  return _completions.putIfAbsent(partialLetters, () => _completionsFor(partialLetters));
}

List<String> _completionsFor(String partialLetters) {
  final digits = t9DigitsOf(partialLetters);
  if (digits.isEmpty) return const [];
  final matches = kT9SyllablesByDigits[digits];
  if (matches == null) return const [];
  return List.unmodifiable([
    for (final syllable in matches)
      if (syllable.length > partialLetters.length &&
          syllable.startsWith(partialLetters))
        syllable,
  ]);
}
