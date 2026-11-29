import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/klondike/auto.dart';
import 'package:plainsimplegames_core/games/klondike/cards.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';
import 'package:plainsimplegames_core/games/klondike/tap.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _ranks = 'A23456789TJQK';
const _suits = 'cdhs';

/// The first [n] cards of [suit], as a foundation holds them.
String _found(String suit, int n) =>
    [for (var r = 0; r < n; r++) '${_ranks[r]}$suit'].join(' ');

/// Foundation pile of a suit letter.
int _foundation(String suit) => firstFoundationPile + _suits.indexOf(suit);

/// A board with [name] alone in column 6 and its own suit up to just below it, the other
/// colour's foundations holding [first] and [second] cards.
KlondikeState _single(String name, int first, int second) {
  final suit = name[1];
  final red = 'dh'.contains(suit);
  final others = red ? ['c', 's'] : ['d', 'h'];
  return board(
    piles: {
      6: name,
      _foundation(suit): _found(suit, _ranks.indexOf(name[0])),
      _foundation(others[0]): _found(others[0], first),
      _foundation(others[1]): _found(others[1], second),
    },
  );
}

final _draw = const KlondikeMove.draw();

/// Whether [card] is safe by sheet §8, written differently from the code: it counts the cards of
/// the other colour by suit letter.
bool _safe(KlondikeState s, int card) {
  final rank = rankOf(card);
  if (rank <= 1) return true;
  final others = isRed(card) ? [0, 3] : [1, 2];
  return others.every((suit) => s.piles[2 + suit].length >= rank);
}

