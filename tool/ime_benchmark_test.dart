import 'package:android_ime_flutter/ime/pinyin/pinyin_engine.dart';
import 'package:android_ime_flutter/ime/pinyin/t9.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('warm dictionary per-keystroke latency', () async {
    final engine = PinyinEngine();
    await engine.warmUpFullDictionary();
    for (final useDigits in [false, true]) {
      final times = <int>[];
      for (var round = 0; round < 5; round++) {
        for (final phrase in [
          'nihaoma',
          'womenyiqiquchifanba',
          'mingtianjidianjian',
          'wobawenjianfageini',
          'jintiantianqizhenhao',
        ]) {
          final input = useDigits ? t9DigitsOf(phrase) : phrase;
          for (var count = 1; count <= input.length; count++) {
            final raw = input.substring(0, count);
            final timer = Stopwatch()..start();
            if (useDigits) {
              engine.decodeT9(raw);
            } else {
              engine.query(raw);
            }
            timer.stop();
            if (round > 0) times.add(timer.elapsedMicroseconds);
          }
        }
      }
      times.sort();
      debugPrint(
        't9=$useDigits count=${times.length} median=${times[times.length ~/ 2]}us p95=${times[(times.length * .95).floor()]}us',
      );
    }
  });
}
