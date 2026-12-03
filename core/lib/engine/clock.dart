/// The play time of one game (docs/ARCHITECTURE.md §5): runs only while the game is on screen and
/// being played, and is paused otherwise. Immutable: [start] and [pause] return a new value.
///
/// Core may not read the time itself (§3), so every "now" is passed in by the app: monotonic
/// milliseconds, which jump neither with the wall clock nor with time zones. A monotonic clock
/// restarts with the app, so a clock is paused before the app is hidden and only its
/// [elapsedMs] is saved (the save's `elapsedMs`, §7); a loaded game makes `Clock(elapsedMs)`.
final class Clock {
  /// A paused clock that has counted [elapsedMs] so far; `Clock()` is a new game's clock.
  const Clock([int elapsedMs = 0]) : this._(elapsedMs, null);

  const Clock._(this._baseMs, this._runningSince)
    : assert(_baseMs >= 0, 'a play time is never negative');

  /// The time counted before the clock last started.
  final int _baseMs;

  /// The "now" the clock last started at, or null while paused.
  final int? _runningSince;

  bool get isRunning => _runningSince != null;

  /// The play time in milliseconds at [now]. A [now] before the clock started counts as no time,
  /// so a mistake in the app can never make the time go backwards.
  int elapsedMs(int now) {
    final since = _runningSince;
    if (since == null || now <= since) return _baseMs;
    return _baseMs + now - since;
  }

  /// This clock running from [now]; a running clock is returned as it is.
  Clock start(int now) => isRunning ? this : Clock._(_baseMs, now);

  /// This clock stopped at [now], keeping the time counted so far; a paused clock is returned
  /// as it is.
  Clock pause(int now) => isRunning ? Clock(elapsedMs(now)) : this;
}
