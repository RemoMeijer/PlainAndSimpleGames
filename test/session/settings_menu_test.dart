import 'dart:async';
import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/retro/chip_switch.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/settings_menu.dart';
import 'package:plainsimplegames/shell/large_screen_scale.dart';

import 'real_io.dart';

// The menu of docs/look.md §8.6 for any game: a made-up game with one screen preference,
// Speed, stored as a game stores its own (see `PrefsCodec`).

const _ms = Duration(milliseconds: 1);

enum _Speed { slow, quick }

final class _SpeedCodec implements PrefsCodec<_Speed> {
  const _SpeedCodec();

  @override
  String get gameId => 'test';

  @override
  _Speed get defaults => _Speed.slow;

  @override
  _Speed decode(Object? json) => _Speed.values.asNameMap()[json] ?? _Speed.slow;

  @override
  Object? encode(_Speed prefs) => prefs.name;
}

const _codec = _SpeedCodec();

/// The made-up game's row; its second chip reads [quick].
List<SettingsRow<Object?>> _speedRow(
  SettingsController settings,
  String quick,
) => [
  SettingsRow<_Speed>(
    label: 'Speed',
    value: settings.prefsFor(_codec),
    choices: [
      (value: _Speed.slow, label: 'Slow', semanticLabel: 'Slow cards'),
      (value: _Speed.quick, label: quick, semanticLabel: 'Quick cards'),
    ],
    onChanged: (speed) => settings.setPrefs(_codec, speed),
  ),
];

/// A row of three choices, like chess's Your side.
final _sideRow = SettingsRow<int>(
  label: 'Your side',
  value: 0,
  choices: const [
    (value: 0, label: 'White', semanticLabel: 'Play White'),
    (value: 1, label: 'Black', semanticLabel: 'Play Black'),
    (value: 2, label: 'Random', semanticLabel: 'Play either side'),
  ],
  onChanged: (_) {},
);

final _paceRow = SettingsRow<int>.button(
  label: 'Pace',
  buttonText: 'Steady',
  buttonSemantics: 'Choose a pace',
  onOpen: () {},
  value: 0,
);

/// The storage folder of the test's settings, deleted after it.
late AppStorage _storage;

/// Shows a screen of [view] size with the settings chip [inset] in at its top right (or left),
/// over a table that counts the taps that reach it in [tableTaps], and returns the settings it
/// changes. Pressing a chip counts in [presses]. With [overHome] the screen is pushed over a
/// stand-in home screen that shows "home".
Future<SettingsController> _pump(
  WidgetTester tester, {
  bool gameRows = true,
  String quick = 'Quick',
  bool sideRow = false,
  double inset = 14,
  bool alignRight = true,
  double textScale = 1,
  bool reduceMotion = false,
  bool overHome = false,
  Size view = const Size(360, 780),
  List<int>? presses,
  List<int>? tableTaps,
}) async {
  tester.view
    ..physicalSize = view * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final storage = _storage = AppStorage(
    Directory.systemTemp.createTempSync('settings_menu'),
  );
  addTearDown(() => storage.directory.deleteSync(recursive: true));
  final settings = (await tester.runAsync(
    () => SettingsController.load(storage),
  ))!;
  final screen = RetroPressSound(
    onPress: () => presses?.add(1),
    child: Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => tableTaps?.add(1),
          ),
        ),
        Positioned(
          top: 20,
          left: alignRight ? null : inset,
          right: alignRight ? inset : null,
          child: SettingsButton(
            settings: settings,
            gameRows: (_) => [
              if (gameRows) ..._speedRow(settings, quick),
              if (sideRow) ...[_sideRow, _paceRow],
            ],
            alignRight: alignRight,
          ),
        ),
      ],
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(textScale),
        ),
        // As the app does (lib/app.dart): tablets draw it bigger.
        child: LargeScreenScale(child: child!),
      ),
      home: overHome ? const Text('home') : screen,
    ),
  );
  if (overHome) {
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(MaterialPageRoute<void>(builder: (_) => screen)),
    );
    await tester.pumpAndSettle();
  }
  return settings;
}

Finder _chip(String label) => find.byWidgetPredicate(
  (widget) => widget is RetroChipButton && widget.semanticLabel == label,
);

Finder get _menu => find.byType(SettingsMenu);

/// The menu's opacity right now.
double _opacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: _menu, matching: find.byType(Opacity)).first,
    )
    .opacity;

