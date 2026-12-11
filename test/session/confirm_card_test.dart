import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/session/confirm_card.dart';

/// Pumps a screen with nothing on it and asks [ask] over it.
Future<void> _ask(
  WidgetTester tester,
  Future<bool> Function(BuildContext context) ask,
) async {
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    ),
  );
  unawaited(ask(context));
  await tester.pumpAndSettle();
}

String _message(WidgetTester tester) =>
    tester.widget<ConfirmCard>(find.byType(ConfirmCard)).message;

void main() {
  // A game the stats don't count (chess between two players, docs/games/chess.md §12) is asked
  // the same question, without the sentence that would not be true for it.
  for (final (name, confirm, counted, uncounted) in [
    (
      'New game',
      confirmAbandon,
      'This game isn\'t finished. It will count as lost.',
      'This game isn\'t finished.',
    ),
    (
      'changed settings',
      confirmOptionsNow,
      'This game isn\'t finished. It will count as lost. Or keep playing: the new settings '
          'start with your next game.',
      'This game isn\'t finished. Or keep playing: the new settings start with your next '
          'game.',
    ),
  ]) {
    testWidgets('$name: a counted game is said to count as lost', (
      tester,
    ) async {
      await _ask(
        tester,
        (context) => confirm(context, title: 'Game', action: 'New game'),
      );
      expect(_message(tester), counted);
      expect(find.text(counted), findsOneWidget);
    });

    testWidgets('$name: a game the stats don\'t count is not said to', (
      tester,
    ) async {
      await _ask(
        tester,
        (context) =>
            confirm(context, title: 'Game', action: 'New game', counted: false),
      );
      expect(_message(tester), uncounted);
      expect(find.text(uncounted), findsOneWidget);
      expect(find.textContaining('count as lost'), findsNothing);
    });
  }
}
