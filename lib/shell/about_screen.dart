import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../retro/background.dart';
import '../retro/chip_button.dart';
import '../retro/colors.dart';
import '../retro/printed_card.dart';
import '../retro/shape.dart';
import '../retro/system_bars.dart';
import '../retro/type.dart';

/// The about page: what the app promises, its licence and where its source lives. A printed
/// card on the home screen's background; it scrolls when the text is large. System back and the
/// Close chip leave it.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _cardWidth = 320.0;

  /// The source address, shown as plain text: the app opens no addresses (ARCHITECTURE.md R3).
  static const sourceUrl = 'https://github.com/RemoMeijer/PlainAndSimpleGames';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final caption = RetroType.winCaption.copyWith(
      color: colors.ink.withValues(alpha: 0.55),
    );
    // Sentences are not spaced capitals (look.md §5): the chip label's weight and size, with
    // no tracking, in the card's ink.
    final body = RetroType.chipLabel.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      height: 1.4,
      color: colors.ink,
    );

    Widget section(String heading, Widget content) => Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(heading.toUpperCase(), style: caption),
          const SizedBox(height: 6),
          content,
        ],
      ),
    );

    return RetroSystemBars(
      child: CustomPaint(
        painter: BackgroundPainter.home(colors),
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            child: Center(
              child: CustomPaint(
                painter: PrintedCardPainter(
                  colors,
                  radius: RetroShape.radiusLid + 2,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _cardWidth),
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            l10n.shellAppTitle.toUpperCase(),
                            style: RetroType.screenTitle.copyWith(
                              color: colors.ink,
                            ),
                          ),
                        ),
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                section(
                                  l10n.shellAboutPrivacyHeading,
                                  Text(l10n.shellAboutPrivacy, style: body),
                                ),
                                section(
                                  l10n.shellAboutLicenceHeading,
                                  Text(l10n.shellAboutLicence, style: body),
                                ),
                                section(
                                  l10n.shellAboutSourceHeading,
                                  // Plain text to select and copy: the app has no networking and
                                  // opens no links (ARCHITECTURE.md R3).
                                  SelectableText(
                                    AboutScreen.sourceUrl,
                                    style: body,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 12,
                          runSpacing: 14,
                          children: [
                            RetroChipButton(
                              semanticLabel: l10n.shellAboutLicences,
                              label: l10n.shellAboutLicences,
                              onPressed: () => showLicensePage(
                                context: context,
                                applicationName: l10n.shellAppTitle,
                              ),
                            ),
                            RetroChipButton(
                              semanticLabel: l10n.shellAboutClose,
                              label: l10n.shellAboutClose,
                              accent: true,
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
