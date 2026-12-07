import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/mines/board.dart';
import 'package:plainsimplegames/games/mines/board_painter.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames_core/games/mines/deal.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:plainsimplegames_core/games/mines/rules.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';

const _rules = MinesRules();
const _easy = MinesOptions(width: 9, height: 9, mines: 10, noGuess: false);

/// Mines on cell 71 and the whole bottom row; nothing open.
MinesState _dealt() =>
    _rules.start(_easy, MinesDeal.placed([for (var i = 71; i < 81; i++) i]));

MinesState _play(MinesState s, List<MinesMove> moves) {
  for (final m in moves) {
    if (!_rules.isLegal(s, m)) throw StateError('illegal move ${m.code}');
    s = _rules.apply(s, m);
  }
  return s;
}

/// Cell 64 open: a 3 over mines 72, 73 and 74.
MinesState _three() => _play(_dealt(), [const MinesMove.reveal(64)]);

void main() {
  late List<List<MinesMove>> played;
  late List<String> haptics;

  setUp(() {
    played = [];
    haptics = [];
  });

  Future<void> pump(
    WidgetTester tester,
    MinesState state, {
    bool flagMode = false,
  }) async {
    // Small enough that the board zooms, so the viewer pans and pinches.
    tester.view
      ..physicalSize = const Size(300, 300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        haptics.add(call.method);
        return null;
      },
    );
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('en'),
        delegates: AppLocalizations.localizationsDelegates,
        child: MinesBoard(state: state, onMove: played.add, flagMode: flagMode),
      ),
    );
  }

  Offset at(WidgetTester tester, int cell) {
    final paint = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is MinesBoardPainter,
    );
    final painter =
        tester.widget<CustomPaint>(paint).painter! as MinesBoardPainter;
    return tester.getTopLeft(paint) + painter.layout.cellRect(cell).center;
  }

  testWidgets('a tap reveals, a long-press flags with a vibration', (
    tester,
  ) async {
    await pump(tester, _dealt());
    await tester.tapAt(at(tester, 10));
    expect(played, [
      [const MinesMove.reveal(10)],
    ]);
    expect(haptics, isEmpty);
    await tester.longPressAt(at(tester, 10));
    expect(played.last, [const MinesMove.flag(10, on: true)]);
    expect(haptics, ['HapticFeedback.vibrate']);
  });

  testWidgets('a long-press takes a flag off; a tap on a flag does nothing', (
    tester,
  ) async {
    await pump(tester, _play(_dealt(), [const MinesMove.flag(10, on: true)]));
    await tester.tapAt(at(tester, 10));
    expect(played, isEmpty);
    await tester.longPressAt(at(tester, 10));
    expect(played, [
      [const MinesMove.flag(10, on: false)],
    ]);
  });

  testWidgets('a tap on an open number chords only when its flags are placed', (
    tester,
  ) async {
    await pump(tester, _three());
    await tester.tapAt(at(tester, 64));
    await tester.longPressAt(at(tester, 64));
    expect(played, isEmpty);
    expect(haptics, isEmpty);

    await pump(
      tester,
      _play(_three(), [
        for (final m in [72, 73, 74]) MinesMove.flag(m, on: true),
      ]),
    );
    await tester.tapAt(at(tester, 64));
    expect(played, [
      [const MinesMove.chord(64)],
    ]);
  });

  testWidgets('flag mode swaps tap and long-press', (tester) async {
    await pump(tester, _dealt(), flagMode: true);
    await tester.tapAt(at(tester, 10));
    await tester.longPressAt(at(tester, 11));
    expect(played, [
      [const MinesMove.flag(10, on: true)],
      [const MinesMove.reveal(11)],
    ]);
  });

  testWidgets('before the deal only a revealing tap plays', (tester) async {
    final fresh = _rules.start(_easy, _rules.deal(_easy, 0));
    await pump(tester, fresh);
    await tester.longPressAt(at(tester, 10));
    expect(played, isEmpty);
    expect(haptics, isEmpty);
    await tester.tapAt(at(tester, 10));
    expect(played, [
      [const MinesMove.reveal(10)],
    ]);

    played.clear();
    await pump(tester, fresh, flagMode: true);
    await tester.tapAt(at(tester, 10));
    await tester.longPressAt(at(tester, 10));
    expect(played, [
      [const MinesMove.reveal(10)],
    ]);
  });

  testWidgets('a 350 ms hold is enough for a flag (not Flutter\'s 500 ms)', (
    tester,
  ) async {
    await pump(tester, _dealt());
    final finger = await tester.startGesture(at(tester, 40));
    await tester.pump(const Duration(milliseconds: 350));
    await finger.up();
    await tester.pump();
    expect(played, [
      [const MinesMove.flag(40, on: true)],
    ]);
    expect(haptics, isNotEmpty);
  });

  testWidgets('a pan or a pinch never taps or long-presses', (tester) async {
    await pump(tester, _dealt());
    await tester.dragFrom(at(tester, 40), const Offset(60, 0));
    await tester.pumpAndSettle();

    final one = await tester.startGesture(at(tester, 40));
    final two = await tester.startGesture(at(tester, 41));
    for (var i = 0; i < 5; i++) {
      await two.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 150));
    }
    await one.up();
    await two.up();
    await tester.pumpAndSettle();
    expect(played, isEmpty);
    expect(haptics, isEmpty);
  });

  testWidgets("a screen reader's tap and long-press play the same moves", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, _dealt());
    tester.semantics.tap(find.semantics.byLabel('Row 2, column 2: closed'));
    tester.semantics.longPress(
      find.semantics.byLabel('Row 2, column 2: closed'),
    );
    expect(played, [
      [const MinesMove.reveal(10)],
      [const MinesMove.flag(10, on: true)],
    ]);
    handle.dispose();
  });
}
