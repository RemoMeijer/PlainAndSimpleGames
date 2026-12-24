import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/chess/board.dart';
import 'package:plainsimplegames/games/chess/computer.dart';
import 'package:plainsimplegames/games/chess/layout.dart';
import 'package:plainsimplegames/games/chess/move_list.dart';
import 'package:plainsimplegames/games/chess/screen.dart';
import 'package:plainsimplegames/games/chess/side_row.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/session/game_title.dart';
import 'package:plainsimplegames/session/opponent.dart';
import 'package:plainsimplegames/session/win_card.dart';
import 'package:plainsimplegames/session/settings_menu.dart';
import 'package:plainsimplegames/session/stats_panel.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import 'screen_harness.dart';

const _question = 'Start a new game?';
const _optionsQuestion = 'Start a new game with these settings?';
const _countsAsLost = 'This game isn\'t finished. It will count as lost.';
const _notCounted = 'This game isn\'t finished.';

/// The status line under the title.
Finder _status(String text) =>
    find.descendant(of: find.byType(GameTitle), matching: find.text(text));

/// [text] on the result card: move numbers stand in the list too.
Finder _onCard(String text) =>
    find.descendant(of: find.byType(WinCard), matching: find.text(text));

Finder _row(String name) =>
    find.byWidgetPredicate((w) => w is ChessSideRow && w.name == name);

ChessSideRow _rowOf(WidgetTester tester, String name) =>
    tester.widget<ChessSideRow>(_row(name));

bool _enabled(WidgetTester tester, String label) =>
    tester.widget<RetroChipButton>(chip(label)).onPressed != null;

/// The moves the list holds, as they are printed.
List<String> _listed(WidgetTester tester) {
  final list = find.byType(ChessMoveList);
  final l10n = AppLocalizations.of(tester.element(list));
  return [
    for (final note in tester.widget<ChessMoveList>(list).notes)
      chessMoveText(l10n, note),
  ];
}

/// The bot that answers as [move] does, and notes each move whose pace it was asked for.
BotOpponent _bot(
  List<ChessMove> asked, {
  Duration pace = Duration.zero,
  ChessMove Function(ChessOptions, ChessDeal, ChessState) move =
      chessComputerMove,
}) => Opponent(
  toMove: chessBotToMove,
  move: move,
  pace: (state, reply) {
    asked.add(reply);
    return pace;
  },
);

/// Black's half of Fool's Mate: e7–e5, then Qd8–h4 mate.
ChessMove _foolsMate(ChessOptions options, ChessDeal deal, ChessState state) =>
    state.board[squareNamed('e7')] != empty
    ? move('e7', 'e5')
    : move('d8', 'h4');

/// Opens settings, taps the chip [label] in the menu, and lets it settle.
Future<void> _setting(WidgetTester tester, String label) async {
  await tester.tap(chip('Settings'));
  await tester.pumpAndSettle();
  await tester.tap(chip(label));
  await tester.pumpAndSettle();
}

