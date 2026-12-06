import 'package:plainsimplegames_core/games/sudoku/candidate_grid.dart';
import 'package:plainsimplegames_core/games/sudoku/grader.dart';
import 'package:plainsimplegames_core/games/sudoku/grid.dart';
import 'package:test/test.dart';

// Every technique on the published examples of HoDoKu's technique guide
// (hodoku.sourceforge.net/en/tech_*.php, each example's "show example" page), with exactly the
// change the guide gives (sheet §11). The positions are HoDoKu's library lines, copied as
// published: `:technique:digits:grid:deleted candidates:eliminations:…`. The grid has a number
// per filled cell (`+` marks one placed after the start) and `.` per empty cell; an empty cell
// holds every number its peers don't, minus the deleted candidates. Candidates are written as
// number, row, column: `545` is a 5 in r4c5. The comment above each line is the guide's step.
//
// Three of the guide's examples are left out: in h102, n202 and n302 a second instance of the
// technique comes first in our scan order, so the first step is a different (valid) one.
//
// A near miss changes one cell so that the guide's pattern breaks: `r2c4+5` adds candidate 5
// to r2c4, `r8c5-` empties r8c5 and leaves its number as its only candidate.
const _examples = [
  // fh01: Full House: r9c6=6
  _Example(
    Technique.fullHouse,
    'fh01',
    ':0000::8..+7+39..637.+465....4.1+82..9...+6...4..54+3..61..6.+5.....4..8+53.7....27+1.641..9+4...2:::',
    placed: 'r9c6=6',
    nearMiss: 'r8c5-',
  ),
  // fh02: Full House: r5c8=1
  _Example(
    Technique.fullHouse,
    'fh02',
    ':0000::2.7.......8..9.....3.6..8....8.649..6+927853.4..132.5....9..1.2.....4..9.......4.8:::',
    placed: 'r5c8=1',
  ),
  // n101: Naked Single: r6c7=6
  _Example(
    Technique.nakedSingle,
    'n101',
    ':0003::4+127+36+5+8+9......+1.656+8.1.+37....+85.21.1.......8.87.9.....3..7.+8658...........9.84.1:653 558 661 582 782 982 583 983::',
    placed: 'r6c7=6',
    nearMiss: 'r6c7+2',
  ),
  // n102: Naked Single: r3c3=5
  _Example(
    Technique.nakedSingle,
    'n102',
    ':0003::.1.9..74....8....3.7.+32.69...4.3.2.....6.2.....8.1.3...81.7..3.3....8....69..3.2.:::',
    placed: 'r3c3=5',
  ),
  // h101: Hidden Single: r3c4=6
  _Example(
    Technique.hiddenSingle,
    'h101',
    ':0002::.+28..7....16.83.+7.....+2.+8511+3729.......+7+3........463.729..+7.......86.14....3..7..:::',
    placed: 'r3c4=6',
  ),
  // lc101: Pointing: 5 in b1 => r3c7<>5
  _Example(
    Technique.pointing,
    'lc101',
    ':0100:5:984........+25...4...+1+9.+4..2..6.972+3...3+6.2...+2.+9.+3+5+61.+1+95+76+8+4+234+27+35189+6+63+8..97+5+1::537:',
  ),
  // lc102: Pointing: 1 in b8 => r7c123789<>1
  _Example(
    Technique.pointing,
    'lc102',
    ':0100:1:34...6.7..8....93...2.+3..6.....1.....97+3+6+485......2...............6.8.9....923785::171 172 173 177 178 179:',
  ),
  // lc201: Claiming: 7 in r2 => r3c2<>7
  _Example(
    Technique.claiming,
    'lc201',
    ':0101:7:+31+8..+54.+6...6.3+8+1...6.8.+5.38+6+495+21+3+7+12+34+7+6+958795+3+1+8+2+6+4.+3.5..7+8......7+3.+5....3+9641::732:',
  ),
  // lc202: Claiming: 4 in c6 => r1c45,r2c45,r3c45<>4
  _Example(
    Technique.claiming,
    'lc202',
    ':0101:4:+762..8..19+8......6+1+5.....8+7478..+3+1+6+9+5+2+6..9+873+3+1+9+8..42+5+8+35..1+6+9+2+2+9768+53+1+4+6+4+1+9327+58::414 415 424 425 434 435:',
  ),
  // n201: Naked Pair: 3,9 in r8c34 => r8c2<>3
  _Example(
    Technique.nakedPair,
    'n201',
    ':0200:3:7..+8+49.3.+9+2+81+35..64..26+7.+89+6+42+783951+3+97+4+5+1+6+2+8+8+156+9+2+3..+2.+4+5+1+6.+931....+8.6.+5....4.1.::382:',
  ),
  // n301: Naked Triple: 3,9,6 in r245c2 => r1c2<>6
  _Example(
    Technique.nakedTriple,
    'n301',
    ':0201:6:...+2+94+3+8....17+86+4.48.3561....4+8+375.+1...+41+57..5..+62+9+83495+3+7+8+2+4+1612+6+5+4+3+9+78.+4.+9+6+1+2+5+3::612:',
    nearMiss: 'r2c2+1',
  ),
  // h201: Hidden Pair: 1,9 in r57c9 => r5c9<>6
  _Example(
    Technique.hiddenPair,
    'h201',
    ':0210:6:.+4+9+132....+8+1+4+7+9...+3+276+8+5914.96.+5+18...+75.+28....3+8.4+6..5+85+32+6+7...7+1+2+8+9+456+39+64+51+3...::659:',
    nearMiss: 'r1c9+1',
  ),
  // h202: Hidden Pair: 4,7 in r1c12 => r1c2<>1, r1c12<>2, r1c12<>3, r1c12<>5, r1c12<>8, r1c1<>9
  _Example(
    Technique.hiddenPair,
    'h202',
    ':0210:123589:....+6........4273+6..67+3..4..94....+6+8....96+4.+7+6.7.+5.+9231......85.6..8.27+1..5.1..+9+4::112 211 212 311 312 511 512 811 812 911:',
  ),
  // h301: Hidden Triple: 2,4,5 in r89c2,r9c3 => r9c2<>1, r9c3<>6
  _Example(
    Technique.hiddenTriple,
    'h301',
    ':0211:16:2+8....4+7+35+3+4+8+2+7+1+96.+71.34.8.+3..5...4....+3+4..+6.+46.79.+3+1..9.2.+36+5+4..3..9+8+21....8.+937::192 693:',
    nearMiss: 'r8c1+2',
  ),
  // h302: Hidden Triple: 2,5,6 in r468c6 => r468c6<>1, r8c6<>3, r468c6<>4, r4c6<>7, r468c6<>8
  _Example(
    Technique.hiddenTriple,
    'h302',
    ':0211:13478:5..62..37..489........5....93........2....6.57.......3.....9.........7..68.57...2::146 166 186 386 446 466 486 746 846 866 886:',
  ),
  // n401: Naked Quadruple: 3,4,8,9 in r8c1346 => r8c7<>3, r8c7<>8, r8c8<>9
  _Example(
    Technique.nakedQuad,
    'n401',
    ':0202:389:.+1.+7+2.+56+3.+5+6.3.+247+7325+4+6+1+8+96+9+3+2+87+4+152+47+61+59+38+581+3+94........2...........1..587....::387 887 988:',
    nearMiss: 'r8c1+1',
  ),
  // n402: Naked Quadruple: 4,6,7,9 in r789c3,r8c2 => r7c12,r89c1,r9c2<>4, r7c12,r9c12<>6, r7c2<>9
  _Example(
    Technique.nakedQuad,
    'n402',
    ':0202:469:+53+2+78+6...9+78+241.+6...19+5+32+87.254..6+7...3+617.5+27..+5........+1........+8.51.6...3...98::471 472 481 491 492 671 672 691 692 972:',
  ),
  // h401: Hidden Quadruple: 2,4,5,8 in r7c56,r8c56 => r7c5<>3, r78c5<>6
  _Example(
    Technique.hiddenQuad,
    'h401',
    ':0212:36:8+1+657+329+439+2......+4+5+72.+9..+6+9+41...5+68+7+8+5496+1+2+3+6+2+38...+4.2+79.....1+1+38....7.56+4....82:766 377 987:375 675 685:',
    nearMiss: 'r7c4+2',
  ),
  // h402: Hidden Quadruple: 2,4,5,9 in r1238c9 => r238c9<>3, r128c9<>6, r123c9<>7, r18c9<>8
  _Example(
    Technique.hiddenQuad,
    'h402',
    ':0212:3678:.3.....1...8.9....4..6.8......+57694....+9+8+352....124...2+76..+519....7.+9....95...47.:121 151 361 861 485 299:329 339 389 619 629 689 719 729 739 819 889:',
  ),
  // bf201: X-Wing: 5 r25 c58 => r4c5<>5
  _Example(
    Technique.xWing,
    'bf201',
    ':0300:5:.+4+1+7+2+9.+3.76+9..3+4.2.+3264.+7+194.39..+17.+6.+7..49.3+1+95+3+7..2+4+21+456+7+3+9+837+6.9.+541+9+5+8+4+3+1+26+7::545:r25 c58',
    nearMiss: 'r2c4+5',
  ),
  // bf202: X-Wing: 1 c15 r25 => r2c4789,r5c34789<>1
  _Example(
    Technique.xWing,
    'bf202',
    ':0300:1:9+8..627+5+3.+65..3...+3+2+7.+5...67+9..3.+5...+5...9...8+32.45..9+6+735+91+428+24+9.+8+7..5+51+8.+2...+7::124 127 128 129 153 154 157 158 159:c15 r25',
  ),
  // bf301: Swordfish: 2 r239 c158 => r6c8,r7c1<>2
  _Example(
    Technique.swordfish,
    'bf301',
    ':0301:2:16.54+3.7..+78+6.1+43+5+43+58.+7+6.+17+2.+45+8.696..9+12.57...+3+7+6..+4.+1+6.3..4.+3...+8..16..+71645.+3::268 271:r239 c158',
  ),
  // bf302: Swordfish: 4 r247 c235 => r3c235,r6c235,r8c235,r9c23<>4
  _Example(
    Technique.swordfish,
    'bf302',
    ':0301:4:1.+8+5..+2345..3.2+178...8..+5+6+9+8..6.5+7+93..5+9..4+8+13....+86+5298.2.6+31.......+8.....78.9..::432 433 435 462 463 465 482 483 485 492 493:r247 c235',
  ),
  // xy01: XY-Wing: 5/7/2 in r1c36,r2c1 => r2c6<>2
  _Example(
    Technique.yWing,
    'xy01',
    ':0800:2:+8..+36.+9....+9.1.863.+63.+89..+59+24+6+7+3+1+5+83+8+6+9+5+17+2457+182+4+3+9+6+4+3+2+1+9658+769+8+5+37......+24+8+63+9::226:',
    nearMiss: 'r1c3+1',
  ),
  // xy02: XY-Wing: 1/6/9 in r4c14,r5c2 => r4c23,r5c456<>9
  _Example(
    Technique.yWing,
    'xy02',
    ':0800:9:+71+4.+6.5+38+8..4+53..+7+3567+1+8+4+2+9....2+4.8+54.....3.22+8+5376+9+419+78+6+3+1254.....7..+6........3::942 943 954 955 956:',
  ),
  // xyz01: XYZ-Wing: 4/5/7 in r27c2,r7c1 => r9c2<>7
  _Example(
    Technique.xyzWing,
    'xyz01',
    ':0801:7:+869+4+5+3+7+2+1...+921+5+6+8+2+1+58..4+3+9+6+2153+4+98+7+4.76+1.+35+2...+2..1+4+6...+1.+2+8.39+32+78+5+61+4+1..34.2.5::792:',
    nearMiss: 'r2c2+1',
  ),
  // xyz02: XYZ-Wing: 4/7/6 in r23c4,r3c7 => r3c56<>6
  _Example(
    Technique.xyzWing,
    'xyz02',
    ':0801:6:+673.+8.+2.9514.92..+3+9+82.....+5+167+359..28.+9.1.53+6..+5+8..+7+9+1..+614.9+2+8..+1..835+4..+8...1+67::635 636:',
  ),
  // w01: W-Wing: 5/9 in r4c4,r8c9 connected by 9 in r48c8 => r4c9<>5
  _Example(
    Technique.wWing,
    'w01',
    ':0803:5:+9251+3+4+6+8+7+8..+6+59+43+24+3+67+289+5+1+64..+1.8..15.4+8..+6.+3.+8.6..+14+5..+2+7+6+3+48263+84+1...+78+439+51+26::549:',
  ),
  // w02: W-Wing: 4/1 in r1c9,r8c7 connected by 1 in r18c3 => r123c7,r89c9<>4
  _Example(
    Technique.wWing,
    'w02',
    ':0803:4:6..+9+5..7...+9.2.....58.+31...+1+64+3+8+9+7+52...1+7+59+46597+24+6..892+54+1+76+8+3...5+6+2.....68+93...::417 427 437 489 499:',
    nearMiss: 'r5c3+1',
  ),
  // sc01 (colour trap): Simple Colors: 3 (r1c4,r3c3,r5c6,r6c1,r7c5,r9c7) /
  //   (r6c4,r7c3,r8c9,r9c6) => r13c9,r8c1<>3
  _Example(
    Technique.simpleColouring,
    'sc01',
    ':0500:3:21+4..+6.....+79.+2..4...4.7.....+1+87..32..+26+9.....48.21..642.+7.986+1..91+68...1+86+2+4...9:937 938 387 587 787 588 788 789:319 339 381:',
  ),
  // sc02 (colour wrap): Simple Colors: 8, 6 cells / 10 cells => the 10 cells <> 8
  _Example(
    Technique.simpleColouring,
    'sc02',
    ':0500:8:+6+5+9...+1+3...+1.3.6+252.+31+65.4+9.+2..9+63+1.+36.7..5+9.+91.+3.4.+6279.6..+2+5+35.+6...9811.2...+4+7+6:814 815 424 826 443 843 849 855 856 863 875 285 896:819 821 824 832 844 853 867 876 892 895:',
  ),
];

