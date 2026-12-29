import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/mines/board.dart';
import 'package:plainsimplegames/games/mines/layout.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/mines/grid.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:plainsimplegames_core/games/mines/rules.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';

const _rules = MinesRules();
const _easy = MinesOptions(width: 9, height: 9, mines: 10, noGuess: false);

MinesState _fresh(MinesOptions o) => _rules.start(o, _rules.deal(o, 0));

/// Dealt around cell 0 and revealed there.
MinesState _mid() {
  const first = MinesMove.reveal(0);
  final s = _rules.start(_easy, _rules.dealOnFirstMove(_easy, 7, first));
  return _play(s, first);
}

MinesState _play(MinesState s, MinesMove m) {
  if (!_rules.isLegal(s, m)) throw StateError('illegal move ${m.code}');
  return _rules.apply(s, m);
}

bool _mine(MinesState s, int i) => s.cells[i] & mineBit != 0;
bool _closed(MinesState s, int i) => s.cells[i] & openBit == 0;

/// One correct flag, one wrong flag, then a mine opened.
({MinesState state, int exploded, int wrongFlag, int flag}) _lost() {
  var s = _mid();
  final mines = [
    for (var i = 0; i < s.cells.length; i++)
      if (_mine(s, i)) i,
  ];
  final safe = [
    for (var i = 0; i < s.cells.length; i++)
      if (!_mine(s, i) && _closed(s, i)) i,
  ];
  s = _play(s, MinesMove.flag(safe.first, on: true));
  s = _play(s, MinesMove.flag(mines.first, on: true));
  s = _play(s, MinesMove.reveal(mines.last));
  if (_rules.outcome(s) != Outcome.lost) throw StateError('not lost');
  return (
    state: s,
    exploded: mines.last,
    wrongFlag: safe.first,
    flag: mines.first,
  );
}

MinesState _won() {
  var s = _mid();
  for (var i = 0; i < s.cells.length; i++) {
    if (!_mine(s, i) && _closed(s, i)) s = _play(s, MinesMove.reveal(i));
  }
  if (_rules.outcome(s) != Outcome.won) throw StateError('not won');
  return s;
}

Widget _host(
  MinesState state, {
  Brightness brightness = Brightness.light,
  void Function(List<MinesMove>)? onMove,
}) => MediaQuery(
  data: MediaQueryData(platformBrightness: brightness),
  child: Localizations(
    locale: const Locale('en'),
    delegates: AppLocalizations.localizationsDelegates,
    child: onMove == null
        ? MinesBoard(state: state)
        : MinesBoard(state: state, onMove: onMove),
  ),
);

