import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';

import '../platform/storage.dart';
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
class SessionHost<O, D, S, M> extends StatefulWidget {
  const SessionHost({
    super.key,
    required this.rules,
    required this.storage,
    required this.settings,
    required this.stats,
    required this.sound,
    required this.screen,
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

  @override
  State<SessionHost<O, D, S, M>> createState() =>
      _SessionHostState<O, D, S, M>();
}

class _SessionHostState<O, D, S, M> extends State<SessionHost<O, D, S, M>> {
  /// Null while the save is being read.
  SessionController<O, D, S, M>? _controller;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final controller = await SessionController.load(
      widget.rules,
      widget.storage,
      newOptions: () => widget.settings.optionsFor(widget.rules),
      stats: widget.stats,
    );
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
    // An empty page in the theme's colours: reading a save of a few KB takes milliseconds, less
    // than the page transition, so anything more would only flash.
    return controller == null
        ? const Scaffold()
        : widget.screen(controller, widget.settings, widget.sound);
  }
}
