import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
import '../../retro/printed_card.dart';
import '../../retro/shape.dart';
import '../../retro/type.dart';

/// Asks whether to leave the started game for a new deal (ARCHITECTURE.md §6: leaving a
/// started game that isn't over abandons it). True when the player chose to deal again.
/// [onPress] is the screen's press sound (see [overScreen]).
Future<bool> confirmAbandon(BuildContext context, {VoidCallback? onPress}) {
  final l10n = AppLocalizations.of(context);
  return _confirm(
    context,
    onPress: onPress,
    question: l10n.klondikeAbandonTitle,
    message: l10n.klondikeAbandonMessage,
    action: l10n.klondikeDealAgain,
  );
}

/// Asks whether to reset Solitaire's statistics. True when the player chose to reset them.
Future<bool> confirmResetStats(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return _confirm(
    context,
    question: l10n.klondikeResetTitle,
    message: l10n.klondikeResetMessage,
    action: l10n.klondikeReset,
  );
}

/// Shows [ConfirmCard] over the screen, as the stats panel shows itself; system back and a tap
/// outside answer no.
Future<bool> _confirm(
  BuildContext context, {
  required String question,
  required String message,
  required String action,
  VoidCallback? onPress,
}) async {
  final l10n = AppLocalizations.of(context);
  final over = overScreen(context, onPress: onPress);
  final answer = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: l10n.klondikeCancel,
    barrierColor: const Color(0x00000000),
    transitionDuration: const Duration(milliseconds: 160),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => over(
      ConfirmCard(
        question: question,
        message: message,
        action: action,
        onAnswer: (yes) => Navigator.pop(context, yes),
      ),
    ),
  );
  return answer ?? false;
}

/// Wraps a printed card shown over the screen from [opener] (a confirmation, the stats panel):
/// centred in the safe area, with a plain default text style (a dialog route sits outside the
/// screen's, and the app's fallback underlines text), and a press sound for its chips (§10.6),
/// which the route can't reach on its own: [onPress], or else the [RetroPressSound] above
/// [opener].
Widget Function(Widget card) overScreen(
  BuildContext opener, {
  VoidCallback? onPress,
}) {
  final press =
      onPress ??
      opener.getInheritedWidgetOfExactType<RetroPressSound>()?.onPress;
  return (card) {
    final placed = DefaultTextStyle(
      style: const TextStyle(),
      child: SafeArea(child: Center(child: card)),
    );
    return press == null
        ? placed
        : RetroPressSound(onPress: press, child: placed);
  };
}

/// A question on the printed card of the win card and the stats panel (docs/look.md §8.8): the
/// game's name as a caption, the [question], a line of [message], and two chips: Cancel, and
/// [action] as the accent chip.
class ConfirmCard extends StatelessWidget {
  const ConfirmCard({
    required this.question,
    required this.message,
    required this.action,
    required this.onAnswer,
    super.key,
  });

  final String question;
  final String message;
  final String action;
  final ValueChanged<bool> onAnswer;

  static const width = 280.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: question,
      child: CustomPaint(
        painter: PrintedCardPainter(colors, radius: RetroShape.radiusLid + 2),
        child: SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.klondikeTitle.toUpperCase(),
                  style: RetroType.winCaption.copyWith(
                    color: colors.ink.withValues(alpha: 0.55),
                  ),
                ),
                const SizedBox(height: 12),
                // Scrolls when large text needs more room than the screen has.
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Text(
                          question,
                          textAlign: TextAlign.center,
                          style: RetroType.confirmQuestion.copyWith(
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: RetroType.body.copyWith(color: colors.ink),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    RetroChipButton(
                      semanticLabel: l10n.klondikeCancel,
                      label: l10n.klondikeCancel,
                      onPressed: () => onAnswer(false),
                    ),
                    RetroChipButton(
                      semanticLabel: action,
                      label: action,
                      accent: true,
                      onPressed: () => onAnswer(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
