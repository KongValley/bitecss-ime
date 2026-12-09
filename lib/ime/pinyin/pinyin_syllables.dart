const Set<String> kValidPinyinSyllables = {
  'a', 'ai', 'an', 'ang', 'ao',
  'ba', 'bai', 'ban', 'bang', 'bao', 'bei', 'ben', 'beng', 'bi', 'bian', 'biao', 'bie', 'bin', 'bing', 'bo', 'bu',
  'ca', 'cai', 'can', 'cang', 'cao', 'ce', 'cen', 'ceng', 'cha', 'chai', 'chan', 'chang', 'chao', 'che', 'chen', 'cheng', 'chi', 'chong', 'chou', 'chu', 'chua', 'chuai', 'chuan', 'chuang', 'chui', 'chun', 'chuo', 'ci', 'cong', 'cou', 'cu', 'cuan', 'cui', 'cun', 'cuo',
  'da', 'dai', 'dan', 'dang', 'dao', 'de', 'dei', 'den', 'deng', 'di', 'dia', 'dian', 'diao', 'die', 'ding', 'diu', 'dong', 'dou', 'du', 'duan', 'dui', 'dun', 'duo',
  'e', 'ei', 'en', 'eng', 'er',
  'fa', 'fan', 'fang', 'fei', 'fen', 'feng', 'fiao', 'fo', 'fou', 'fu',
  'ga', 'gai', 'gan', 'gang', 'gao', 'ge', 'gei', 'gen', 'geng', 'gong', 'gou', 'gu', 'gua', 'guai', 'guan', 'guang', 'gui', 'gun', 'guo',
  'ha', 'hai', 'han', 'hang', 'hao', 'he', 'hei', 'hen', 'heng', 'hong', 'hou', 'hu', 'hua', 'huai', 'huan', 'huang', 'hui', 'hun', 'huo',
  'ji', 'jia', 'jian', 'jiang', 'jiao', 'jie', 'jin', 'jing', 'jiong', 'jiu', 'ju', 'juan', 'jue', 'jun',
  'ka', 'kai', 'kan', 'kang', 'kao', 'ke', 'kei', 'ken', 'keng', 'kong', 'kou', 'ku', 'kua', 'kuai', 'kuan', 'kuang', 'kui', 'kun', 'kuo',
  'la', 'lai', 'lan', 'lang', 'lao', 'le', 'lei', 'leng', 'li', 'lia', 'lian', 'liang', 'liao', 'lie', 'lin', 'ling', 'liu', 'lo', 'long', 'lou', 'lu', 'luan', 'lun', 'luo', 'lv', 'lve',
  'ma', 'mai', 'man', 'mang', 'mao', 'me', 'mei', 'men', 'meng', 'mi', 'mian', 'miao', 'mie', 'min', 'ming', 'miu', 'mo', 'mou', 'mu',
  'na', 'nai', 'nan', 'nang', 'nao', 'ne', 'nei', 'nen', 'neng', 'ni', 'nian', 'niang', 'niao', 'nie', 'nin', 'ning', 'niu', 'nong', 'nou', 'nu', 'nuan', 'nun', 'nuo', 'nv', 'nve',
  'o', 'ou',
  'pa', 'pai', 'pan', 'pang', 'pao', 'pei', 'pen', 'peng', 'pi', 'pian', 'piao', 'pie', 'pin', 'ping', 'po', 'pou', 'pu',
  'qi', 'qia', 'qian', 'qiang', 'qiao', 'qie', 'qin', 'qing', 'qiong', 'qiu', 'qu', 'quan', 'que', 'qun',
  'ran', 'rang', 'rao', 're', 'ren', 'reng', 'ri', 'rong', 'rou', 'ru', 'rua', 'ruan', 'rui', 'run', 'ruo',
  'sa', 'sai', 'san', 'sang', 'sao', 'se', 'sen', 'seng', 'sha', 'shai', 'shan', 'shang', 'shao', 'she', 'shei', 'shen', 'sheng', 'shi', 'shou', 'shu', 'shua', 'shuai', 'shuan', 'shuang', 'shui', 'shun', 'shuo', 'si', 'song', 'sou', 'su', 'suan', 'sui', 'sun', 'suo',
  'ta', 'tai', 'tan', 'tang', 'tao', 'te', 'tei', 'teng', 'ti', 'tian', 'tiao', 'tie', 'ting', 'tong', 'tou', 'tu', 'tuan', 'tui', 'tun', 'tuo',
  'wa', 'wai', 'wan', 'wang', 'wei', 'wen', 'weng', 'wo', 'wu',
  'xi', 'xia', 'xian', 'xiang', 'xiao', 'xie', 'xin', 'xing', 'xiong', 'xiu', 'xu', 'xuan', 'xue', 'xun',
  'ya', 'yan', 'yang', 'yao', 'ye', 'yi', 'yin', 'ying', 'yo', 'yong', 'you', 'yu', 'yuan', 'yue', 'yun',
  'za', 'zai', 'zan', 'zang', 'zao', 'ze', 'zei', 'zen', 'zeng', 'zha', 'zhai', 'zhan', 'zhang', 'zhao', 'zhe', 'zhei', 'zhen', 'zheng', 'zhi', 'zhong', 'zhou', 'zhu', 'zhua', 'zhuai', 'zhuan', 'zhuang', 'zhui', 'zhun', 'zhuo', 'zi', 'zong', 'zou', 'zu', 'zuan', 'zui', 'zun', 'zuo',
};

