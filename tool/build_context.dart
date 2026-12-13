import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// Compile Cassotis Lexicon's forward character n-grams into a breadth-first
// trie. Unigrams use their UTF-16 code units as node IDs. Higher orders are
// sorted by parent, then final character, with one child range per parent.
Future<void> main(List<String> args) async {
  if (args.length != 1) {
    throw ArgumentError(
      'Usage: dart tool/build_context.dart dict_char_lm_sc.txt',
    );
  }
  final weights = <String, int>{};
  final input = File(args.single)
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter());
  await for (final line in input.skip(1)) {
    final fields = line.split('\t');
    final text = fields[0];
    if (text.isEmpty || text.length > 4 || text.runes.length != text.length) {
      continue;
    }
    // Store log scores in eighths, with the (nonpositive) backoff as a cost.
    final score = (int.parse(fields[1]) / 125).round().clamp(-128, 127);
    final cost = (-int.parse(fields[2]) / 125).round().clamp(0, 255);
    weights[text] =
        text.codeUnitAt(text.length - 1) | ((128 + score) << 16) | (cost << 24);
  }
  final nodes = List<int>.filled(65536, 0, growable: true);
  final offsets = <int>[];
  var parents = <String>[];
  for (var i = 0; i < nodes.length; i++) {
    final text = String.fromCharCode(i);
    parents.add(text);
    nodes[i] = weights[text] ?? i;
  }
  for (var order = 2; order <= 4; order++) {
    final children = weights.keys.where((s) => s.length == order).toList()
      ..sort();
    var cursor = 0;
    for (final parent in parents) {
      offsets.add(nodes.length);
      while (cursor < children.length && children[cursor].startsWith(parent)) {
        nodes.add(weights[children[cursor++]]!);
      }
    }
    if (cursor != children.length) {
      throw FormatException('Missing prefix for ${children[cursor]}');
    }
    parents = children;
  }
  offsets.add(nodes.length);
  // Android reads little-endian Uint32List views directly from the buffer.
  final packed = ByteData((1 + offsets.length + nodes.length) * 4);
  var offset = 0;
  for (final value in [offsets.length, ...offsets, ...nodes]) {
    packed.setUint32(offset, value, Endian.little);
    offset += 4;
  }
  final bytes = gzip.encode(packed.buffer.asUint8List());
  await File('assets/dict/context.gz').writeAsBytes(bytes);
  stdout.writeln('${weights.length} n-grams, ${bytes.length} bytes');
}
