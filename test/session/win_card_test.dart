import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/session/win_card.dart';

void main() {
  testWidgets(
    'the win card shows its figures 28 pt apart, and the game\'s words',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Center(
            child: WinCard(
              title: 'Game',
              headline: 'Done',
              figures: const [
                WinFigure(number: '1:04', label: 'Time'),
                WinFigure(number: '8', label: 'Moves'),
              ],
              againLabel: 'Again',
              onHome: () {},
              onAgain: () {},
            ),
          ),
        ),
      );
      Rect column(String text) => tester.getRect(
        find.ancestor(of: find.text(text), matching: find.byType(Column)).first,
      );
      expect(find.text('TIME'), findsOneWidget);
      expect(find.text('MOVES'), findsOneWidget);
      expect(find.text('GAME'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('AGAIN'), findsOneWidget);
      expect(find.text('HOME'), findsOneWidget);
      expect(column('8').left - column('1:04').right, 28);
      expect(column('8').top, column('1:04').top);
    },
  );

  testWidgets('clockText gives minutes and two-digit seconds', (tester) async {
    late AppLocalizations l10n;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) {
            l10n = AppLocalizations.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(clockText(l10n, 4000), '0:04');
    expect(clockText(l10n, 750999), '12:30');
  });
}
