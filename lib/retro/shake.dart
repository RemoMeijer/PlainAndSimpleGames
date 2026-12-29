/// The small "can't" shake of a refused tap (docs/look.md §10.5), the same in every game.
library;

import 'dart:math' as math;

import 'package:flutter/animation.dart';

const shakeDuration = Duration(milliseconds: 170);

/// The sideways offset [t] of the way through: 0 → −3 → 3 → −1.5 → 0 pt, evenly spaced,
/// ease-out. Each game scales the points to its own board.
double shakeOffset(double t) {
  const keys = [0.0, -3.0, 3.0, -1.5, 0.0];
  final at = Curves.easeOut.transform(t.clamp(0.0, 1.0)) * (keys.length - 1);
  final i = math.min(at.floor(), keys.length - 2);
  return keys[i] + (keys[i + 1] - keys[i]) * (at - i);
}
