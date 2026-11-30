import 'package:plainsimplegames_core/engine/rules.dart';

/// A game won in three moves, for what would need a whole won Klondike game: the state counts
/// the moves played, and the only move is 1. Never lost.
final class ThreeMoves implements Rules<int, int, int, int> {
  const ThreeMoves();

  @override
  String get id => 'three';

  @override
  int get rulesVersion => 1;

  @override
  int get defaultOptions => 0;

  @override
  Object? encodeOptions(int o) => o;

  @override
  int decodeOptions(Object? json) =>
      json is int ? json : throw const FormatException('options');

  @override
  String statsKey(int o) => 'all';

  @override
  int deal(int o, int seed) => seed;

  @override
  Object? encodeDeal(int d) => d;

  @override
  int decodeDeal(Object? json) =>
      json is int ? json : throw const FormatException('deal');

  @override
  int start(int o, int deal) => 0;

  @override
  int encodeMove(int m) => m;

  @override
  int? decodeMove(int code) => code == 1 ? 1 : null;

  @override
  bool isLegal(int s, int m) => m == 1 && s < 3;

  @override
  int apply(int s, int m) => s + 1;

  @override
  Outcome outcome(int s) => s == 3 ? Outcome.won : Outcome.playing;

  @override
  int hash(int s) => s;
}
