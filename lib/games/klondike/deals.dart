import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/winnable.dart';

import '../../session/session_controller.dart';

/// The deal number of a new Solitaire game: only winnable deals (docs/games/klondike.md §4,
/// C6), the first after the [previous] game's, so none comes again before all have been dealt.
/// Without a previous game, from a random place in the table.
int klondikeNewSeed(KlondikeOptions options, int? previous) =>
    winnableSeed(options.draw, previous == null ? randomSeed() : previous + 1);
