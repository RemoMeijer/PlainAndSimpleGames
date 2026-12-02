import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Asks whether to leave the started game for a new deal (ARCHITECTURE.md §6: leaving a
/// started game that isn't over abandons it). True when the player chose to deal again.
Future<bool> confirmAbandon(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final cancel = MaterialLocalizations.of(context).cancelButtonLabel;
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.klondikeAbandonTitle),
      content: Text(l10n.klondikeAbandonMessage),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.klondikeDealAgain),
        ),
      ],
    ),
  );
  return answer ?? false;
}
