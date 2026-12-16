import 'package:android_ime_flutter/ime/pinyin/pinyin_engine.dart';
import 'package:android_ime_flutter/ime/pinyin/pinyin_syllables.dart';
import 'package:android_ime_flutter/ime/pinyin/t9.dart';
import 'package:android_ime_flutter/shared/ime_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('segmentPinyin', () {
    test('segments common multi-syllable strings accurately', () {
      expect(segmentPinyin('nihao').displayText, "ni'hao");
      expect(segmentPinyin('zhongguo').displayText, "zhong'guo");
      expect(segmentPinyin('shurufa').displayText, "shu'ru'fa");
      expect(segmentPinyin('women').displayText, "wo'men");
    });

    test('preserves explicit apostrophe boundary', () {
      final seg = segmentPinyin("xi'an");
      expect(seg.syllables, ['xi', 'an']);
      expect(seg.displayText, "xi'an");
      expect(segmentPinyin('xian').syllables, ['xian']);
    });

    test('keeps trailing partial syllable prefix', () {
      final seg = segmentPinyin('nih');
      expect(seg.syllables, ['ni', 'h']);
      expect(seg.hasTrailingPartial, isTrue);
      expect(seg.hasUnrecognizedTail, isFalse);
    });
  });

  group('PinyinEngine', () {
    late PinyinEngine engine;

    setUp(() {
      engine = PinyinEngine();
    });

    test('returns high-frequency single syllable Hanzi first', () {
      final candidates = engine.query('ni');
      expect(candidates, isNotEmpty);
      expect(candidates.first.text, '你');
      expect(candidates.first.consumedLength, 2);
    });

    test('matches exact phrases and alternative splits', () {
      expect(engine.query('nihao').first.text, '你好');
      expect(engine.query('zhongguo').first.text, '中国');
      expect(engine.query('shurufa').first.text, '输入法');
      expect(engine.query('hunan').any((c) => c.text == '湖南'), isTrue);
      expect(engine.query('wanan').any((c) => c.text == '晚安'), isTrue);
    });

    test('supports v as u-umlaut for nv and lv', () {
      expect(engine.query('nv').first.text, '女');
      expect(engine.query('lv').first.text, '绿');
      expect(engine.query('lve').first.text, '略');
      expect(engine.query('nve').first.text, '虐');
    });

    test('supports initial-letter abbreviations (jianpin)', () {
      expect(engine.query('nh').any((c) => c.text == '你好'), isTrue);
      expect(engine.query('zg').any((c) => c.text == '中国'), isTrue);
      expect(engine.query('srf').any((c) => c.text == '输入法'), isTrue);
    });

    test('offers and locks T9 initials when a spelling also looks like Pinyin', () async {
      await engine.warmUpFullDictionary();
      final result = engine.decodeT9('27');
      expect(result.leadingSyllables, containsAll(['a', 'b', 'c']));
      expect(result.candidates.map((item) => item.text), contains('测试'));
      expect(engine.decodeT9('64').candidates.first.text, '你');
      expect(engine.decodeT9('64', lockedSyllable: "n'h").candidates.first.text, '你好');
      expect(engine.decodeT9('64426').candidates.first.text, '你好');

      final first = engine.decodeT9('27', lockedSyllable: 'c');
      expect(first.lockedKey, 'c');
      expect(first.nextSyllables, contains('s'));
      expect(first.candidates.map((item) => item.text), contains('测试'));

      final complete = engine.decodeT9('27', lockedSyllable: "c's");
      expect(complete.lockedKey, "c's");
      expect(complete.candidates.map((item) => item.text), containsAll(['城市', '测试', '超市']));
      for (final candidate in complete.candidates) {
        expect(candidate.consumedLength, 2);
        expect(candidate.pinyinKey, matches(RegExp("^c[a-z]*'s")));
      }
      expect(engine.decodeT9('27', maxResults: 1).candidates, hasLength(1));
    });

    test('T9 initials preserve vowel alternatives, names and separators', () {
      for (final sample in const {
        'aq': '安全',
        'oe': '偶尔',
        'eq': '而且',
        'ecy': '二次元',
        'mh': '漫画',
        'dm': '动漫',
        'srf': '输入法',
      }.entries) {
        final digits = t9DigitsOf(sample.key);
        for (final raw in [digits, digits.split('').join("'")]) {
          var result = engine.decodeT9(raw);
          var options = result.leadingSyllables;
          final selected = <String>[];
          for (final initial in sample.key.split('')) {
            expect(options, contains(initial), reason: sample.key);
            selected.add(initial);
            result = engine.decodeT9(raw, lockedSyllable: selected.join("'"));
            expect(result.lockedKey, selected.join("'"));
            options = result.nextSyllables;
          }
          final word = result.candidates.firstWhere((c) => c.text == sample.value);
          expect(word.consumedLength, raw.length);
        }
      }
    });

    test('long personal T9 initials follow typing memory settings', () {
      const key = "zhang'xiao'ming'lao'shi";
      const text = '张晓明老师';
      engine.recordUserPhrase(key, text);
      final digits = t9DigitsOf('zxmls');
      List<String> choices() => engine
          .decodeT9(digits, lockedSyllable: "z'x'm'l's")
          .candidates.map((c) => c.text).toList();
      expect(choices(), contains(text));
      engine.memoryEnabled = false;
      expect(choices(), isNot(contains(text)));
      engine.memoryEnabled = true;
      engine.removeMemoryEntry(key, text);
      expect(choices(), isNot(contains(text)));
    });

    test('mixed initials, adjacent typos and retroflex variants keep full consumption', () {
      for (final entry in {'shurf': '输入法', 'nihoa': '你好', 'zongguo': '中国'}.entries) {
        final word = engine.query(entry.key).firstWhere((item) => item.text == entry.value);
        expect(word.consumedLength, entry.key.length);
      }
      expect(engine.query('nihao').first.text, '你好');
      expect(engine.query("ni'ho'a").any((word) => word.text == '你好'), isFalse);
    });

    test('composes multi-syllable sentences', () {
      final candidates = engine.query('nihaoshijie');
      expect(candidates, isNotEmpty);
      expect(candidates.first.text, '你好世界');
      expect(candidates.first.consumedLength, 11);
    });

    test('supports partial phrase selection leaving remaining Pinyin', () {
      final candidates = engine.query('nihaoma');
      final nihao = candidates.firstWhere((c) => c.text == '你好');
      expect(nihao.consumedLength, 5);
    });

    test('boosts user-selected candidate in subsequent queries', () {
      final before = engine.query('shi');
      final target = before.firstWhere((c) => c.text == '事');
      expect(before.first.text, isNot('事'));

      engine.recordSelection(target);
      final after = engine.query('shi');
      expect(after.first.text, '事');
    });

    test('warms up full-Unicode Tier-2 dictionary cleanly', () async {
      await engine.warmUpFullDictionary();
      expect(engine.isWarmedUp, isTrue);

      // Rare character outside Tier-1 curated list should now appear.
      final results = engine.query('qiong', maxResults: 100);
      expect(results.length, greaterThan(2));
      expect(results.any((c) => c.text == '穹'), isTrue);
    });
  });

  group('T9 nine-key decoding', () {
    late PinyinEngine engine;

    setUp(() {
      engine = PinyinEngine();
    });

    test('decodes digit strings into the expected Pinyin and phrase', () {
      final nihao = engine.decodeT9('64426');
      expect(nihao.display, "ni'hao");
      expect(nihao.candidates.first.text, '你好');
      expect(nihao.candidates.first.consumedLength, 5);

      final zhongguo = engine.decodeT9('94664486');
      expect(zhongguo.display, "zhong'guo");
      expect(zhongguo.candidates.first.text, '中国');

      final shurufa = engine.decodeT9('7487832');
      expect(shurufa.display, "shu'ru'fa");
      expect(shurufa.candidates.first.text, '输入法');
    });

    test('keeps single-syllable Hanzi for every matching syllable', () {
      final result = engine.decodeT9('64');
      expect(result.display, 'ni');
      expect(result.candidates.first.text, '你');
      expect(result.candidates.first.consumedLength, 2);
      expect(result.candidates.any((c) => c.text == '米'), isTrue);
    });

    test('offers phrase candidates while the last syllable is incomplete', () {
      final result = engine.decodeT9('644');
      expect(result.display, "ni'h");
      expect(result.candidates.first.text, '你好');
      expect(result.candidates.first.consumedLength, 3);
    });

    test('exact learned T9 phrases survive warm-up and narrow beams', () async {
      const key = "zhang'xiao'ming'lao'shi";
      const text = '张晓明老师';
      const digits = '9426494266464526744';
      engine.recordUserPhrase(key, text);
      expect(engine.decodeT9(digits).candidates.first.text, text);
      final snapshot = engine.exportTypingMemory();
      await engine.warmUpFullDictionary();
      engine.loadTypingMemory(snapshot);
      for (var i = 1; i < digits.length; i++) {
        engine.decodeT9(digits.substring(0, i));
      }
      final result = engine.decodeT9(digits, maxResults: 1);
      expect(result.display, key);
      expect(result.leadingSyllables.first, 'zhang');
      expect(result.candidates.single.text, text);
      expect(result.candidates.single.consumedLength, digits.length);

      final separated = engine.decodeT9("94264'94266464526744");
      expect(separated.candidates.first.text, text);
      expect(separated.candidates.first.consumedLength, digits.length + 1);
      for (final other in [
        engine.decodeT9("94'26494266464526744"),
        engine.decodeT9(digits, lockedSyllable: 'xiang'),
      ]) {
        expect(other.candidates.map((item) => item.text), isNot(contains(text)));
      }
      engine.memoryEnabled = false;
      expect(engine.decodeT9(digits).candidates.first.text, isNot(text));
      engine.memoryEnabled = true;
      engine.removeMemoryEntry(key, text);
      expect(engine.decodeT9(digits).candidates.first.text, isNot(text));
      for (final entry in const {
        "zhang'xiao'yu'lao'shi": '张小雨老师',
        "zhang'jia'ming'lao'shi": '张佳明老师',
        "zhang'yu'xin'tong'xue": '张雨欣同学',
      }.entries) {
        engine.recordUserPhrase(entry.key, entry.value);
        final input = t9DigitsOf(entry.key.replaceAll("'", ''));
        expect(engine.decodeT9(input).candidates.first.text, entry.value);
      }
    });

    test('same digits respect frequency, recency and locked readings', () {
      engine.recordUserPhrase("feng'luo", '冯洛');
      engine.recordUserPhrase("deng'luo", '邓洛');
      const digits = '3364586';
      expect(engine.decodeT9(digits).candidates.first.text, '邓洛');
      engine.recordUserPhrase("feng'luo", '冯洛');
      expect(engine.decodeT9(digits).candidates.first.text, '冯洛');
      final locked = engine.decodeT9(digits, lockedSyllable: 'deng');
      expect(locked.candidates.first.text, '邓洛');
      expect(locked.candidates.map((item) => item.text), isNot(contains('冯洛')));
    });

    test('T9 keeps matching sentences and prefixes across reading locks', () async {
      await engine.warmUpFullDictionary();
      const key = "tuan'dui'fa'bu'le'xin'de'ban'ben";
      final parts = key.split("'");
      final digits = parts.map(t9DigitsOf).toList();
      for (final input in [digits.join(), digits.join("'")]) {
        for (var count = 1; count <= parts.length; count++) {
          final lock = parts.take(count).join("'");
          final result = engine.decodeT9(input, lockedSyllable: lock);
          final sentence = result.candidates.firstWhere((c) => c.text == '团队发布了新的版本');
          expect(sentence.pinyinKey, key);
          expect(sentence.consumedLength, input.length);
          final prefix = result.candidates.firstWhere((c) => c.text == '团队发布');
          final remaining = input.substring(prefix.consumedLength).replaceAll("'", '');
          expect(remaining, digits.skip(4).join());
        }
      }
    });

    test('T9 filters competing readings in sentences and partial words', () async {
      await engine.warmUpFullDictionary();
      final digits = t9DigitsOf('womenyiqiquchifanba');
      for (final lock in ["wo'men", "wo'nen"]) {
        final result = engine.decodeT9(digits, lockedSyllable: lock);
        expect(result.lockedKey, lock);
        for (final candidate in result.candidates) {
          final key = candidate.pinyinKey;
          expect(key == 'wo' || key == lock || key.startsWith("$lock'"), isTrue,
              reason: '$lock returned $key');
        }
      }
    });

    test('incremental T9 matches a fresh search across edits and beam changes', () async {
      await engine.warmUpFullDictionary();
      final digits = t9DigitsOf('zhongguorenminyinhang');
      final inputs = [
        for (var i = 1; i <= digits.length; i++) digits.substring(0, i),
        '3364', '33644', '336448', '33644', '336442', "3364'482",
      ];
      for (final input in inputs) {
        final incremental = engine.decodeT9(input);
        engine.clearT9Prefix();
        final fresh = engine.decodeT9(input);
        expect(incremental.display, fresh.display, reason: input);
        expect(incremental.leadingSyllables, fresh.leadingSyllables, reason: input);
        expect(
          incremental.candidates.map((c) => (c.text, c.pinyinKey, c.consumedLength)),
          fresh.candidates.map((c) => (c.text, c.pinyinKey, c.consumedLength)),
          reason: input,
        );
      }
    });

    test('measures consumedLength in digits for partial selection', () {
      final result = engine.decodeT9('6442626');
      final nihao = result.candidates.firstWhere((c) => c.text == '你好');
      expect(nihao.consumedLength, 5);
    });

    test('ignores digits without letters', () {
      expect(engine.decodeT9('').display, '');
      expect(engine.decodeT9('1').candidates, isEmpty);
    });

    test('maps letters and u-umlaut syllables to digits', () {
      expect(t9DigitsOf('nihao'), '64426');
      expect(t9DigitsOf('zhongguo'), '94664486');
      expect(t9DigitsOf('nv'), '68');
      expect(t9DigitsOf('lv'), '58');
    });

    test('decodes fenghua into 奉化 after full dictionary warm-up without Tier-2 hijacking', () async {
      await engine.warmUpFullDictionary();

      final fenghua = engine.decodeT9(t9DigitsOf('fenghua'));
      expect(fenghua.display, "feng'hua");
      expect(fenghua.candidates.first.text, '奉化');
      expect(fenghua.candidates.first.consumedLength, 7);
      expect(fenghua.leadingSyllables, containsAll(['feng', 'deng', 'fen', 'de']));

      // Short prefixes must not be hijacked by fragmented Tier-2 phrases like `e'e` (`呃呃`).
      expect(engine.decodeT9('33').candidates.first.text, '的');
      final dengOrFeng = engine.decodeT9('3364');
      expect(dengOrFeng.candidates.first.text, '等');
      // Tier-1 characters of competing syllables (`feng`) appear ahead of Tier-2 rare chars.
      final fengIndex = dengOrFeng.candidates.indexWhere((c) => c.text == '奉');
      expect(fengIndex, greaterThanOrEqualTo(0));
      expect(fengIndex, lessThan(25));

      // Other multi-syllable words stay clean after warm-up too.
      expect(engine.decodeT9(t9DigitsOf('fengjing')).candidates.first.text, '风景');
      expect(engine.decodeT9(t9DigitsOf('fenghuang')).candidates.first.text, '凤凰');
      expect(
        engine.decodeT9(t9DigitsOf('ningbo')).candidates.any((c) => c.text == '宁波'),
        isTrue,
      );
    });

    test('supports locking a leading syllable and explicit separators in T9', () async {
      await engine.warmUpFullDictionary();

      final lockedDeng = engine.decodeT9('3364482', lockedSyllable: 'deng');
      expect(lockedDeng.display, "deng'hua");
      expect(lockedDeng.candidates.any((c) => c.text == '等'), isTrue);
      expect(lockedDeng.candidates.any((c) => c.text == '奉化'), isFalse);
      expect(lockedDeng.leadingSyllables, containsAll(['feng', 'deng']));

      final lockedFeng = engine.decodeT9('3364482', lockedSyllable: 'feng');
      expect(lockedFeng.display, "feng'hua");
      expect(lockedFeng.candidates.first.text, '奉化');

      // Locking a shorter syllable whose remaining tail cannot segment still
      // yields single-character candidates for that locked syllable.
      final lockedFen = engine.decodeT9('3364482', lockedSyllable: 'fen');
      expect(lockedFen.candidates.first.text, '分');
      expect(lockedFen.candidates.first.consumedLength, 3);

      // Explicit apostrophe separator splits digits cleanly.
      final separated = engine.decodeT9("94'26");
      expect(separated.display, "xi'an");
      expect(separated.candidates.first.text, '西安');
      expect(separated.candidates.first.consumedLength, 5);
    });
  });

  group('Typing preference memory', () {
    test('persists frequency, recency, user phrases, and bigrams across engine restarts', () {
      final engine1 = PinyinEngine();

      // 1. Boost alternate single character with recency tie-breaker.
      final shiBefore = engine1.query('shi');
      final shiEvent = shiBefore.firstWhere((c) => c.text == '事');
      final shiCity = shiBefore.firstWhere((c) => c.text == '市');
      engine1.recordSelection(shiEvent, timestampMs: 1000);
      engine1.recordSelection(shiCity, timestampMs: 2000);
      // Equal count (1 vs 1): more recently used `市` wins.
      expect(engine1.query('shi').first.text, '市');
      // Higher count (2 vs 1): `事` wins.
      engine1.recordSelection(shiEvent, timestampMs: 3000);
      expect(engine1.query('shi').first.text, '事');

      // 2. Learn custom multi-syllable user phrase.
      final learned = engine1.recordUserPhrase(
        "wang'xiao'ming",
        '王小明',
        timestampMs: 4000,
      );
      expect(learned, isNotNull);
      expect(learned!.isUserPhrase, isTrue);

      // 3. Learn contextual bigram (`吃` -> `饭`).
      engine1.recordBigram('吃', '饭', timestampMs: 5000);

      // Round-trip serialize and restore into a brand new engine instance.
      final exported = engine1.exportTypingMemory(recentEmojis: const ['🔥']);
      final restoredSnapshot = TypingMemorySnapshot.fromMap(exported.toMap());
      expect(restoredSnapshot, exported);

      final engine2 = PinyinEngine();
      engine2.loadTypingMemory(restoredSnapshot);

      // Frequency preference survived restart.
      expect(engine2.query('shi').first.text, '事');

      // Custom phrase works in 26-key exact, prefix, jianpin, sentence, and T9.
      expect(engine2.query('wangxiaoming').first.text, '王小明');
      expect(engine2.query('wangxiaom').first.text, '王小明');
      expect(engine2.query('wxm').first.text, '王小明');
      expect(
        engine2.query('woxihuanwangxiaoming').first.text,
        '我喜欢王小明',
      );
      expect(
        engine2.decodeT9(t9DigitsOf('wangxiaoming')).candidates.first.text,
        '王小明',
      );
      expect(engine2.decodeT9('996').candidates.first.text, '王小明');

      // Contextual bigram boosts `饭` after `吃` without polluting neutral query.
      final neutralFan = engine2.query('fan').first.text;
      final afterEat = engine2.query('fan', contextWord: '吃').first.text;
      expect(afterEat, '饭');
      expect(neutralFan, isNot('饭'));
    });

    test('T9 boosts user-preferred single char across competing syllables', () {
      final engine = PinyinEngine();
      final before = engine.decodeT9('3364');
      expect(before.candidates.first.text, '等');
      final fengChar = before.candidates.firstWhere((c) => c.text == '奉');

      engine.recordSelection(fengChar);
      final after = engine.decodeT9('3364');
      expect(after.candidates.first.text, '奉');
    });

    test('respects memoryEnabled toggle, individual deletion, and clearAll', () {
      final engine = PinyinEngine();
      engine.recordUserPhrase("ku'luo", '库洛');
      expect(engine.query('kuluo').first.text, '库洛');
      expect(engine.query('kl').first.text, '库洛');
      expect(engine.decodeT9('58586').candidates.first.text, '库洛');

      // Pausing memory hides learned preferences without deleting them.
      engine.memoryEnabled = false;
      expect(engine.query('kuluo').first.text, isNot('库洛'));
      // Selections made while disabled are ignored.
      engine.recordUserPhrase("lin'shuo", '林硕');
      engine.memoryEnabled = true;
      expect(engine.query('kuluo').first.text, '库洛');
      expect(engine.query('linshuo').any((c) => c.text == '林硕'), isFalse);

      // Removing one entry removes custom phrase from all indexes.
      engine.removeMemoryEntry("ku'luo", '库洛');
      expect(engine.query('kuluo').any((c) => c.text == '库洛'), isFalse);
      expect(engine.query('kl').any((c) => c.text == '库洛'), isFalse);

      // Clearing resets all remaining preferences.
      final shiAlt = engine.query('shi').firstWhere((c) => c.text == '事');
      engine.recordSelection(shiAlt);
      expect(engine.query('shi').first.text, '事');
      engine.clearTypingMemory();
      expect(engine.query('shi').first.text, isNot('事'));
      expect(engine.exportTypingMemory().isEmpty, isTrue);
    });
  });
}
