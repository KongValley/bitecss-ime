import 'dart:math';

import 'package:android_ime_flutter/ime/bridge/ime_bridge.dart';
import 'package:android_ime_flutter/ime/controller/ime_controller.dart';
import 'package:android_ime_flutter/ime/pinyin/pinyin_engine.dart';
import 'package:android_ime_flutter/ime/pinyin/pinyin_syllables.dart';
import 'package:android_ime_flutter/ime/pinyin/t9.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Original paragraphs split at punctuation. Spaces mark the intended readings
// for review, but typing uses continuous letters/digits with no hints.
const articles = {
  '科技': '''
团队发布了新的版本， tuan dui fa bu le xin de ban ben
系统会自动保存文件。 xi tong hui zi dong bao cun wen jian
即使网络突然中断， ji shi wang luo tu ran zhong duan
用户也能继续编辑。 yong hu ye neng ji xu bian ji
连接恢复以后， lian jie hui fu yi hou
数据将同步到服务器。 shu ju jiang tong bu dao fu wu qi
''',
  '财经': '''
今年以来， jin nian yi lai
国内市场需求逐步恢复， guo nei shi chang xu qiu zhu bu hui fu
企业订单明显增加。 qi ye ding dan ming xian zeng jia
随着原材料价格上涨， sui zhe yuan cai liao jia ge shang zhang
生产成本也在上升， sheng chan cheng ben ye zai shang sheng
部分企业开始调整计划。 bu fen qi ye kai shi tiao zheng ji hua
''',
  '医疗': '''
社区医院开设了新的门诊， she qu yi yuan kai she le xin de men zhen
居民可以提前预约。 ju min ke yi ti qian yu yue
医生详细了解病情， yi sheng xiang xi liao jie bing qing
然后安排检查。 ran hou an pai jian cha
检查结果出来后， jian cha jie guo chu lai hou
护士会及时通知患者。 hu shi hui ji shi tong zhi huan zhe
''',
  '教育': '''
今天的语文课上， jin tian de yu wen ke shang
老师让同学们分组讨论。 lao shi rang tong xue men fen zu tao lun
大家先阅读课文， da jia xian yue du ke wen
再用自己的话讲故事。 zai yong zi ji de hua jiang gu shi
下课以后， xia ke yi hou
孩子们还在交流各自的想法。 hai zi men hai zai jiao liu ge zi de xiang fa
''',
  '体育': '''
比赛进入下半场， bi sai jin ru xia ban chang
主队加快了进攻节奏， zhu dui jia kuai le jin gong jie zou
客队加强防守。 ke dui jia qiang fang shou
最后一分钟， zui hou yi fen zhong
队长抓住机会打进一球， dui zhang zhua zhu ji hui da jin yi qiu
全场观众起立鼓掌。 quan chang guan zhong qi li gu zhang
''',
  '文学': '''
黄昏的时候， huang hun de shi hou
小雨终于停了。 xiao yu zhong yu ting le
我沿着河边慢慢地走。 wo yan zhe he bian man man de zou
风吹过树梢， feng chui guo shu shao
远处的灯光落在水面上， yuan chu de deng guang luo zai shui mian shang
像一条流动的星河。 xiang yi tiao liu dong de xing he
''',
  '政务': '''
为了方便群众办理业务， wei le fang bian qun zhong ban li ye wu
服务中心延长了工作时间。 fu wu zhong xin yan chang le gong zuo shi jian
从下周开始， cong xia zhou kai shi
市民可以在网上提交申请。 shi min ke yi zai wang shang ti jiao shen qing
材料审核通过后， cai liao shen he tong guo hou
工作人员将电话联系本人。 gong zuo ren yuan jiang dian hua lian xi ben ren
''',
  '生活': '''
周末我和朋友约好， zhou mo wo he peng you yue hao
一起去附近的公园野餐。 yi qi qu fu jin de gong yuan ye can
她准备了水果和面包， ta zhun bei le shui guo he mian bao
我带上了相机。 wo dai shang le xiang ji
我们坐在草地上聊天， wo men zuo zai cao di shang liao tian
一直到太阳下山才回家。 yi zhi dao tai yang xia shan cai hui jia
''',
};

