import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/layout.dart';
import 'package:plainsimplegames/retro/background.dart';
import 'package:plainsimplegames/retro/card_back.dart';
import 'package:plainsimplegames/retro/card_face.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/slot.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

/// The longest column there can be: six face-down cards under a king-to-ace run.
const _tallColumn = '2d 3d 4d 5d 6d 7d Ks Qh Js Th 9s 8h 7s 6h 5s 4h 3s 2h As';

KlondikeState _tall([int count = 19]) => board(
  piles: {12: _tallColumn.split(' ').take(count).join(' ')},
  down: {12: 6},
);

/// The painters of [T] on screen.
Iterable<T> _painters<T>(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<T>();

void main() {
  group('the layout at the sheet\'s numbers', () {
    test(
      '390 × 844: 48 × 68 cards, the rows of §8.1 and the overlaps of §8.4',
      () {
        final s = _tall(9);
        final l = layout(s, const Size(390, 844 - 78), deck: DeckSide.right);
        expect(l.cardSize.width, closeTo(48, 0.01));
        expect(l.cardSize.height, closeTo(68, 0.01));
        // The stock at the deck's edge of the board, 10 pt in.
        expect(l.slots[stockPile].right, closeTo(390 - 10, 0.01));
        expect(
          layout(
            s,
            const Size(390, 844 - 78),
            deck: DeckSide.left,
          ).slots[stockPile].left,
          closeTo(10, 0.01),
        );
        expect(l.slots[stockPile].top, 14);
        expect(l.slots[firstColumnPile].top, closeTo(14 + 68 + 22, 0.01));
        final col = s.piles[12];
        double step(int i) =>
            l.cards[col[i]]!.rect.top - l.cards[col[i - 1]]!.rect.top;
        expect(step(1), closeTo(10, 0.01), reason: 'face-down overlap 10 pt');
        expect(step(7), closeTo(21, 0.1), reason: 'face-up overlap 21 pt');
      },
    );

    test(
      'a column that cannot fit at the minimum shrinks the cards instead',
      () {
        // Wide enough for 48 pt cards, too short for a 19-card column of them.
        const size = Size(390, 400);
        final s = _tall();
        final l = layout(s, size, deck: DeckSide.right);
        expect(l.cardSize.width, lessThan(40));
        expect(
          l.cards[s.piles[12].last]!.rect.bottom,
          lessThanOrEqualTo(size.height - bottomReserve + 1e-6),
        );
        final col = s.piles[12];
        for (var i = 7; i < col.length; i++) {
          final step =
              l.cards[col[i]]!.rect.top - l.cards[col[i - 1]]!.rect.top;
          expect(
            step,
            greaterThanOrEqualTo(upOffsetMin * l.cardSize.height - 1e-6),
          );
        }
      },
    );
  });

  testWidgets('the longest column stops above the Undo and Deal again chips', (
    tester,
  ) async {
    final s = _tall();
    await pumpScreen(tester, rules: TestRules(startState: s));
    final last = shownRect(tester, s.piles[12].last);
    for (final name in ['Undo', 'Deal again']) {
      expect(
        last.bottom,
        lessThan(tester.getRect(chip(name)).top),
        reason: name,
      );
    }
  });

  testWidgets('the title and the move count use the hud tokens', (
    tester,
  ) async {
    await pumpScreen(tester);
    expect(
      tester.widget<Text>(find.text('SOLITAIRE')).style!.color,
      RetroColors.light.hud,
    );
    expect(
      tester.widget<Text>(find.text('0 MOVES')).style!.color,
      RetroColors.light.hudSoft,
    );
  });

  for (final (brightness, tokens) in [
    (Brightness.light, RetroColors.light),
    (Brightness.dark, RetroColors.night),
  ]) {
    testWidgets('$brightness: the table, cards and slots use its tokens', (
      tester,
    ) async {
      await pumpScreen(tester, brightness: brightness);
      for (final painter in [
        ..._painters<BackgroundPainter>(tester).map((p) => p.colors),
        ..._painters<CardFacePainter>(tester).map((p) => p.colors),
        ..._painters<CardBackPainter>(tester).map((p) => p.colors),
        ..._painters<SlotPainter>(tester).map((p) => p.colors),
      ]) {
        expect(painter, same(tokens));
      }
      expect(_painters<BackgroundPainter>(tester), hasLength(1));
      expect(_painters<CardFacePainter>(tester), hasLength(7));
      // The columns' 21 face-down cards and the stock's 24 in four levels of six, of which only
      // each level's top is built; slots only where no card lies: the waste and foundations.
      expect(_painters<CardBackPainter>(tester), hasLength(21 + 4));
      expect(_painters<SlotPainter>(tester), hasLength(5));
    });
  }

  testWidgets(
    'nothing ticks while the board is idle: after a move and the win',
    (tester) async {
      final c = await pumpScreen(tester, rules: TestRules(startState: nearWon));
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
      await tapCard(tester, card('Qd'));
      await tester.pump();
      expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
      await tester.pumpAndSettle();
      expect(c.outcome, Outcome.won);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    },
  );
}
