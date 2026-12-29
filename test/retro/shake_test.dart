import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames/retro/shake.dart';

void main() {
  test('the shake of look.md §10.5: 170 ms through 0, −3, 3, −1.5, 0 pt, '
      'ease-out', () {
    expect(shakeDuration, const Duration(milliseconds: 170));
    expect(shakeOffset(0), 0);
    expect(shakeOffset(1), closeTo(0, 1e-9));
    // Where the eased time reaches each key.
    for (final (eased, offset) in [(.25, -3.0), (.5, 3.0), (.75, -1.5)]) {
      var low = 0.0, high = 1.0;
      for (var i = 0; i < 40; i++) {
        final mid = (low + high) / 2;
        Curves.easeOut.transform(mid) < eased ? low = mid : high = mid;
      }
      expect(shakeOffset(low), closeTo(offset, 0.05));
    }
    // Values of the three former copies.
    expect(shakeOffset(.1), closeTo(-1.928, .001));
    expect(shakeOffset(.3), closeTo(1.667, .001));
    expect(shakeOffset(.5), closeTo(-0.305, .001));
    expect(shakeOffset(.8), closeTo(-0.375, .001));
  });
}
