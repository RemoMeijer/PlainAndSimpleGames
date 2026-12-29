import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/sudoku/board.dart';
import 'package:plainsimplegames/games/sudoku/pad.dart';
import 'package:plainsimplegames/games/sudoku/prefs.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/session/game_title.dart';
import 'package:plainsimplegames/session/win_card.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/move.dart';

import 'harness.dart';

// Seed 0 of Easy: cell 0 holds a given 8, cell 1 is empty, cell 2 holds a given 3.
const _pen = 'Write numbers', _pencil = 'Write notes';
const _cellFirst = 'Cell first', _numberFirst = 'Number first';

/// The level under the title.
Finder _status(String level) =>
    find.descendant(of: find.byType(GameTitle), matching: find.text(level));

bool _chosen(WidgetTester tester, String label) =>
    !tester.widget<RetroChipButton>(chip(label)).flat;

void main() {
  testWidgets('Cell first: a cell, then a key; Pen writes, Pencil toggles a '
      'mark, Erase empties; each with its sound', (tester) async {
    final h = await pumpSudoku(tester);
    expect(h.game.state.cells[0], 8);
    expect(_chosen(tester, _pen) && _chosen(tester, _cellFirst), isTrue);
    final answer = h.solution[1];
    await tapCell(tester, 1);
    expect(boardPainter(tester).selected, 1);
    h.sound.played.clear();
    await tapKey(tester, answer);
    expect(h.game.state.cells[1], answer);
    expect(h.sound.played, [SoundEffect.press, SoundEffect.place]);
    // The cell stays selected, and its number is highlighted.
    expect(boardPainter(tester).selected, 1);
    expect(boardPainter(tester).number, answer);

    await tester.tap(chip(_pencil));
    await tester.pump();
    expect(_chosen(tester, _pencil), isTrue);
    await tapCell(tester, 3);
    await tapKey(tester, 4);
    await tapKey(tester, 6);
    expect(h.game.state.hasNote(3, 4) && h.game.state.hasNote(3, 6), isTrue);
    await tapKey(tester, 4);
    expect(h.game.state.hasNote(3, 4), isFalse);
    h.sound.played.clear();
    await tapKey(tester, 0);
    expect(h.game.state.notes[3], 0);
    expect(h.sound.played, [SoundEffect.press, SoundEffect.flip]);
  });

  testWidgets('Number first: a key, then cells; a given picks its number', (
    tester,
  ) async {
    final h = await pumpSudoku(tester);
    await tester.tap(chip(_numberFirst));
    await tester.pump();
    await tapKey(tester, 7);
    expect(boardPainter(tester).number, 7);
    expect(tester.widget<RetroChipButton>(key(7)).accent, isTrue);
    await tapCell(tester, 1);
    await tapCell(tester, 3);
    expect((h.game.state.cells[1], h.game.state.cells[3]), (7, 7));
    // The picked key stays picked, and no cell is selected in this order.
    expect(boardPainter(tester).selected, isNull);
    await tapCell(tester, 0);
    expect(boardPainter(tester).number, 8);
    expect(tester.widget<RetroChipButton>(key(8)).accent, isTrue);
    await tapKey(tester, 8);
    expect(boardPainter(tester).number, 0);
  });

  testWidgets('illegal taps shake with the "can\'t" sound and never reach '
      'the game', (tester) async {
    final h = await pumpSudoku(tester);
    h.sound.played.clear();
    // A key with no cell selected.
    await tapKey(tester, 5);
    expect(h.sound.played, [SoundEffect.press, SoundEffect.cant]);
    expect(tester.widget<SudokuPad>(find.byType(SudokuPad)).shakeKey, 5);
    expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
    await tester.pumpAndSettle();
    // A number on a given.
    await tapCell(tester, 0);
    h.sound.played.clear();
    await tapKey(tester, 1);
    expect(h.sound.played, [SoundEffect.press, SoundEffect.cant]);
    expect(boardPainter(tester).shakeCell, 0);
    // A mark on a filled cell.
    await tapCell(tester, 1);
    await tapKey(tester, h.solution[1]);
    await tester.tap(chip(_pencil));
    await tester.pump();
    final before = h.game.state;
    h.sound.played.clear();
    await tapKey(tester, 2);
    expect(h.game.state, same(before));
    expect(h.sound.played.last, SoundEffect.cant);
    expect(h.game.canUndo, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion: an illegal tap only sounds', (tester) async {
    final h = await pumpSudoku(tester, reducedMotion: true);
    await tapKey(tester, 5);
    expect(h.sound.played.last, SoundEffect.cant);
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
  });

  testWidgets('a clash is marked in both cells, givens too', (tester) async {
    final h = await pumpSudoku(tester);
    final semantics = tester.ensureSemantics();
    await tapCell(tester, 1);
    // Cell 0 holds a given 8 in the same row.
    await tapKey(tester, 8);
    expect(h.game.state.cells[1], 8);
    expect(
      find.semantics.byLabel('Row 1, column 1: 8, given, clashes'),
      findsOneWidget,
    );
    expect(
      find.semantics.byLabel('Row 1, column 2: 8, clashes'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('a key whose number is on the board nine times goes faint and '
      'still works', (tester) async {
    final h = await pumpSudoku(tester);
    final semantics = tester.ensureSemantics();
    Color ink() => tester
        .widget<Text>(find.descendant(of: key(8), matching: find.text('8')))
        .style!
        .color!;
    expect(ink().a, 1);
    final s = h.solution;
    h.game.play([
      for (final c in h.empty)
        if (s[c] == 8) SudokuMove.put(c, 8),
    ]);
    await tester.pump();
    expect(ink().a, closeTo(SudokuPad.faint, 1e-6));
    expect(find.bySemanticsLabel('8, all nine placed'), findsOneWidget);
    final cell = h.empty.first;
    await tapCell(tester, cell);
    await tapKey(tester, 8);
    expect(h.game.state.cells[cell], 8);
    semantics.dispose();
  });

  testWidgets('cells read their row, column and content to a screen reader', (
    tester,
  ) async {
    final h = await pumpSudoku(tester);
    final semantics = tester.ensureSemantics();
    expect(find.semantics.byLabel('Row 1, column 1: 8, given'), findsOneWidget);
    expect(find.semantics.byLabel('Row 1, column 2: empty'), findsOneWidget);
    await tester.tap(chip(_pencil));
    await tapCell(tester, 1);
    await tapKey(tester, 4);
    await tapKey(tester, 1);
    expect(
      find.semantics.byLabel('Row 1, column 2: empty, notes 1, 4'),
      findsOneWidget,
    );
    expect(h.game.state.notes[1], isNot(0));
    // A screen reader's tap selects the cell.
    tester.semantics.tap(find.semantics.byLabel('Row 2, column 1: empty'));
    await tester.pump();
    expect(boardPainter(tester).selected, 9);
    for (final label in [_pen, _pencil, _cellFirst, _numberFirst, 'Erase']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    semantics.dispose();
  });

  testWidgets('Undo takes back one move; there is nothing to undo at first', (
    tester,
  ) async {
    final h = await pumpSudoku(tester);
    bool enabled() =>
        tester.widget<RetroChipButton>(chip('Undo')).onPressed != null;
    expect(enabled(), isFalse);
    final start = h.game.state;
    await tapCell(tester, 1);
    await tapKey(tester, 4);
    expect(enabled(), isTrue);
    await tester.tap(chip('Undo'));
    await tester.pump();
    expect(h.game.state.cells, start.cells);
    expect(enabled(), isFalse);
  });

  testWidgets('New game asks first while playing; Cancel keeps the game', (
    tester,
  ) async {
    final h = await pumpSudoku(tester);
    final first = h.game.seed;
    await tester.tap(chip('New game'));
    await tester.pumpAndSettle();
    expect(find.text('Start a new game?'), findsNothing);
    expect(h.game.seed, first + 1);
    expect(h.sound.played.last, SoundEffect.deal);

    final cell = h.empty.first;
    await tapCell(tester, cell);
    await tapKey(tester, 1);
    expect(boardPainter(tester).selected, cell);
    await tester.tap(chip('New game'));
    await tester.pumpAndSettle();
    expect(find.text('Start a new game?'), findsOneWidget);
    await tester.tap(chip('Cancel'));
    await tester.pumpAndSettle();
    expect(h.game.started, isTrue);

    await tester.tap(chip('New game'));
    await tester.pumpAndSettle();
    await tester.tap(chip('New game').last);
    await tester.pumpAndSettle();
    expect(h.game.started, isFalse);
    expect(h.game.seed, first + 2);
    expect(boardPainter(tester).selected, isNull);
  });

  testWidgets('Level applies at once to a fresh game, and asks first '
      'mid-game', (tester) async {
    // The test font is wider than Nunito: at 412 pt the three levels fit at 44 pt as Nunito's
    // do from 360 pt.
    final h = await pumpSudoku(tester, screen: const Size(412, 915));
    expect(_status('EASY'), findsOneWidget);
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final medium = tester.getRect(chip('Level: Medium'));
    expect(medium.height, greaterThanOrEqualTo(44));
    await tester.tap(chip('Level: Medium'));
    await tester.pumpAndSettle();
    expect(h.game.options.level, BankLevel.medium);
    expect(_status('MEDIUM'), findsOneWidget);

    await tester.tapAt(const Offset(5, 400));
    await tester.pumpAndSettle();
    await tapCell(tester, h.empty.first);
    await tapKey(tester, 1);
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(chip('Level: Hard'));
    await tester.pumpAndSettle();
    expect(find.text('Start a new game with these settings?'), findsOneWidget);
    await tester.tap(chip('Cancel'));
    await tester.pumpAndSettle();
    // The game on the table keeps its level; the next one is Hard.
    expect(h.game.started, isTrue);
    expect(h.game.options.level, BankLevel.medium);
    expect(h.settings.optionsFor(h.game.rules).level, BankLevel.hard);
    expect(_status('MEDIUM'), findsOneWidget);

    // Back to the game's own level: saved, no question, the game goes on.
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(chip('Level: Medium'));
    await tester.pumpAndSettle();
    expect(find.text('Start a new game with these settings?'), findsNothing);
    expect(h.game.started, isTrue);
    expect(h.settings.optionsFor(h.game.rules).level, BankLevel.medium);
  });

  testWidgets('the statistics have a block per level', (tester) async {
    await pumpSudoku(tester);
    await tester.tap(chip('Statistics'));
    await tester.pumpAndSettle();
    for (final heading in ['EASY', 'MEDIUM', 'HARD']) {
      expect(find.text(heading), findsWidgets);
    }
  });

  testWidgets('the input order is remembered; Pen comes back each time', (
    tester,
  ) async {
    final h = await pumpSudoku(tester);
    await tester.tap(chip(_numberFirst));
    await tester.tap(chip(_pencil));
    await tester.pump();
    expect(h.settings.prefsFor(sudokuPrefs).input, InputOrder.numberFirst);

    // The screen opens anew, as from the home screen.
    await tester.pumpWidget(const SizedBox());
    await pumpSudoku(
      tester,
      before: (settings) => settings.setPrefs(
        sudokuPrefs,
        const SudokuPrefs(input: InputOrder.numberFirst),
      ),
    );
    expect(_chosen(tester, _numberFirst), isTrue);
    expect(_chosen(tester, _pen), isTrue);
  });

  group('the win', () {
    Future<SudokuHarness> almost(
      WidgetTester tester, {
      bool reduced = false,
    }) async {
      final h = await pumpSudoku(tester, reducedMotion: reduced);
      final last = h.empty.last;
      final answer = h.solution[last];
      h.fillBut(last);
      await tester.pump();
      await tapCell(tester, last);
      h.sound.played.clear();
      await tapKey(tester, answer);
      expect(h.game.outcome, Outcome.won);
      return h;
    }

    testWidgets('the boxes lift one after another, then the win card rises '
        'with time and level', (tester) async {
      final h = await almost(tester);
      expect(h.sound.played, [
        SoundEffect.press,
        SoundEffect.place,
        SoundEffect.win,
      ]);
      expect(find.byType(WinCard), findsNothing);
      expect(boardPainter(tester).lift!.isAnimating, isTrue);
      // Undo and the other chips take no taps from the winning move on.
      expect(tester.widget<RetroChipButton>(chip('Undo')).onPressed, isNull);
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.byType(WinCard), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.byType(WinCard), findsOneWidget);
      expect(find.text('Well played'), findsOneWidget);
      expect(find.text('TIME'), findsOneWidget);
      expect(find.text('LEVEL'), findsOneWidget);
      expect(find.text('Easy'), findsOneWidget);
      expect(h.sound.played.last, SoundEffect.place);
      expect(tester.takeException(), isNull);
      // The table's chips and the pad faded out under the card.
      expect(chip('Undo').hitTestable(), findsNothing);

      await tester.tap(chip('New game').last);
      await tester.pumpAndSettle();
      expect(find.text('Start a new game?'), findsNothing);
      expect(h.game.outcome, Outcome.playing);
      expect(find.byType(WinCard), findsNothing);
    });

    testWidgets('reduced motion skips the lift', (tester) async {
      await almost(tester, reduced: true);
      await tester.pump();
      expect(find.byType(WinCard), findsOneWidget);
    });
  });

  testWidgets('nothing ticks while the board is idle: after a move, a shake '
      'and the win', (tester) async {
    final h = await pumpSudoku(tester);
    await tester.pumpAndSettle();
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    await tapCell(tester, h.empty.first);
    await tapKey(tester, 1);
    await tapKey(tester, 1);
    await tester.pumpAndSettle();
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    h.fillBut(-1);
    await tester.pumpAndSettle();
    expect(h.game.outcome, Outcome.won);
    expect(find.byType(WinCard), findsOneWidget);
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    await tester.pump(const Duration(seconds: 3));
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
  });

  group('fits (sheet §10)', () {
    for (final (screen, padding) in [
      (const Size(360, 640), EdgeInsets.zero),
      (const Size(360, 640), const EdgeInsets.only(top: 24, bottom: 48)),
      (const Size(412, 915), const EdgeInsets.only(top: 24, bottom: 48)),
      (const Size(800, 360), EdgeInsets.zero),
      (const Size(800, 360), const EdgeInsets.only(top: 24)),
      (const Size(800, 360), const EdgeInsets.only(bottom: 16)),
      (const Size(800, 360), const EdgeInsets.only(top: 24, bottom: 24)),
      (const Size(780, 360), const EdgeInsets.fromLTRB(30, 24, 0, 16)),
      (const Size(640, 360), const EdgeInsets.only(top: 24, right: 48)),
      (const Size(568, 320), EdgeInsets.zero),
      (const Size(844, 390), const EdgeInsets.fromLTRB(47, 0, 47, 21)),
    ]) {
      for (final textScale in [1.0, 2.0]) {
        testWidgets('$screen, $padding, ${textScale}x text', (tester) async {
          await pumpSudoku(
            tester,
            screen: screen,
            padding: padding,
            textScale: textScale,
          );
          expect(tester.takeException(), isNull);
          final sideways = screen.width > screen.height;
          final board = tester.getRect(find.byType(SudokuBoard));
          final pad = tester.getRect(find.byType(SudokuPad));
          final safe = Rect.fromLTRB(
            padding.left,
            padding.top,
            screen.width - padding.right,
            screen.height - padding.bottom,
          );
          final chips = [
            for (final label in [
              'Home',
              'Settings',
              'Statistics',
              'Undo',
              'New game',
              _pen,
              _pencil,
              _cellFirst,
              _numberFirst,
            ])
              tester.getRect(chip(label)),
          ];
          for (final r in [board, pad, ...chips]) {
            expect(
              safe.contains(r.topLeft) &&
                  safe.contains(r.bottomRight - const Offset(1, 1)),
              isTrue,
              reason: '$r',
            );
            expect(r.overlaps(board) && r != board, isFalse, reason: '$r');
          }
          expect(pad.overlaps(board), isFalse);
          for (final c in chips.skip(3)) {
            expect(c.overlaps(pad), isFalse, reason: '$c');
          }
          final toggles = [
            tester.getRect(find.byType(SudokuToggle<bool>)),
            tester.getRect(find.byType(SudokuToggle<InputOrder>)),
          ];
          expect(toggles[0].overlaps(toggles[1]), isFalse);
          for (final t in toggles) {
            for (final c in chips.take(5)) {
              expect(t.overlaps(c), isFalse, reason: '$t over $c');
            }
          }
          final title = tester.getRect(find.byType(GameTitle));
          expect(title.overlaps(pad), isFalse);
          if (textScale == 1) {
            // Every key and toggle keeps its touch target; under a title in a low right rail
            // the pad shrinks a little.
            final least = sideways && safe.height < 350 ? 36 : 44;
            for (var k = 0; k <= 9; k++) {
              final r = tester.getRect(key(k));
              expect(
                r.width >= least && r.height >= least,
                isTrue,
                reason: '$k: $r',
              );
            }
            // The toggles' chips; Undo and New game carry labels and fit as Solitaire's do (the
            // test font is wider than Nunito, with which they keep 44 pt at 360 pt).
            for (final c in chips.skip(5)) {
              expect(c.width >= 44 && c.height >= 44, isTrue, reason: '$c');
            }
          }
          if (sideways) {
            // The board between the rails, the pad in the right rail, the toggles in the left
            // one above Undo.
            final home = tester.getRect(chip('Home'));
            final undo = tester.getRect(chip('Undo'));
            expect(board.left, greaterThan(home.right));
            expect(pad.left, greaterThan(board.right));
            expect(pad.top, greaterThan(title.bottom));
            expect(chips[5].right, lessThan(board.left));
            expect(chips[7].bottom, lessThan(undo.top));
          } else {
            expect(pad.top, greaterThan(board.bottom));
            // The toggles in a row of their own under the pad, lined up with its edges; Undo and
            // New game under them on one line (PO 2026-12-09).
            expect(toggles[0].top, greaterThan(pad.bottom));
            expect(toggles[1].top, closeTo(toggles[0].top, 1e-6));
            expect(toggles[0].left, closeTo(pad.left, 1e-6));
            expect(toggles[1].right, closeTo(pad.right, 1e-6));
            expect(chips[3].top, greaterThan(toggles[0].bottom));
            expect(chips[3].bottom, closeTo(chips[4].bottom, 1e-6));
          }
        });
      }
    }

    testWidgets('a low rail puts Home, Settings and Statistics in one row; a '
        'high one stacks them with their labels', (tester) async {
      await pumpSudoku(tester, screen: const Size(800, 360));
      expect(find.text('HOME'), findsOneWidget);
      expect(
        tester.getRect(chip('Settings')).top,
        greaterThan(tester.getRect(chip('Home')).bottom),
      );
      await pumpSudoku(tester, screen: const Size(568, 320));
      expect(find.text('HOME'), findsNothing);
      final row = [
        for (final label in ['Home', 'Settings', 'Statistics'])
          tester.getRect(chip(label)),
      ];
      for (final r in row) {
        expect(r.top, row.first.top);
        expect(r.width >= 44 && r.height >= 44, isTrue, reason: '$r');
      }
      await tester.tap(chip('Settings'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final level = tester.getRect(find.text('MEDIUM'));
      expect((Offset.zero & const Size(568, 320)).contains(level.center), true);
    });

    testWidgets('a window too low even for that shrinks the toggles', (
      tester,
    ) async {
      await pumpSudoku(tester, screen: const Size(500, 220));
      expect(tester.takeException(), isNull);
      expect(
        tester.getRect(find.byType(SudokuToggle<InputOrder>)).bottom,
        lessThan(tester.getRect(chip('Undo')).top),
      );
    });

    testWidgets('a tap low on a toggle never lands on Undo', (tester) async {
      final h = await pumpSudoku(
        tester,
        screen: const Size(800, 360),
        padding: const EdgeInsets.only(top: 24, bottom: 24),
      );
      expect(tester.takeException(), isNull);
      await tapCell(tester, h.empty.first);
      await tapKey(tester, h.solution[h.empty.first]);
      final moves = h.game.groups.length;
      expect(moves, 1);
      for (final label in [_pencil, _numberFirst]) {
        final r = tester.getRect(chip(label));
        await tester.tapAt(Offset(r.center.dx, r.bottom - 4));
        await tester.pump();
        expect(h.game.groups.length, moves);
        expect(_chosen(tester, label), isTrue);
      }
    });
  });
}
