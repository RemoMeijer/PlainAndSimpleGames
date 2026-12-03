/// The results under one game id and stats key: games [played], how many of them were [won],
/// and the fastest win in milliseconds ([bestMs]), null until a timed win.
typedef StatsEntry = ({int played, int won, int? bestMs});

const StatsEntry _none = (played: 0, won: 0, bestMs: null);

/// The counters of `stats.json` (docs/ARCHITECTURE.md §5–§7), per game id and per stats key
/// (`Rules.statsKey`). Immutable: [record] returns new stats.
///
/// A game is counted once, when it ends (§6): played and its result together, so the two can
/// never disagree. An abandoned game counts as played and lost.
final class Stats {
  const Stats() : _games = const {};

  Stats._(this._games);

  final Map<String, Map<String, StatsEntry>> _games;

  /// The results under [game] and [key]; all zero when nothing was recorded there.
  StatsEntry of(String game, String key) => _games[game]?[key] ?? _none;

  /// These stats without anything recorded for [game], under any key: the player reset them.
  Stats clear(String game) => Stats._({..._games}..remove(game));

  /// These stats with one more ended game under [game] and [key]: played, and [won] or lost.
  /// [timeMs] is the play time of a win; leave it out where the game keeps no best time (the
  /// sheet says where, e.g. Minesweeper's custom sizes). It is ignored for a loss.
  Stats record(String game, String key, {required bool won, int? timeMs}) {
    assert(timeMs == null || timeMs >= 0, 'a play time is never negative');
    final old = of(game, key);
    final best = old.bestMs;
    final entry = (
      played: old.played + 1,
      won: old.won + (won ? 1 : 0),
      bestMs: won && timeMs != null && (best == null || timeMs < best)
          ? timeMs
          : best,
    );
    return Stats._({
      ..._games,
      game: {...?_games[game], key: entry},
    });
  }

  /// These stats as the JSON value of `stats.json`:
  /// `{"klondike": {"draw1": {"played": 3, "won": 1, "bestMs": 84210}}}`, with `bestMs` left
  /// out while there is none. Its keys are stable forever, like the stats keys (§9).
  Map<String, Object?> toJson() => {
    for (final MapEntry(key: game, value: keys) in _games.entries)
      game: {
        for (final MapEntry(:key, value: e) in keys.entries)
          key: {
            'played': e.played,
            'won': e.won,
            if (e.bestMs != null) 'bestMs': e.bestMs,
          },
      },
  };

  /// The stats in [json], a value as `AppStorage.readJson` returns it. Never throws.
  ///
  /// A broken file counts as no file (§7), and that holds per entry here: an entry that is not
  /// sound is dropped and every sound one is kept, so one damaged counter does not wipe a
  /// player's whole history when the stats are next written. Keys this version doesn't know
  /// are ignored, so a newer file still gives its counters.
  static Stats fromJson(Object? json) {
    if (json is! Map<Object?, Object?>) return const Stats();
    final games = <String, Map<String, StatsEntry>>{};
    for (final MapEntry(key: game, value: keys) in json.entries) {
      if (game is! String || keys is! Map<Object?, Object?>) continue;
      final entries = <String, StatsEntry>{
        for (final MapEntry(:key, :value) in keys.entries)
          if (key is String) key: ?_entry(value),
      };
      if (entries.isNotEmpty) games[game] = entries;
    }
    return Stats._(games);
  }

  static StatsEntry? _entry(Object? json) {
    if (json
        case final Map<Object?, Object?> map &&
            {'played': final int played && >= 0, 'won': final int won && >= 0}
        when won <= played) {
      final bestMs = map['bestMs'];
      if (bestMs == null) return (played: played, won: won, bestMs: null);
      if (bestMs is int && bestMs >= 0 && won > 0) {
        return (played: played, won: won, bestMs: bestMs);
      }
    }
    return null;
  }
}
