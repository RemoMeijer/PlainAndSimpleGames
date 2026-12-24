import 'dart:async';
import 'dart:isolate';

/// Work that runs in an isolate of its own, so that [stop] can end it at once however long it
/// runs, which `Isolate.run` can't. Its two users are the deal a game makes on its first move
/// and a computer opponent's move (docs/ARCHITECTURE.md §4, §8); each handles its result in its
/// own way.
final class IsolateJob<R> {
  /// Starts [work] in a new isolate. [work] is sent there, so it may hold only what can be sent:
  /// build it in a top-level function from what it names, never as a closure in a method of an
  /// object that holds a port, a timer or a widget.
  ///
  /// Unless [stop] comes first, exactly one of [onResult] and [onError] is called, once, after
  /// the job has stopped: [onResult] with what [work] returned, [onError] with what it threw, or
  /// why its isolate could not start or ended without a result. After [stop], neither is.
  IsolateJob(
    R Function() work, {
    required void Function(R result) onResult,
    required void Function(Object error, StackTrace stack) onError,
  }) {
    _port.listen((message) {
      if (_stopped) return;
      stop();
      switch (message) {
        case (final R result,):
          onResult(result);
        // An uncaught error arrives as [error, stack], both strings, before the exit.
        case [final Object error, final String stack]:
          onError(error, StackTrace.fromString(stack));
        default:
          onError(
            StateError('the isolate ended without a result'),
            StackTrace.current,
          );
      }
    });
    unawaited(
      Isolate.spawn(
        _runIn<R>,
        (_port.sendPort, work),
        onExit: _port.sendPort,
        onError: _port.sendPort,
      ).then(
        (isolate) => _stopped
            ? isolate.kill(priority: Isolate.immediate)
            : _isolate = isolate,
        onError: (Object error, StackTrace stack) {
          if (_stopped) return;
          stop();
          onError(error, stack);
        },
      ),
    );
  }

  /// Where the result, an uncaught error and the exit arrive; closing it drops whatever comes
  /// after [stop].
  final _port = ReceivePort();

  /// Null until the isolate has started, and again once stopped.
  Isolate? _isolate;

  bool _stopped = false;

  /// Kills the isolate, if it has started yet (else it is killed as soon as it does), and drops
  /// anything it would still send. Calling it again does nothing.
  void stop() {
    if (_stopped) return;
    _stopped = true;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _port.close();
  }
}

/// The isolate's entry: sends the result wrapped in a record, so that a null result is told
/// apart from the exit.
void _runIn<R>((SendPort, R Function()) job) => job.$1.send((job.$2(),));