/// The width of the chip that reads [label].
double _tileWidth(WidgetTester tester, String label) => tester
    .getSize(find.widgetWithText(RetroChipButton, label.toUpperCase()))
    .width;

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_chip('Settings'));
  await tester.pumpAndSettle();
}

/// The thin line between the game's rows and the app-wide ones.
Finder get _line => find.descendant(
  of: _menu,
  matching: find.byWidgetPredicate(
    (w) => w is ColoredBox && w.color == RetroColors.light.paperEdge,
  ),
);

void main() {
  // The real font, so labels take the room they take on a phone (the test font is wider, and
  // would stack every row at any size).
  setUpAll(() async {
    final font = File('assets/fonts/Nunito-Latin.ttf').readAsBytesSync();
    await (FontLoader(
      'Nunito',
    )..addFont(Future.value(ByteData.sublistView(font)))).load();
  });

  testWidgets(
    'it opens under the chip in 160 ms, right-aligned, and closes the '
    'same way when the chip is tapped again',
    (tester) async {
      await _pump(tester);
      final settings = tester.getRect(_chip('Settings'));
      expect(_menu, findsNothing);

      await tester.tap(_chip('Settings'));
      await tester.pump();
      await tester.pump(_ms * 80);
      expect(_opacity(tester), inExclusiveRange(0, 1));
      await tester.pump(_ms * 81);
      expect(_opacity(tester), 1);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
      final card = tester.getRect(_menu);
      expect(card.width, 270);
      expect(card.right, settings.right);
      expect(card.top, settings.bottom + SettingsButton.drop);

      // The chip lies under the menu's outside, which closes the menu the same way.
      await tester.tap(_chip('Settings'), warnIfMissed: false);
      await tester.pump();
      await tester.pump(_ms * 80);
      expect(_opacity(tester), inExclusiveRange(0, 1));
      await tester.pump(_ms * 81);
      expect(_menu, findsNothing);
      expect(SchedulerBinding.instance.transientCallbackCount, 0);
    },
  );

  testWidgets('not right-aligned, it lies left-aligned under the chip', (
    tester,
  ) async {
    await _pump(tester, alignRight: false);
    await _open(tester);
    expect(tester.getRect(_menu).left, tester.getRect(_chip('Settings')).left);
  });

  testWidgets('with reduced motion it opens and closes at once', (
    tester,
  ) async {
    await _pump(tester, reduceMotion: true);
    await tester.tap(_chip('Settings'));
    await tester.pump();
    expect(_opacity(tester), 1);
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
    await tester.tap(_chip('Settings'), warnIfMissed: false);
    await tester.pump();
    expect(_menu, findsNothing);
  });

  testWidgets('a tap outside it closes it and reaches nothing else', (
    tester,
  ) async {
    final taps = <int>[];
    await _pump(tester, tableTaps: taps);
    await _open(tester);
    await tester.tapAt(const Offset(30, 700));
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(taps, isEmpty);

    await tester.tapAt(const Offset(30, 700));
    expect(taps, hasLength(1));
  });

  testWidgets('system back closes an open menu first, then leaves the screen', (
    tester,
  ) async {
    await _pump(tester, overHome: true);
    await _open(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_menu, findsNothing);
    expect(find.text('home'), findsNothing, reason: 'still on the screen');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('the game rows come first, a line, then Sound and Look', (
    tester,
  ) async {
    await _pump(tester);
    await _open(tester);
    final tops = [
      for (final label in ['SPEED', 'SOUND', 'LOOK'])
        tester.getRect(find.text(label)).top,
    ];
    final line = tester.getRect(_line);
    expect(line.height, 1);
    expect(tops[0], lessThan(line.top));
    expect(line.bottom, lessThan(tops[1]));
    expect(tops[1], lessThan(tops[2]));
  });

  testWidgets('without game rows there is no line', (tester) async {
    await _pump(tester, gameRows: false);
    await _open(tester);
    expect(_line, findsNothing);
    expect(find.text('SOUND'), findsOneWidget);
    expect(find.text('LOOK'), findsOneWidget);
  });

  testWidgets('every tile of every row is as wide, so the switches match; '
      'labels and switches line up in two columns', (tester) async {
    await _pump(tester);
    await _open(tester);
    final switches = [
      tester.getRect(find.byType(RetroChipSwitch<_Speed>)),
      tester.getRect(find.byType(RetroChipSwitch<bool>)),
      tester.getRect(find.byType(RetroChipSwitch<LookSetting>)),
    ];
    final labels = [
      for (final t in ['SPEED', 'SOUND', 'LOOK']) tester.getRect(find.text(t)),
    ];
    for (final (i, r) in switches.indexed) {
      expect(r.width, switches.first.width);
      expect(r.left, switches.first.left);
      expect(r.height, greaterThanOrEqualTo(44));
      expect(labels[i].left, labels.first.left);
      expect(labels[i].right, lessThanOrEqualTo(r.left));
      expect(labels[i].center.dy, inExclusiveRange(r.top, r.bottom));
    }
    final tile = _tileWidth(tester, 'Quick');
    for (final t in ['Slow', 'On', 'Off', 'Day', 'Night']) {
      expect(_tileWidth(tester, t), tile, reason: t);
    }
  });

  testWidgets('a label too wide for the second column stacks every row, each '
      'switch as wide as the card', (tester) async {
    await _pump(tester, quick: 'Quickest of all');
    await _open(tester);
    final card = tester.getRect(_menu);
    expect(card.width, 270);
    for (final row in [
      find.byType(RetroChipSwitch<_Speed>),
      find.byType(RetroChipSwitch<bool>),
      find.byType(RetroChipSwitch<LookSetting>),
    ]) {
      final rect = tester.getRect(row);
      expect(rect.left, moreOrLessEquals(card.left + 16));
      expect(rect.right, moreOrLessEquals(card.right - 16));
    }
  });

  for (final width in [360.0, 411.0]) {
    for (final alignRight in [true, false]) {
      testWidgets(
        'three choices beside a wide label, the chip 44 pt in for the gesture '
        'zones: one block, evenly placed, nothing shrunk '
        '(${width.toInt()} pt, right: $alignRight)',
        (tester) async {
          await _pump(
            tester,
            quick: '2 players',
            sideRow: true,
            inset: 44,
            alignRight: alignRight,
            view: Size(width, 780),
          );
          await _open(tester);
          // As far from both sides of the screen as the chip it hangs from.
          final card = tester.getRect(_menu);
          expect(card.left, moreOrLessEquals(44));
          expect(card.right, moreOrLessEquals(width - 44));
          // One block: every row starts and ends with the card's padding, at full size.
          for (final row in [
            find.byType(RetroChipSwitch<_Speed>),
            find.byType(RetroChipSwitch<int>),
            _chip('Choose a pace'),
            find.byType(RetroChipSwitch<bool>),
            find.byType(RetroChipSwitch<LookSetting>),
          ]) {
            final rect = tester.getRect(row);
            expect(rect.left, moreOrLessEquals(card.left + 16));
            expect(rect.right, moreOrLessEquals(card.right - 16));
          }
          final height = tester.getRect(find.text('SLOW')).height;
          for (final t in ['2 PLAYERS', 'RANDOM', 'STEADY']) {
            final label = tester.getRect(find.text(t));
            expect(label.height, moreOrLessEquals(height), reason: t);
          }
          for (final t in ['SPEED', 'YOUR SIDE', 'PACE', 'SOUND', 'LOOK']) {
            expect(
              tester.getRect(find.text(t)).left,
              card.left + 16,
              reason: t,
            );
          }
        },
      );
    }
  }

  for (final textScale in [1.0, 2.0]) {
    testWidgets('on a tablet, where the app is drawn bigger, it stays on the '
        'screen (${textScale}x text)', (tester) async {
      await _pump(
        tester,
        quick: '2 players',
        sideRow: true,
        inset: 38,
        textScale: textScale,
        view: const Size(600, 960),
      );
      await _open(tester);
      expect(tester.takeException(), isNull);
      final card = tester.getRect(_menu);
      final chip = tester.getRect(_chip('Settings'));
      expect(card.right, moreOrLessEquals(chip.right, epsilon: 1e-6));
      expect(card.left, greaterThanOrEqualTo(600 - chip.right - 1e-6));
      expect(card.bottom, lessThanOrEqualTo(960));
    });
  }

  testWidgets('a label lies closer to its own switch than to the row above', (
    tester,
  ) async {
    await _pump(tester, quick: '2 players', sideRow: true);
    await _open(tester);
    final label = tester.getRect(find.text('YOUR SIDE'));
    final above = tester.getRect(find.byType(RetroChipSwitch<_Speed>));
    final own = tester.getRect(find.byType(RetroChipSwitch<int>));
    expect(own.top - label.bottom, lessThan(label.top - above.bottom));
  });

  testWidgets(
    'at 2× text the rows stack, stay aligned and fit inside the card',
    (tester) async {
      await _pump(tester, textScale: 2);
      await _open(tester);
      expect(tester.takeException(), isNull);
      final card = tester.getRect(_menu);
      final left = tester.getRect(find.byType(RetroChipSwitch<_Speed>)).left;
      for (final type in [
        find.byType(RetroChipSwitch<bool>),
        find.byType(RetroChipSwitch<LookSetting>),
      ]) {
        expect(tester.getRect(type).left, left, reason: 'rows stay aligned');
      }
      expect(
        tester.getRect(find.byType(RetroChipSwitch<bool>)).top,
        greaterThan(tester.getRect(find.text('SOUND')).bottom),
        reason: 'stacked under its label',
      );
      for (final label in ['Quick cards', 'Look: night', 'Sound on']) {
        final rect = tester.getRect(_chip(label));
        expect(rect.left, greaterThanOrEqualTo(card.left));
        expect(rect.right, lessThanOrEqualTo(card.right));
        expect(rect.height, greaterThanOrEqualTo(44 * 0.5));
      }
    },
  );

  testWidgets('a menu taller than the room below the chip stays on the screen '
      'and scrolls', (tester) async {
    final settings = await _pump(tester, view: const Size(360, 220));
    await _open(tester);
    final card = tester.getRect(_menu);
    expect(card.top, tester.getRect(_chip('Settings')).bottom + 10);
    expect(card.bottom, 220 - 10);
    expect(tester.getRect(_chip('Look: night')).top, greaterThan(card.bottom));

    await tester.drag(find.text('SOUND'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(tester.getRect(_chip('Look: night')).bottom, lessThan(card.bottom));
    await tester.tap(_chip('Look: night'));
    await tester.pumpAndSettle();
    expect(settings.settings.look, LookSetting.night);
  });

  testWidgets('a change applies at once and is saved: a game row and Sound', (
    tester,
  ) async {
    final settings = await _pump(tester);
    await _open(tester);
    await tester.tap(_chip('Quick cards'));
    await tester.pumpAndSettle();
    expect(settings.prefsFor(_codec), _Speed.quick);
    expect(
      tester
          .widget<RetroChipSwitch<_Speed>>(find.byType(RetroChipSwitch<_Speed>))
          .value,
      _Speed.quick,
    );
    await tester.tap(_chip('Sound off'));
    await tester.pumpAndSettle();
    expect(settings.settings.sound, isFalse);
    expect(_menu, findsOneWidget, reason: 'no OK button: it stays open');

    final file = File('${_storage.directory.path}/settings.json');
    await pumpUntil(
      tester,
      () =>
          file.existsSync() &&
          file.readAsStringSync().contains('"sound":false'),
    );
    expect(file.readAsStringSync(), contains('"prefs":{"test":"quick"}'));
  });

  testWidgets('Look: Day or Night, and the lit one again goes back to Auto', (
    tester,
  ) async {
    final settings = await _pump(tester);
    await _open(tester);
    await tester.tap(_chip('Look: night'));
    await tester.pumpAndSettle();
    expect(settings.settings.look, LookSetting.night);
    await tester.tap(_chip('Look: day'));
    await tester.pumpAndSettle();
    expect(settings.settings.look, LookSetting.day);
    await tester.tap(_chip('Look: day'));
    await tester.pumpAndSettle();
    expect(settings.settings.look, LookSetting.auto);
  });

  testWidgets('the chip and each choice press with the press sound', (
    tester,
  ) async {
    final presses = <int>[];
    await _pump(tester, presses: presses);
    await _open(tester);
    await tester.tap(_chip('Quick cards'));
    await tester.pumpAndSettle();
    expect(presses, hasLength(2));
  });

  testWidgets('screen readers hear every chip, its state and the Look hint', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(
      tester.getSemantics(_chip('Settings')),
      isSemantics(label: 'Settings', isButton: true, hasTapAction: true),
    );
    await _open(tester);
    for (final (label, selected) in [
      ('Slow cards', true),
      ('Quick cards', false),
      ('Sound on', true),
      ('Sound off', false),
      ('Look: day', false),
      ('Look: night', false),
    ]) {
      expect(
        tester.getSemantics(_chip(label)),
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
    expect(
      tester.getSemantics(find.text('LOOK')),
      isSemantics(
        label: 'LOOK',
        hint: 'Tap the chosen one again to follow the system',
      ),
    );
    semantics.dispose();
  });
}
