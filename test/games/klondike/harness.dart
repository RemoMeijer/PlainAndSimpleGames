import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/klondike/board.dart';
import 'package:plainsimplegames/games/klondike/input.dart';
import 'package:plainsimplegames/games/klondike/layout.dart';
import 'package:plainsimplegames/games/klondike/screen.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames/session/stats.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../platform/fake_sound.dart';

/// Shared by the Klondike screen tests: a screen on a known deal, card names, and where
/// `layout()` puts things on screen.

const rules = KlondikeRules();

/// The card named like `7h` or `Ks`: rank `A23456789TJQK`, then suit `cdhs`.
int card(String name) =>
    'cdhs'.indexOf(name[1]) * 13 + 'A23456789TJQK'.indexOf(name[0]);

/// `move(from, to, count)` of docs/games/klondike.md §5.
KlondikeMove move(int from, int to, [int count = 1]) =>
    KlondikeMove.move(from: from, to: to, count: count);

/// The state after playing [moves] from [state], built without the screen.
KlondikeState played(KlondikeState state, List<KlondikeMove> moves) =>
    moves.fold(state, rules.apply);

/// The start of deal [seed] with [draw].
KlondikeState dealt(int seed, [DrawCount draw = DrawCount.one]) {
  final options = KlondikeOptions(draw: draw);
  return rules.start(options, rules.deal(options, seed));
}

/// Klondike with other options, or starting every game from [startState]: a board a real
/// deal would take many moves to reach, played through the real controller and moves.
///
/// Not const: the analyzer of the pinned SDK wrongly reports that a constant whose type
/// arguments include an extension type throws (see `GameEntry`).
final class TestRules
    implements
        Rules<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove> {
  TestRules({this.draw = DrawCount.one, this.startState});

  final DrawCount draw;
  final KlondikeState? startState;

  @override
  KlondikeOptions get defaultOptions => KlondikeOptions(draw: draw);

  @override
  KlondikeState start(KlondikeOptions o, KlondikeDeal deal) =>
      startState ?? rules.start(o, deal);

  @override
  String get id => rules.id;
  @override
  int get rulesVersion => rules.rulesVersion;
  @override
  Object? encodeOptions(KlondikeOptions o) => rules.encodeOptions(o);
  @override
  KlondikeOptions decodeOptions(Object? json) => rules.decodeOptions(json);
  @override
  String statsKey(KlondikeOptions o) => rules.statsKey(o);
  @override
  KlondikeDeal deal(KlondikeOptions o, int seed) => rules.deal(o, seed);
  @override
  Object? encodeDeal(KlondikeDeal d) => rules.encodeDeal(d);
  @override
  KlondikeDeal decodeDeal(Object? json) => rules.decodeDeal(json);
  @override
  int encodeMove(KlondikeMove m) => rules.encodeMove(m);
  @override
  KlondikeMove? decodeMove(int code) => rules.decodeMove(code);
  @override
  bool isLegal(KlondikeState s, KlondikeMove m) => rules.isLegal(s, m);
  @override
  KlondikeState apply(KlondikeState s, KlondikeMove m) => rules.apply(s, m);
  @override
  Outcome outcome(KlondikeState s) => rules.outcome(s);
  @override
  int hash(KlondikeState s) => rules.hash(s);
}

/// One card short of a win: every foundation holds ace to jack, and the queens and kings lie
/// in four columns. Tapping Q♦ sends it up, and the finish then takes the other seven, so one
/// tap plays a group of eight steps that ends the game.
final KlondikeState nearWon = KlondikeState(
  piles: [
    const [],
    const [],
    for (var suit = 0; suit < 4; suit++)
      List.unmodifiable([
        for (var rank = 0; rank < 11; rank++) suit * 13 + rank,
      ]),
    List.unmodifiable([card('Kc'), card('Qd')]),
    List.unmodifiable([card('Kd'), card('Qc')]),
    List.unmodifiable([card('Kh'), card('Qs')]),
    List.unmodifiable([card('Ks'), card('Qh')]),
    const [],
    const [],
    const [],
  ],
  down: List.filled(columnCount, 0),
  draw: DrawCount.one,
  recycles: 0,
  fan: 0,
  moves: 0,
);

