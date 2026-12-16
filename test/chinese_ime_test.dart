import 'package:android_ime_flutter/ime/bridge/ime_bridge.dart';
import 'package:android_ime_flutter/ime/controller/ime_controller.dart';
import 'package:android_ime_flutter/ime/pinyin/anime_game_phrases.dart';
import 'package:android_ime_flutter/ime/pinyin/pinyin_data.dart';
import 'package:android_ime_flutter/ime/pinyin/pinyin_engine.dart';
import 'package:android_ime_flutter/ime/pinyin/pinyin_syllables.dart';
import 'package:android_ime_flutter/ime/pinyin/t9.dart';
import 'package:android_ime_flutter/shared/ime_models.dart';
import 'package:android_ime_flutter/shared/ime_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestImeBridge implements ImeBridge {
  final List<String> committedTexts = [];
  final List<String> composingTexts = [];

  @override
  void setHandlers({
    StartInputCallback? onStartInput,
    StartInputViewCallback? onStartInputView,
    VoidCallback? onFinishInputView,
    VoidCallback? onSelectionReset,
    SettingsChangedCallback? onSettingsChanged,
    ConfigChangedCallback? onConfigChanged,
    ClipboardUpdatedCallback? onClipboardUpdated,
    TypingMemoryUpdatedCallback? onTypingMemoryUpdated,
  }) {}

  @override
  Future<bool> commitText(String text, {int newCursorPosition = 1}) async {
    committedTexts.add(text);
    return true;
  }

  @override
  Future<void> setComposingText(String text, {int newCursorPosition = 1}) async {
    composingTexts.add(text);
  }

  @override
  Future<void> finishComposingText() async {}

  @override
  Future<void> deleteSurroundingText({
    int beforeLength = 1,
    int afterLength = 0,
  }) async {}

  @override
  Future<void> performEnterAction() async {}

  @override
  Future<void> moveCursor(int delta) async {}

  @override
  Future<void> contextMenuAction(String action) async {}

  @override
  Future<void> hideKeyboard() async {}

  @override
  Future<void> showInputMethodPicker() async {}

  @override
  Future<void> switchToNextInputMethod() async {}

  @override
  Future<void> keyFeedback(ImeFeedbackType type) async {}

  @override
  Future<void> hapticFeedback() async {}

  @override
  Future<void> updateKeyboardHeight(double heightDp) async {}

  @override
  Future<void> updateSystemBarColor(int colorArgb, {required bool isDark}) async {}

  @override
  Future<ImeSettings> getSettings() async => const ImeSettings();

  @override
  Future<ImeSettings> saveSettings(ImeSettings settings) async => settings;

  @override
  Future<ClipboardSnapshot> getClipboardData() async => const ClipboardSnapshot();

  @override
  Future<ClipboardSnapshot> deleteClipboardItem(String id) async =>
      const ClipboardSnapshot();

  @override
  Future<ClipboardSnapshot> togglePinClipboardItem(String id) async =>
      const ClipboardSnapshot();

  @override
  Future<ClipboardSnapshot> clearClipboardHistory() async =>
      const ClipboardSnapshot();

  @override
  Future<ClipboardSnapshot> addPhrase(String text) async =>
      const ClipboardSnapshot();

  @override
  Future<ClipboardSnapshot> deletePhrase(String id) async =>
      const ClipboardSnapshot();

  @override
  Future<ClipboardSnapshot> togglePinPhrase(String id) async =>
      const ClipboardSnapshot();

  @override
  Future<TypingMemorySnapshot> getTypingMemory() async =>
      const TypingMemorySnapshot();

  @override
  Future<void> recordTypingSelection({
    required String pinyinKey,
    required String text,
    bool isUserPhrase = false,
    String? previousText,
    int? timestampMs,
  }) async {}

  @override
  Future<void> recordRecentEmoji(String emoji) async {}

  @override
  Future<TypingMemorySnapshot> deleteTypingMemoryEntry({
    required String pinyinKey,
    required String text,
  }) async =>
      const TypingMemorySnapshot();

  @override
  Future<TypingMemorySnapshot> clearTypingMemory() async =>
      const TypingMemorySnapshot();

  @override
  Future<void> openSettings() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PinyinEngine engine;

  setUpAll(() async {
    engine = PinyinEngine();
    await engine.warmUpFullDictionary();
  });

  group('中文词库完整性校验 (Dictionary Integrity)', () {
    test('动漫和游戏词条在两种布局下都能整词输入', () {
      for (final entry in kAnimeGamePhrases.entries) {
        final parts = entry.key.split("'");
        final letters = parts.join();
        expect(parts.every(kValidPinyinSyllables.contains), isTrue, reason: entry.key);
        expect(letters.length, lessThanOrEqualTo(64), reason: entry.key);
        expect(entry.value, isNotEmpty);
        expect(entry.value, hasLength(entry.value.toSet().length));
        final qwerty = engine.query(letters);
        final initials = parts.map((part) => part[0]).join();
        final abbreviated = engine.query(initials);
        final digits = t9DigitsOf(letters);
        final nine = engine.decodeT9(digits).candidates;
        final shortDigits = t9DigitsOf(initials);
        final nineAbbreviated = engine.decodeT9(shortDigits).candidates;
        for (final text in entry.value) {
          expect(text.runes.length, parts.length, reason: text);
          final full = qwerty.singleWhere((word) => word.text == text);
          expect(full.pinyinKey, entry.key, reason: text);
          expect(full.consumedLength, letters.length, reason: text);
          final short = abbreviated.singleWhere((word) => word.text == text);
          expect(short.consumedLength, initials.length, reason: text);
          expect(short.pinyinKey.split("'").map((s) => s[0]).join(), initials);
          // Alternative readings such as mi / ni can share one T9 code.
          final match = nine.singleWhere((word) => word.text == text);
          expect(match.consumedLength, digits.length, reason: text);
          expect(t9DigitsOf(match.pinyinKey.replaceAll("'", '')), digits);
          final nineShort = nineAbbreviated.singleWhere(
            (word) => word.text == text,
          );
          expect(nineShort.consumedLength, shortDigits.length, reason: text);
          final syllables = nineShort.pinyinKey.split("'");
          final reading = syllables.map((s) => s[0]).join();
          expect(t9DigitsOf(reading), shortDigits, reason: text);
        }
      }
    });

    test('every Tier-1 phrase key uses valid Pinyin syllables with non-empty words', () {
      for (final entry in kTier1PinyinPhrases.entries) {
        final parts = entry.key.split("'");
        expect(parts.length, greaterThanOrEqualTo(2), reason: 'key=${entry.key}');
        for (final syl in parts) {
          expect(
            kValidPinyinSyllables.contains(syl),
            isTrue,
            reason: 'Invalid syllable "$syl" in phrase key "${entry.key}"',
          );
        }
        expect(entry.value, isNotEmpty, reason: 'Empty words for "${entry.key}"');
        for (final word in entry.value) {
          expect(
            word.runes.length,
            parts.length,
            reason: 'Word "$word" length mismatch for "${entry.key}"',
          );
        }
      }
    });

    test('every Tier-1 single-char entry covers a valid syllable with unique characters', () {
      for (final entry in kTier1PinyinChars.entries) {
        expect(
          kValidPinyinSyllables.contains(entry.key),
          isTrue,
          reason: 'Invalid syllable "${entry.key}"',
        );
        expect(entry.value, isNotEmpty, reason: 'Empty chars for "${entry.key}"');
        final chars = entry.value.split('');
        expect(
          chars.toSet().length,
          chars.length,
          reason: 'Duplicate character inside kTier1PinyinChars["${entry.key}"]',
        );
      }
    });
  });

  group('高频中文短语与词条（9键与26键预热后全覆盖）', () {
    const everydayPhrases = <({String pinyin, String expected})>[
      // 日常问候与聊天
      (pinyin: 'nihao', expected: '你好'),
      (pinyin: 'ninhao', expected: '您好'),
      (pinyin: 'xiexie', expected: '谢谢'),
      (pinyin: 'meiguanxi', expected: '没关系'),
      (pinyin: 'duibuqi', expected: '对不起'),
      (pinyin: 'buhaoyisi', expected: '不好意思'),
      (pinyin: 'zaoshanghao', expected: '早上好'),
      (pinyin: 'wanshanghao', expected: '晚上好'),
      (pinyin: 'wanan', expected: '晚安'),
      (pinyin: 'zaijian', expected: '再见'),
      (pinyin: 'haode', expected: '好的'),
      (pinyin: 'shoudao', expected: '收到'),
      (pinyin: 'meiwenti', expected: '没问题'),
      (pinyin: 'buzhidao', expected: '不知道'),
      (pinyin: 'weishenme', expected: '为什么'),
      (pinyin: 'zenmeban', expected: '怎么办'),
      (pinyin: 'shenmeshihou', expected: '什么时候'),
      (pinyin: 'chabuduo', expected: '差不多'),
      (pinyin: 'taihaole', expected: '太好了'),
      (pinyin: 'xinkule', expected: '辛苦了'),
      (pinyin: 'shide', expected: '是的'),
      (pinyin: 'meishi', expected: '没事'),
      (pinyin: 'haoma', expected: '好吗'),
      (pinyin: 'zaina', expected: '在哪'),
      (pinyin: 'zainali', expected: '在哪里'),
      (pinyin: 'wode', expected: '我的'),
      (pinyin: 'nide', expected: '你的'),
      (pinyin: 'tade', expected: '他的'),
      (pinyin: 'zhege', expected: '这个'),
      (pinyin: 'nage', expected: '那个'),
      (pinyin: 'shibushi', expected: '是不是'),
      (pinyin: 'youmeiyou', expected: '有没有'),
      (pinyin: 'yaobuyao', expected: '要不要'),
      (pinyin: 'dengyixia', expected: '等一下'),
      (pinyin: 'zailushang', expected: '在路上'),
      (pinyin: 'zhidaole', expected: '知道了'),
      // 叠词
      (pinyin: 'kankan', expected: '看看'),
      (pinyin: 'xiangxiang', expected: '想想'),
      (pinyin: 'shishi', expected: '试试'),
      (pinyin: 'dengdeng', expected: '等等'),
      (pinyin: 'manman', expected: '慢慢'),
      (pinyin: 'haohao', expected: '好好'),
      (pinyin: 'ganggang', expected: '刚刚'),
      // 城市与地名
      (pinyin: 'fenghua', expected: '奉化'),
      (pinyin: 'ningbo', expected: '宁波'),
      (pinyin: 'hangzhou', expected: '杭州'),
      (pinyin: 'wenzhou', expected: '温州'),
      (pinyin: 'zhejiang', expected: '浙江'),
      (pinyin: 'xikou', expected: '溪口'),
      (pinyin: 'beijing', expected: '北京'),
      (pinyin: 'shanghai', expected: '上海'),
      (pinyin: 'guangzhou', expected: '广州'),
      (pinyin: 'shenzhen', expected: '深圳'),
      (pinyin: 'chengdu', expected: '成都'),
      (pinyin: 'chongqing', expected: '重庆'),
      (pinyin: 'xian', expected: '西安'),
      (pinyin: 'tiananmen', expected: '天安门'),
      // 高频重码与日常词汇
      (pinyin: 'xihuan', expected: '喜欢'),
      (pinyin: 'xiguan', expected: '习惯'),
      (pinyin: 'dianhua', expected: '电话'),
      (pinyin: 'shijie', expected: '世界'),
      (pinyin: 'shijian', expected: '时间'),
      (pinyin: 'shili', expected: '实力'),
      (pinyin: 'fangan', expected: '方案'),
      (pinyin: 'fangan', expected: '反感'),
      (pinyin: 'fengjing', expected: '风景'),
      (pinyin: 'fenghuang', expected: '凤凰'),
      (pinyin: 'dengdai', expected: '等待'),
      (pinyin: 'denglu', expected: '登录'),
      (pinyin: 'wenhua', expected: '文化'),
      (pinyin: 'gongzuo', expected: '工作'),
      (pinyin: 'shurufa', expected: '输入法'),
      (pinyin: 'weixin', expected: '微信'),
      (pinyin: 'kuaidi', expected: '快递'),
      (pinyin: 'waimai', expected: '外卖'),
      (pinyin: 'shuimitao', expected: '水蜜桃'),
      // ü / v 音节词
      (pinyin: 'lvyou', expected: '旅游'),
      (pinyin: 'lvxing', expected: '旅行'),
      (pinyin: 'nvsheng', expected: '女生'),
      (pinyin: 'nver', expected: '女儿'),
      (pinyin: 'nvpengyou', expected: '女朋友'),
      (pinyin: 'xiaolv', expected: '效率'),
      // 祝福语与常用四字
      (pinyin: 'xinniankuaile', expected: '新年快乐'),
      (pinyin: 'shengrikuaile', expected: '生日快乐'),
      (pinyin: 'shentijiankang', expected: '身体健康'),
      (pinyin: 'feichangganxie', expected: '非常感谢'),
    ];

    test('9-key T9 finds every everyday Chinese phrase within top 5 after warm-up', () {
      for (final item in everydayPhrases) {
        final digits = t9DigitsOf(item.pinyin);
        final result = engine.decodeT9(digits);
        final index = result.candidates.indexWhere((c) => c.text == item.expected);
        expect(
          index,
          allOf(greaterThanOrEqualTo(0), lessThan(5)),
          reason:
              'T9 "${item.pinyin}" ($digits) expected "${item.expected}" in top 5, '
              'got display="${result.display}", top=${result.candidates.take(6).map((c) => c.text).toList()}',
        );
      }
    });

    test('26-key full Pinyin finds every everyday Chinese phrase within top 5 after warm-up', () {
      for (final item in everydayPhrases) {
        final candidates = engine.query(item.pinyin);
        final index = candidates.indexWhere((c) => c.text == item.expected);
        expect(
          index,
          allOf(greaterThanOrEqualTo(0), lessThan(5)),
          reason:
              '26-key "${item.pinyin}" expected "${item.expected}" in top 5, '
              'got top=${candidates.take(6).map((c) => c.text).toList()}',
        );
      }
    });
  });

  group('9键重码单音节与多音节竞争 (T9 Ambiguity & Interleaving)', () {
    const ambiguousSingleSyllables = <String, List<String>>{
      '74': ['起', '日', '皮', '四'], // qi, ri, pi, si
      '94': ['西', '一', '子'], // xi, yi, zi
      '24': ['爱', '比', '此'], // ai, bi, ci
      '54': ['几', '里'], // ji, li
      '62': ['吗', '那'], // ma, na
      '64': ['你', '米'], // ni, mi
      '482': ['话', '花', '化', '刮'], // hua, gua
      '486': ['国', '过', '活', '火'], // guo, huo
      '4664': ['工', '公', '红'], // gong, hong
      '3264': ['当', '方', '放'], // dang, fang
      '3364': ['等', '风', '奉'], // deng, feng
      '5426': ['见', '叫', '连', '脸', '料'], // jian, jiao, lian, liao
      '94264': ['想', '向', '张', '长'], // xiang, zhang
      '74264': ['上', '商', '强', '抢'], // shang, qiang
      '943': ['这', '些', '写'], // zhe, xie
    };

    test('all competing Tier-1 syllables stay reachable within top 25 candidates', () {
      for (final entry in ambiguousSingleSyllables.entries) {
        final res = engine.decodeT9(entry.key);
        for (final expectedChar in entry.value) {
          final index = res.candidates.indexWhere((c) => c.text == expectedChar);
          expect(
            index,
            allOf(greaterThanOrEqualTo(0), lessThan(25)),
            reason:
                'Digits "${entry.key}" expected "$expectedChar" in top 25, '
                'got idx=$index, leads=${res.leadingSyllables}',
          );
        }
      }
    });

    test('progressive typing never produces empty candidates or archaic Tier-2 hijacks', () {
      const words = [
        'fenghua',
        'zhongguo',
        'shurufa',
        'beijing',
        'shanghai',
        'hangzhou',
        'ningbo',
        'dianhua',
        'buhaoyisi',
      ];
      const archaicJunk = {'呃呃', '峉峉', '沨沨', '坎埳', '谩谩', '守蕃', '吱喽'};
      for (final word in words) {
        final digits = t9DigitsOf(word);
        for (var i = 1; i <= digits.length; i++) {
          final sub = digits.substring(0, i);
          final res = engine.decodeT9(sub);
          expect(
            res.candidates,
            isNotEmpty,
            reason: 'Empty candidates at "$word" prefix "$sub"',
          );
          expect(
            archaicJunk.contains(res.candidates.first.text),
            isFalse,
            reason: 'Archaic Tier-2 hijack "${res.candidates.first.text}" at "$word" prefix "$sub"',
          );
        }
      }
    });
  });

  group('长句连拼、简拼与切分歧义 (Sentences, Jianpin & Splits)', () {
    test('简拼与完整音节重合时保留常用单字和专名', () {
      final words = engine.query('fan');
      expect(words.first.text, '反');
      expect(words.take(5).map((word) => word.text), contains('菲奥娜'));
      final nine = engine.decodeT9('64');
      expect(nine.candidates.first.text, '你');
      expect(nine.candidates.map((word) => word.text), contains('漫画'));
      expect(engine.query('64'), isEmpty);
    });

    test('九键元音简拼优先匹配当前长度，继续输入可选长词', () {
      final local = PinyinEngine();
      local.recordUserPhrase("ai'er", '艾尔');
      local.recordSelection(local.query('aierhaisen').first);
      final short = local.decodeT9('23', lockedSyllable: "a'e");
      expect(short.candidates.first.text, '艾尔');
      final longer = local.decodeT9('234', lockedSyllable: "a'e");
      expect(longer.nextSyllables, contains('h'));
      final full = local.decodeT9('2347', lockedSyllable: "a'e'h's");
      expect(full.candidates.first.text, '艾尔海森');
    });

    test('九键分词后的拼音显示与整词首选一致', () {
      final result = engine.decodeT9("3664'482");
      expect(result.candidates.first.text, '动画');
      expect(result.display, "dong'hua");
      expect(result.candidates.first.consumedLength, 8);
    });

    test('重码专名按实际读音学习，锁定其他读音时仍按筛选结果显示', () {
      final local = PinyinEngine();
      const digits = '265426';
      final choices = local.decodeT9(digits).candidates;
      expect(choices.first.text, '按键');
      local.recordSelection(choices.singleWhere((word) => word.text == '傲娇'));
      final learned = local.decodeT9(digits, maxResults: 1);
      expect(learned.candidates.single.text, '傲娇');
      expect(learned.display, "ao'jiao");
      expect(learned.leadingSyllables.first, 'ao');
      final locked = local.decodeT9(digits, lockedSyllable: 'an');
      expect(locked.candidates.first.text, '按键');
      expect(locked.candidates.map((word) => word.text), isNot(contains('傲娇')));

      final alias = local.query('nidouzi').first;
      local.recordSelection(alias);
      final name = local.decodeT9(t9DigitsOf('midouzi')).candidates;
      final selected = name.singleWhere((word) => word.text == '祢豆子');
      expect(selected.pinyinKey, alias.pinyinKey);
      final role = local.query('js').singleWhere((word) => word.text == '角色');
      expect(role.pinyinKey, "jue'se");
      local.recordSelection(local.query('jiaose').first);
      expect(local.query('js').first.pinyinKey, "jiao'se");
    });

    test('游戏同音词遵守选词记忆、无痕模式和手动分词', () async {
      final local = PinyinEngine();
      await local.warmUpFullDictionary();
      final digits = t9DigitsOf('mingchao');
      expect(local.query('mingchao').first.text, '明朝');
      final game = local.decodeT9(digits).candidates.singleWhere(
        (word) => word.text == '鸣潮',
      );
      expect(local.recordSelection(game)!.isUserPhrase, isFalse);
      expect(local.query('mingchao').first.text, '鸣潮');
      expect(local.decodeT9(digits).candidates.first.text, '鸣潮');
      local.memoryEnabled = false;
      expect(local.query('mingchao').first.text, '明朝');
      expect(local.query("ming'chao").first.text, '鸣潮');
      expect(local.query("min'gchao").map((c) => c.text), isNot(contains('鸣潮')));
      final locked = local.decodeT9(digits, lockedSyllable: 'min');
      expect(locked.candidates.map((c) => c.text), isNot(contains('鸣潮')));
      expect(local.decodeT9("6464'2426").candidates.first.text, '鸣潮');
    });

    test('composes multi-word sentences in both 9-key and 26-key modes', () {
      const sentences = <({String pinyin, String expected})>[
        (pinyin: 'wozaizhuifan', expected: '我在追番'),
        (pinyin: 'wozaiwanyuanshen', expected: '我在玩原神'),
        (pinyin: 'nihaoshijie', expected: '你好世界'),
        (pinyin: 'jintiantianqi', expected: '今天天气'),
        (pinyin: 'zhongguorenmin', expected: '中国人民'),
        (pinyin: 'woxihuanni', expected: '我喜欢你'),
        (pinyin: 'woqufenghua', expected: '我去奉化'),
        (pinyin: 'huijiale', expected: '回家了'),
        (pinyin: 'chifanle', expected: '吃饭了'),
        (pinyin: 'mingtianjian', expected: '明天见'),
        (pinyin: 'xiexieni', expected: '谢谢你'),
        (pinyin: 'wozaizhejiangningbo', expected: '我在浙江宁波'),
      ];

      for (final item in sentences) {
        final t9 = engine.decodeT9(t9DigitsOf(item.pinyin));
        expect(
          t9.candidates.take(5).any((c) => c.text == item.expected),
          isTrue,
          reason:
              'T9 sentence "${item.pinyin}" expected "${item.expected}", '
              'got ${t9.candidates.take(5).map((c) => c.text).toList()}',
        );

        final qwerty = engine.query(item.pinyin);
        expect(
          qwerty.take(5).any((c) => c.text == item.expected),
          isTrue,
          reason:
              '26-key sentence "${item.pinyin}" expected "${item.expected}", '
              'got ${qwerty.take(5).map((c) => c.text).toList()}',
        );
      }
    });

    test('supports 9-key and 26-key initial-letter abbreviations (简拼)', () {
      const t9Jianpin = <String, String>{
        '773': '输入法', // srf
        '976': '为什么', // wsm
        '293': '不知道', // bzd
        '698': '没问题', // mwt
        '3249': '非常感谢', // fcgx
      };
      for (final entry in t9Jianpin.entries) {
        final res = engine.decodeT9(entry.key);
        expect(
          res.candidates.first.text,
          entry.value,
          reason: 'T9 jianpin "${entry.key}" expected "${entry.value}" at #1',
        );
        expect(res.candidates.first.consumedLength, entry.key.length);
      }

      const qwertyJianpin = <String, String>{
        'fh': '奉化',
        'nb': '宁波',
        'hz': '杭州',
        'bj': '北京',
        'sh': '上海',
        'wsm': '为什么',
        'bzd': '不知道',
        'mwt': '没问题',
        'bhys': '不好意思',
        'fcgx': '非常感谢',
      };
      for (final entry in qwertyJianpin.entries) {
        final cands = engine.query(entry.key);
        expect(
          cands.any((c) => c.text == entry.value),
          isTrue,
          reason: '26-key jianpin "${entry.key}" missing "${entry.value}"',
        );
      }
    });

    test('26-key surfaces 2-syllable Tier-1 split phrases alongside single-syllable Hanzi', () {
      final xian = engine.query('xian');
      expect(xian.first.text, '先');
      expect(xian.take(6).any((c) => c.text == '西安'), isTrue);

      final qie = engine.query('qie');
      expect(qie.first.text, '且');
      expect(qie.take(6).any((c) => c.text == '企鹅'), isTrue);

      final jie = engine.query('jie');
      expect(jie.first.text, '接');
      expect(jie.take(6).any((c) => c.text == '饥饿'), isTrue);
    });

    test('explicit separator disambiguates fang\'an vs fan\'gan in 9-key', () {
      final fangan = engine.decodeT9("3264'26");
      expect(fangan.display, "fang'an");
      expect(fangan.candidates.first.text, '方案');

      final fangan2 = engine.decodeT9("326'426");
      expect(fangan2.display, "fan'gan");
      expect(fangan2.candidates.first.text, '反感');
    });

    test('multi-syllable phrases surface shorter prefix words right after the full word in both 26-key and 9-key', () {
      const prefixChecks = <({
        String pinyin,
        String fullWord,
        String prefixWord,
        int prefixLength,
      })>[
        (pinyin: 'shurufa', fullWord: '输入法', prefixWord: '输入', prefixLength: 5),
        (pinyin: 'huochezhan', fullWord: '火车站', prefixWord: '火车', prefixLength: 6),
        (pinyin: 'chuzuche', fullWord: '出租车', prefixWord: '出租', prefixLength: 5),
        (pinyin: 'bijiben', fullWord: '笔记本', prefixWord: '笔记', prefixLength: 4),
        (pinyin: 'liulanqi', fullWord: '浏览器', prefixWord: '浏览', prefixLength: 6),
        (pinyin: 'nihaoshijie', fullWord: '你好世界', prefixWord: '你好', prefixLength: 5),
      ];

      for (final item in prefixChecks) {
        final qwerty = engine.query(item.pinyin);
        expect(qwerty[0].text, item.fullWord, reason: '26K ${item.pinyin}');
        expect(qwerty[1].text, item.prefixWord, reason: '26K ${item.pinyin}');
        expect(qwerty[1].consumedLength, item.prefixLength);

        final t9 = engine.decodeT9(t9DigitsOf(item.pinyin));
        expect(t9.candidates[0].text, item.fullWord, reason: '9K ${item.pinyin}');
        expect(t9.candidates[1].text, item.prefixWord, reason: '9K ${item.pinyin}');
        expect(t9.candidates[1].consumedLength, item.prefixLength);
      }
    });
  });

  group('端到端中文输入流程 (Controller E2E)', () {
    test('九键简拼选中遗器后，两种布局的全拼和简拼都按记忆排序', () async {
      final bridge = _TestImeBridge();
      final controller = ImeController(bridge: bridge);
      addTearDown(controller.dispose);
      await controller.setLayoutMode(ImeLayoutMode.nineKey);
      for (final digit in '97'.split('')) {
        await controller.onNineKeyDigit(digit);
      }
      await controller.toggleT9LockedSyllable('y');
      await controller.toggleT9LockedSyllable('q');
      expect(controller.candidates.first.text, '一起');
      await controller.selectCandidate(
        controller.candidates.singleWhere((word) => word.text == '遗器'),
      );
      expect(bridge.committedTexts, ['遗器']);
      final saved = controller.pinyinEngine.exportTypingMemory();
      expect(saved.entries.single.pinyinKey, "yi'qi");
      expect(saved.entries.single.isUserPhrase, isFalse);

      final restored = PinyinEngine()..loadTypingMemory(saved);
      await restored.warmUpFullDictionary();
      List<String> firstChoices() => [
        restored.query('yiqi', maxResults: 1).single.text,
        restored.query('yq', maxResults: 1).single.text,
        restored.decodeT9('9474', maxResults: 1).candidates.single.text,
        restored
            .decodeT9("9'7", lockedSyllable: "y'q", maxResults: 1)
            .candidates.single.text,
      ];

      expect(firstChoices(), everyElement('遗器'));
      restored.memoryEnabled = false;
      expect(firstChoices(), everyElement('一起'));
      restored.memoryEnabled = true;
      restored.removeMemoryEntry("yi'qi", '遗器');
      expect(firstChoices(), everyElement('一起'));
    });

    test('九键逐键选简拼，退格时保留长标题的有效首字母', () async {
      final bridge = _TestImeBridge();
      final controller = ImeController(bridge: bridge);
      addTearDown(controller.dispose);
      await controller.setLayoutMode(ImeLayoutMode.nineKey);
      for (final sample in const {'wzry': '王者荣耀', 'bhxqtd': '崩坏星穹铁道'}.entries) {
        final initials = <String>[];
        for (final letter in sample.key.split('')) {
          await controller.onNineKeyDigit(t9DigitsOf(letter));
          initials.add(letter);
          final lock = initials.join("'");
          expect(controller.t9SyllableKeys, contains(lock));
          await controller.toggleT9LockedSyllable(lock);
          expect(controller.t9LockedSyllable, lock);
        }
        final last = initials.removeLast();
        await controller.onBackspace();
        expect(controller.t9LockedSyllable, initials.join("'"));
        await controller.onNineKeyDigit(t9DigitsOf(last));
        await controller.toggleT9LockedSyllable(last);
        expect(controller.candidates.first.text, sample.value);
        await controller.onSpace();
        expect(bridge.committedTexts.last, sample.value);
        expect(controller.isComposing, isFalse);
      }
    });

    test('九键简拼逐字选音覆盖常用词和专名，支持手动分词', () async {
      final controller = ImeController(bridge: _TestImeBridge(), pinyinEngine: engine);
      addTearDown(controller.dispose);
      await controller.setLayoutMode(ImeLayoutMode.nineKey);
      final wordsByInitials = <String, Set<String>>{};
      for (final dictionary in [kTier1PinyinPhrases, kAnimeGamePhrases]) {
        for (final entry in dictionary.entries) {
          final initials = entry.key.split("'").map((s) => s[0]).join();
          if (initials.length < 2) continue;
          (wordsByInitials[initials] ??= {}).addAll(entry.value);
        }
      }
      for (final entry in wordsByInitials.entries) {
        final digits = t9DigitsOf(entry.key);
        for (final input in [digits, digits.split('').join("'")]) {
          await controller.clearComposing();
          for (final key in input.split('')) {
            if (key == "'") {
              await controller.onNineKeySeparator();
            } else {
              await controller.onNineKeyDigit(key);
            }
          }
          final reason = '${entry.key} ($input)';
          final selected = <String>[];
          for (final initial in entry.key.split('')) {
            selected.add(initial);
            final key = selected.join("'");
            expect(controller.t9SyllableKeys, contains(key), reason: reason);
            await controller.toggleT9LockedSyllable(key);
            expect(controller.t9LockedSyllable, key, reason: reason);
          }
          final words = controller.candidates.where((candidate) =>
              candidate.consumedLength == input.length &&
              candidate.pinyinKey.split("'").map((s) => s[0]).join() == entry.key);
          expect(words.map((c) => c.text), containsAll(entry.value), reason: reason);
        }
      }
    });

    test('26 键整词首选的分音用于显示，简拼保留输入的字母', () async {
      final controller = ImeController(bridge: _TestImeBridge());
      addTearDown(controller.dispose);
      for (final letter in 'mingzhentankenan'.split('')) {
        await controller.onCharacterKey(letter);
      }
      expect(controller.candidates.first.text, '名侦探柯南');
      expect(controller.composingDisplay, "ming'zhen'tan'ke'nan");
      await controller.clearComposing();
      for (final letter in 'mztkn'.split('')) {
        await controller.onCharacterKey(letter);
      }
      expect(controller.candidates.first.text, '名侦探柯南');
      expect(controller.composingDisplay.replaceAll("'", ''), 'mztkn');
    });

    test('动漫、游戏标题支持简拼和长拼音上屏', () async {
      final bridge = _TestImeBridge();
      final controller = ImeController(bridge: bridge);
      addTearDown(controller.dispose);
      for (final layout in ImeLayoutMode.values) {
        await controller.setLayoutMode(layout);
        for (final sample in const {
          'hyrz': '火影忍者',
          'wzry': '王者荣耀',
          'bhxqtd': '崩坏星穹铁道',
          'zangsongdefulilian': '葬送的芙莉莲',
          'heishenhuawukong': '黑神话悟空',
          'jiaocuozhanxian': '交错战线',
        }.entries) {
          if (layout == ImeLayoutMode.nineKey) {
            for (final digit in t9DigitsOf(sample.key).split('')) {
              await controller.onNineKeyDigit(digit);
            }
          } else {
            for (final letter in sample.key.split('')) {
              await controller.onCharacterKey(letter);
            }
          }
          expect(controller.candidates.first.text, sample.value, reason: sample.key);
          await controller.onSpace();
          expect(bridge.committedTexts.last, sample.value);
          expect(controller.isComposing, isFalse);
        }
      }
    });

    test('9-key char-by-char composition of unlisted name and syllable lock flow', () async {
      final bridge = _TestImeBridge();
      final controller = ImeController(bridge: bridge, pinyinEngine: engine);
      addTearDown(controller.dispose);
      await controller.setLayoutMode(ImeLayoutMode.nineKey);

      // Type `fenghua` (`3364482`), lock `feng`, pick `奉`, then pick `化`.
      for (final d in '3364482'.split('')) {
        await controller.onNineKeyDigit(d);
      }
      await controller.toggleT9LockedSyllable('feng');
      final fengChar = controller.candidates.firstWhere((c) => c.text == '奉');
      await controller.selectCandidate(fengChar);
      expect(bridge.committedTexts, ['奉']);
      expect(controller.composingRaw, '482');
      expect(controller.t9LockedSyllable, isNull);

      final huaChar = controller.candidates.firstWhere((c) => c.text == '化');
      await controller.selectCandidate(huaChar);
      expect(bridge.committedTexts, ['奉', '化']);
      expect(controller.isComposing, isFalse);

      // Type an unlisted person name `王小明` (`926494266464`) char by char.
      for (final d in t9DigitsOf('wangxiaoming').split('')) {
        await controller.onNineKeyDigit(d);
      }
      final wang = controller.candidates.firstWhere((c) => c.text == '王');
      await controller.selectCandidate(wang);
      final xiao = controller.candidates.firstWhere((c) => c.text == '小');
      await controller.selectCandidate(xiao);
      final ming = controller.candidates.firstWhere((c) => c.text == '明');
      await controller.selectCandidate(ming);
      expect(bridge.committedTexts.sublist(2), ['王', '小', '明']);
      expect(controller.isComposing, isFalse);
    });

    test('9-key separator key inserts apostrophe and commits split phrase cleanly', () async {
      final bridge = _TestImeBridge();
      final controller = ImeController(bridge: bridge, pinyinEngine: engine);
      addTearDown(controller.dispose);
      await controller.setLayoutMode(ImeLayoutMode.nineKey);

      for (final d in '3364'.split('')) {
        await controller.onNineKeyDigit(d);
      }
      await controller.onNineKeySeparator();
      for (final d in '482'.split('')) {
        await controller.onNineKeyDigit(d);
      }
      expect(controller.composingRaw, "3364'482");
      expect(controller.composingDisplay, "feng'hua");
      expect(controller.candidates.first.text, '奉化');

      await controller.onSpace();
      expect(bridge.committedTexts, ['奉化']);
      expect(controller.isComposing, isFalse);
    });

    test('9-key learns user preference when selecting an alternate phrase', () async {
      final localEngine = PinyinEngine();
      await localEngine.warmUpFullDictionary();

      final before = localEngine.decodeT9('3364482');
      expect(before.candidates.first.text, '奉化');
      final fenghuaAlt = before.candidates.firstWhere((c) => c.text == '风华');

      localEngine.recordSelection(fenghuaAlt);
      final after = localEngine.decodeT9('3364482');
      expect(after.candidates.first.text, '风华');
    });
  });
}
