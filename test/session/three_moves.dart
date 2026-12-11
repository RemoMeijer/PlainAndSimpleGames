import 'package:plainsimplegames_core/engine/rules.dart';

/// A game won in three moves, for what would need a whole won Klondike game: the state counts
/// the moves played, and the only move is 1. Never lost.
///
/// [end] is how the third move ends it: won, or drawn for a game that can draw. [key] is its
/// stats key, null for a game the stats don't count.
final class ThreeMoves implements Rules<int, int, int, int> {
  const ThreeMoves({this.end = Outcome.won, this.key = 'all'});

  final Outcome end;

  final String? key;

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
  String? statsKey(int o) => key;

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
  Outcome outcome(int s) => s == 3 ? end : Outcome.playing;

  @override
  int hash(int s) => s;
}
