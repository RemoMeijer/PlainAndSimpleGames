import 'rng.dart';
import 'rules.dart';
import 'session.dart';

/// The version of the save format this codec writes. A save of any other version is refused,
/// not migrated.
const _format = 1;

/// The number of keys in a save: one with any other key, or one missing, is refused.
const _keyCount = 10;

/// The longest play time a save may hold: a hundred years. No one plays that long, so more
/// means a damaged or edited file, and a value near the end of the int range would turn the
/// running clock negative.
const maxElapsedMs = 100 * 365 * 24 * 60 * 60 * 1000;

/// A [Session] as the small JSON value of docs/ARCHITECTURE.md §7, and back.
///
/// A save holds the deal and every move group, not the board, so undo still works after a
/// load. Loading builds a fresh [Session] and replays every group through [Session.play], which
/// holds a save to exactly the rules of live play: whole groups, every move legal, none after
/// the end of the game. The final [Rules.hash] must then match the saved one.
///
/// Saves can be damaged, edited, or written for moves that meant something else, so [decode]
/// never throws: anything off gives null, which the app treats as no save.
final class SaveCodec<O, D, S, M> {
  const SaveCodec(this.rules);

  /// The game this codec writes and reads saves of.
  final Rules<O, D, S, M> rules;

  /// The save of [session] as a JSON value, as `AppStorage.writeJson` takes it. [elapsedMs] is
  /// the play time so far in milliseconds; the codec only carries it, the app's clock owns it.
  Map<String, Object?> encode(
    Session<O, D, S, M> session, {
    required int elapsedMs,
  }) {
    assert(elapsedMs >= 0, 'a play time is never negative');
    assert(session.seed >= 0 && session.seed < seedCount, 'a uint32 seed');
    return {
      'format': _format,
      'game': rules.id,
      'rules': rules.rulesVersion,
      'options': rules.encodeOptions(session.options),
      'seed': session.seed,
      'deal': rules.encodeDeal(session.deal),
      'started': session.started,
      'groups': [
        for (final group in session.groups)
          [for (final move in group) rules.encodeMove(move)],
      ],
      'hash': rules.hash(session.state),
      'elapsedMs': elapsedMs,
    };
  }

  /// The game saved in [json], a value as `AppStorage.readJson` returns it, and its play time.
  /// Null unless [json] is exactly a save of this game and these rules that replays to its
  /// hash; it never throws.
  ///
  /// A finished game loads too: the codec only checks that the save is sound, and the app
  /// decides to drop it (§6).
  ({Session<O, D, S, M> session, int elapsedMs})? decode(Object? json) {
    if (json is! Map<Object?, Object?> || json.length != _keyCount) return null;
    if (json
        case {
          'format': final int format,
          'game': final String game,
          'rules': final int version,
          'options': final Object? optionsJson,
          'seed': final int seed && >= 0 && < seedCount,
          'deal': final Object? dealJson,
          'started': final bool started,
          'groups': final List<Object?> groups,
          'hash': final int hash,
          'elapsedMs': final int elapsedMs && >= 0 && <= maxElapsedMs,
        }
        when format == _format &&
            game == rules.id &&
            version == rules.rulesVersion) {
      // Playing a group starts a game, so groups in a game that isn't started mean an edited
      // file.
      if (!started && groups.isNotEmpty) return null;
      final Session<O, D, S, M> session;
      try {
        // Session runs rules.start, which refuses a deal that doesn't fit the options.
        session = Session(
          rules: rules,
          options: rules.decodeOptions(optionsJson),
          seed: seed,
          deal: rules.decodeDeal(dealJson),
          started: started,
        );
      } on FormatException {
        return null;
      }
      for (final group in groups) {
        final moves = _moves(group);
        if (moves == null || session.play(moves) == null) return null;
      }
      if (rules.hash(session.state) != hash) return null;
      return (session: session, elapsedMs: elapsedMs);
    }
    return null;
  }

  /// The moves of one saved group, or null when [json] is not a list of valid move codes. An
  /// empty group passes here and is refused by [Session.play].
  List<M>? _moves(Object? json) {
    if (json is! List<Object?>) return null;
    final moves = <M>[];
    for (final code in json) {
      final move = code is int ? rules.decodeMove(code) : null;
      if (move == null) return null;
      moves.add(move);
    }
    return moves;
  }
}