const validation = {
  '交通': '''
早上七点， zao shang qi dian
第一班列车准时出发。 di yi ban lie che zhun shi chu fa
车站增加了两个检票口， che zhan zeng jia le liang ge jian piao kou
旅客按照提示排队进站。 lv ke an zhao ti shi pai dui jin zhan
高峰期间， gao feng qi jian
地铁还会增加运行班次。 di tie hai hui zeng jia yun xing ban ci
''',
  '农业': '''
春天到了， chun tian dao le
村里的农民开始播种。 cun li de nong min kai shi bo zhong
技术人员来到田间， ji shu ren yuan lai dao tian jian
帮助大家解决灌溉问题。 bang zhu da jia jie jue guan gai wen ti
今年雨水充足， jin nian yu shui chong zu
小麦长得特别好。 xiao mai zhang de te bie hao
''',
  '科研': '''
研究人员发现， yan jiu ren yuan fa xian
温度变化会影响实验结果。 wen du bian hua hui ying xiang shi yan jie guo
为了验证这个结论， wei le yan zheng zhe ge jie lun
他们重新设计了实验方案。 ta men chong xin she ji le shi yan fang an
经过多次测量， jing guo duo ci ce liang
最终得到了一组可靠的数据。 zui zhong de dao le yi zu ke kao de shu ju
''',
  '文化': '''
博物馆今天正式开放， bo wu guan jin tian zheng shi kai fang
展厅里陈列着古代陶器， zhan ting li chen lie zhe gu dai tao qi
讲解员介绍了当地的历史。 jiang jie yuan jie shao le dang di de li shi
不少游客停下脚步， bu shao you ke ting xia jiao bu
仔细观察上面的图案， zi xi guan cha shang mian de tu an
还有人拿出手机拍照。 hai you ren na chu shou ji pai zhao
''',
};

// Reserved until the character model and its ranking weights were finalized.
const additional = {
  '天气': '''
天气预报显示， tian qi yu bao xian shi
明天下午可能会下雨， ming tian xia wu ke neng hui xia yu
出门记得带伞。 chu men ji de dai san
雨后的空气格外清新， yu hou de kong qi ge wai qing xin
我们沿着小路往前走， wo men yan zhe xiao lu wang qian zou
路边开满了鲜花。 lu bian kai man le xian hua
''',
  '手机': '''
请将图片上传到相册。 qing jiang tu pian shang chuan dao xiang ce
打开手机设置， da kai shou ji she zhi
选择需要备份的文件。 xuan ze xu yao bei fen de wen jian
如果忘记密码， ru guo wang ji mi ma
可以通过短信验证， ke yi tong guo duan xin yan zheng
重新登录账号。 chong xin deng lu zhang hao
''',
  '烹饪': '''
今天晚上吃什么？ jin tian wan shang chi shen me
先把鸡蛋打入碗中， xian ba ji dan da ru wan zhong
加入适量的清水， jia ru shi liang de qing shui
用筷子搅拌均匀， yong kuai zi jiao ban jun yun
放进锅里蒸十分钟， fang jin guo li zheng shi fen zhong
最后撒上葱花。 zui hou sa shang cong hua
''',
  '公共服务': '''
图书馆周一闭馆， tu shu guan zhou yi bi guan
读者可以在线续借。 du zhe ke yi zai xian xu jie
为了保护环境， wei le bao hu huan jing
我们应该减少使用塑料袋。 wo men ying gai jian shao shi yong su liao dai
垃圾分类从我做起， la ji fen lei cong wo zuo qi
让城市变得更加美丽。 rang cheng shi bian de geng jia mei li
''',
};

int editDistance(String target, String actual) {
  var previous = List.generate(actual.length + 1, (i) => i);
  for (var i = 0; i < target.length; i++) {
    final row = [i + 1];
    for (var j = 0; j < actual.length; j++) {
      row.add(
        min(
          previous[j] + (target[i] == actual[j] ? 0 : 1),
          1 + min(row[j], previous[j + 1]),
        ),
      );
    }
    previous = row;
  }
  return previous.last;
}

typedef Clause = ({String text, String punctuation, List<String> syllables});

Iterable<Clause> clauses(String article) sync* {
  for (final line in article.trim().split('\n')) {
    final parts = line.split(' ');
    final phrase = parts.removeAt(0);
    final text = phrase.substring(0, phrase.length - 1);
    expect(parts, hasLength(text.length));
    expect(parts.every(kValidPinyinSyllables.contains), isTrue, reason: line);
    yield (
      text: text,
      punctuation: phrase[phrase.length - 1],
      syllables: parts,
    );
  }
}

