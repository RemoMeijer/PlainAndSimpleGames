import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/card_painter.dart';
import 'package:plainsimplegames/games/klondike/layout.dart';
import 'package:plainsimplegames/retro/colors.dart';

void main() {
  const cards = [Size(46, 64.4), Size(100, 140), Size(20, 28)];

  test(
    'the corner index stays in the part of a card a column always shows',
    () {
      for (final size in cards) {
        final box = indexBox(size);
        expect(box.top, greaterThanOrEqualTo(0));
        expect(box.bottom, lessThanOrEqualTo(size.height * upOffsetMin));
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(size.width));
      }
    },
  );

  test('a laid-out rank letter ends inside that part too, and is reused', () {
    final text = IndexText();
    addTearDown(text.dispose);
    for (final size in cards) {
      final box = indexBox(size);
      for (final letter in ['10', 'Q']) {
        final painter = text.of(letter, const Color(0xFF000000), box.height);
        // The engine rounds line heights to whole pixels.
        expect(painter.height, closeTo(box.height, 1));
        expect(
          box.top + painter.height,
          lessThanOrEqualTo(size.height * upOffsetMin),
        );
        expect(
          text.of(letter, const Color(0xFF000000), box.height),
          same(painter),
        );
      }
    }
  });

  test('cards are painted with the look sheet tokens, light and night', () {
    for (final tokens in [RetroColors.light, RetroColors.night]) {
      final colors = cardColors(tokens);
      // Night cards stay light paper with dark ink (docs/look.md §12), never the dark chip.
      expect(colors.face, tokens.paper);
      expect(colors.black, tokens.ink);
      expect(colors.red, tokens.red);
      expect(colors.table, tokens.table);
      expect(colors.back, tokens.back);
    }
  });
}
