import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/storage.dart';
import '../registry.dart' show GameEntry;
import '../registry.dart' as registry;

/// The home screen: the registry's games, each opening its screen (ARCHITECTURE.md §8).
///
/// The lists default to the registry's; [debugGames] is only used in debug builds. Both are
/// parameters so widget tests can pass fake entries.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.storage,
    this.games,
    this.debugGames,
  });

  /// Where the games are saved, passed on to each game it opens.
  final AppStorage storage;

  /// The games to list; the registry's [registry.games] when null.
  final List<GameEntry<Object?, Object?, Object?, Object?>>? games;

  /// Games still being built, listed after [games] and marked as in development; when null, the
  /// registry's [registry.debugGames] in debug builds and none otherwise.
  final List<GameEntry<Object?, Object?, Object?, Object?>>? debugGames;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final games = this.games ?? registry.games;
    final debugGames =
        this.debugGames ?? (kDebugMode ? registry.debugGames : const []);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.shellAppTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: games.isEmpty && debugGames.isEmpty
                  ? Center(child: Text(l10n.shellNoGames))
                  : ListView(
                      children: [
                        for (final entry in games)
                          _GameTile(
                            entry: entry,
                            storage: storage,
                            inDevelopment: false,
                          ),
                        for (final entry in debugGames)
                          _GameTile(
                            entry: entry,
                            storage: storage,
                            inDevelopment: true,
                          ),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                l10n.shellPromise,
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

class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.entry,
    required this.storage,
    required this.inDevelopment,
  });

  final GameEntry<Object?, Object?, Object?, Object?> entry;
  final AppStorage storage;
  final bool inDevelopment;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      title: Text(entry.title(l10n)),
      subtitle: inDevelopment ? Text(l10n.shellInDevelopment) : null,
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (context) => entry.open(storage)),
      ),
    );
  }
}
