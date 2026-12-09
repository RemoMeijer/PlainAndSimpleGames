import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/board.dart';
import 'package:plainsimplegames/games/klondike/hud.dart';
import 'package:plainsimplegames/games/klondike/prefs.dart';
import 'package:plainsimplegames/session/game_title.dart';
import 'package:plainsimplegames/session/win_card.dart';
import 'package:plainsimplegames/retro/card_drawings.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/slot.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import 'harness.dart';

/// The longest column, in pile 12, with the waste holding a card.
final KlondikeState _tall = board(
  piles: {
    1: 'Ac',
    12: '2d 3d 4d 5d 6d 7d Ks Qh Js Th 9s 8h 7s 6h 5s 4h 3s 2h As',
  },
  down: {12: 6},
);

/// Expects the chips and the title to lie clear of every card and slot, and of each other.
void _expectNothingOnTheCards(WidgetTester tester, KlondikeState state) {
  final places = boardLayout(tester, state);
  final things = [...places.cards.values, ...places.slots];
  final chrome = {
    for (final name in ['Home', 'Settings', 'Statistics', 'Undo', 'Deal again'])
      name: tester.getRect(chip(name)),
    'title': tester.getRect(find.byType(KlondikeHud)),
  };
  for (final MapEntry(key: name, value: rect) in chrome.entries) {
    for (final thing in things) {
      expect(rect.overlaps(thing), isFalse, reason: '$name over $thing');
    }
    for (final MapEntry(key: other, value: otherRect) in chrome.entries) {
      if (other != name) {
        expect(rect.overlaps(otherRect), isFalse, reason: '$name over $other');
      }
    }
  }
}