/// After a tap on Q♦ of [nearWon], plays the finish until its last card has landed: the frame
/// the cascade starts in, before it has moved (docs/look.md §9).
Future<void> pumpFinish(WidgetTester tester) async {
  await tester.pump();
  // Q♦ lands at 190 ms; the last of the seven after it sets off 6 × 60 ms later.
  await tester.pump(const Duration(milliseconds: 190 + 360 + 190 + 1));
}

/// A storage folder of the test's own, deleted after it.
AppStorage tempStorage() {
  final storage = AppStorage(
    Directory.systemTemp.createTempSync('klondike_screen'),
  );
  addTearDown(() => storage.directory.deleteSync(recursive: true));
  return storage;
}

/// The settings stored in [storage], read as the app reads them at start.
Future<SettingsController> loadSettings(
  WidgetTester tester,
  AppStorage storage,
) async => (await tester.runAsync(() => SettingsController.load(storage)))!;

/// Shows a Klondike screen on a phone-sized view ([screen] and its [padding], in logical
/// pixels) and returns its controller, whose games are dealt from [seeds] in order, each with
/// the options [settings] hold when it is dealt, as `SessionHost` deals them. The screen's
/// sounds go to [sound]. With [overHome] the screen is pushed over a stand-in home screen that
/// shows [homeText], as the shell opens it. [played] is played before the screen opens, as in
/// a resumed game. Unless [settle] is false, it returns once the opening deal is over.
Future<KlondikeController> pumpScreen(
  WidgetTester tester, {
  SettingsController? settings,
  StatsController? stats,
  FakeSound? sound,
  List<int> seeds = const [6, 7],
  Rules<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove>? rules,
  bool reduceMotion = false,
  bool overHome = false,
  Brightness brightness = Brightness.light,
  Size screen = const Size(360, 780),
  EdgeInsets padding = EdgeInsets.zero,
  double textScale = 1,
  List<KlondikeMove> played = const [],
  bool settle = true,
}) async {
  tester.view
    ..physicalSize = screen * 3
    ..devicePixelRatio = 3
    ..padding = FakeViewPadding(
      left: padding.left * 3,
      top: padding.top * 3,
      right: padding.right * 3,
      bottom: padding.bottom * 3,
    );
  addTearDown(tester.view.reset);
  final next = seeds.iterator;
  final theRules = rules ?? TestRules();
  final theSettings = settings ?? await loadSettings(tester, tempStorage());
  final effects = SoundEffects(theSettings, sound ?? FakeSound());
  final controller = SessionController(
    theRules,
    newSeed: (_, _) => (next..moveNext()).current,
    newOptions: () => theSettings.optionsFor(theRules),
    stats: stats,
  );
  addTearDown(controller.dispose);
  if (played.isNotEmpty) controller.play(played);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          platformBrightness: brightness,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: overHome
          ? const Text(homeText)
          : KlondikeScreen(controller, theSettings, effects),
    ),
  );
  if (overHome) {
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute<void>(
              builder: (_) => KlondikeScreen(controller, theSettings, effects),
            ),
          ),
    );
    await tester.pumpAndSettle();
  }
  if (settle) await tester.pumpAndSettle();
  return controller;
}

/// What the stand-in home screen of [pumpScreen] shows.
const homeText = 'home';

/// Where [card] is drawn now.
Rect shownRect(WidgetTester tester, int card) =>
    tester.getRect(find.byKey(ValueKey(card)));

