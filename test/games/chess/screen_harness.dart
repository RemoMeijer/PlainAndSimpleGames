import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/games/chess/board.dart';
import 'package:plainsimplegames/games/chess/computer.dart';
import 'package:plainsimplegames/games/chess/layout.dart';
import 'package:plainsimplegames/games/chess/screen.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/retro/chip_button.dart';
import 'package:plainsimplegames/session/opponent.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/session/settings.dart';
import 'package:plainsimplegames/session/sound_effects.dart';
import 'package:plainsimplegames/shell/large_screen_scale.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import '../../platform/fake_sound.dart';

typedef BotOpponent = Opponent<ChessOptions, ChessDeal, ChessState, ChessMove>;

/// The chess screen on fixed deals (seed 0, then 1, 2, …), as the tests drive it.
final class ChessHarness {
  ChessHarness._(this.game, this.settings, this.sound);

  final ChessController game;
  final SettingsController settings;
  final FakeSound sound;

  /// The board as the screen shows it now.
  ChessBoard board(WidgetTester tester) =>
      tester.widget<ChessBoard>(find.byType(ChessBoard));
}

const twoPlayers = ChessOptions(
  opponent: ChessOpponent.two,
  level: 3,
  side: ChessSidePick.white,
);

ChessMove move(String from, String to) =>
    ChessMove(squareNamed(from), squareNamed(to));

Finder chip(String label) => find.byWidgetPredicate(
  (w) => w is RetroChipButton && w.semanticLabel == label,
);

/// Shows the chess screen with new games dealt with [options] (the default ones when null)
/// against [opponent] (the registry's when null). The system keeps [gestures] wide zones at the
/// sides for its own swipes.
Future<ChessHarness> pumpChess(
  WidgetTester tester, {
  Size screen = const Size(390, 844),
  EdgeInsets padding = EdgeInsets.zero,
  double gestures = 0,
  double textScale = 1,
  ChessOptions? options,
  BotOpponent? opponent,
}) async {
  tester.view
    ..physicalSize = screen
    ..devicePixelRatio = 1
    ..padding = FakeViewPadding(
      left: padding.left,
      top: padding.top,
      right: padding.right,
      bottom: padding.bottom,
    )
    ..systemGestureInsets = FakeViewPadding(left: gestures, right: gestures);
  addTearDown(tester.view.reset);
  final storage = AppStorage(Directory.systemTemp.createTempSync('chess'));
  addTearDown(() => storage.directory.deleteSync(recursive: true));
  final settings = (await tester.runAsync(
    () => SettingsController.load(storage),
  ))!;
  const rules = ChessRules();
  if (options != null) settings.setOptions(rules, options);
  final controller = SessionController(
    rules,
    newSeed: (options, previous) => previous == null ? 0 : previous + 1,
    newOptions: () => settings.optionsFor(rules),
    opponent: opponent ?? chessOpponent,
  );
  addTearDown(controller.dispose);
  final h = ChessHarness._(controller, settings, FakeSound());
  await showScreen(tester, h, textScale: textScale);
  return h;
}

/// Shows a new screen on [h]'s game, as when the player comes back to a saved one.
Future<void> showScreen(
  WidgetTester tester,
  ChessHarness h, {
  double textScale = 1,
}) => tester.pumpWidget(
  MaterialApp(
    // A new screen, not the old one rebuilt.
    key: UniqueKey(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      // As the app does (lib/app.dart): tablets draw it bigger.
      child: LargeScreenScale(child: child!),
    ),
    home: ChessScreen(h.game, h.settings, SoundEffects(h.settings, h.sound)),
  ),
);

/// Taps [square] on the board as the screen shows it, turned or not.
Future<void> tapSquare(WidgetTester tester, String square) async {
  final board = tester.widget<ChessBoard>(find.byType(ChessBoard));
  final rect = tester.getRect(find.byType(ChessBoard));
  final g = ChessBoardGeometry(rect.shortestSide, flipped: board.flipped);
  await tester.tapAt(rect.topLeft + g.squareRect(squareNamed(square)).center);
  await tester.pump();
}

/// Plays [from]–[to] by tapping the piece, then its square, and lets the slide end.
Future<void> playByTaps(WidgetTester tester, String from, String to) async {
  await tapSquare(tester, from);
  await tapSquare(tester, to);
  await tester.pumpAndSettle();
}

/// Lets the bot's isolate run until [arrived] says its move came back. Only then does its
/// pace start counting in the test's own time.
Future<void> untilBotAnswers(
  WidgetTester tester,
  bool Function() arrived,
) async {
  for (var i = 0; i < 500 && !arrived(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  expect(arrived(), isTrue, reason: "the bot's search never came back");
}
