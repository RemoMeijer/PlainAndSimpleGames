import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/notation.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// The move written plainly, in the parts [MoveNotation] gives.
String _write(MoveNotation n) {
  final mark = const ['', '+', '#'][n.mark.index];
  if (n.castling) return (n.long ? 'O-O-O' : 'O-O') + mark;
  const letters = ['', '', 'N', 'B', 'R', 'Q', 'K'];
  final from = squareName(n.from);
  return '${letters[n.piece]}${n.showsFile ? from[0] : ''}'
      '${n.showsRank ? from[1] : ''}${n.takes ? 'x' : ''}${squareName(n.to)}'
      '${n.promotion == empty ? '' : '=${letters[n.promotion]}'}$mark';
}

void main() {
  // Checked once against python-chess on 735,000 moves (3,865 opening lines, 3,000 random
  // games); these keep each rule.
  for (final (what, fen, move, written) in [
    ('a pawn', startFen, 'e2e4', 'e4'),
    ('a piece', startFen, 'g1f3', 'Nf3'),
    ('a pawn takes', '4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1', 'e4d5', 'exd5'),
    ('en passant', '4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 2', 'e5d6', 'exd6'),
    ('a piece takes', '4k3/8/8/3p4/8/2N5/8/4K3 w - - 0 1', 'c3d5', 'Nxd5'),
    ('the king', '4k3/8/8/8/8/8/3p4/4K3 w - - 0 1', 'e1d2', 'Kxd2'),
    ('check', '4k3/8/8/8/8/8/8/R3K3 w - - 0 1', 'a1a8', 'Ra8+'),
    ('mate', '6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1', 'a1a8', 'Ra8#'),
    ('a promotion', '8/P6k/8/8/8/8/8/4K3 w - - 0 1', 'a7a8q', 'a8=Q'),
    ('one that takes', '1n5k/P7/8/8/8/8/8/4K3 w - - 0 1', 'a7b8n', 'axb8=N'),
    ('castling short', '4k3/8/8/8/8/8/8/4K2R w K - 0 1', 'e1g1', 'O-O'),
    ('castling long', '4k3/8/8/8/8/8/8/R3K3 w Q - 0 1', 'e1c1', 'O-O-O'),
    ('castling with check', '5k2/8/8/8/8/8/8/4K2R w K - 0 1', 'e1g1', 'O-O+'),
    // Two pieces that could go there: the file, else the rank, else both.
    ('the file', '4k3/8/8/8/8/8/8/1N1K1N2 w - - 0 1', 'b1d2', 'Nbd2'),
    ('the rank', 'R7/7k/8/8/8/8/8/R3K3 w - - 0 1', 'a1a4', 'R1a4'),
    ('both', '1k6/8/8/8/4Q2Q/8/8/K6Q w - - 0 1', 'h4e1', 'Qh4e1'),
    // A knight that is pinned can't go there, so nothing needs telling apart.
    ('a pinned one', '4r1k1/8/8/8/8/4N3/8/N3K3 w - - 0 1', 'a1c2', 'Nc2'),
  ]) {
    test('$what: $written', () {
      expect(_write(MoveNotation.of(fromFen(fen), uci(move))), written);
    });
  }
}
