/// Klondike games shared by the engine tests, which drive the engine with a real game.
library;

import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';

import '../games/klondike/fixtures.dart';

/// [count] legal moves from the start of deal [seed], each picked by `Rng(seed)` among the
/// legal ones in code order: a real line of play with draws and card moves mixed.
List<KlondikeMove> randomLine(KlondikeOptions options, int seed, int count) {
  var s = rules.start(options, rules.deal(options, seed));
  final rng = Rng(seed);
  final line = <KlondikeMove>[];
  for (var i = 0; i < count; i++) {
    final legal = legalMoves(s);
    final m = legal[rng.nextInt(legal.length)];
    line.add(m);
    s = rules.apply(s, m);
  }
  return line;
}

/// A deal that plays out to a win without a choice. Sheet §4: the columns take the first 28
/// cards (1 to 7 each, the last one on top) and the stock the rest (the last drawn first).
/// Each column is a run of one suit with its lowest card on top; the stock gives the hearts
/// from 3 and then the spades in foundation order.
final winnable = KlondikeDeal.decode(
  cards(
    'Kd  2h Ah  Qd Jd Td  9d 8d 7d 6d  5d 4d 3d 2d Ad  Kc Qc Jc Tc 9c 8c  '
    '7c 6c 5c 4c 3c 2c Ac  '
    'Ks Qs Js Ts 9s 8s 7s 6s 5s 4s 3s 2s As  Kh Qh Jh Th 9h 8h 7h 6h 5h 4h 3h',
  ),
);

/// The 76 moves that win [winnable] with draw 1: each column onto its foundation, then every
/// stock card drawn and put up.
final winningLine = [
  for (final (from, count, to) in const [
    (12, 7, 2),
    (11, 6, 2),
    (10, 5, 3),
    (9, 4, 3),
    (8, 3, 3),
    (6, 1, 3),
    (7, 2, 4),
  ])
    for (var i = 0; i < count; i++) move(from, to),
  for (var i = 0; i < 11; i++) ...[const KlondikeMove.draw(), move(1, 4)],
  for (var i = 0; i < 13; i++) ...[const KlondikeMove.draw(), move(1, 5)],
];
