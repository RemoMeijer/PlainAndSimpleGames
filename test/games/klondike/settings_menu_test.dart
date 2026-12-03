import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/settings_menu.dart';
import 'package:plainsimplegames/platform/sound.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/retro/chip_switch.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../platform/fake_sound.dart';
import '../../session/real_io.dart';
import 'harness.dart';

// Deal 6 (draw 1): 3♦ (pile 9) fits on 4♠ (pile 6).

const _ms = Duration(milliseconds: 1);

Finder get _menu => find.byType(RetroChipSwitch<DrawCount>);

/// The menu's opacity right now.
double _opacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: _menu, matching: find.byType(Opacity)).first,
    )
    .opacity;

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

void main() {
  _largeText();
  _aligned();
  testWidgets(
    'the settings chip lies at the top right, level with Home, and opens the menu '
    'under it in 160 ms; tapping it again closes it the same way',
    (tester) async {
      await pumpScreen(tester);
      final settings = tester.getRect(chip('Settings'));
      final home = tester.getRect(chip('Home'));
      expect(settings.top, home.top);
      expect(settings.right, 360 - 14);
      expect(_menu, findsNothing);

      await tester.tap(chip('Settings'));
      await tester.pump();
      await tester.pump(_ms * 80);
      expect(_opacity(tester), inExclusiveRange(0, 1));
      await tester.pump(_ms * 81);
      expect(_opacity(tester), 1);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
      final card = tester.getRect(find.byType(SettingsMenu));
      expect(card.width, 260);
      expect(
        card.right,
        settings.right,
        reason: 'right-aligned under the chip',
      );
      expect(card.top, greaterThan(settings.bottom));

      // The chip lies under the menu's outside, which closes the menu the same way.
      await tester.tap(chip('Settings'), warnIfMissed: false);
      await tester.pump();
      await tester.pump(_ms * 80);
      expect(_opacity(tester), inExclusiveRange(0, 1));
      await tester.pump(_ms * 81);
      expect(_menu, findsNothing);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    },
  );

  testWidgets('system back closes an open menu first, then leaves the screen', (
    tester,
  ) async {
    await pumpScreen(tester, overHome: true);
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(find.text(homeText), findsNothing, reason: 'still on the game');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(homeText), findsOneWidget);
  });

  testWidgets('a tap outside the menu closes it and does nothing else', (
    tester,
  ) async {
    final c = await pumpScreen(tester);
    final start = c.state;
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    // The stock lies left of the menu: a tap on it would draw.
    await tapSlot(tester, start, stockPile);
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(c.state, same(start), reason: 'the tap only closed the menu');

    await tapSlot(tester, start, stockPile);
    await tester.pumpAndSettle();
    expect(c.state, isNot(same(start)));
  });

  testWidgets(
    'Draw is saved at once and survives a reload; it counts from the next deal',
    (tester) async {
      final storage = tempStorage();
      final settings = await loadSettings(tester, storage);
      final c = await pumpScreen(tester, settings: settings);
      await tester.tap(chip('Settings'));
      await tester.pumpAndSettle();
      await _tapChoice(tester, 'Draw 3 cards, from the next game');

      expect(settings.optionsFor(rules).draw, DrawCount.three);
      expect(c.state.draw, DrawCount.one, reason: 'the running game keeps it');
      final selected = tester.widget<RetroChipSwitch<DrawCount>>(_menu).value;
      expect(selected, DrawCount.three);
      await _saved(tester, storage, '"draw":3');
      // A new start of the app: a storage of its own on the same folder.
      final reloaded = await loadSettings(
        tester,
        AppStorage(storage.directory),
      );
      expect(reloaded.optionsFor(rules).draw, DrawCount.three);

      // Outside the menu, then Deal again: the game has not started, so it deals at once.
      await tester.tapAt(const Offset(180, 400));
      await tester.pumpAndSettle();
      await tester.tap(chip('Deal again'));
      await tester.pumpAndSettle();
      expect(c.state.draw, DrawCount.three);
    },
  );

  testWidgets('Sound off is saved and silences the screen', (tester) async {
    final storage = tempStorage();
    final settings = await loadSettings(tester, storage);
    final sound = FakeSound();
    await pumpScreen(tester, settings: settings, sound: sound);
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    await _tapChoice(tester, 'Sound off');
    expect(settings.settings.sound, isFalse);
    expect(
      tester
          .widget<RetroChipSwitch<bool>>(find.byType(RetroChipSwitch<bool>))
          .value,
      isFalse,
    );
    // The press of Off itself still sounded.
    expect(sound.played.last, SoundEffect.press);

    sound.played.clear();
    await tester.tapAt(const Offset(180, 400));
    await tester.pumpAndSettle();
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

  testWidgets('choosing a switch chip presses it with the press sound', (
    tester,
  ) async {
    final sound = FakeSound();
    await pumpScreen(tester, sound: sound);
    sound.played.clear();
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    await _tapChoice(tester, 'Draw 3 cards, from the next game');
    expect(sound.played, [SoundEffect.press, SoundEffect.press]);
  });

  testWidgets('with reduced motion the menu opens and closes at once', (
    tester,
  ) async {
    await pumpScreen(tester, reduceMotion: true);
    await tester.tap(chip('Settings'));
    await tester.pump();
    expect(_opacity(tester), 1);
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    await tester.tap(chip('Settings'), warnIfMissed: false);
    await tester.pump();
    expect(_menu, findsNothing);
  });

  testWidgets('sideways the chip lies next to Home, the menu under it on the '
      'screen', (tester) async {
    await pumpScreen(tester, screen: const Size(844, 390));
    final home = tester.getRect(chip('Home'));
    final settings = tester.getRect(chip('Settings'));
    expect(settings.top, home.top);
    expect(settings.left, greaterThan(home.right));
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    final menu = tester.getRect(find.byType(SettingsMenu));
    expect(menu.left, settings.left);
    expect(menu.top, greaterThan(settings.bottom));
    expect(menu.bottom, lessThan(390));
  });

  testWidgets('the menu controls have screen-reader labels and states', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester);
    expect(
      tester.getSemantics(chip('Settings')),
      isSemantics(label: 'Settings', isButton: true, hasTapAction: true),
    );
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    for (final (label, selected) in [
      ('Draw 1 card, from the next game', true),
      ('Draw 3 cards, from the next game', false),
      ('Sound on', true),
      ('Sound off', false),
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
    expect(find.text('DRAW'), findsOneWidget);
    expect(find.text('SOUND'), findsOneWidget);
    semantics.dispose();
  });
}

void _aligned() {
  testWidgets('the three switches are equally wide and the columns line up', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    final switches = [
      tester.getRect(find.byType(RetroChipSwitch<DrawCount>)),
      tester.getRect(find.byType(RetroChipSwitch<bool>)),
      tester.getRect(find.byType(RetroChipSwitch<LookSetting>)),
    ];
    final labels = [
      for (final t in ['DRAW', 'SOUND', 'LOOK']) tester.getRect(find.text(t)),
    ];
    for (final r in switches) {
      expect(r.width, switches.first.width);
      expect(r.left, switches.first.left);
    }
    for (final r in labels) {
      expect(r.left, labels.first.left);
    }
    final tiles = tester.widgetList<RetroChipButton>(
      find.byType(RetroChipButton),
    );
    for (final t in ['Day', 'Night', 'On', 'Off', '1', '3']) {
      expect(
        tester
            .getSize(find.widgetWithText(RetroChipButton, t.toUpperCase()))
            .width,
        tester.getSize(find.widgetWithText(RetroChipButton, 'NIGHT')).width,
      );
    }
    expect(tiles.length, greaterThan(6));
    for (final r in switches) {
      expect(r.height, greaterThanOrEqualTo(44));
    }
  });
}

void _largeText() {
  testWidgets('at 2× text every row still fits inside the menu card', (
    tester,
  ) async {
    await pumpScreen(tester, textScale: 2);
    await tester.tap(chip('Settings'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final card = tester.getRect(find.byType(SettingsMenu));
    final left = tester.getRect(find.byType(RetroChipSwitch<DrawCount>)).left;
    for (final type in [
      find.byType(RetroChipSwitch<bool>),
      find.byType(RetroChipSwitch<LookSetting>),
    ]) {
      expect(tester.getRect(type).left, left, reason: 'rows stay aligned');
    }
    for (final label in ['Look: night', 'Look: day', 'Sound on']) {
      final rect = tester.getRect(chip(label));
      expect(rect.left, greaterThanOrEqualTo(card.left));
      expect(rect.right, lessThanOrEqualTo(card.right));
      expect(rect.height, greaterThanOrEqualTo(44 * 0.5));
    }
  });
}
