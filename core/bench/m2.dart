import 'dart:typed_data';
import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';

bool mated(Board b) => b.inCheck && b.generate(Int32List(256), 0) == 0;
bool hasMate(Board b) {
  final ms = Int32List(256);
  final n = b.generate(ms, 0);
  for (var i = 0; i < n; i++) {
    b.make(ms[i]);
    final m = mated(b);
    b.unmake();
    if (m) return true;
  }
  return false;
}
void main(List<String> a) {
  final b = boardFromFen(a[0]);
  final ms = Int32List(256);
  final n = b.generate(ms, 0);
  for (var i = 0; i < n; i++) {
    b.make(ms[i]);
    final rs = Int32List(256);
    final r = b.generate(rs, 0);
    var all = r > 0 || b.inCheck;
    for (var j = 0; j < r && all; j++) {
      b.make(rs[j]);
      if (!hasMate(b)) all = false;
      b.unmake();
    }
    b.unmake();
    if (all) print('${squareName(ms[i] & 63)}${squareName((ms[i] >> 6) & 63)}');
  }
}
