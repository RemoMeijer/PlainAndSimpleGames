import 'package:plainsimplegames_core/games/chess/bot/bot.dart';
import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/opening.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:test/test.dart';

import '../fixtures.dart';

/// How the bot uses its book (docs/games/chess.md §8.6). The rules, not the lines: the real
/// book is #154.
void main() {
  // One line of 20 plies: each position has one book move, so a game can follow it to the end.
  const line =
      'e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1 f8e7 '
      'f1e1 b7b5 a4b3 d7d6 c2c3 e8g8 h2h3 c6a5 b3c2 c7c5';
  final book = LineBook(const [line]);
  // The state before each of the line's plies, and after the last.
  final states = [fromFen(startFen)];
  for (final move in line.split(' ')) {
    states.add(rules.apply(states.last, uci(move)));
  }

  ChessMove? ask(int ply, int level, int seed) =>
      bookMove(states[ply], botLevel(level), BotSeed(seed), book);

  test('plays from the book as often as the level says', () {
    for (final level in botLevels) {
      for (final ply in [0, 1]) {
        var fromBook = 0;
        for (var seed = 0; seed < 4000; seed++) {
          if (ask(ply, level.level, seed) != null) fromBook++;
        }
        expect(
          fromBook / 40,
          level.bookChance == 100 ? 100 : closeTo(level.bookChance, 3),
          reason: 'level ${level.level}, ply $ply',
        );
      }
    }
  });

  test('follows it to the level\'s depth and no further', () {
    for (final level in botLevels) {
      final last = level.bookDepth < 20 ? level.bookDepth : 20;
      bool ever(int ply) {
        for (var seed = 0; seed < 4000; seed++) {
          if (ask(ply, level.level, seed) != null) return true;
        }
        return false;
      }

      expect(ever(last - 1), isTrue, reason: 'level ${level.level}');
      for (var ply = last; ply <= 20; ply++) {
        expect(ever(ply), isFalse, reason: 'level ${level.level}, ply $ply');
      }
    }
  });

  test('once out, out', () {
    // Both sides play the line whatever the bot would do, so only its own memory keeps it out.
    for (final level in botLevels) {
      for (var seed = 0; seed < 300; seed++) {
        for (final first in [0, 1]) {
          var out = false;
          for (var ply = first; ply < 20; ply += 2) {
            final move = ask(ply, level.level, seed);
            final where = 'level ${level.level}, seed $seed, ply $ply';
            if (out) expect(move, isNull, reason: where);
            if (move == null) out = true;
          }
        }
      }
    }
  });

  test('a player who leaves the book takes the bot out of it for good', () {
    // 1.d4 d5 2.c4 by another move order: the last position is the book's, the way there not.
    final qgd = LineBook(const ['d2d4 d7d5 c2c4 e7e6', 'c2c4 e7e5']);
    ChessMove? after(String moves) => bookMove(
      playAll(fromFen(startFen), moves),
      botLevel(10),
      BotSeed(1),
      qgd,
    );
    expect(after('d2d4 d7d5 c2c4'), uci('e7e6'));
    expect(after('c2c4 d7d5 d2d4'), isNull);
  });

  test('knows a book position reached in another book order', () {
    final both = LineBook(const ['d2d4 d7d5 c2c4 e7e6', 'c2c4 d7d5 d2d4']);
    final state = playAll(fromFen(startFen), 'c2c4 d7d5 d2d4');
    expect(bookMove(state, botLevel(10), BotSeed(1), both), uci('e7e6'));
  });

  test('picks by weight', () {
    final three = LineBook(const ['e2e4 e7e5', 'e2e4 c7c5', 'e2e4', 'd2d4']);
    var e4 = 0;
    for (var seed = 0; seed < 4000; seed++) {
      final move = bookMove(states[0], botLevel(10), BotSeed(seed), three)!;
      if (move == uci('e2e4')) e4++;
    }
    expect(e4 / 40, closeTo(75, 3));
  });

  test('never plays a move that is not legal', () {
    final broken = _FakeBook([
      (move: uci('e2e5'), weight: 1000),
      (move: uci('e7e5'), weight: 1000),
      (move: uci('g1f3'), weight: 1),
    ]);
    final none = _FakeBook([(move: uci('e2e5'), weight: 1)]);
    for (var seed = 0; seed < 100; seed++) {
      final s = BotSeed(seed);
      expect(bookMove(states[0], botLevel(10), s, broken), uci('g1f3'));
      expect(bookMove(states[0], botLevel(10), s, none), isNull);
    }
  });

  test('a position set up on the board is not in the book', () {
    final state = fromFen(
      'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
    );
    expect(book.movesAt(state.key), isNotEmpty);
    expect(bookMove(state, botLevel(10), BotSeed(1), book), isNull);
  });

  test('botMove plays the book move and says so', () {
    final thought = botThink(states[4], level: 10, seed: 1, book: book);
    expect(thought.source, BotSource.book);
    expect(thought.move, uci('f1b5'));
  });

  test('a line with an impossible move is refused', () {
    for (final bad in ['e2e4 e7e5 e4e5', 'e2e9', 'e2', 'e2e4x']) {
      expect(() => LineBook([bad]).movesAt(0), throwsFormatException);
    }
  });
}

/// The same moves in every position, legal or not.
final class _FakeBook implements OpeningBook {
  _FakeBook(this.moves);

  final List<BookMove> moves;

  @override
  List<BookMove> movesAt(int key) => moves;
}