final Set<String> kValidPinyinPrefixes = _buildPinyinPrefixes();

Set<String> _buildPinyinPrefixes() {
  final prefixes = <String>{};
  for (final syllable in kValidPinyinSyllables) {
    for (var i = 1; i <= syllable.length; i++) {
      prefixes.add(syllable.substring(0, i));
    }
  }
  return Set.unmodifiable(prefixes);
}

class PinyinSegmentResult {
  const PinyinSegmentResult({
    required this.syllables,
    required this.endIndices,
    required this.hasTrailingPartial,
    required this.hasUnrecognizedTail,
  });

  final List<String> syllables;
  final List<int> endIndices;
  final bool hasTrailingPartial;
  final bool hasUnrecognizedTail;

  String get displayText => syllables.join("'");

  String get key => syllables.join("'");
}

/// Segments a continuous Pinyin string (optionally containing explicit `'`)
/// into syllables, supporting a trailing incomplete syllable prefix.
PinyinSegmentResult segmentPinyin(String rawInput) {
  final normalized = rawInput.toLowerCase();
  if (normalized.isEmpty) {
    return const PinyinSegmentResult(
      syllables: [],
      endIndices: [],
      hasTrailingPartial: false,
      hasUnrecognizedTail: false,
    );
  }

  final syllables = <String>[];
  final endIndices = <int>[];
  var hasTrailingPartial = false;
  var hasUnrecognizedTail = false;

  var offset = 0;
  final parts = normalized.split("'");
  for (var partIndex = 0; partIndex < parts.length; partIndex++) {
    final chunk = parts[partIndex];
    if (chunk.isNotEmpty) {
      final isLastChunk = partIndex == parts.length - 1;
      final seg = _segmentChunk(chunk, allowTrailingPartial: isLastChunk);
      for (var i = 0; i < seg.syllables.length; i++) {
        syllables.add(seg.syllables[i]);
        endIndices.add(offset + seg.endIndices[i]);
      }
      if (isLastChunk) {
        hasTrailingPartial = seg.hasTrailingPartial;
        hasUnrecognizedTail = seg.hasUnrecognizedTail;
      }
    }
    offset += chunk.length;
    if (partIndex < parts.length - 1) {
      offset += 1; // Skip explicit apostrophe separator.
    }
  }

  return PinyinSegmentResult(
    syllables: syllables,
    endIndices: endIndices,
    hasTrailingPartial: hasTrailingPartial,
    hasUnrecognizedTail: hasUnrecognizedTail,
  );
}

/// Returns alternative valid full-syllable segmentations for a clean chunk
/// (used for phrase lookup when a sequence has multiple minimum-syllable splits
/// like `hunan` -> `hu'nan` / `hun'an`, `fangan` -> `fang'an` / `fan'gan`).
List<PinyinSegmentResult> generateAlternativeSegmentations(
  String rawInput, {
  int maxResults = 6,
}) {
  final primary = segmentPinyin(rawInput);
  if (rawInput.contains("'") || primary.hasUnrecognizedTail || rawInput.isEmpty) {
    return [primary];
  }

  final normalized = rawInput.toLowerCase();
  final n = normalized.length;
  if (n > 20) return [primary];

  // Compute minimum syllable cost per suffix index.
  final minCost = List<int>.filled(n + 1, 1 << 20);
  minCost[n] = 0;
  for (var i = n - 1; i >= 0; i--) {
    final maxEnd = (i + 6 < n) ? i + 6 : n;
    for (var j = maxEnd; j >= i + 1; j--) {
      final sub = normalized.substring(i, j);
      final validFull = kValidPinyinSyllables.contains(sub);
      final validTrailingPartial =
          j == n && !validFull && kValidPinyinPrefixes.contains(sub);
      if (validFull || validTrailingPartial) {
        final cost = 1 + minCost[j];
        if (cost < minCost[i]) {
          minCost[i] = cost;
        }
      }
    }
  }

  if (minCost[0] >= (1 << 19)) {
    return [primary];
  }

  final results = <PinyinSegmentResult>[primary];
  final seenKeys = <String>{primary.key};

  void dfs(
    int pos,
    List<String> currentSyllables,
    List<int> currentEnds,
    bool trailingPartial,
  ) {
    if (results.length >= maxResults) return;
    if (pos == n) {
      final key = currentSyllables.join("'");
      if (seenKeys.add(key)) {
        results.add(
          PinyinSegmentResult(
            syllables: List.unmodifiable(currentSyllables),
            endIndices: List.unmodifiable(currentEnds),
            hasTrailingPartial: trailingPartial,
            hasUnrecognizedTail: false,
          ),
        );
      }
      return;
    }

    final maxEnd = (pos + 6 < n) ? pos + 6 : n;
    for (var j = maxEnd; j >= pos + 1; j--) {
      final sub = normalized.substring(pos, j);
      final validFull = kValidPinyinSyllables.contains(sub);
      final validTrailingPartial =
          j == n && !validFull && kValidPinyinPrefixes.contains(sub);
      if (!validFull && !validTrailingPartial) continue;
      if (1 + minCost[j] == minCost[pos]) {
        currentSyllables.add(sub);
        currentEnds.add(j);
        dfs(j, currentSyllables, currentEnds, validTrailingPartial);
        currentSyllables.removeLast();
        currentEnds.removeLast();
      }
    }
  }

  dfs(0, [], [], false);
  return results;
}

