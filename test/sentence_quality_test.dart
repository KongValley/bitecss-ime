import 'package:android_ime_flutter/ime/pinyin/pinyin_engine.dart';
import 'package:android_ime_flutter/ime/pinyin/t9.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

const everyday = {
  'nihaoma': '你好吗',
  'haojiubujian': '好久不见',
  'wozaishangban': '我在上班',
  'womashangdaole': '我马上到了',
  'woxianghuijia': '我想回家',
  'wozaikaiche': '我在开车',
  'jintianniyoukongma': '今天你有空吗',
  'womenyiqiquchifanba': '我们一起去吃饭吧',
  'nixiangchishenme': '你想吃什么',
  'wochiguofanle': '我吃过饭了',
  'mingtianjian': '明天见',
  'mingtianjidianjian': '明天几点见',
  'jintiantianqizhenhao': '今天天气真好',
  'woxianqushuijiaole': '我先去睡觉了',
  'dajiazaoshanghao': '大家早上好',
  'qingdengyixia': '请等一下',
  'niyoudianhua': '你有电话',
  'woshoudaole': '我收到了',
  'meiyouwenti': '没有问题',
  'xiexienidebangzhu': '谢谢你的帮助',
  'wobawenjianfageini': '我把文件发给你',
  'jidianhuiqu': '几点回去',
  'wozaiditieli': '我在地铁里',
  'lushangxiaoxin': '路上小心',
};

const additional = {
  'nizaiganshenme': '你在干什么',
  'wodaogongsile': '我到公司了',
  'mingtianqushangban': '明天去上班',
  'wanshangjian': '晚上见',
  'nixiabanlema': '你下班了吗',
  'woyaoquchaoshi': '我要去超市',
  'womenmingtianjian': '我们明天见',
  'xiawuliangdian': '下午两点',
  'jintianxiayule': '今天下雨了',
  'womendaojiale': '我们到家了',
  'woxianzaihenmang': '我现在很忙',
  'keyibangwoma': '可以帮我吗',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final engine = PinyinEngine();
  setUpAll(engine.warmUpFullDictionary);
  test('private input ignores the preceding committed text', () {
    const raw = 'xiakeyihou';
    final standalone = engine.query(raw);
    expect(engine.query(raw, contextWord: '今天'), isNot(standalone));
    engine.memoryEnabled = false;
    addTearDown(() => engine.memoryEnabled = true);
    expect(engine.query(raw, contextWord: '今天'), standalone);
  });

  test('fallback characters remain reachable after sentence candidates', () {
    final choices = engine.query('zhengshifenzhong');
    final prefix = choices.firstWhere((candidate) => candidate.text == '蒸');
    expect(prefix.pinyinKey, 'zheng');
    expect(prefix.consumedLength, 5);
  });

  for (final samples in [everyday, additional]) {
    for (final nineKey in [false, true]) {
      test('${samples.length} sentences on ${nineKey ? 9 : 26} keys', () {
        var first = 0;
        var five = 0;
        for (final sample in samples.entries) {
          final raw = sample.key;
          final choices = nineKey
              ? engine.decodeT9(t9DigitsOf(raw)).candidates
              : engine.query(raw);
          final rank = choices.indexWhere(
            (item) =>
                item.text == sample.value && item.consumedLength == raw.length,
          );
          if (rank == 0) first++;
          if (rank >= 0 && rank < 5) five++;
          if (rank != 0) {
            printOnFailure(
              '${sample.value} #${rank + 1} ${choices.take(4).map((item) => item.text)}',
            );
          }
        }
        final original = identical(samples, everyday);
        final summary = 'top1=$first top5=$five total=${samples.length}';
        debugPrint(summary);
        expect(
          first,
          greaterThanOrEqualTo(
            original ? (nineKey ? 22 : 23) : (nineKey ? 8 : 11),
          ),
          reason: summary,
        );
        expect(
          five,
          greaterThanOrEqualTo(original ? 24 : (nineKey ? 10 : 11)),
          reason: summary,
        );
      });
    }
  }
}
