import 'package:plainsimplegames_core/engine/clock.dart';
import 'package:test/test.dart';

void main() {
  test('a new clock is paused at zero and stays there', () {
    const clock = Clock();
    expect(clock.isRunning, isFalse);
    expect(clock.elapsedMs(0), 0);
    expect(clock.elapsedMs(5000), 0);
  });

  test('a running clock counts from the now it started at', () {
    final clock = const Clock().start(1000);
    expect(clock.isRunning, isTrue);
    expect(clock.elapsedMs(1000), 0);
    expect(clock.elapsedMs(3500), 2500);
  });

  test('pausing keeps the time so far and stops counting', () {
    final paused = const Clock().start(1000).pause(4000);
    expect(paused.isRunning, isFalse);
    expect(paused.elapsedMs(4000), 3000);
    expect(paused.elapsedMs(99000), 3000);
  });

  test('time adds up over several running spans, not the pauses between', () {
    final clock = const Clock()
        .start(0)
        .pause(1000)
        .start(50000)
        .pause(52000)
        .start(60000);
    expect(clock.elapsedMs(60500), 3500);
  });

  test('a loaded game continues from its saved elapsedMs', () {
    const loaded = Clock(84210);
    expect(loaded.elapsedMs(7), 84210);
    // A monotonic clock restarts with the app, so "now" may be smaller than before the save.
    expect(loaded.start(7).elapsedMs(1007), 85210);
  });

  test('start on a running clock and pause on a paused one change nothing', () {
    final running = const Clock().start(1000);
    expect(running.start(2000), same(running));
    expect(running.elapsedMs(3000), 2000);
    const paused = Clock(500);
    expect(paused.pause(2000), same(paused));
  });

  test('a now before the start never makes the time go backwards', () {
    final clock = const Clock(400).start(1000);
    expect(clock.elapsedMs(900), 400);
    expect(clock.pause(900).elapsedMs(900), 400);
  });

  test('start and pause return new clocks and leave the old one as it was', () {
    const paused = Clock(100);
    final running = paused.start(1000);
    expect(paused.isRunning, isFalse);
    expect(paused.elapsedMs(2000), 100);
    final pausedAgain = running.pause(1500);
    expect(running.isRunning, isTrue);
    expect(running.elapsedMs(2000), 1100);
    expect(pausedAgain.elapsedMs(2000), 600);
  });
}