void main() {
  for (final (what, screen, padding, textScale) in [
    (
      'upright, bottom inset',
      const Size(360, 780),
      const EdgeInsets.only(top: 24, bottom: 48),
      1.0,
    ),
    (
      'upright, 2× text',
      const Size(360, 780),
      const EdgeInsets.only(top: 24),
      2.0,
    ),
    (
      'sideways phone',
      const Size(844, 390),
      const EdgeInsets.fromLTRB(47, 0, 47, 21),
      1.0,
    ),
    ('sideways phone, no insets', const Size(844, 390), EdgeInsets.zero, 1.0),
    (
      'sideways phone, 2× text',
      const Size(844, 390),
      const EdgeInsets.fromLTRB(47, 0, 47, 21),
      2.0,
    ),
    (
      'sideways small phone, insets all round',
      const Size(780, 360),
      const EdgeInsets.all(24),
      1.0,
    ),
    (
      'sideways tablet',
      const Size(1024, 768),
      const EdgeInsets.only(top: 24),
      1.0,
    ),
  ]) {
    testWidgets('$what: chips and title never lie on the cards', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        rules: TestRules(startState: _tall),
        screen: screen,
        padding: padding,
        textScale: textScale,
      );
      _expectNothingOnTheCards(tester, _tall);
      for (final name in ['Home', 'Settings', 'Undo', 'Deal again']) {
        final rect = tester.getRect(chip(name));
        expect(rect.left, greaterThanOrEqualTo(padding.left), reason: name);
        expect(
          rect.right,
          lessThanOrEqualTo(screen.width - padding.right),
          reason: name,
        );
        expect(
          rect.bottom,
          lessThanOrEqualTo(screen.height - padding.bottom),
          reason: name,
        );
      }
    });
  }

  for (final screen in const [Size(360, 780), Size(844, 390)]) {
    testWidgets(
      '$screen: a gesture zone taller than the inset is kept free too',
      (tester) async {
        // 60 pt of bottom gesture zone over a 20 pt system bar, at the pixel ratio of 3.
        tester.view.systemGestureInsets = const FakeViewPadding(bottom: 180);
        await pumpScreen(
          tester,
          rules: TestRules(startState: _tall),
          screen: screen,
          padding: const EdgeInsets.only(bottom: 20),
        );
        for (final name in ['Undo', 'Deal again']) {
          expect(
            tester.getRect(chip(name)).bottom,
            lessThanOrEqualTo(screen.height - 60),
            reason: name,
          );
        }
        for (final rect in boardLayout(tester, _tall).cards.values) {
          expect(rect.bottom, lessThanOrEqualTo(screen.height - 60));
        }
        _expectNothingOnTheCards(tester, _tall);
      },
    );
  }

  for (final (screen, padding) in const [
    (Size(844, 390), EdgeInsets.fromLTRB(47, 0, 47, 21)),
    (Size(780, 360), EdgeInsets.all(24)),
  ]) {
    for (final deck in DeckSide.values) {
      testWidgets('sideways $screen, deck ${deck.name}: every chip shows its '
          'label at full size, as wide as the others, in its rail; the title '
          'keeps its size', (tester) async {
        final settings = await loadSettings(tester, tempStorage());
        settings.setPrefs(klondikePrefs, KlondikePrefs(deck: deck));
        await pumpScreen(
          tester,
          settings: settings,
          screen: screen,
          padding: padding,
        );
        final board = tester.getRect(find.byType(KlondikeBoard));
        final rail = tester
            .widget<KlondikeBoard>(find.byType(KlondikeBoard))
            .rail;
        final names = ['Home', 'Settings', 'Statistics', 'Undo', 'Deal again'];
        final width = tester.getSize(chip('Home')).width;
        for (final name in names) {
          expect(find.text(name.toUpperCase()), findsOneWidget, reason: name);
          final rect = tester.getRect(chip(name));
          // Not shrunk: the touch target's full height.
          expect(rect.height, 44, reason: name);
          expect(rect.width, closeTo(width, 1e-6), reason: name);
          expect(
            rect.right <= board.left + rail || rect.left >= board.right - rail,
            isTrue,
            reason: '$name in a rail',
          );
        }
        expect(
          tester.getSize(find.byType(KlondikeHud)).height,
          // The test font rounds line heights to whole points; a shrunk title is far smaller.
          closeTo(GameTitle.heightFor(TextScaler.noScaling), 0.5),
        );
      });
    }
  }

  for (final deck in DeckSide.values) {
    testWidgets('sideways, deck on the ${deck.name}: the rare chips at the '
        'top, Undo at the bottom away from the stock (§8.1)', (tester) async {
      const screen = Size(844, 390);
      final settings = await loadSettings(tester, tempStorage());
      settings.setPrefs(klondikePrefs, KlondikePrefs(deck: deck));
      final c = await pumpScreen(tester, settings: settings, screen: screen);
      final railWidth = tester
          .widget<KlondikeBoard>(find.byType(KlondikeBoard))
          .rail;
      final home = tester.getRect(chip('Home'));
      final settingsChip = tester.getRect(chip('Settings'));
      final stats = tester.getRect(chip('Statistics'));
      expect(home.right, lessThanOrEqualTo(railWidth));
      for (final (upper, lower) in [
        (home, settingsChip),
        (settingsChip, stats),
      ]) {
        expect(lower.left, upper.left);
        expect(lower.top, greaterThan(upper.bottom));
      }
      final deal = tester.getRect(chip('Deal again'));
      expect(deal.left, greaterThanOrEqualTo(screen.width - railWidth));
      expect(deal.bottom, lessThan(screen.height / 2));

      final stock = shownRect(tester, c.state.piles[stockPile].last);
      final undo = tester.getRect(chip('Undo'));
      final stockLeft = stock.center.dx < screen.width / 2;
      expect(stockLeft, deck == DeckSide.left);
      expect(stock.top, greaterThan(screen.height / 2));
      expect(undo.top, greaterThan(screen.height / 2));
      expect(undo.center.dx < screen.width / 2, !stockLeft);
      // The title in the right rail on both sides, centred under Deal again, clear of its
      // shadow, and above Undo when Undo shares the rail.
      final title = tester.getRect(find.byType(KlondikeHud));
      expect(title.center.dx, closeTo(deal.center.dx, 1e-6));
      expect(title.top, greaterThanOrEqualTo(deal.bottom + 24));
      expect(title.bottom, lessThan(undo.top));

      // Stacked chips line their icons up.
      final icons = [
        for (final name in ['Home', 'Settings', 'Statistics'])
          tester
              .getRect(
                find
                    .descendant(
                      of: chip(name),
                      matching: find.byType(IconTheme),
                    )
                    .last,
              )
              .left,
      ];
      expect(icons, everyElement(closeTo(icons.first, 1e-6)));
    });
  }

  for (final deck in DeckSide.values) {
    testWidgets('a short wide window, deck ${deck.name}: no room for the title '
        'leaves it out rather than failing', (tester) async {
      final settings = await loadSettings(tester, tempStorage());
      settings.setPrefs(klondikePrefs, KlondikePrefs(deck: deck));
      await pumpScreen(
        tester,
        settings: settings,
        screen: const Size(1200, 200),
      );
      expect(tester.takeException(), isNull);
      for (final hud in find.byType(KlondikeHud).evaluate()) {
        final rect = tester.getRect(find.byWidget(hud.widget));
        expect(rect.width.isFinite && rect.height.isFinite, isTrue);
      }
    });
  }

  testWidgets('each empty place shows its mark of look.md §8.2', (
    tester,
  ) async {
    await pumpScreen(tester, rules: TestRules(startState: board()));
    final marks = [
      for (final p in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
        if (p.painter case final SlotPainter slot) slot.mark,
    ];
    expect(marks, [
      SlotMark.recycle,
      SlotMark.ring,
      // The foundations in the game sheet's order ♣ ♦ ♥ ♠.
      for (final suit in suitPaths) SlotMark.shape(suit),
      for (var c = 0; c < 7; c++) const SlotMark.letter('K'),
    ]);
  });

  testWidgets(
    'the win card is printed card: 300 wide, radius 20, 5 pt edge, win shadow',
    (tester) async {
      await pumpScreen(tester, rules: TestRules(startState: nearWon));
      await tapCard(tester, card('Qd'));
      await tester.pumpAndSettle();
      final size = tester.getSize(find.byType(WinCard));
      expect(size.width, 300);
      final face = RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(20),
      );
      expect(
        tester.renderObject(
          find
              .descendant(
                of: find.byType(WinCard),
                matching: find.byType(CustomPaint),
              )
              .first,
        ),
        paints
          ..rrect(
            rrect: face.shift(const Offset(0, 18)),
            color: const Color.fromRGBO(0, 0, 0, .22),
          )
          ..rrect(
            rrect: face.shift(const Offset(0, 5)),
            color: RetroColors.light.paperEdge,
          )
          ..rrect(rrect: face, color: RetroColors.light.paper),
      );
      // About 190 pt down the board below the top bar, scaled from the sheet's 766 pt.
      final top = tester.getRect(find.byType(WinCard)).top;
      expect(top, closeTo(78 + 190 / 766 * (780 - 78), 1));
    },
  );
}
