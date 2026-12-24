import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/chess/board.dart';
import 'package:plainsimplegames/games/chess/board_painter.dart';
import 'package:plainsimplegames/games/chess/colors.dart';
import 'package:plainsimplegames/games/chess/layout.dart';
import 'package:plainsimplegames/games/chess/piece_paths.dart';
import 'package:plainsimplegames/games/chess/promotion_picker.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/l10n/app_localizations_en.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

const _rules = ChessRules();
const _side = 360.0;

ChessState _fen(String fen) => ChessState.of(boardFromFen(fen), human: null);

int _sq(String name) => squareNamed(name);

ChessMove _move(String from, String to, {int promotion = 0}) =>
    ChessMove(_sq(from), _sq(to), promotion: promotion);

/// White's pawn on e7 may promote on e8 or by taking on d8.
const _promotion = '3r3k/4P3/8/8/8/8/8/4K3 w - - 0 1';

/// White to move, in check from the rook on e8.
const _check = '4r2k/8/8/8/8/8/P7/4K3 w - - 0 1';

/// What the board handed over and refused.
final class _Log {
  final moves = <ChessMove>[];
  final cants = <int>[];
}

/// A stand-in for the screen: plays every move the board hands over.
class _Game extends StatefulWidget {
  const _Game(
    this.start,
    this.log, {
    this.flipped = false,
    this.enabled = true,
  });

  final ChessState start;
  final _Log log;
  final bool flipped;
  final bool enabled;

  @override
  State<_Game> createState() => _GameState();
}

class _GameState extends State<_Game> {
  late ChessState _state = widget.start;
  ChessMove? _last;

  @override
  Widget build(BuildContext context) => ChessBoard(
    state: _state,
    lastMove: _last,
    flipped: widget.flipped,
    enabled: widget.enabled,
    onMove: (move) {
      widget.log.moves.add(move);
      setState(() {
        _state = _rules.apply(_state, move);
        _last = move;
      });
    },
    onCant: widget.log.cants.add,
  );
}

Widget _host(
  Widget board, {
  Brightness brightness = Brightness.light,
  bool reducedMotion = false,
  EdgeInsets gestureInsets = EdgeInsets.zero,
  double side = _side,
}) => MediaQuery(
  data: MediaQueryData(
    size: const Size(400, 800),
    platformBrightness: brightness,
    disableAnimations: reducedMotion,
    systemGestureInsets: gestureInsets,
  ),
  child: Localizations(
    locale: const Locale('en'),
    delegates: AppLocalizations.localizationsDelegates,
    child: Overlay.wrap(
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.square(dimension: side, child: board),
      ),
    ),
  ),
);

/// Pumps the board on [fen] and returns what it hands over.
Future<_Log> _pump(
  WidgetTester tester,
  String fen, {
  bool flipped = false,
  bool enabled = true,
  bool reducedMotion = false,
  EdgeInsets gestureInsets = EdgeInsets.zero,
  double side = _side,
}) async {
  final log = _Log();
  await tester.pumpWidget(
    _host(
      _Game(_fen(fen), log, flipped: flipped, enabled: enabled),
      reducedMotion: reducedMotion,
      gestureInsets: gestureInsets,
      side: side,
    ),
  );
  return log;
}

/// Where [square] lies on screen (the board is at the top left).
Offset _at(String square, {bool flipped = false, double side = _side}) =>
    ChessBoardGeometry(side, flipped: flipped).squareRect(_sq(square)).center;

