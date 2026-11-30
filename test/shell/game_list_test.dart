import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/platform/storage.dart';
import 'package:plainsimplegames/registry.dart';
import 'package:plainsimplegames/session/session_controller.dart';
import 'package:plainsimplegames/shell/home_screen.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/rules.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../session/real_io.dart';

typedef _Controller =
    SessionController<
      KlondikeOptions,
      KlondikeDeal,
      KlondikeState,
      KlondikeMove
    >;

Widget _screen(_Controller controller) =>
    const Scaffold(body: Text('Fake game screen'));

List<GameEntry<Object?, Object?, Object?, Object?>> _entries(String title) => [
  GameEntry<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove>(
    const KlondikeRules(),
    _screen,
    title: (l10n) => title,
  ),
];

late AppStorage _storage;

Future<void> _pump(
  WidgetTester tester, {
  List<GameEntry<Object?, Object?, Object?, Object?>> games = const [],
  List<GameEntry<Object?, Object?, Object?, Object?>> debugGames = const [],
}) => tester.pumpWidget(
  MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: HomeScreen(storage: _storage, games: games, debugGames: debugGames),
  ),
);

void main() {
  setUp(() {
    _storage = AppStorage(
      Directory.systemTemp.createTempSync('game_list_test'),
    );
  });

  tearDown(() => _storage.directory.deleteSync(recursive: true));

  testWidgets('an empty registry shows the no-games text', (tester) async {
    await _pump(tester);
    expect(find.text('The first game is on its way.'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('a game is listed by its title', (tester) async {
    await _pump(tester, games: _entries('Fake Klondike'));
    expect(find.text('Fake Klondike'), findsOneWidget);
    expect(find.text('The first game is on its way.'), findsNothing);
    expect(find.text('In development'), findsNothing);
  });

  testWidgets('tapping a game opens its screen and back returns home', (
    tester,
  ) async {
    await _pump(tester, games: _entries('Fake Klondike'));
    await tester.tap(find.text('Fake Klondike'));
    await tester.pumpAndSettle();
    // The game opens once its save is read, and its new deal is saved.
    await pumpUntil(
      tester,
      () =>
          find.text('Fake game screen').evaluate().isNotEmpty &&
          File('${_storage.directory.path}/saves/klondike.json').existsSync(),
    );
    expect(find.byType(HomeScreen), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Fake game screen'), findsNothing);
    expect(find.text('Fake Klondike'), findsOneWidget);
  });

  testWidgets('debug games are listed and marked as in development', (
    tester,
  ) async {
    await _pump(tester, debugGames: _entries('Debug Klondike'));
    expect(find.text('Debug Klondike'), findsOneWidget);
    expect(find.text('In development'), findsOneWidget);
    expect(find.text('The first game is on its way.'), findsNothing);
  });
}
