import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/klondike/cover.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/retro/cover_art.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';

void main() {
  testWidgets('the subtitle names the draw count new games get', (
    tester,
  ) async {
    late CoverArt one;
    late CoverArt three;
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('en'),
        delegates: AppLocalizations.localizationsDelegates,
        child: Builder(
          builder: (context) {
            one = klondikeCover(
              context,
              const KlondikeOptions(draw: DrawCount.one),
            );
            three = klondikeCover(
              context,
              const KlondikeOptions(draw: DrawCount.three),
            );
            return const SizedBox();
          },
        ),
      ),
    );
    expect(one.subtitle, 'Klondike · Draw one');
    expect(three.subtitle, 'Klondike · Draw three');
  });
}