Finder _chip(String label) => find.byWidgetPredicate(
  (w) => w is RetroChipButton && w.semanticLabel == label,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('tap', () {
    testWidgets('tap then tap plays the move', (tester) async {
      final log = await _pump(tester, startFen);
      await tester.tapAt(_at('g1'));
      await tester.pump();
      await tester.tapAt(_at('f3'));
      await tester.pumpAndSettle();
      expect(log.moves, [_move('g1', 'f3')]);
      expect(log.cants, isEmpty);
    });

    testWidgets('switching and dropping the selection play nothing', (
      tester,
    ) async {
      final log = await _pump(tester, startFen);
      for (final square in ['e2', 'd2', 'd2', 'g1', 'e5', 'e4']) {
        await tester.tapAt(_at(square));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      expect(
        log.moves,
        isEmpty,
        reason: 'e4 has no dot once nothing is selected',
      );
      expect(log.cants, isEmpty);
    });

    testWidgets('a piece that can\'t move shakes and calls can\'t', (
      tester,
    ) async {
      final log = await _pump(tester, startFen);
      await tester.tapAt(_at('a1'));
      await tester.tapAt(_at('e7'));
      await tester.pumpAndSettle();
      expect(log.cants, [_sq('a1'), _sq('e7')]);
      expect(log.moves, isEmpty);
    });

    testWidgets('flipped, the squares are found where they are shown', (
      tester,
    ) async {
      final log = await _pump(
        tester,
        'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1',
        flipped: true,
      );
      await tester.tapAt(_at('e7', flipped: true));
      await tester.pump();
      await tester.tapAt(_at('e5', flipped: true));
      await tester.pumpAndSettle();
      expect(log.moves, [_move('e7', 'e5')]);
    });

    testWidgets('while the board is not enabled nothing happens', (
      tester,
    ) async {
      final log = await _pump(tester, startFen, enabled: false);
      await tester.tapAt(_at('e2'));
      await tester.pump();
      await tester.tapAt(_at('e4'));
      await tester.tapAt(_at('e7'));
      await tester.dragFrom(_at('g1'), _at('f3') - _at('g1'));
      await tester.pumpAndSettle();
      expect(log.moves, isEmpty);
      expect(log.cants, isEmpty);
    });
  });

  group('drag', () {
    testWidgets('a piece dragged onto a dot moves', (tester) async {
      final log = await _pump(tester, startFen);
      await tester.dragFrom(_at('e2'), _at('e4') - _at('e2'));
      await tester.pumpAndSettle();
      expect(log.moves, [_move('e2', 'e4')]);
    });

    testWidgets('dropped anywhere else it slides back, with can\'t', (
      tester,
    ) async {
      final log = await _pump(tester, startFen);
      await tester.dragFrom(_at('e2'), _at('e5') - _at('e2'));
      await tester.pump();
      expect(log.cants, [_sq('e2')]);
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pumpAndSettle();
      expect(log.moves, isEmpty);
      // It is down again: a tap on e4 plays nothing.
      await tester.tapAt(_at('e4'));
      await tester.pumpAndSettle();
      expect(log.moves, isEmpty);
    });

    testWidgets('dropped back on its square it stays selected', (tester) async {
      final log = await _pump(tester, startFen);
      final gesture = await tester.startGesture(_at('g1'));
      await gesture.moveBy(const Offset(0, -30));
      await gesture.moveBy(const Offset(0, 30));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(log.cants, isEmpty);
      await tester.tapAt(_at('f3'));
      await tester.pumpAndSettle();
      expect(log.moves, [_move('g1', 'f3')]);
    });

    testWidgets(
      'a drag from the system\'s gesture zone is left to the system',
      (tester) async {
        final log = await _pump(
          tester,
          startFen,
          gestureInsets: const EdgeInsets.only(left: 40),
        );
        await tester.dragFrom(_at('a2'), _at('a4') - _at('a2'));
        await tester.pumpAndSettle();
        expect(log.moves, isEmpty);
        await tester.dragFrom(_at('b2'), _at('b4') - _at('b2'));
        await tester.pumpAndSettle();
        expect(log.moves, [_move('b2', 'b4')]);
      },
    );
  });

  group('promotion', () {
    testWidgets('the card asks for the piece', (tester) async {
      final log = await _pump(tester, _promotion);
      await tester.tapAt(_at('e7'));
      await tester.pump();
      await tester.tapAt(_at('e8'));
      await tester.pumpAndSettle();
      expect(log.moves, isEmpty);
      expect(find.byType(ChessPromotionPicker), findsOneWidget);
      for (final label in ['Queen', 'Rook', 'Bishop', 'Knight']) {
        expect(_chip(label), findsOneWidget);
        expect(
          tester.getSize(_chip(label)).shortestSide,
          greaterThanOrEqualTo(44),
        );
      }
      await tester.tap(_chip('Knight'));
      await tester.pumpAndSettle();
      expect(log.moves, [_move('e7', 'e8', promotion: promoteToKnight)]);
      expect(find.byType(ChessPromotionPicker), findsNothing);
    });

    testWidgets('a drop asks too; a tap outside the card cancels', (
      tester,
    ) async {
      final log = await _pump(tester, _promotion);
      await tester.dragFrom(_at('e7'), _at('d8') - _at('e7'));
      await tester.pumpAndSettle();
      expect(find.byType(ChessPromotionPicker), findsOneWidget);
      // The card lies over the square, inside the board.
      final card = tester.getRect(find.byType(ChessPromotionPicker));
      expect(card.contains(_at('d8')), isTrue);
      expect(card.left, greaterThanOrEqualTo(0));
      expect(card.right, lessThanOrEqualTo(_side));
      await tester.tapAt(_at('a1'));
      await tester.pumpAndSettle();
      expect(find.byType(ChessPromotionPicker), findsNothing);
      expect(log.moves, isEmpty);
      expect(log.cants, isEmpty, reason: 'cancelling is no refusal');
      // The pawn is home and the board takes moves again.
      await tester.tapAt(_at('e7'));
      await tester.pump();
      await tester.tapAt(_at('d8'));
      await tester.pumpAndSettle();
      await tester.tap(_chip('Queen'));
      await tester.pumpAndSettle();
      expect(log.moves, [_move('e7', 'd8', promotion: promoteToQueen)]);
    });

    // A small phone sideways has a board of 212 pt, a split screen about 200.
    for (final side in [200.0, 212.0, 236.0]) {
      testWidgets('on a board of $side pt every piece can still be picked', (
        tester,
      ) async {
        for (final (label, promotion) in [
          ('Queen', promoteToQueen),
          ('Rook', promoteToRook),
          ('Bishop', promoteToBishop),
          ('Knight', promoteToKnight),
        ]) {
          await tester.pumpWidget(const SizedBox());
          final log = await _pump(tester, _promotion, side: side);
          await tester.tapAt(_at('e7', side: side));
          await tester.pump();
          await tester.tapAt(_at('e8', side: side));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: label);
          final card = tester.getRect(find.byType(ChessPromotionPicker));
          expect(card.right, lessThanOrEqualTo(side + 1e-6));
          await tester.tap(_chip(label));
          await tester.pumpAndSettle();
          expect(log.moves, [_move('e7', 'e8', promotion: promotion)]);
        }
      });
    }

    testWidgets('it goes when the position changes under it', (tester) async {
      Widget on(ChessState state) => _host(
        ChessBoard(state: state, onMove: (_) => fail('no move'), enabled: true),
      );
      await tester.pumpWidget(on(_fen(_promotion)));
      await tester.tapAt(_at('e7'));
      await tester.pump();
      await tester.tapAt(_at('e8'));
      await tester.pumpAndSettle();
      expect(find.byType(ChessPromotionPicker), findsOneWidget);
      // As Undo with another finger does: the board is given a new state while the card is up.
      await tester.pumpWidget(on(_fen(_check)));
      expect(tester.takeException(), isNull);
      expect(find.byType(ChessPromotionPicker), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(ModalBarrier), findsNothing);
    });
  });

  group('semantics', () {
    testWidgets('one node per square: piece, empty, in check', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _check);
      expect(
        find.semantics.byLabel(RegExp(r'^[a-h][1-8], ')),
        findsExactly(64),
      );
      expect(
        find.semantics.byLabel('e1, white king, in check'),
        findsOneWidget,
      );
      expect(find.semantics.byLabel('e8, black rook'), findsOneWidget);
      expect(find.semantics.byLabel('e4, empty'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the selected piece\'s dots and rings are said', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        'rnbqkbnr/ppp1pppp/8/3p4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
      );
      expect(find.semantics.byLabel(RegExp('can ')), findsNothing);
      await tester.tapAt(_at('e4'));
      await tester.pumpAndSettle();
      expect(
        find.semantics.byLabel('e5, empty, can move here'),
        findsOneWidget,
      );
      expect(
        find.semantics.byLabel('d5, black pawn, can capture'),
        findsOneWidget,
      );
      expect(find.semantics.byLabel(RegExp('can ')), findsExactly(2));
      handle.dispose();
    });

    testWidgets('a square\'s tap action taps it', (tester) async {
      final handle = tester.ensureSemantics();
      final log = await _pump(tester, startFen);
      tester.semantics.tap(find.semantics.byLabel('b1, white knight'));
      await tester.pumpAndSettle();
      tester.semantics.tap(find.semantics.byLabel('c3, empty, can move here'));
      await tester.pumpAndSettle();
      expect(log.moves, [_move('b1', 'c3')]);
      handle.dispose();
    });
  });

  group('motion', () {
    testWidgets('a move slides in and then nothing ticks', (tester) async {
      await _pump(tester, startFen);
      await tester.tapAt(_at('e2'));
      await tester.pump();
      await tester.tapAt(_at('e4'));
      await tester.pump();
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('with reduced motion nothing animates', (tester) async {
      final log = await _pump(tester, startFen, reducedMotion: true);
      await tester.tapAt(_at('e2'));
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
      await tester.tapAt(_at('e4'));
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
      await tester.dragFrom(_at('g8'), _at('f6') - _at('g8'));
      await tester.tapAt(_at('a8'));
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
      expect(log.moves, [_move('e2', 'e4'), _move('g8', 'f6')]);
      expect(log.cants, [_sq('a8')]);
    });
  });

  group('painting', () {
    final positions = {
      'start': startFen,
      'check': _check,
      'promotion': _promotion,
    };
    for (final MapEntry(key: name, value: fen) in positions.entries) {
      for (final brightness in Brightness.values) {
        for (final flipped in [false, true]) {
          testWidgets(
            '$name paints in ${brightness.name}${flipped ? ', flipped' : ''}',
            (tester) async {
              await tester.pumpWidget(
                _host(
                  _Game(_fen(fen), _Log(), flipped: flipped),
                  brightness: brightness,
                ),
              );
              await tester.tapAt(_at('e7', flipped: flipped));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }

    /// The board of [state] painted at 360 pt with [selected] picked up, as pixels.
    Future<ByteData> pixels(
      ChessState state,
      ChessColors colors, {
      int? selected,
    }) async {
      final moves = _rules.legalMoves(state);
      final painter = ChessBoardPainter(
        state: state,
        geometry: const ChessBoardGeometry(_side),
        colors: colors,
        l10n: AppLocalizationsEn(),
        textDirection: TextDirection.ltr,
        selected: selected,
        targets: {
          for (final m in moves)
            if (m.from == selected) m.to,
        },
        check: _rules.inCheck(state) ? _sq('e1') : null,
      );
      final recorder = ui.PictureRecorder();
      painter.paint(Canvas(recorder), const Size.square(_side));
      final image = recorder.endRecording().toImageSync(
        _side.toInt(),
        _side.toInt(),
      );
      return (await image.toByteData())!;
    }

    Color at(ByteData data, Offset p) {
      final i = (p.dy.round() * _side.toInt() + p.dx.round()) * 4;
      return Color.fromARGB(
        data.getUint8(i + 3),
        data.getUint8(i),
        data.getUint8(i + 1),
        data.getUint8(i + 2),
      );
    }

    /// [top] painted over [bottom].
    Color over(Color top, Color bottom) => Color.alphaBlend(top, bottom);

    Matcher near(Color expected) => predicate<Color>(
      (c) =>
          // The paper grain may lie over it: up to 15 / 255 (look.md §4.3).
          (c.r - expected.r).abs() < .07 &&
          (c.g - expected.g).abs() < .07 &&
          (c.b - expected.b).abs() < .07,
      'about $expected',
    );

    test('squares, dots, rings, last move and check land where they should', () async {
      const g = ChessBoardGeometry(_side);
      for (final colors in [ChessColors.light, ChessColors.night]) {
        final start = await pixels(_fen(startFen), colors, selected: _sq('e2'));
        Offset middle(String s) => g.squareRect(_sq(s)).center;
        // d5 light, e5 dark; e3 and e4 carry a dot in their middle, not off it.
        expect(at(start, middle('d5')), near(colors.woodLight));
        expect(at(start, middle('e5')), near(colors.woodDark));
        expect(
          at(start, middle('e3')),
          near(over(colors.mark, colors.woodDark)),
        );
        expect(
          at(start, middle('e4') + Offset(.3 * g.square, 0)),
          near(colors.woodLight),
        );
        // The picked-up piece's square is tinted, the margin is the board card.
        expect(
          at(start, g.squareRect(_sq('e2')).topLeft + const Offset(2, 2)),
          near(over(colors.lastMove, colors.woodLight)),
        );
        expect(at(start, const Offset(180, 4)), near(colors.board));

        final check = await pixels(_fen(_check), colors, selected: _sq('e1'));
        final e1 = g.squareRect(_sq('e1'));
        expect(
          at(check, e1.topRight + const Offset(-2, 2)),
          near(colors.checkCorner),
        );
        // The king's left edge: outside the piece, on the disc.
        expect(
          at(check, e1.centerLeft + Offset(.1 * g.square, 0)),
          near(over(colors.checkDisc, over(colors.lastMove, colors.woodDark))),
        );
        // The king may step to d1 and d2: dots on a light and a dark square.
        expect(
          at(check, g.squareRect(_sq('d1')).center),
          near(over(colors.mark, colors.woodLight)),
        );
        expect(
          at(check, g.squareRect(_sq('d2')).center),
          near(over(colors.mark, colors.woodDark)),
        );
      }
    });
  });

  test('the piece set has the six shapes, each inside its square', () {
    for (final side in [20.0, 42.0, 46.0]) {
      final shapes = PieceShape.forSquare(side);
      expect(shapes.keys, unorderedEquals([1, 2, 3, 4, 5, 6]));
      for (final shape in shapes.values) {
        final bounds = shape.body.getBounds();
        expect(bounds.left, greaterThanOrEqualTo(0));
        expect(bounds.top, greaterThanOrEqualTo(0));
        expect(bounds.right, lessThanOrEqualTo(side));
        expect(bounds.bottom, lessThanOrEqualTo(side));
        expect(bounds.height, greaterThan(side / 2));
      }
    }
  });
}