void main() {
  group('layout', () {
    test(
      'a wide board stands upright in portrait, a tall one lies in landscape',
      () {
        final portrait = MinesLayout.fit(30, 16, const Size(390, 700));
        expect(portrait.transposed, isTrue);
        expect((portrait.columns, portrait.rows), (16, 30));
        expect(
          MinesLayout.fit(30, 16, const Size(700, 390)).transposed,
          isFalse,
        );
        expect(
          MinesLayout.fit(16, 30, const Size(700, 390)).transposed,
          isTrue,
        );
        // A square board keeps its orientation.
        expect(MinesLayout.fit(9, 9, const Size(390, 700)).transposed, isFalse);
      },
    );

    test('the chosen orientation has the bigger cells and fits', () {
      for (final size in [const Size(390, 700), const Size(700, 390)]) {
        for (final (w, h) in [(30, 16), (9, 9), (40, 10), (5, 40)]) {
          final l = MinesLayout.fit(w, h, size);
          final other = MinesLayout.fit(h, w, size);
          expect(l.cell, greaterThanOrEqualTo(other.cell));
          expect(l.size.width, lessThanOrEqualTo(size.width + 1e-9));
          expect(l.size.height, lessThanOrEqualTo(size.height + 1e-9));
        }
      }
    });

    test('zoom goes in until a cell is 44', () {
      final l = MinesLayout.fit(30, 16, const Size(390, 700));
      expect(l.cell * l.maxScale, closeTo(MinesLayout.zoomedCell, 1e-9));
      expect(MinesLayout.fit(3, 3, const Size(390, 700)).maxScale, 1);
    });

    test('a tap maps to the core cell under it, as is and transposed', () {
      for (final l in [
        MinesLayout.fit(30, 16, const Size(700, 390)),
        MinesLayout.fit(30, 16, const Size(390, 700)),
      ]) {
        for (var i = 0; i < 30 * 16; i++) {
          final r = l.cellRect(i);
          expect(l.cellAt(r.center), i);
          expect(l.cellAt(r.topLeft + const Offset(.01, .01)), i);
          expect(l.cellAt(r.bottomRight - const Offset(.01, .01)), i);
        }
        expect(l.cellAt(Offset.zero), isNull, reason: 'on the frame');
        expect(l.cellAt(Offset(l.size.width - .1, l.size.height / 2)), isNull);
        expect(l.cellAt(Offset(l.size.width / 2, l.size.height + 5)), isNull);
      }
      // Transposed: core (x 0, y 1) is shown at column 1, row 0.
      final t = MinesLayout.fit(30, 16, const Size(390, 700));
      final topSecond = t.grid.topLeft + Offset(t.cell * 1.5, t.cell * .5);
      expect(t.cellAt(topSecond), 30);
    });
  });

  group('painting', () {
    final states = {
      'fresh': _fresh(_easy),
      'mid': _mid(),
      'lost': _lost().state,
      'won': _won(),
      'expert fresh': _fresh(
        const MinesOptions(width: 30, height: 16, mines: 99, noGuess: false),
      ),
    };
    for (final MapEntry(key: name, value: state) in states.entries) {
      for (final brightness in Brightness.values) {
        testWidgets('$name paints in ${brightness.name}', (tester) async {
          await tester.pumpWidget(_host(state, brightness: brightness));
          expect(tester.takeException(), isNull);
          expect(find.byType(CustomPaint), findsWidgets);
        });
      }
    }
  });

  testWidgets('a finger held across a resize still counts', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final played = <MinesMove>[];
    await tester.pumpWidget(_host(_mid(), onMove: played.addAll));
    final first = await tester.startGesture(const Offset(2, 2));
    tester.view.physicalSize = const Size(700, 390);
    await tester.pump();
    final state = _mid();
    final closed = List.generate(
      81,
      (i) => i,
    ).firstWhere((i) => _closed(state, i));
    final layout = MinesLayout.fit(
      9,
      9,
      const Size(700 - 2 * MinesBoard.margin, 390 - 2 * MinesBoard.margin),
    );
    final at =
        tester.getTopLeft(
          find
              .descendant(
                of: find.byType(MinesBoard),
                matching: find.byType(CustomPaint),
              )
              .last,
        ) +
        layout.cellRect(closed).center;
    await tester.longPressAt(at);
    expect(played, isEmpty, reason: 'a second finger: no flag');
    await first.up();
    await tester.longPressAt(at);
    expect(played, hasLength(1));
  });

  group('semantics', () {
    testWidgets('one node per cell with its state', (tester) async {
      final handle = tester.ensureSemantics();
      final lost = _lost();
      await tester.pumpWidget(_host(lost.state));
      String label(int i) {
        final (row, column) = (i ~/ 9 + 1, i % 9 + 1);
        return 'Row $row, column $column: ';
      }

      expect(find.semantics.byLabel(RegExp('^Row ')), findsExactly(81));
      expect(
        find.semantics.byLabel('${label(lost.exploded)}mine, went off'),
        findsOneWidget,
      );
      expect(
        find.semantics.byLabel('${label(lost.wrongFlag)}flag, no mine'),
        findsOneWidget,
      );
      expect(find.semantics.byLabel('${label(lost.flag)}flag'), findsOneWidget);
      // Ten mines: one went off, one flagged, eight shown.
      expect(find.semantics.byLabel(RegExp(r': mine$')), findsExactly(8));
      final count = lost.state.cells[0] & countMask;
      expect(
        find.semantics.byLabel(
          count == 0
              ? '${label(0)}empty'
              : RegExp('^${label(0)}$count mines? next to it\$'),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('rows and columns are the shown ones on a transposed board', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          _fresh(
            const MinesOptions(
              width: 30,
              height: 16,
              mines: 99,
              noGuess: false,
            ),
          ),
        ),
      );
      expect(
        find.semantics.byLabel(RegExp('^Row 30, column 16: closed\$')),
        findsOneWidget,
      );
      expect(
        find.semantics.byLabel(RegExp('^Row 16, column 30')),
        findsNothing,
      );
      handle.dispose();
    });

    testWidgets('a tap and the tap action give the core cell', (tester) async {
      final handle = tester.ensureSemantics();
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final tapped = <int>[];
      await tester.pumpWidget(
        _host(
          _fresh(
            const MinesOptions(
              width: 30,
              height: 16,
              mines: 99,
              noGuess: false,
            ),
          ),
          // Before the deal a tap reveals its cell.
          onMove: (group) => tapped.add(group.single.cell),
        ),
      );
      // Shown at row 1, column 2: core x 0, y 1.
      final layout = MinesLayout.fit(
        30,
        16,
        const Size(390 - 2 * MinesBoard.margin, 700 - 2 * MinesBoard.margin),
      );
      final board = find.descendant(
        of: find.byType(MinesBoard),
        matching: find.byType(CustomPaint),
      );
      await tester.tapAt(
        tester.getTopLeft(board.last) + layout.cellRect(30).center,
      );
      tester.semantics.tap(find.semantics.byLabel('Row 3, column 1: closed'));
      expect(tapped, [30, 2]);
      handle.dispose();
    });
  });
}
