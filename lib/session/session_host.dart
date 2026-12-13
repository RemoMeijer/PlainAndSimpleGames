import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';

import '../platform/storage.dart';
import 'load_failed_page.dart';
import 'opponent.dart';
import 'session_controller.dart';
import 'settings.dart';
import 'sound_effects.dart';
import 'stats.dart';

/// Shows a game's screen on a [SessionController] of its own, which lives exactly as long as
/// this widget stays in the tree: the game saved in [storage] if there is one to resume, or a
/// new one (see [SessionController.load]). Every new game starts with the default options stored
/// in [settings] at the moment it is dealt, and each ended game is recorded in [stats]. The
/// screen gets [settings] and [sound] too: its settings menu and its sounds (docs/look.md §8.6,
/// §11).
///
/// The controller is made and disposed here rather than by the screen, so every game screen
/// only listens to it and none can forget to dispose it.
///
/// If the game cannot be loaded (a save that is there but cannot be read, see
/// [SessionController.load], or a bug), the error goes to Flutter's error reporting and the host
/// shows [LoadFailedPage] instead of the game: it offers the way back home, and the save is left
/// as it is.
class SessionHost<O, D, S, M> extends StatefulWidget {
  const SessionHost({
    super.key,
    required this.rules,
    required this.storage,
    required this.settings,
    required this.stats,
    required this.sound,
    required this.screen,
    this.newSeed = randomSeed,
    this.withoutCheck,
    this.opponent,
  });

  final Rules<O, D, S, M> rules;

  /// Where the game is saved. Read once, when the host is first built.
  final AppStorage storage;

  final SettingsController settings;

  final StatsController stats;

  final SoundEffects sound;

  final Widget Function(
    SessionController<O, D, S, M> controller,
    SettingsController settings,
    SoundEffects sound,
  )
  screen;

  /// Picks each new game's deal number (see [SessionController.load]).
  final int Function(O options, int? previous) newSeed;

  /// The options of a quick deal for "Play without check" (see [SessionController.load]).
  final O Function(O options)? withoutCheck;

  /// The computer the player plays against (see [SessionController.load]).
  final Opponent<O, D, S, M>? opponent;

  @override
  State<SessionHost<O, D, S, M>> createState() =>
      _SessionHostState<O, D, S, M>();
}

class _SessionHostState<O, D, S, M> extends State<SessionHost<O, D, S, M>> {
  /// Null while the save is being read, and when it could not be.
  SessionController<O, D, S, M>? _controller;

  /// What loading the game threw; null unless it did.
  Object? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final SessionController<O, D, S, M> controller;
    try {
      controller = await SessionController.load(
        widget.rules,
        widget.storage,
        newSeed: widget.newSeed,
        newOptions: () => widget.settings.optionsFor(widget.rules),
        stats: widget.stats,
        withoutCheck: widget.withoutCheck,
        opponent: widget.opponent,
      );
      // Errors (bugs) too: whatever went wrong, the player gets a page with a way out rather
      // than an empty one, and the error is still reported.
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'session',
          context: ErrorDescription(
            'while loading the ${widget.rules.id} game',
          ),
        ),
      );
      if (mounted) setState(() => _error = error);
      return;
    }
    if (!mounted) {
      // The player left before the save was read: no screen will ever show this controller.
      controller.dispose();
      return;
    }
    setState(() => _controller = controller);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final error = _error;
    if (error != null) return LoadFailedPage(sound: widget.sound);
    // An empty page in the theme's colours: reading a save of a few KB takes milliseconds, less
    // than the page transition, so anything more would only flash.
    return controller == null
        ? const Scaffold()
        : widget.screen(controller, widget.settings, widget.sound);
  }
}
