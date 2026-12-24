import 'dart:io';
import 'dart:typed_data';

import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/book.dart';
import 'package:plainsimplegames_core/games/chess/bot/levels.dart';
import 'package:plainsimplegames_core/games/chess/bot/opening.dart';
import 'package:plainsimplegames_core/games/chess/bot/seed.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:test/test.dart';

import '../fixtures.dart';

/// The bot's own book (docs/games/chess.md §8.6, §13). The bot's rules for using a book are in
/// opening_test.dart, the script that makes it in test/tool/chess_book_test.dart.
void main() {
  /// Every position of the book by key, found by walking it from the start.
  Map<int, List<BookMove>> walk() {
    final positions = <int, List<BookMove>>{};
    final board = boardFromFen(startFen);
    final legal = <Int32List>[];
    void visit(int depth) {
      final moves = chessBook.movesAt(board.key);
      if (moves.isEmpty || positions.containsKey(board.key)) return;
      positions[board.key] = moves;
      if (legal.length == depth) legal.add(Int32List(maxMoves));
      final n = board.generate(legal[depth], 0);
      for (final entry in moves) {
        final move = legal[depth]
            .sublist(0, n)
            .singleWhere((m) => m & moveCodeMask == entry.move.code);
        board.make(move);
        visit(depth + 1);
        board.unmake();
      }
    }

    visit(0);
    return positions;
  }

  test('every move is legal, none twice, weights positive and not one too '
      'heavy', () {
    final positions = walk();
    expect(positions, isNotEmpty);
    for (final moves in positions.values) {
      expect(moves.map((m) => m.move).toSet(), hasLength(moves.length));
      for (final m in moves) {
        expect(m.weight, greaterThan(0));
      }
      if (moves.length > 1) {
        final total = moves.fold(0, (sum, m) => sum + m.weight);
        for (final m in moves) {
          expect(m.weight / total, lessThanOrEqualTo(0.75));
        }
      }
    }
  });

  test('every book move was scored sound by the script', () {
    final rows = {
      for (final row in File(
        'test/games/chess/bot/book_scores.tsv',
      ).readAsLinesSync())
        if (!row.startsWith('#'))
          int.parse(row.split('\t').first): row.split('\t').sublist(1),
    };
    final positions = walk();
    expect(rows.keys.toSet(), positions.keys.toSet());
    for (final MapEntry(:key, value: moves) in positions.entries) {
      final [best, ...scored] = rows[key]!;
      final scores = {
        for (final s in scored)
          int.parse(s.split(':').first): int.parse(s.split(':').last),
      };
      expect(scores.keys.toSet(), {for (final m in moves) m.move.code});
      for (final score in scores.values) {
        expect(int.parse(best) - score, lessThanOrEqualTo(150));
      }
    }
  });

  test('per level: no book move past its depth, and once out, never back', () {
    var deepest = 0;
    for (final level in botLevels) {
      for (var seed = 0; seed < 200; seed++) {
        for (final botFirst in [true, false]) {
          // The player plays book moves, so only the bot can leave the book.
          var state = fromFen(startFen);
          final rng = Rng(seed);
          var out = false;
          while (chessBook.movesAt(state.key).isNotEmpty) {
            final ChessMove move;
            if (state.ply.isEven == botFirst) {
              final book = bookMove(state, level, BotSeed(seed), chessBook);
              final where = 'level ${level.level}, seed $seed, ${state.ply}';
              if (out || state.ply >= level.bookDepth) {
                expect(book, isNull, reason: where);
              }
              if (book == null) {
                out = true;
                break;
              }
              if (state.ply > deepest) deepest = state.ply;
              move = book;
            } else {
              final moves = chessBook.movesAt(state.key);
              move = moves[rng.nextInt(moves.length)].move;
            }
            state = rules.apply(state, move);
          }
        }
      }
    }
    expect(deepest, greaterThan(6));
  });

  test('the deal\'s first move and the bot\'s later turns agree', () {
    var fromBook = 0;
    for (final level in botLevels) {
      final options = ChessOptions(
        opponent: ChessOpponent.bot,
        level: level.level,
        side: ChessSidePick.black,
      );
      for (var seed = 0; seed < 300; seed++) {
        final deal = ChessDeal.dealt(options, seed);
        final start = fromFen(startFen, human: ChessSide.black);
        final book = bookMove(start, level, BotSeed(deal.bot), chessBook);
        final where = 'level ${level.level}, seed $seed';
        if (book != null) {
          fromBook++;
          expect(deal.first, book, reason: where);
          continue;
        }
        // Out of the book from the first move: no book move later either.
        var state = rules.start(options, deal);
        final replies = chessBook.movesAt(state.key);
        if (replies.isEmpty) continue;
        state = rules.apply(state, replies.first.move);
        expect(
          bookMove(state, level, BotSeed(deal.bot), chessBook),
          isNull,
          reason: where,
        );
      }
    }
    // Both branches were taken.
    expect(fromBook, inExclusiveRange(1000, 2900));
  });
}
