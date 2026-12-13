import 'dart:io';
import 'dart:typed_data';

typedef CharacterHistory = ({int last, int pair, int triple});

/// Compact four-gram language model. Each path carries the trie nodes for its
/// last one, two and three characters, independent of its word boundaries.
class CharacterModel {
  CharacterModel(List<int> compressed) {
    final decoded = gzip.decode(compressed);
    final bytes = decoded is Uint8List ? decoded : Uint8List.fromList(decoded);
    final packed = Uint32List.sublistView(bytes);
    _offsets = Uint32List.sublistView(packed, 1, 1 + packed.first);
    _nodes = Uint32List.sublistView(packed, 1 + packed.first);
  }

  static const start = (last: 2, pair: 0, triple: 0);
  static const _scoreOffset = 5.0;
  // Each per-character contribution in extend() is clamped at zero.
  static double maxScore(int length, {required bool finalWord}) =>
      (length + (finalWord ? 1 : 0)) * _scoreOffset;

  static const _end = 3;
  late final Uint32List _nodes;
  late final Uint32List _offsets;

  int _unigramScore(String character) =>
      (_nodes[character.codeUnitAt(0)] >> 16) & 255;

  int compareCharacters(String a, String b) {
    final order = _unigramScore(b).compareTo(_unigramScore(a));
    return order != 0 ? order : a.compareTo(b);
  }

  int _child(int parent, int character) {
    if (parent == 0) return 0;
    var low = _offsets[parent];
    var high = _offsets[parent + 1] - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final value = _nodes[mid] & 0xffff;
      if (value == character) return mid;
      if (value < character) {
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return 0;
  }

  // Prefer the longest matching history. Each missing continuation incurs
  // the backoff cost of the history being discarded.
  ({CharacterHistory history, double score}) extend(
    CharacterHistory history,
    String word, {
    required bool finalWord,
  }) {
    var last = history.last;
    var pair = history.pair;
    var triple = history.triple;
    var score = 0;
    final length = word.length + (finalWord ? 1 : 0);
    for (var i = 0; i < length; i++) {
      final character = i == word.length ? _end : word.codeUnitAt(i);
      final nextPair = _child(last, character);
      final nextTriple = _child(pair, character);
      var node = _child(triple, character);
      var cost = 0;
      if (node == 0) {
        if (triple != 0) cost += _nodes[triple] >> 24;
        node = nextTriple;
      }
      if (node == 0) {
        if (pair != 0) cost += _nodes[pair] >> 24;
        node = nextPair;
      }
      if (node == 0) {
        cost += _nodes[last] >> 24;
        node = character;
      }
      final value = ((_nodes[node] >> 16) & 255) - 128 - cost;
      // An unseen character pair inside a known dictionary word is less
      // surprising than one across word boundaries. Limit its penalty.
      final insideWord = i > 0 && i < word.length;
      score += value.clamp(insideWord ? -72 : -96, 0);
      last = character;
      pair = nextPair;
      triple = nextTriple;
    }
    return (
      history: (last: last, pair: pair, triple: triple),
      score: score / 8 + length * _scoreOffset,
    );
  }
}