void main() {
  group('published examples', () {
    for (final example in _examples) {
      test('${example.technique.name}: HoDoKu ${example.source}', () {
        final position = _Position.parse(example.line);
        final grid = position.grid();
        expect(example.technique.apply(grid), isTrue);
        expect(
          position.changesIn(grid),
          example.placed == null ? position.eliminations : [example.placed],
        );
      });
    }
  });

  group('near misses: one changed cell and the technique finds nothing', () {
    for (final example in _examples.where((e) => e.nearMiss != null)) {
      test(
        '${example.technique.name}: HoDoKu ${example.source}, ${example.nearMiss}',
        () {
          final position = _Position.parse(example.line)
              .edited(example.nearMiss!);
          final grid = position.grid();
          expect(example.technique.apply(grid), isFalse);
          expect(position.changesIn(grid), isEmpty);
        },
      );
    }
  });

  test('in HoDoKu xy01 only the Y-Wing applies', () {
    final position = _Position.parse(
      _examples.singleWhere((e) => e.source == 'xy01').line,
    );
    for (final technique in Technique.values) {
      final grid = position.grid();
      expect(
        technique.apply(grid),
        technique == Technique.yWing,
        reason: technique.name,
      );
      if (technique != Technique.yWing) {
        expect(position.changesIn(grid), isEmpty, reason: technique.name);
      }
    }
  });

  test('every technique has a published example', () {
    expect(_examples.map((e) => e.technique).toSet(), Technique.values.toSet());
  });
}

