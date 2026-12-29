import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/board.dart';
import 'package:plainsimplegames/games/klondike/prefs.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/chip_switch.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/settings_menu.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../platform/fake_sound.dart';
import '../../session/real_io.dart';
import 'harness.dart';

// Solitaire's own part of the settings menu (docs/look.md §8.6) and where the chip lies; the
// menu itself is tested in test/session/settings_menu_test.dart.
// Deal 6 (draw 1): 3♦ (pile 9) fits on 4♠ (pile 6); the stock gives T♠ first.

Finder get _menu => find.byType(SettingsMenu);

/// Waits until `settings.json` in [storage] holds [text].
Future<void> _saved(WidgetTester tester, AppStorage storage, String text) {
  final file = File('${storage.directory.path}/settings.json');
  return pumpUntil(
    tester,
    () => file.existsSync() && file.readAsStringSync().contains(text),
  );
}

Future<void> _tapChoice(WidgetTester tester, String label) async {
  await tester.tap(chip(label));
  await tester.pumpAndSettle();
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(chip('Settings'));
  await tester.pumpAndSettle();
}

/// Closes the menu with a tap on the table outside it.
Future<void> _closeMenu(WidgetTester tester) async {
  await tester.tapAt(const Offset(180, 700));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'the settings chip lies at the top right, level with Home, the menu '
    'right-aligned under it',
    (tester) async {
      await pumpScreen(tester);
      final settings = tester.getRect(chip('Settings'));
      final home = tester.getRect(chip('Home'));
      expect(settings.top, home.top);
      expect(settings.right, 360 - 14);
      await _openMenu(tester);
      final card = tester.getRect(_menu);
      expect(card.width, 270);
      expect(card.right, settings.right);
      expect(card.top, greaterThan(settings.bottom));
    },
  );

  testWidgets('sideways the chip lies under Home, the menu under it on the '
      'screen', (tester) async {
    await pumpScreen(tester, screen: const Size(844, 390));
    final home = tester.getRect(chip('Home'));
    final settings = tester.getRect(chip('Settings'));
    expect(settings.left, home.left);
    expect(settings.top, greaterThan(home.bottom));
    await _openMenu(tester);
    final menu = tester.getRect(_menu);
    expect(menu.left, settings.left);
    expect(menu.top, greaterThan(settings.bottom));
    expect(menu.bottom, lessThan(390));
  });

  testWidgets('its rows: Draw and Deck, a line, then Sound and Look, every '
      'switch as wide', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester);
    await _openMenu(tester);
    final tops = [
      for (final label in ['DRAW', 'DECK', 'SOUND', 'LOOK'])
        tester.getRect(find.text(label)).top,
    ];
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i], greaterThan(tops[i - 1]));
    }
    final switches = [
      tester.getRect(find.byType(RetroChipSwitch<DrawCount>)),
      tester.getRect(find.byType(RetroChipSwitch<DeckSide>)),
      tester.getRect(find.byType(RetroChipSwitch<bool>)),
      tester.getRect(find.byType(RetroChipSwitch<LookSetting>)),
    ];
    for (final r in switches) {
      expect(r.width, switches.first.width);
      expect(r.left, switches.first.left);
    }
    for (final (label, selected) in [
      ('Draw 1 card', true),
      ('Draw 3 cards', false),
      ('Deck on the left', false),
      ('Deck on the right', true),
    ]) {
      expect(
        tester.getSemantics(chip(label)),
        isSemantics(
          label: label,
          isButton: true,
          hasSelectedState: true,
          isSelected: selected,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
        reason: label,
      );
    }
    semantics.dispose();
  });

  testWidgets('a tap outside the menu closes it and does nothing else', (
    tester,
  ) async {
    final settings = await loadSettings(tester, tempStorage());
    // The stock lies left of the menu with the deck on the left: a tap on it would draw.
    settings.setPrefs(klondikePrefs, const KlondikePrefs(deck: DeckSide.left));
    final c = await pumpScreen(tester, settings: settings);
    final start = c.state;
    await _openMenu(tester);
    await tapSlot(tester, start, stockPile);
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(c.state, same(start), reason: 'the tap only closed the menu');

    await tapSlot(tester, start, stockPile);
    await tester.pumpAndSettle();
    expect(c.state, isNot(same(start)));
  });

  testWidgets(
    'Draw is saved at once and survives a reload; a deal not yet played takes it at once',
    (tester) async {
      final storage = tempStorage();
      final settings = await loadSettings(tester, storage);
      final c = await pumpScreen(tester, settings: settings);
      await _openMenu(tester);
      await _tapChoice(tester, 'Draw 3 cards');
      await tester.pumpAndSettle();

      expect(settings.optionsFor(rules).draw, DrawCount.three);
      expect(c.state.draw, DrawCount.three, reason: 'nothing played yet');
      final selected = tester
          .widget<RetroChipSwitch<DrawCount>>(
            find.byType(RetroChipSwitch<DrawCount>),
          )
          .value;
      expect(selected, DrawCount.three);
      await _saved(tester, storage, '"draw":3');
      // A new start of the app: a storage of its own on the same folder.
      final reloaded = await loadSettings(
        tester,
        AppStorage(storage.directory),
      );
      expect(reloaded.optionsFor(rules).draw, DrawCount.three);
    },
  );

  testWidgets('Draw changed again while its deal plays is dealt too', (
    tester,
  ) async {
    final settings = await loadSettings(tester, tempStorage());
    final c = await pumpScreen(tester, settings: settings, seeds: [6, 7, 8]);
    await _openMenu(tester);
    await tester.tap(chip('Draw 3 cards'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.hasRunningAnimations, isTrue, reason: 'still dealing');
    await _tapChoice(tester, 'Draw 1 card');

    expect(settings.optionsFor(rules).draw, DrawCount.one);
    expect((c.state.draw, c.seed), (DrawCount.one, 8));
    expectAllInPlace(tester, c.state);
  });

  testWidgets('Draw changed during the opening deal is dealt at once', (
    tester,
  ) async {
    final settings = await loadSettings(tester, tempStorage());
    final sound = FakeSound();
    final c = await pumpScreen(
      tester,
      settings: settings,
      sound: sound,
      settle: false,
    );
    await tester.pump();
    await tester.tap(chip('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.hasRunningAnimations, isTrue, reason: 'still dealing');
    sound.played.clear();
    await tester.tap(chip('Draw 3 cards'));
    await tester.pump();
    // The new sweep riffles; the deal it cut short is heard no more.
    expect(sound.played, [SoundEffect.press, SoundEffect.deal]);
    await tester.pumpAndSettle();

    expect((c.state.draw, c.seed), (DrawCount.three, 7));
    expectAllInPlace(tester, c.state);
  });

  testWidgets(
    'mid-game, Draw asks first: Cancel keeps the game, the game\'s own Draw '
    'back asks nothing, Deal again deals with it',
    (tester) async {
      final settings = await loadSettings(tester, tempStorage());
      final c = await pumpScreen(tester, settings: settings);
      await tapSlot(tester, c.state, stockPile);
      await tester.pumpAndSettle();
      expect(c.started, isTrue);

      await _openMenu(tester);
      await _tapChoice(tester, 'Draw 3 cards');
      await tester.pumpAndSettle();
      expect(
        find.text('Start a new game with these settings?'),
        findsOneWidget,
      );
      await tester.tap(chip('Cancel'));
      await tester.pumpAndSettle();
      expect((c.started, c.state.draw), (true, DrawCount.one));
      expect(settings.optionsFor(rules).draw, DrawCount.three);

      // Back to the deal's own Draw: saved, no question, the game goes on.
      await _openMenu(tester);
      await _tapChoice(tester, 'Draw 1 card');
      await tester.pumpAndSettle();
      expect(find.text('Start a new game with these settings?'), findsNothing);
      expect((c.started, c.state.draw), (true, DrawCount.one));
      expect(settings.optionsFor(rules).draw, DrawCount.one);

      await _tapChoice(tester, 'Draw 3 cards');
      await tester.pumpAndSettle();
      // The card's chip, over the toolbar's chip of the same name.
      await tester.tap(chip('Deal again').last);
      await tester.pumpAndSettle();
      expect((c.started, c.state.draw), (false, DrawCount.three));
    },
  );

  testWidgets(
    'Deck moves the stock and the waste at once, mid-game; it is saved as a '
    'screen preference, not an option, and survives a reload',
    (tester) async {
      final storage = tempStorage();
      final settings = await loadSettings(tester, storage);
      final c = await pumpScreen(tester, settings: settings);
      await tapSlot(tester, c.state, stockPile);
      await tester.pumpAndSettle();
      final drawn = c.state;
      final stockTop = drawn.piles[stockPile].last;
      final wasteTop = drawn.piles[wastePile].last;
      expect(shownRect(tester, stockTop).left, greaterThan(180));

      await _openMenu(tester);
      await tester.tap(chip('Deck on the left'));
      // One frame: no animation, the cards are simply there.
      await tester.pump();
      expect(settings.prefsFor(klondikePrefs).deck, DeckSide.left);
      expect(
        tester.widget<KlondikeBoard>(find.byType(KlondikeBoard)).deck,
        DeckSide.left,
      );
      expect(c.state, same(drawn), reason: 'no move, the same game');
      expectAllInPlace(tester, drawn);
      expect(shownRect(tester, stockTop).right, lessThan(180));
      expect(
        shownRect(tester, wasteTop).left,
        greaterThan(shownRect(tester, stockTop).right),
      );
      expect(settings.optionsFor(rules).draw, DrawCount.one);
      expect(settings.settings.options, isEmpty, reason: 'not an option');

      await _saved(tester, storage, '"prefs":{"klondike":{"deck":"left"}}');
      final reloaded = await loadSettings(
        tester,
        AppStorage(storage.directory),
      );
      expect(reloaded.prefsFor(klondikePrefs).deck, DeckSide.left);

      // Taps follow the stock to its new place.
      await tester.pumpAndSettle();
      await _closeMenu(tester);
      await tapSlot(tester, drawn, stockPile);
      await tester.pumpAndSettle();
      expect(c.state.piles[wastePile], hasLength(2));
      expectAllInPlace(tester, c.state);
    },
  );

  testWidgets('Sound off is saved and silences the screen', (tester) async {
    final storage = tempStorage();
    final settings = await loadSettings(tester, storage);
    final sound = FakeSound();
    await pumpScreen(tester, settings: settings, sound: sound);
    await _openMenu(tester);
    await _tapChoice(tester, 'Sound off');
    expect(settings.settings.sound, isFalse);
    // The press of Off itself still sounded.
    expect(sound.played.last, SoundEffect.press);

    sound.played.clear();
    await _closeMenu(tester);
    await tapCard(tester, card('3d'));
    await tapCard(tester, card('7h'));
    await tester.tap(chip('Undo'));
    await tester.pumpAndSettle();
    expect(sound.played, isEmpty);

    await _saved(tester, storage, '"sound":false');
    // A new start of the app: a storage of its own on the same folder.
    final reloaded = await loadSettings(tester, AppStorage(storage.directory));
    expect(reloaded.settings.sound, isFalse);
  });
}