/// Closes the settings menu by tapping the table beside it.
Future<void> _closeMenu(WidgetTester tester) async {
  await tester.tapAt(const Offset(5, 400));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a new game against the bot: Level 3, the bot above, you below '
      'as White, nothing to undo', (tester) async {
    final h = await pumpChess(tester);
    expect(_status('LEVEL 3'), findsOneWidget);
    expect(find.text('CHESS'), findsOneWidget);
    final board = h.board(tester);
    expect(board.flipped, isFalse);
    expect(board.enabled, isTrue);
    expect(board.lastMove, isNull);
    final bot = tester.getRect(_row('Bot'));
    final you = tester.getRect(_row('You'));
    final square = tester.getRect(find.byType(ChessBoard));
    expect(bot.bottom, lessThanOrEqualTo(square.top));
    expect(you.top, greaterThanOrEqualTo(square.bottom));
    // A 374 pt board on a 390 pt phone (look.md §13.4).
    expect(square.width, closeTo(374, 1e-6));
    expect(_enabled(tester, 'Undo'), isFalse);
    expect(find.byType(ThinkingMark), findsNothing);
  });

  testWidgets("a move gets the stand-in computer's reply after its pace, "
      'with the thinking mark meanwhile; Undo takes both back', (tester) async {
    final asked = <ChessMove>[];
    final h = await pumpChess(
      tester,
      opponent: _bot(asked, pace: const Duration(seconds: 60)),
    );
    final start = h.game.state;
    await playByTaps(tester, 'e2', 'e4');
    expect(h.game.groups, [
      [move('e2', 'e4')],
    ]);
    expect(h.sound.played, [SoundEffect.place]);
    expect(h.game.thinking.value, isTrue);
    expect(h.board(tester).enabled, isFalse);
    expect(h.board(tester).lastMove, move('e2', 'e4'));
    expect(_rowOf(tester, 'Bot').thinking, isTrue);
    expect(_rowOf(tester, 'You').thinking, isFalse);
    expect(find.byType(ThinkingMark), findsOneWidget);

    await untilBotAnswers(tester, () => asked.isNotEmpty);
    // The search is back, but the move waits for its pace, counted from when it began.
    await tester.pump(const Duration(seconds: 50));
    expect(h.game.groups, hasLength(1));
    expect(h.game.thinking.value, isTrue);
    await tester.pump(const Duration(seconds: 10));
    final reply = asked.single;
    expect(h.game.groups, [
      [move('e2', 'e4')],
      [reply],
    ]);
    expect(
      reply,
      chessComputerMove(
        h.game.options,
        h.game.deal,
        _after(start, move('e2', 'e4')),
      ),
    );
    expect(h.sound.played, [SoundEffect.place, SoundEffect.place]);
    await tester.pumpAndSettle();
    expect(find.byType(ThinkingMark), findsNothing);
    expect(h.board(tester).enabled, isTrue);
    expect(h.board(tester).lastMove, reply);

    await tester.tap(chip('Undo'));
    await tester.pumpAndSettle();
    expect(h.game.groups, isEmpty);
    expect(h.game.state.board, start.board);
    expect(h.board(tester).lastMove, isNull);
    expect(_enabled(tester, 'Undo'), isFalse);
  });

  testWidgets("Undo while the bot thinks stops it and takes back the player's "
      'move', (tester) async {
    final h = await pumpChess(tester);
    await playByTaps(tester, 'g1', 'f3');
    expect(h.game.thinking.value, isTrue);
    expect(_enabled(tester, 'Undo'), isTrue);
    await tester.tap(chip('Undo'));
    await tester.pumpAndSettle();
    expect(h.game.thinking.value, isFalse);
    expect(h.game.groups, isEmpty);
    expect(h.board(tester).enabled, isTrue);
    expect(find.byType(ThinkingMark), findsNothing);
  });

  testWidgets('two players: White at the bottom, nobody thinks, Undo takes '
      'back one move', (tester) async {
    final h = await pumpChess(tester, options: twoPlayers);
    expect(_status('2 PLAYERS'), findsOneWidget);
    expect(h.board(tester).flipped, isFalse);
    expect(
      tester.getRect(_row('Black')).bottom,
      lessThan(tester.getRect(_row('White')).top),
    );
    await playByTaps(tester, 'e2', 'e4');
    expect(h.game.thinking.value, isFalse);
    expect(h.board(tester).enabled, isTrue);
    expect(h.board(tester).flipped, isFalse, reason: 'nothing turns');
    await playByTaps(tester, 'e7', 'e5');
    expect(h.game.groups, hasLength(2));
    expect(find.byType(ThinkingMark), findsNothing);
    await tester.tap(chip('Undo'));
    await tester.pumpAndSettle();
    expect(h.game.groups, [
      [move('e2', 'e4')],
    ]);
  });

  testWidgets("playing Black: the board turns, the bot's first move is marked, "
      'and the game is fresh until your move', (tester) async {
    final h = await pumpChess(
      tester,
      options: const ChessOptions(
        opponent: ChessOpponent.bot,
        level: 3,
        side: ChessSidePick.black,
      ),
    );
    final first = h.game.deal.first!;
    final board = h.board(tester);
    expect(board.flipped, isTrue);
    expect(board.lastMove, first);
    expect(board.enabled, isTrue);
    // Your side at the bottom, the bot's above, as when playing White.
    expect(
      tester.getRect(_row('Bot')).bottom,
      lessThan(tester.getRect(_row('You')).top),
    );
    expect(h.game.started, isFalse);
    expect(_enabled(tester, 'Undo'), isFalse);
    // Fresh: New game deals again without asking.
    await tester.tap(chip('New game'));
    await tester.pumpAndSettle();
    expect(find.text(_question), findsNothing);
    expect(h.game.seed, 1);
    expect(h.sound.played.last, SoundEffect.deal);
    // Taps reach the right squares of the turned board.
    await playByTaps(tester, 'e7', 'e5');
    expect(h.game.groups, [
      [move('e7', 'e5')],
    ]);
    expect(h.game.started, isTrue);
  });

  group('New game asks first while playing', () {
    testWidgets('against the bot it says the game counts as lost', (
      tester,
    ) async {
      final h = await pumpChess(tester);
      await playByTaps(tester, 'e2', 'e4');
      await tester.tap(chip('New game'));
      await tester.pumpAndSettle();
      expect(find.text(_question), findsOneWidget);
      expect(find.text(_countsAsLost), findsOneWidget);
      await tester.tap(chip('Cancel'));
      await tester.pumpAndSettle();
      expect((h.game.started, h.game.seed), (true, 0));

      await tester.tap(chip('New game'));
      await tester.pumpAndSettle();
      await tester.tap(chip('New game').last);
      await tester.pumpAndSettle();
      expect((h.game.started, h.game.seed), (false, 1));
      expect(h.game.thinking.value, isFalse);
    });

    testWidgets('between two players it does not', (tester) async {
      await pumpChess(tester, options: twoPlayers);
      await playByTaps(tester, 'e2', 'e4');
      await tester.tap(chip('New game'));
      await tester.pumpAndSettle();
      expect(find.text(_question), findsOneWidget);
      expect(find.text(_notCounted), findsOneWidget);
      expect(find.textContaining('count as lost'), findsNothing);
    });
  });

  testWidgets('settings apply at once to a fresh game and ask first mid-game '
      '(D67); the question counts by the game on the table', (tester) async {
    final h = await pumpChess(tester, screen: const Size(412, 915));
    expect(chip('Your side: white'), findsNothing);
    // Fresh: at once, without asking. Level and Your side go with the bot.
    await _setting(tester, 'Opponent: 2 players');
    expect(find.text(_optionsQuestion), findsNothing);
    expect(h.game.options.opponent, ChessOpponent.two);
    expect(_status('2 PLAYERS'), findsOneWidget);
    expect(chip('Your side: white'), findsNothing);
    expect(chip('Level 3. Choose another'), findsNothing);
    await _closeMenu(tester);

    // A two-player game being played: the question doesn't say it counts as lost.
    await playByTaps(tester, 'e2', 'e4');
    await _setting(tester, 'Opponent: bot');
    expect(find.text(_optionsQuestion), findsOneWidget);
    expect(find.textContaining('count as lost'), findsNothing);
    await tester.tap(chip('Cancel'));
    await tester.pumpAndSettle();
    // The game keeps its options; the next one is against the bot.
    expect(h.game.options.opponent, ChessOpponent.two);
    expect(h.settings.optionsFor(h.game.rules).opponent, ChessOpponent.bot);
    expect(_status('2 PLAYERS'), findsOneWidget);
    expect(h.game.groups, hasLength(1));

    // Back to the game's own options: saved, nothing asked.
    await _setting(tester, 'Opponent: 2 players');
    expect(find.text(_optionsQuestion), findsNothing);
    expect(h.game.groups, hasLength(1));
    await _closeMenu(tester);

    // Yes starts the new game at once.
    await _setting(tester, 'Opponent: bot');
    await tester.tap(chip('New game').last);
    await tester.pumpAndSettle();
    expect(h.game.options.opponent, ChessOpponent.bot);
    expect(h.game.started, isFalse);
    expect(_status('LEVEL 3'), findsOneWidget);

    // A bot game being played: this one would count as lost.
    await playByTaps(tester, 'd2', 'd4');
    await _setting(tester, 'Your side: black');
    expect(find.text(_optionsQuestion), findsOneWidget);
    expect(find.textContaining('count as lost'), findsOneWidget);
    await tester.tap(chip('Cancel'));
    await tester.pumpAndSettle();
    expect(h.game.options.side, ChessSidePick.white);
    expect(h.settings.optionsFor(h.game.rules).side, ChessSidePick.black);
  });

  testWidgets('the level card picks the level of new games', (tester) async {
    final h = await pumpChess(tester, screen: const Size(412, 915));
    await _setting(tester, 'Level 3. Choose another');
    expect(find.text('LEVEL'), findsOneWidget);
    await tester.tap(chip('Higher level'));
    await tester.tap(chip('Higher level'));
    await tester.pump();
    expect(find.text('5'), findsOneWidget);
    await tester.tap(chip('Lower level'));
    await tester.pump();
    await tester.tap(chip('Apply'));
    await tester.pumpAndSettle();
    // The game on the table was fresh: it starts again at once at the new level.
    expect(h.settings.optionsFor(h.game.rules).level, 4);
    expect(h.game.options.level, 4);
    expect(_status('LEVEL 4'), findsOneWidget);
  });

  group('the result card', () {
    testWidgets('a mate between two players: who won, how, in how many '
        'moves', (tester) async {
      final h = await pumpChess(tester, options: twoPlayers);
      h.game
        ..play([move('f2', 'f3')])
        ..play([move('e7', 'e5')])
        ..play([move('g2', 'g4')]);
      await tester.pumpAndSettle();
      h.sound.played.clear();
      await playByTaps(tester, 'd8', 'h4');
      expect(h.game.outcome, Outcome.won);
      expect(h.sound.played, [SoundEffect.place, SoundEffect.win]);
      expect(find.byType(WinCard), findsOneWidget);
      expect(find.text('CHECKMATE'), findsOneWidget);
      expect(find.text('Black wins'), findsOneWidget);
      expect(_onCard('2'), findsOneWidget);
      expect(find.text('MOVES'), findsOneWidget);
      expect(find.text('TIME'), findsNothing);
      expect(h.board(tester).enabled, isFalse);
      // Undo and New game fade out under the card (look.md §9).
      expect(chip('Undo').hitTestable(), findsNothing);

      await tester.tap(chip('New game').last);
      await tester.pumpAndSettle();
      expect(find.text(_question), findsNothing);
      expect(find.byType(WinCard), findsNothing);
      expect(h.game.outcome, Outcome.playing);
    });

    testWidgets('a draw by repetition', (tester) async {
      final h = await pumpChess(tester, options: twoPlayers);
      for (var i = 0; i < 2; i++) {
        h.game
          ..play([move('g1', 'f3')])
          ..play([move('g8', 'f6')])
          ..play([move('f3', 'g1')]);
        if (i == 0) h.game.play([move('f6', 'g8')]);
      }
      await tester.pumpAndSettle();
      h.sound.played.clear();
      await playByTaps(tester, 'f6', 'g8');
      expect(h.game.outcome, Outcome.drawn);
      expect(h.sound.played, [SoundEffect.place]);
      expect(find.text('REPETITION'), findsOneWidget);
      expect(find.text('Draw'), findsOneWidget);
      expect(_onCard('4'), findsOneWidget);
    });

    testWidgets('a mate by the bot: you lost, no win sound', (tester) async {
      final asked = <ChessMove>[];
      final h = await pumpChess(
        tester,
        opponent: _bot(asked, move: _foolsMate),
      );
      await playByTaps(tester, 'f2', 'f3');
      await untilBotAnswers(tester, () => asked.length == 1);
      await tester.pumpAndSettle();
      await playByTaps(tester, 'g2', 'g4');
      h.sound.played.clear();
      await untilBotAnswers(tester, () => asked.length == 2);
      await tester.pumpAndSettle();
      expect(h.game.outcome, Outcome.lost);
      expect(h.sound.played, [SoundEffect.place]);
      expect(find.text('CHECKMATE'), findsOneWidget);
      expect(find.text('You lost'), findsOneWidget);
      expect(_onCard('2'), findsOneWidget);
    });
  });

  group("the bot's mate closes what the player has open", () {
    /// Plays into Fool's Mate, opens a card with [open] while the bot waits with its mate, and
    /// lets it play.
    Future<ChessHarness> mated(
      WidgetTester tester,
      Future<void> Function() open,
    ) async {
      final asked = <ChessMove>[];
      final h = await pumpChess(
        tester,
        screen: const Size(412, 915),
        opponent: Opponent(
          toMove: chessBotToMove,
          move: _foolsMate,
          pace: (state, reply) {
            asked.add(reply);
            return Duration(seconds: asked.length == 1 ? 0 : 60);
          },
        ),
      );
      await playByTaps(tester, 'f2', 'f3');
      await untilBotAnswers(tester, () => asked.length == 1);
      await tester.pumpAndSettle();
      await playByTaps(tester, 'g2', 'g4');
      await untilBotAnswers(tester, () => asked.length == 2);
      await open();
      await tester.pumpAndSettle();
      expect(h.game.outcome, Outcome.playing);
      await tester.pump(const Duration(seconds: 60));
      await tester.pumpAndSettle();
      expect(h.game.outcome, Outcome.lost);
      expect(find.byType(ChessScreen), findsOneWidget);
      expect(find.text('You lost'), findsOneWidget);
      return h;
    }

    testWidgets('the settings menu', (tester) async {
      await mated(tester, () async {
        await tester.tap(chip('Settings'));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsMenu), findsOneWidget);
      });
      expect(find.byType(SettingsMenu), findsNothing);
    });

    testWidgets('the question of New game, as a no', (tester) async {
      final h = await mated(tester, () async {
        await tester.tap(chip('New game'));
        await tester.pumpAndSettle();
        expect(find.text(_question), findsOneWidget);
      });
      expect(find.text(_question), findsNothing);
      expect(h.game.seed, 0, reason: 'no new game was dealt');
    });

    testWidgets('the level card, changing nothing', (tester) async {
      final h = await mated(tester, () async {
        await _setting(tester, 'Level 3. Choose another');
        await tester.tap(chip('Higher level'));
        await tester.pump();
        expect(chip('Apply'), findsOneWidget);
      });
      expect(chip('Apply'), findsNothing);
      expect(h.settings.optionsFor(h.game.rules).level, 3);
      expect(h.game.seed, 0);
    });

    testWidgets('the statistics', (tester) async {
      await mated(tester, () async {
        await tester.tap(chip('Statistics'));
        await tester.pumpAndSettle();
        expect(find.byType(StatsPanel), findsOneWidget);
      });
      expect(find.byType(StatsPanel), findsNothing);
    });
  });

  testWidgets('the rows show what each side took and how far it is ahead', (
    tester,
  ) async {
    final h = await pumpChess(tester, options: twoPlayers);
    final semantics = tester.ensureSemantics();
    expect(find.semantics.byLabel('White: captured nothing'), findsOneWidget);
    h.game
      ..play([move('e2', 'e4')])
      ..play([move('d7', 'd5')]);
    await tester.pumpAndSettle();
    await playByTaps(tester, 'e4', 'd5');
    expect(_rowOf(tester, 'White').captured, [black | pawn]);
    expect(_rowOf(tester, 'White').ahead, 1);
    expect(_rowOf(tester, 'Black').captured, isEmpty);
    expect(_rowOf(tester, 'Black').ahead, 0);
    expect(find.text('+1'), findsOneWidget);
    expect(
      find.semantics.byLabel('White: captured a pawn, 1 point ahead'),
      findsOneWidget,
    );
    expect(find.semantics.byLabel('Black: captured nothing'), findsOneWidget);
    semantics.dispose();
  });

  group('the move list', () {
    testWidgets('shows each move as it is played, and Undo takes it back', (
      tester,
    ) async {
      final h = await pumpChess(tester, options: twoPlayers);
      expect(_listed(tester), isEmpty);
      await playByTaps(tester, 'e2', 'e4');
      await playByTaps(tester, 'd7', 'd5');
      await playByTaps(tester, 'e4', 'd5');
      expect(_listed(tester), ['e4', 'd5', 'exd5']);
      await tester.tap(chip('Undo'));
      await tester.pumpAndSettle();
      expect(_listed(tester), ['e4', 'd5']);
      await playByTaps(tester, 'b1', 'c3');
      expect(_listed(tester), ['e4', 'd5', 'Nc3']);
      // A screen opened on the same game later lists it all again.
      await showScreen(tester, h);
      expect(_listed(tester), ['e4', 'd5', 'Nc3']);
      h.game.newGame();
      await tester.pumpAndSettle();
      expect(_listed(tester), isEmpty);
    });

    testWidgets('sideways a screen reader gets each move on its own', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpChess(
        tester,
        screen: const Size(800, 360),
        options: twoPlayers,
      );
      await playByTaps(tester, 'e2', 'e4');
      await playByTaps(tester, 'd7', 'd5');
      expect(find.bySemanticsLabel('1, white: pawn e2 to e4'), findsOneWidget);
      expect(find.bySemanticsLabel('1, black: pawn d7 to d5'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets("starts with the bot's first move from the deal", (
      tester,
    ) async {
      final h = await pumpChess(
        tester,
        options: const ChessOptions(
          opponent: ChessOpponent.bot,
          level: 3,
          side: ChessSidePick.black,
        ),
      );
      expect(_listed(tester), hasLength(1));
      expect(h.game.groups, isEmpty);
    });

    for (final (screen, stacked) in [
      (const Size(360, 640), false),
      (const Size(800, 360), true),
    ]) {
      testWidgets('on $screen: in its place, the newest in sight', (
        tester,
      ) async {
        final h = await pumpChess(tester, screen: screen, options: twoPlayers);
        final board = tester.getRect(find.byType(ChessBoard));
        const round = [('g1', 'f3'), ('g8', 'f6'), ('f3', 'g1'), ('f6', 'g8')];
        // Pawn moves between the knights' rounds, or the third would be a draw.
        for (final pawn in ['a', 'b', 'c', 'd', 'e']) {
          for (final (from, to) in [
            (('${pawn}2', '${pawn}3')),
            (('${pawn}7', '${pawn}6')),
            ...round,
          ]) {
            h.game.play([move(from, to)]);
          }
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(find.byType(ChessBoard)),
          board,
          reason: 'the board stays where it was',
        );
        final list = find.byType(ChessMoveList);
        final rect = tester.getRect(list);
        expect(tester.widget<ChessMoveList>(list).stacked, stacked);
        expect((Offset.zero & screen).contains(rect.topLeft), isTrue);
        expect(rect.bottom, lessThanOrEqualTo(screen.height));
        expect(rect.right, lessThanOrEqualTo(screen.width));
        for (final other in [
          find.byType(ChessBoard),
          _row('White'),
          _row('Black'),
          chip('Undo'),
          chip('New game'),
          find.byType(GameTitle),
        ]) {
          expect(rect.overlaps(tester.getRect(other)), isFalse);
        }
        final numbers = find.descendant(of: list, matching: find.text('15'));
        final first = find.descendant(of: list, matching: find.text('1'));
        expect(rect.contains(tester.getCenter(numbers)), isTrue);
        expect(first, findsNothing);
        // A swipe brings the first moves; the next move brings the newest back.
        await tester.fling(
          list,
          stacked ? const Offset(0, 900) : const Offset(900, 0),
          4000,
        );
        await tester.pumpAndSettle();
        expect(rect.contains(tester.getCenter(first)), isTrue);
        h.game.play([move('h2', 'h3')]);
        await tester.pumpAndSettle();
        expect(
          rect.contains(
            tester.getCenter(
              find.descendant(of: list, matching: find.text('16')),
            ),
          ),
          isTrue,
        );
      });
    }

    testWidgets('a split screen has none, and keeps its board', (tester) async {
      await pumpChess(
        tester,
        screen: const Size(411, 440),
        options: twoPlayers,
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(ChessMoveList), findsNothing);
    });
  });

  testWidgets('a screen reader hears the squares, the rows and the thinking '
      'mark', (tester) async {
    await pumpChess(tester);
    final semantics = tester.ensureSemantics();
    expect(find.semantics.byLabel('e2, white pawn'), findsOneWidget);
    expect(find.semantics.byLabel('Bot: captured nothing'), findsOneWidget);
    expect(find.semantics.byLabel('You: captured nothing'), findsOneWidget);
    expect(find.semantics.byLabel('Bot is thinking'), findsNothing);
    await playByTaps(tester, 'e2', 'e4');
    expect(find.semantics.byLabel('Bot is thinking'), findsOneWidget);
    for (final label in ['Undo', 'New game', 'Settings', 'Statistics']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    semantics.dispose();
  });

  testWidgets('a screen opened on a saved game marks its last move and counts '
      'its moves from the game itself', (tester) async {
    final h = await pumpChess(tester, options: twoPlayers);
    h.game
      ..play([move('e2', 'e4')])
      ..play([move('e7', 'e5')]);
    await showScreen(tester, h);
    await tester.pumpAndSettle();
    expect(h.board(tester).lastMove, move('e7', 'e5'));
  });

  testWidgets('the statistics have a block per level, with draws and no best '
      'time', (tester) async {
    await pumpChess(tester);
    await tester.tap(chip('Statistics'));
    await tester.pumpAndSettle();
    expect(find.text('LEVEL 1'), findsOneWidget);
    expect(find.text('DRAWN'), findsWidgets);
    expect(find.text('BEST TIME'), findsNothing);
  });

  testWidgets("upright the board lies over the system's side zones; what is "
      'around it lines up with the chips clear of them', (tester) async {
    final h = await pumpChess(
      tester,
      screen: const Size(411, 914),
      gestures: 30,
      options: twoPlayers,
    );
    await playByTaps(tester, 'a2', 'a4');
    expect(h.game.groups, hasLength(1), reason: 'a tap in the zone plays');
    final board = tester.getRect(find.byType(ChessBoard));
    expect(board.left, closeTo(8, 1e-6));
    expect(board.right, closeTo(411 - 8, 1e-6));
    final left = tester.getRect(chip('Home')).left;
    final right = tester.getRect(chip('Settings')).right;
    expect(left, 30 + 14);
    for (final around in [
      _row('White'),
      _row('Black'),
      find.byType(ChessMoveList),
    ]) {
      expect(tester.getRect(around).left, closeTo(left, 1e-6));
      expect(tester.getRect(around).right, closeTo(right, 1e-6));
    }
  });

  testWidgets(
    'with a cutout on one side the rows still line up with the chips',
    (tester) async {
      await pumpChess(
        tester,
        padding: const EdgeInsets.only(left: 40),
        gestures: 24,
      );
      for (final around in [_row('Bot'), find.byType(ChessMoveList)]) {
        final rect = tester.getRect(around);
        expect(rect.left, closeTo(tester.getRect(chip('Home')).left, 1e-6));
        expect(
          rect.right,
          closeTo(tester.getRect(chip('Settings')).right, 1e-6),
        );
      }
    },
  );

  testWidgets('on a tablet, where the app is drawn bigger, a drag plays '
      'anywhere on the board', (tester) async {
    final h = await pumpChess(
      tester,
      screen: const Size(800, 1280),
      gestures: 24,
      options: twoPlayers,
    );
    final played = [('h2', 'h4'), ('a7', 'a5'), ('g2', 'g4')];
    for (final (from, to) in played) {
      final board = tester.getRect(find.byType(ChessBoard));
      final g = ChessBoardGeometry(board.shortestSide, flipped: false);
      Offset at(String square) =>
          board.topLeft + g.squareRect(squareNamed(square)).center;
      await tester.dragFrom(at(from), at(to) - at(from));
      await tester.pumpAndSettle();
    }
    expect(h.game.groups, [
      for (final (from, to) in played) [move(from, to)],
    ]);
  });

  for (final (screen, textScale) in [
    (const Size(480, 240), 2.0),
    (const Size(640, 200), 1.0),
  ]) {
    testWidgets('a low window ($screen, ${textScale}x text) shrinks the row in '
        'the right rail', (tester) async {
      await pumpChess(
        tester,
        screen: screen,
        padding: const EdgeInsets.symmetric(vertical: 24),
        textScale: textScale,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getRect(_row('Bot')).bottom, lessThan(screen.height));
    });
  }

  testWidgets('sideways the board and the rails stay clear of the side zones', (
    tester,
  ) async {
    await pumpChess(tester, screen: const Size(914, 411), gestures: 30);
    final board = tester.getRect(find.byType(ChessBoard));
    expect(board.height, closeTo(411 - 20, 1e-6));
    expect(board.center.dx, closeTo(914 / 2, 1e-6));
    expect(tester.getRect(chip('Home')).left, greaterThanOrEqualTo(30));
  });

  group('fits (sheet §11)', () {
    for (final (screen, padding) in [
      (const Size(360, 640), EdgeInsets.zero),
      (const Size(360, 640), const EdgeInsets.only(top: 24, bottom: 48)),
      (const Size(412, 915), const EdgeInsets.only(top: 24, bottom: 48)),
      (const Size(800, 360), EdgeInsets.zero),
      (const Size(844, 390), const EdgeInsets.fromLTRB(47, 0, 47, 21)),
    ]) {
      for (final textScale in [1.0, 2.0]) {
        testWidgets('$screen, $padding, ${textScale}x text', (tester) async {
          await pumpChess(
            tester,
            screen: screen,
            padding: padding,
            textScale: textScale,
          );
          expect(tester.takeException(), isNull);
          final safe = Rect.fromLTRB(
            padding.left,
            padding.top,
            screen.width - padding.right,
            screen.height - padding.bottom,
          );
          final board = tester.getRect(find.byType(ChessBoard));
          final rows = [
            tester.getRect(_row('Bot')),
            tester.getRect(_row('You')),
          ];
          final chips = [
            for (final label in [
              'Home',
              'Settings',
              'Statistics',
              'Undo',
              'New game',
            ])
              tester.getRect(chip(label)),
          ];
          for (final r in [board, ...rows, ...chips]) {
            expect(
              safe.contains(r.topLeft) &&
                  safe.contains(r.bottomRight - const Offset(1, 1)),
              isTrue,
              reason: '$r',
            );
          }
          for (final r in [...rows, ...chips]) {
            expect(r.overlaps(board), isFalse, reason: '$r');
            for (final c in chips) {
              if (c != r) expect(r.overlaps(c), isFalse, reason: '$r, $c');
            }
          }
          final title = tester.getRect(find.byType(GameTitle));
          if (screen.width > screen.height) {
            // The board between the rails, at full height unless the rails need the width
            // (side insets and the test font, wider than Nunito); your row in the left rail
            // above Undo, the bot's in the right rail under the title.
            expect(board.height, lessThanOrEqualTo(safe.height - 20 + 1e-6));
            if (padding == EdgeInsets.zero) {
              expect(board.height, closeTo(safe.height - 20, 1e-6));
            }
            expect(
              board.center.dx,
              closeTo(safe.center.dx, 1e-6),
              reason: 'equal rails',
            );
            final you = rows[1], bot = rows[0];
            expect(you.right, lessThan(board.left));
            expect(you.top, greaterThan(chips[2].bottom));
            expect(you.bottom, lessThanOrEqualTo(chips[3].top));
            expect(bot.left, greaterThan(board.right));
            expect(bot.top, greaterThan(title.bottom));
          } else {
            expect(rows[0].bottom, lessThanOrEqualTo(board.top));
            expect(rows[1].top, greaterThanOrEqualTo(board.bottom));
            expect(rows[1].bottom, lessThan(chips[3].top));
          }
        });
      }
    }
  });
}

ChessState _after(ChessState state, ChessMove m) =>
    const ChessRules().apply(state, m);
