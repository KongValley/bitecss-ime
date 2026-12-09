import 'package:android_ime_flutter/ime/pinyin/pinyin_engine.dart';
import 'package:android_ime_flutter/ime/pinyin/pinyin_syllables.dart';
import 'package:android_ime_flutter/ime/pinyin/t9.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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

    test('composes multi-syllable sentences greedily', () {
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
}