final class _Example {
  const _Example(
    this.technique,
    this.source,
    this.line, {
    this.placed,
    this.nearMiss,
  });

  final Technique technique;

  /// The example's name on HoDoKu's site.
  final String source;

  /// The position, as a HoDoKu library line.
  final String line;

  /// For a single: the cell it fills, as `r9c6=6`. Other techniques only remove candidates,
  /// the ones the library line lists.
  final String? placed;

  /// A one-cell change that breaks the example's pattern, when one does.
  final String? nearMiss;
}

final class _Position {
  _Position(this.numbers, this.candidates, this.eliminations);

  factory _Position.parse(String line) {
    final fields = line.split(':');
    final numbers = [
      for (final char in fields[3].replaceAll('+', '').split(''))
        char == '.' ? 0 : int.parse(char),
    ];
    final candidates = [
      for (var cell = 0; cell < cellCount; cell++)
        numbers[cell] != 0
            ? 0
            : peers[cell].fold(
                CandidateGrid.allCandidates,
                (mask, peer) =>
                    numbers[peer] == 0 ? mask : mask & ~_bit(numbers[peer]),
              ),
    ];
    for (final (cell, n) in _candidates(fields[4])) {
      candidates[cell] &= ~_bit(n);
    }
    return _Position(
      numbers,
      candidates,
      [for (final (cell, n) in _candidates(fields[5])) '${_name(cell)}<>$n']
        ..sort(),
    );
  }