/// Where `layout()` puts the cards and slots of [state] on the board as shown, in screen
/// coordinates, with the board's deck side, the top it keeps for the title bar and its rails.
({Map<int, Rect> cards, List<Rect> slots}) boardLayout(
  WidgetTester tester,
  KlondikeState state,
) {
  final finder = find.byType(KlondikeBoard);
  final board = tester.getRect(finder);
  final widget = tester.widget<KlondikeBoard>(finder);
  final l = layout(
    state,
    board.size,
    deck: widget.deck,
    top: widget.top,
    bottom: widget.bottom,
    rail: widget.rail,
  );
  final origin = board.topLeft;
  return (
    cards: {
      for (final MapEntry(:key, :value) in l.cards.entries)
        key: value.rect.shift(origin),
    },
    slots: [for (final slot in l.slots) slot.shift(origin)],
  );
}

/// Where `layout()` puts [card] for [state], in screen coordinates.
Rect layoutRect(WidgetTester tester, KlondikeState state, int card) =>
    boardLayout(tester, state).cards[card]!;

/// Taps [card] in its strip that no other card covers.
Future<void> tapCard(WidgetTester tester, int card) {
  final rect = shownRect(tester, card);
  return tester.tapAt(rect.topCenter + Offset(0, rect.height * 0.05));
}

/// Taps the middle of [pile]'s slot: the stock's top card, or the empty stock.
Future<void> tapSlot(WidgetTester tester, KlondikeState state, int pile) =>
    tester.tapAt(boardLayout(tester, state).slots[pile].center);

/// Whether [card] has a tap handler.
bool hasTapHandler(WidgetTester tester, int card) =>
    isBuilt(card) &&
    tester
            .widget<GestureDetector>(
              find.descendant(
                of: find.byKey(ValueKey(card)),
                matching: find.byType(GestureDetector),
              ),
            )
            .onTap !=
        null;

/// The chip a screen reader calls [label].
Finder chip(String label) => find.byWidgetPredicate(
  (widget) => widget is RetroChipButton && widget.semanticLabel == label,
);

/// Whether the chip called [label] can be pressed.
bool isEnabled(WidgetTester tester, String label) =>
    tester.widget<RetroChipButton>(chip(label)).onPressed != null;

/// Whether [card] is on the board: one right under the next card of its pile isn't built.
bool isBuilt(int card) => find.byKey(ValueKey(card)).evaluate().isNotEmpty;

/// The semantics node of [card].
SemanticsNode semanticsOf(WidgetTester tester, int card) => tester.getSemantics(
  find.descendant(
    of: find.byKey(ValueKey(card)),
    matching: find.byType(GestureDetector),
  ),
);

/// Expects every card of [state] to be drawn exactly where `layout()` puts it, or left out
/// because the next card of its pile lies right on top of it (look.md §4.2).
void expectAllInPlace(WidgetTester tester, KlondikeState state) {
  final places = boardLayout(tester, state).cards;
  for (final MapEntry(key: card, value: rect) in places.entries) {
    if (!isBuilt(card)) {
      final (:pile, :index) = locate(state, card)!;
      final cards = state.piles[pile];
      expect(
        index < cards.length - 1 && places[cards[index + 1]] == rect,
        isTrue,
        reason: 'card $card is left out, but nothing lies right on it',
      );
      continue;
    }
    expect(
      shownRect(tester, card),
      rectMoreOrLessEquals(rect, epsilon: 1e-6),
      reason: 'card $card',
    );
  }
}

/// A hand-built state: [piles] by pile number, cards by name separated by spaces, bottom →
/// top; [down] by pile number. Missing piles are empty, missing down counts 0.
KlondikeState board({
  Map<int, String> piles = const {},
  Map<int, int> down = const {},
}) => KlondikeState(
  piles: [
    for (var p = 0; p < pileCount; p++)
      List.unmodifiable([
        for (final name in (piles[p] ?? '').split(' '))
          if (name.isNotEmpty) card(name),
      ]),
  ],
  down: [for (var p = firstColumnPile; p < pileCount; p++) down[p] ?? 0],
  draw: DrawCount.one,
  recycles: 0,
  fan: 0,
  moves: 0,
);
