import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import '../retro/chip_button.dart';
import '../retro/colors.dart';
import '../retro/printed_card.dart';
import '../retro/shape.dart';
import '../retro/type.dart';

/// Asks whether to leave the started game for a new deal (docs/ARCHITECTURE.md §6: leaving a
/// started game that isn't over abandons it). True when the player chose [action] (the game's
/// word for a new game). [title] is the game's name; [onPress] is the screen's press sound (see
/// [overScreen]). [counted] is false for a game the stats don't count (its stats key is null):
/// the question then doesn't say it will count as lost.
Future<bool> confirmAbandon(
  BuildContext context, {
  required String title,
  required String action,
  VoidCallback? onPress,
  bool counted = true,
}) {
  final l10n = AppLocalizations.of(context);
  return _confirm(
    context,
    onPress: onPress,
    title: title,
    question: l10n.sessionAbandonTitle,
    message: counted
        ? l10n.sessionAbandonMessage
        : l10n.sessionAbandonMessageUncounted,
    action: action,
  );
}

/// Asks whether the options the player just changed should start a new game now, while a game is
/// being played (it would count as lost, unless the game on the table is not [counted], as for
/// [confirmAbandon]). No keeps the game; the options still apply from the next one.
Future<bool> confirmOptionsNow(
  BuildContext context, {
  required String title,
  required String action,
  VoidCallback? onPress,
  bool counted = true,
}) {
  final l10n = AppLocalizations.of(context);
  return _confirm(
    context,
    onPress: onPress,
    title: title,
    question: l10n.sessionOptionsTitle,
    message: counted
        ? l10n.sessionOptionsMessage
        : l10n.sessionOptionsMessageUncounted,
    action: action,
  );
}

/// Shows [ConfirmCard] over the screen, as the stats panel shows itself; system back and a tap
/// outside answer no.
Future<bool> _confirm(
  BuildContext context, {
  required String title,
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
    barrierLabel: l10n.sessionCancel,
    barrierColor: const Color(0x00000000),
    transitionDuration: const Duration(milliseconds: 160),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => over(
      ConfirmCard(
        title: title,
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

/// A question asked from the table, on a printed card of its own like the win card's
/// (docs/look.md §8.8). A question asked from inside a card is asked on that card instead (see
/// [ConfirmQuestion]), so only one card lies over the table at a time.
class ConfirmCard extends StatelessWidget {
  const ConfirmCard({
    required this.title,
    required this.question,
    required this.message,
    required this.action,
    required this.onAnswer,
    this.room,
    super.key,
  });

  final String title;
  final String question;
  final String message;
  final String action;
  final ValueChanged<bool> onAnswer;

  /// See [ConfirmQuestion.room].
  final String? room;

  static const width = 280.0;

  @override
  Widget build(BuildContext context) => Semantics(
    scopesRoute: true,
    namesRoute: true,
    explicitChildNodes: true,
    label: question,
    child: CustomPaint(
      painter: PrintedCardPainter(
        RetroColors.of(context),
        radius: RetroShape.radiusLid + 2,
      ),
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: ConfirmQuestion(
            title: title,
            question: question,
            message: message,
            action: action,
            onAnswer: onAnswer,
            room: room,
          ),
        ),
      ),
    ),
  );
}

/// What a question shows, on whichever card asks it (§8.8): the game's [title] as a caption, the
/// [question], a line of [message], and two chips: Cancel, and [action] as the accent chip.
class ConfirmQuestion extends StatelessWidget {
  const ConfirmQuestion({
    required this.title,
    required this.question,
    required this.message,
    required this.action,
    required this.onAnswer,
    this.room,
    super.key,
  });

  final String title;
  final String question;
  final String message;
  final String action;
  final ValueChanged<bool> onAnswer;

  /// A longer [message] the card may show later: its room is kept from the start, so the card
  /// doesn't change size then (which would also cost a frame for its scroll view's semantics).
  final String? room;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    Widget body(String text) => Text(
      text,
      textAlign: TextAlign.center,
      style: RetroType.body.copyWith(color: colors.ink),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title.toUpperCase(),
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
                  style: RetroType.confirmQuestion.copyWith(color: colors.ink),
                ),
                const SizedBox(height: 8),
                Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    if (room case final room?)
                      Visibility.maintain(visible: false, child: body(room)),
                    body(message),
                  ],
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
              semanticLabel: l10n.sessionCancel,
              label: l10n.sessionCancel,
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
    );
  }
}