  final List<int> numbers;
  final List<int> candidates;

  /// The eliminations the library line lists, as `r4c5<>5`, sorted.
  final List<String> eliminations;

  CandidateGrid grid() => CandidateGrid.position(numbers, candidates);

  /// This position with one near-miss change: `r2c4+5` or `r8c5-`.
  _Position edited(String change) {
    final match = RegExp(r'^r(\d)c(\d)(?:\+(\d)|-)$').firstMatch(change)!;
    final cell = (int.parse(match[1]!) - 1) * 9 + int.parse(match[2]!) - 1;
    final numbers = [...this.numbers];
    final candidates = [...this.candidates];
    if (match[3] case final added?) {
      candidates[cell] |= _bit(int.parse(added));
    } else {
      candidates[cell] = _bit(numbers[cell]);
      numbers[cell] = 0;
    }
    return _Position(numbers, candidates, eliminations);
  }

  /// What a step changed from this position to [grid]: the cells it filled, as `r9c6=6`, or,
  /// when it filled none, the candidates it removed, as `r4c5<>5`, sorted.
  List<String> changesIn(CandidateGrid grid) {
    final placed = [
      for (var cell = 0; cell < cellCount; cell++)
        if (grid.numbers[cell] != numbers[cell])
          '${_name(cell)}=${grid.numbers[cell]}',
    ];
    if (placed.isNotEmpty) return placed;
    return [
      for (var cell = 0; cell < cellCount; cell++)
        for (var n = 1; n <= 9; n++)
          if (candidates[cell] & ~grid.candidates[cell] & _bit(n) != 0)
            '${_name(cell)}<>$n',
    ]..sort();
  }
}

/// HoDoKu's candidate list: number, row, column, separated by spaces.
Iterable<(int, int)> _candidates(String field) => field
    .split(' ')
    .where((token) => token.isNotEmpty)
    .map(
      (t) => ((int.parse(t[1]) - 1) * 9 + int.parse(t[2]) - 1, int.parse(t[0])),
    );

int _bit(int n) => 1 << (n - 1);

String _name(int cell) => 'r${rowOf(cell) + 1}c${columnOf(cell) + 1}';