void main() {
  group('safe rule', () {
    test('aces and twos go up on empty foundations or on aces', () {
      expect(autoMoves(board(piles: {6: 'Ah', 7: 'As'}), _draw), [
        move(6, _foundation('h')),
        move(7, _foundation('s')),
      ]);
      expect(autoMoves(board(piles: {6: '2h', 2: 'Ac', 4: 'Ah'}), _draw), [
        move(6, 4),
      ]);
    });

    test('a card from three up needs both other-colour foundations', () {
      for (final suit in _suits.split('')) {
        for (var rank = 2; rank < 13; rank++) {
          final name = '${_ranks[rank]}$suit';
          final target = _foundation(suit);
          expect(autoMoves(_single(name, rank, rank), _draw), [
            move(6, target),
          ], reason: '$name with both at $rank');
          expect(autoMoves(_single(name, 13, 13), _draw), [
            move(6, target),
          ], reason: '$name with both full');
          // One foundation short by a card, either one: not safe.
          expect(
            autoMoves(_single(name, rank - 1, rank), _draw),
            isEmpty,
            reason: '$name with the first at ${rank - 1}',
          );
          expect(
            autoMoves(_single(name, rank, rank - 1), _draw),
            isEmpty,
            reason: '$name with the second at ${rank - 1}',
          );
          expect(
            autoMoves(_single(name, 13, 0), _draw),
            isEmpty,
            reason: '$name with the second at 0',
          );
        }
      }
    });

    test('named cases: red 3 waits for both black 2s, black 5 for red 4s', () {
      final threeWithOneTwo = board(
        piles: {6: '3h', 4: 'Ah 2h', 2: 'Ac 2c', 5: 'As'},
      );
      expect(autoMoves(threeWithOneTwo, _draw), isEmpty);
      final threeWithBoth = board(
        piles: {6: '3h', 4: 'Ah 2h', 2: 'Ac 2c', 5: 'As 2s'},
      );
      expect(autoMoves(threeWithBoth, _draw), [move(6, 4)]);

      final fiveWithOneFour = board(
        piles: {6: '5c', 2: 'Ac 2c 3c 4c', 3: 'Ad 2d 3d 4d', 4: 'Ah 2h 3h'},
      );
      expect(autoMoves(fiveWithOneFour, _draw), isEmpty);
      final fiveWithBoth = board(
        piles: {6: '5c', 2: 'Ac 2c 3c 4c', 3: 'Ad 2d 3d 4d', 4: 'Ah 2h 3h 4h'},
      );
      expect(autoMoves(fiveWithBoth, _draw), [move(6, 2)]);
    });

    test('only the top card of the waste and of a column is looked at', () {
      final s = board(
        piles: {1: 'Ac 5d', 6: 'Ad Ah', 7: '3s As'},
        down: {7: 1},
      );
      // Ac is under 5d and Ad under Ah; As (top of 7) goes up, which turns 3s over, unsafe.
      expect(autoMoves(s, _draw), [move(6, 4), move(6, 3), move(7, 5)]);
    });

    test('a card whose suit foundation is not ready stays', () {
      expect(autoMoves(board(piles: {1: '2c', 6: '2d'}), _draw), isEmpty);
    });
  });

  group('cascade', () {
    test('waste first, then columns in pile order', () {
      final s = board(piles: {1: 'Ac', 6: 'Ad', 7: 'Ah', 12: 'As'});
      expect(autoMoves(s, _draw), [
        move(1, 2),
        move(6, 3),
        move(7, 4),
        move(12, 5),
      ]);
    });

    test('columns are not scanned from the right', () {
      final s = board(piles: {7: 'Ad', 6: 'Ah'});
      expect(autoMoves(s, _draw), [move(6, 4), move(7, 3)]);
    });

    test('each pass starts again at the waste', () {
      // 2c lies under Ac in the waste: once Ac is up, the waste goes before column 6.
      final s = board(piles: {1: '2c Ac', 6: 'Ad'});
      expect(autoMoves(s, _draw), [move(1, 2), move(1, 2), move(6, 3)]);
    });

    test('each pass starts again at column 6 after a later column played', () {
      // 2c can't go until Ac, which is in column 7: then pile 6 comes before pile 8.
      final s = board(piles: {6: '2c', 7: 'Ac', 8: 'Ad'});
      expect(autoMoves(s, _draw), [move(7, 2), move(6, 2), move(8, 3)]);
    });

    test('continues onto a card the last auto-move turned over', () {
      final t = board(piles: {6: '3c 2c Ac'}, down: {6: 2});
      // Ac up turns 2c over; 2c up turns 3c over; 3c needs both red 2s.
      expect(autoMoves(t, _draw), [move(6, 2), move(6, 2)]);
      final u = board(
        piles: {6: '3c 2c Ac', 3: 'Ad 2d', 4: 'Ah 2h'},
        down: {6: 2},
      );
      expect(autoMoves(u, _draw), [move(6, 2), move(6, 2), move(6, 2)]);
    });

    test('a turned-over card that is unsafe stays', () {
      final s = board(piles: {6: '9h Ac'}, down: {6: 1});
      expect(autoMoves(s, _draw), [move(6, 2)]);
    });

    test('every move is legal in sequence and the result is as expected', () {
      final s = board(
        piles: {1: 'Ks 2c Ac', 6: '5h 3c Ad', 7: '9h 2d', 8: 'Ah'},
        down: {6: 2},
      );
      final moves = autoMoves(s, _draw);
      expect(moves, [
        move(1, 2),
        move(1, 2),
        move(6, 3),
        move(7, 3),
        move(8, 4),
      ]);
      var t = s;
      for (final m in moves) {
        expect(rules.isLegal(t, m), isTrue, reason: '${m.code}');
        t = rules.apply(t, m);
      }
      expect(t.piles[1], cards('Ks'));
      expect(t.piles[2], cards('Ac 2c'));
      expect(t.piles[3], cards('Ad 2d'));
      expect(t.piles[4], cards('Ah'));
      expect(t.piles[6], cards('5h 3c'));
      expect(t.down[0], 1);
      expect(t.moves, 5);
      expect(autoMoves(t, moves.last), isEmpty);
    });

    test('the input state is left alone', () {
      final s = board(piles: {1: 'Ac', 6: 'Ad'});
      final before = snapshot(s);
      autoMoves(s, _draw);
      expect(snapshot(s), before);
    });

    test('nothing at all: empty board, won board', () {
      expect(autoMoves(board(), _draw), isEmpty);
      final won = board(
        piles: {
          2: suitRun('c'),
          3: suitRun('d'),
          4: suitRun('h'),
          5: suitRun('s'),
        },
      );
      expect(autoMoves(won, _draw), isEmpty);
    });

    test('draw and recycle as the player move still cascade', () {
      final s = board(piles: {1: 'Ac'});
      expect(autoMoves(s, _draw), [move(1, 2)]);
      expect(autoMoves(s, const KlondikeMove.recycle()), [move(1, 2)]);
    });

    test('an invalid player move does not throw and still cascades', () {
      expect(autoMoves(board(piles: {1: 'Ac'}), cast(3)), [move(1, 2)]);
    });
  });

  group('after a card was taken off a foundation', () {
    // Ac was just put on column 7, and Ad on column 8 is safe to go up.
    final s = board(piles: {7: 'Ac', 8: 'Ad'});

    test('no auto-moves, from every foundation', () {
      for (var f = 2; f < 6; f++) {
        expect(autoMoves(s, move(f, 7)), isEmpty, reason: 'from pile $f');
      }
    });

    test('the same position after another move does cascade', () {
      expect(autoMoves(s, move(6, 7)), [move(7, 2), move(8, 3)]);
      expect(autoMoves(s, move(1, 7)), isNotEmpty);
      expect(autoMoves(s, move(7, 2)), isNotEmpty);
    });
  });

  group('random playouts', () {
    for (final draw in DrawCount.values) {
      for (final seed in [1, 2, 3, 4]) {
        test(
          'seed $seed, draw ${draw.cards}: taps and auto-moves are legal',
          () {
            final options = KlondikeOptions(draw: draw);
            var s = rules.start(options, rules.deal(options, seed));
            final rng = Rng(seed);
            var autoTotal = 0;
            var toFoundation = 0;
            for (var step = 0; step < 150; step++) {
              _checkTaps(s);
              final legal = legalMoves(s);
              if (legal.isEmpty) break;
              // Half of the steps play what a tap would, so the foundations fill up.
              KlondikeMove? m;
              if (rng.nextInt(2) == 0) {
                m = bestTarget(s, rng.nextInt(pileCount), rng.nextInt(14));
              }
              m ??= legal[rng.nextInt(legal.length)];
              var t = rules.apply(s, m);
              final autos = autoMoves(t, m);
              for (final a in autos) {
                expect(rules.isLegal(t, a), isTrue, reason: 'auto ${a.code}');
                expect(a.kind, KlondikeMoveKind.move);
                expect(a.count, 1);
                expect(isFoundation(a.to), isTrue);
                expect(a.from == wastePile || isColumn(a.from), isTrue);
                expect(_safe(t, t.piles[a.from].last), isTrue, reason: 'safe');
                t = rules.apply(t, a);
              }
              autoTotal += autos.length;
              if (m.kind == KlondikeMoveKind.move && isFoundation(m.from)) {
                expect(autos, isEmpty);
              } else {
                _expectNoSafeLeft(t);
              }
              if (m.kind == KlondikeMoveKind.move && isFoundation(m.to)) {
                toFoundation++;
              }
              s = t;
            }
            expect(autoTotal + toFoundation, greaterThan(0));
          },
        );
      }
    }
  });
}

/// Every pile and index, in and out of range, gives null or a legal move.
void _checkTaps(KlondikeState s) {
  for (var pile = -1; pile <= pileCount; pile++) {
    for (var index = -1; index < 14; index++) {
      final m = bestTarget(s, pile, index);
      if (m != null) {
        expect(rules.isLegal(s, m), isTrue, reason: 'tap $pile/$index');
      }
    }
  }
}

/// No card the sheet calls safe is left on the waste's top or a column top.
void _expectNoSafeLeft(KlondikeState s) {
  for (var pile = wastePile; pile < pileCount; pile++) {
    if (pile != wastePile && !isColumn(pile)) continue;
    if (s.piles[pile].isEmpty) continue;
    final c = s.piles[pile].last;
    if (!_safe(s, c)) continue;
    final up = move(pile, firstFoundationPile + suitOf(c));
    expect(rules.isLegal(s, up), isFalse, reason: 'safe card $c left');
  }
}