class _ChunkSeg {
  const _ChunkSeg({
    required this.syllables,
    required this.endIndices,
    required this.hasTrailingPartial,
    required this.hasUnrecognizedTail,
  });

  final List<String> syllables;
  final List<int> endIndices;
  final bool hasTrailingPartial;
  final bool hasUnrecognizedTail;
}

_ChunkSeg _segmentChunk(
  String chunk, {
  required bool allowTrailingPartial,
}) {
  final n = chunk.length;
  // DP from end: minimize (syllableCount, partialPenalty, -firstSyllableLen).
  final count = List<int>.filled(n + 1, 1 << 20);
  final partialPenalty = List<int>.filled(n + 1, 1 << 20);
  final nextEnd = List<int>.filled(n + 1, -1);
  final isPartialAt = List<bool>.filled(n + 1, false);

  count[n] = 0;
  partialPenalty[n] = 0;

  for (var i = n - 1; i >= 0; i--) {
    final maxEnd = (i + 6 < n) ? i + 6 : n;
    for (var j = maxEnd; j >= i + 1; j--) {
      final sub = chunk.substring(i, j);
      final isFull = kValidPinyinSyllables.contains(sub);
      final isPartial =
          allowTrailingPartial && j == n && !isFull && kValidPinyinPrefixes.contains(sub);
      if (!isFull && !isPartial) continue;
      if (count[j] >= (1 << 19)) continue;

      final candidateCount = 1 + count[j];
      final candidatePartial = (isPartial ? 1 : 0) + partialPenalty[j];

      final isBetter = candidateCount < count[i] ||
          (candidateCount == count[i] && candidatePartial < partialPenalty[i]) ||
          (candidateCount == count[i] &&
              candidatePartial == partialPenalty[i] &&
              nextEnd[i] < j);

      if (isBetter) {
        count[i] = candidateCount;
        partialPenalty[i] = candidatePartial;
        nextEnd[i] = j;
        isPartialAt[i] = isPartial;
      }
    }
  }

  if (count[0] < (1 << 19)) {
    final syllables = <String>[];
    final ends = <int>[];
    var pos = 0;
    var trailingPartial = false;
    while (pos < n) {
      final end = nextEnd[pos];
      syllables.add(chunk.substring(pos, end));
      ends.add(end);
      if (end == n && isPartialAt[pos]) {
        trailingPartial = true;
      }
      pos = end;
    }
    return _ChunkSeg(
      syllables: syllables,
      endIndices: ends,
      hasTrailingPartial: trailingPartial,
      hasUnrecognizedTail: false,
    );
  }

  // Fallback greedy match for partial or invalid tail (e.g. "nihk").
  final syllables = <String>[];
  final ends = <int>[];
  var pos = 0;
  while (pos < n) {
    var matchedEnd = -1;
    final maxEnd = (pos + 6 < n) ? pos + 6 : n;
    for (var j = maxEnd; j >= pos + 1; j--) {
      if (kValidPinyinSyllables.contains(chunk.substring(pos, j))) {
        matchedEnd = j;
        break;
      }
    }
    if (matchedEnd != -1) {
      syllables.add(chunk.substring(pos, matchedEnd));
      ends.add(matchedEnd);
      pos = matchedEnd;
    } else {
      syllables.add(chunk.substring(pos));
      ends.add(n);
      return _ChunkSeg(
        syllables: syllables,
        endIndices: ends,
        hasTrailingPartial: kValidPinyinPrefixes.contains(chunk.substring(pos)),
        hasUnrecognizedTail: !kValidPinyinPrefixes.contains(chunk.substring(pos)),
      );
    }
  }

  return _ChunkSeg(
    syllables: syllables,
    endIndices: ends,
    hasTrailingPartial: false,
    hasUnrecognizedTail: false,
  );
}
