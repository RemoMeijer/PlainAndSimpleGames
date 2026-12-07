import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/board.dart';
import 'package:plainsimplegames/games/klondike/layout.dart';
import 'package:plainsimplegames/games/klondike/motion.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/retro/card_back.dart';
import 'package:plainsimplegames/retro/card_face.dart';
import 'package:plainsimplegames/retro/slot.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

// Cards nobody can see aren't built, pile cards don't stack shadows (look.md §4.2) and slots
// under a card at rest aren't painted, on a bare board.

Future<BoardMotion> _pumpBoard(WidgetTester tester, KlondikeState state) async {
  tester.view
    ..physicalSize = const Size(360, 780) * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final motion = BoardMotion(vsync: tester, shown: state);
  addTearDown(motion.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: KlondikeBoard(
        motion: motion,
        onCardTap: (_) {},
        onStockTap: () {},
        onCardDrop: (_) {},
        deck: DeckSide.right,
      ),
    ),
  );
  return motion;
}

/// The painter [card] is drawn with, or null when it isn't built.
CustomPainter? _painter(WidgetTester tester, int card) {
  final paint = find.descendant(
    of: find.byKey(ValueKey(card)),
    matching: find.byType(CustomPaint),
  );
  if (paint.evaluate().isEmpty) return null;
  return tester.widget<CustomPaint>(paint.first).painter;
}

bool _shadow(CustomPainter? painter) => switch (painter) {
  final CardBackPainter p => p.shadow,
  final CardFacePainter p => p.shadow,
  _ => throw StateError('not a card: $painter'),
};

int _paintedSlots(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .where((p) => p.painter is SlotPainter)
    .length;

void main() {
  testWidgets('a full stock builds one card per level; only the lowest casts a '
      'shadow', (tester) async {
    final state = dealt(6);
    await _pumpBoard(tester, state);
    final stock = state.piles[stockPile];
    expect(stock, hasLength(24));
    // The stock rises a point every six cards: the top card of each six is all that shows.
    final built = [
      for (var i = 0; i < stock.length; i++)
        if (_painter(tester, stock[i]) != null) i,
    ];
    expect(built, [5, 11, 17, 23]);
    expect(
      [for (final i in built) _shadow(_painter(tester, stock[i]))],
      [true, false, false, false],
    );
    // Every column card is built: they overlap, but each shows its edge.
    for (var p = firstColumnPile; p < pileCount; p++) {
      for (final c in state.piles[p]) {
        expect(_painter(tester, c), isNotNull);
        expect(_shadow(_painter(tester, c)), isTrue);
      }
    }
  });

  testWidgets('only the empty waste and foundations paint their slots', (
    tester,
  ) async {
    await _pumpBoard(tester, dealt(6));
    expect(_paintedSlots(tester), 5);
  });

  testWidgets('a foundation shows its height by rising, with one shadow', (
    tester,
  ) async {
    final state = board(piles: {2: 'Ah 2h 3h 4h 5h 6h'});
    await _pumpBoard(tester, state);
    final pile = state.piles[2];
    // Foundations rise every four cards: 4♥ tops the first level, 6♥ the second.
    expect(
      [for (final c in pile) _painter(tester, c) != null],
      [false, false, false, true, false, true],
    );
    expect(_shadow(_painter(tester, card('4h'))), isTrue);
    expect(_shadow(_painter(tester, card('6h'))), isFalse);
    expect(_paintedSlots(tester), 12, reason: 'the foundation is covered');
  });

  testWidgets('a held card shows the card under it, and the slot under a '
      'lone card', (tester) async {
    final state = board(piles: {1: '2c 9d', 7: 'Kh'});
    await _pumpBoard(tester, state);
    expect(_painter(tester, card('2c')), isNull);
    expect(_paintedSlots(tester), 11);

    for (final c in ['9d', 'Kh']) {
      final gesture = await tester.startGesture(
        shownRect(tester, card(c)).center,
      );
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      if (c == '9d') {
        expect(_painter(tester, card('2c')), isNotNull);
        expect(_paintedSlots(tester), 11, reason: '2♣ still covers the slot');
      } else {
        expect(_paintedSlots(tester), 12, reason: 'K♥ lifted off its slot');
      }
      await gesture.cancel();
      await tester.pumpAndSettle();
    }
    expect(_painter(tester, card('2c')), isNull, reason: 'back at rest');
    expect(_paintedSlots(tester), 11);
  });
}