// Only accept choices that leave the exact spelling of the remaining text.
PinyinCandidate? longestMatch(
  List<PinyinCandidate> candidates,
  Clause clause,
  int offset,
) {
  PinyinCandidate? best;
  for (final candidate in candidates) {
    if (!clause.text.startsWith(candidate.text, offset)) continue;
    final syllables = clause.syllables.sublist(
      offset,
      offset + candidate.text.length,
    );
    if (candidate.pinyinKey == syllables.join("'") &&
        candidate.consumedLength == syllables.join().length &&
        candidate.text.length > (best?.text.length ?? 0)) {
      best = candidate;
    }
  }
  return best;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final engine = PinyinEngine();
  setUpAll(engine.warmUpFullDictionary);
  for (final nine in [false, true]) {
    final layout = nine ? 9 : 26;
    String encode(String spelling) => nine ? t9DigitsOf(spelling) : spelling;
    List<PinyinCandidate> query(String input) =>
        nine ? engine.decodeT9(input).candidates : engine.query(input);
    for (final extra in [false, true]) {
      final sample = extra ? 'additional' : 'article';
      final paragraphs = extra ? additional : {...articles, ...validation};
      test('$layout keys $sample ranking and latency', () {
        final times = <int>[];
        final groups = extra
            ? [('additional', additional, nine ? 12 : 15, nine ? 14 : 18)]
            : [
                ('articles', articles, nine ? 32 : 43, nine ? 39 : 46),
                ('validation', validation, nine ? 14 : 19, nine ? 18 : 22),
              ];
        for (final (name, group, minFirst, minFive) in groups) {
          final warmup = encode('womenyiqiquchifanba');
          for (var i = 1; i <= warmup.length; i++) {
            query(warmup.substring(0, i));
          }
          var first = 0, five = 0, count = 0, edits = 0, chars = 0;
          for (final article in group.entries) {
            var hits = 0, found = 0;
            for (final clause in clauses(article.value)) {
              final target = clause.text;
              final input = encode(clause.syllables.join());
              var choices = <PinyinCandidate>[];
              for (var i = 1; i <= input.length; i++) {
                final prefix = input.substring(0, i);
                final watch = Stopwatch()..start();
                choices = query(prefix);
                watch.stop();
                times.add(watch.elapsedMicroseconds);
              }
              final rank = choices.indexWhere(
                (c) => c.consumedLength == input.length && c.text == target,
              );
              if (rank == 0) hits++;
              if (rank >= 0 && rank < 5) found++;
              final best = choices.firstOrNull;
              final output = best == null
                  ? input
                  : best.text + input.substring(best.consumedLength);
              edits += editDistance(target, output);
              chars += target.length;
              count++;
              if (rank != 0 && const bool.fromEnvironment('DETAIL')) {
                debugPrint(
                  '$target rank=${rank < 0 ? "miss" : rank + 1} first=$output',
                );
              }
            }
            first += hits;
            five += found;
            debugPrint('$layout ${article.key} top1=$hits top5=$found');
          }
          debugPrint(
            '$layout $name n=$count top1=$first top5=$five edits=$edits/$chars',
          );
          expect(first, greaterThanOrEqualTo(minFirst));
          expect(five, greaterThanOrEqualTo(minFive));
        }
        times.sort();
        debugPrint(
          '$layout keys=${times.length} p50=${times[times.length ~/ 2]}us '
          'p95=${times[(times.length * .95).floor()]}us '
          'over16ms=${times.where((v) => v > 16000).length}',
        );
      });

      test('$layout keys commit $sample paragraphs without retyping', () async {
        const channel = MethodChannel('article_replay');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final committed = StringBuffer();
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'commitText') {
            committed.write(call.arguments['text']);
            return true;
          }
          return null;
        });
        final controller = ImeController(
          bridge: MethodChannelImeBridge(channel: channel),
          pinyinEngine: engine,
        );
        addTearDown(() {
          controller.dispose();
          engine.clearTypingMemory();
          channel.setMethodCallHandler(null);
          messenger.setMockMethodCallHandler(channel, null);
        });
        if (nine) await controller.toggleLayoutMode();
        var selections = 0, locks = 0;
        for (final article in paragraphs.values) {
          engine.clearTypingMemory();
          committed.clear();
          final expected = StringBuffer();
          for (final clause in clauses(article)) {
            expected.write('${clause.text}${clause.punctuation}');
            final input = encode(clause.syllables.join());
            for (final key in input.split('')) {
              if (nine) {
                await controller.onNineKeyDigit(key, triggerFeedback: false);
              } else {
                await controller.onCharacterKey(key, triggerFeedback: false);
              }
            }
            expect(controller.composingRaw, input);
            var offset = 0;
            while (offset < clause.text.length) {
              var choice = longestMatch(controller.candidates, clause, offset);
              if (choice == null && nine) {
                final syllable = clause.syllables[offset];
                expect(controller.t9LeadingSyllables, contains(syllable));
                await controller.toggleT9LockedSyllable(syllable);
                locks++;
                choice = longestMatch(controller.candidates, clause, offset);
              }
              expect(choice, isNotNull, reason: '${clause.text} at $offset');
              await controller.selectCandidate(choice!);
              selections++;
              offset += choice.text.length;
            }
            expect(controller.isComposing, isFalse);
            await controller.onDirectTextKey(clause.punctuation);
            expect(committed.toString(), expected.toString());
          }
        }
        debugPrint('$layout $sample selections=$selections locks=$locks');
        final maxSelections = extra ? (nine ? 51 : 38) : (nine ? 102 : 81);
        final maxLocks = nine ? (extra ? 1 : 2) : 0;
        expect(selections, lessThanOrEqualTo(maxSelections));
        expect(locks, lessThanOrEqualTo(maxLocks));
      });
    }
  }
}
