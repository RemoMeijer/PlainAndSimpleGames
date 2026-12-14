import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/games/chess/cover.dart';
import 'package:plainsimplegames/l10n/app_localizations.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/cover_art.dart';

void main() {
  for (final (name, colors, face) in [
    ('light', RetroColors.light, const Color(0xFFDDD1EE)),
    ('night', RetroColors.night, const Color(0xFF332646)),
  ]) {
    testWidgets("chess's cover paints in $name", (tester) async {
      late CoverArt art;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(platformBrightness: colors.brightness),
          child: Localizations(
            locale: const Locale('en'),
            delegates: AppLocalizations.localizationsDelegates,
            child: Builder(
              builder: (context) {
                art = chessCover(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      // Lilac, provisional (look.md §17); the circle is Butter, as Minesweeper's.
      expect(art.face, face);
      expect(art.circle, colors.msCircle);
      expect(art.subtitle, 'Classic · 10 levels');
      expect(art.players, '1–2 players');
      art.drawing(
        Canvas(PictureRecorder()),
        const Rect.fromLTWH(0, 0, 196, 196),
      );
    });
  }
}
