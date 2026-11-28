import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// The home screen. For now it only shows that the app starts; the list of
/// games arrives with the registry in M1 (PLAN §4.4).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: Center(child: Text(l10n.homeNoGames))),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                l10n.homePromise,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
