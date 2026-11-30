import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/engine/rules.dart';

import 'session_controller.dart';

/// Shows a game's screen on a [SessionController] of its own, which lives exactly as long as
/// this widget stays in the tree.
///
/// The controller is made and disposed here rather than by the screen, so every game screen
/// only listens to it and none can forget to dispose it.
class SessionHost<O, D, S, M> extends StatefulWidget {
  const SessionHost({super.key, required this.rules, required this.screen});

  final Rules<O, D, S, M> rules;

  final Widget Function(SessionController<O, D, S, M> controller) screen;

  @override
  State<SessionHost<O, D, S, M>> createState() =>
      _SessionHostState<O, D, S, M>();
}

class _SessionHostState<O, D, S, M> extends State<SessionHost<O, D, S, M>> {
  late final SessionController<O, D, S, M> _controller;

  @override
  void initState() {
    super.initState();
    _controller = SessionController(widget.rules);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.screen(_controller);
}
