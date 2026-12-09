import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/deal.dart';
import 'package:plainsimplegames_core/games/sudoku/disguise.dart';
import 'package:plainsimplegames_core/games/sudoku/options.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Frozen forever: these freeze the bank order, the disguise's draw order and the `Rng` use
/// (sheet §4.3, §11). A saved game keeps its own puzzle, so a change here breaks no save, but it
/// must be on purpose.
const _vectors = {
  BankLevel.easy: {
    0: '803000020005206070070030016301004095924000687650008040000600008040000001096871400',
    1: '015060002200000960063008501108090400070010000050047130390400200501600704040070059',
    499: '030000426007042100024610070092000060073000500618003000000489030389000010006130085',
    500: '524798000900401050710360090200010048640002300800530000060009000050000004009047265',
    4294967295: '061002570400000008000807041094003080100709230000586090003065402900200860000300907',
  },
  BankLevel.medium: {
    0: '008706020000040080000000900060000000000200000000000731009000100700019300802004000',
    1: '000020004050007030406001000030800010700000905000012080004600003000000000300000870',
    499: '206300700005000046010507800520000038091000000000010005802000000000400000600108004',
    500: '000000008362000000000004000500000900007000000800050042003200670006070000000580090',
    4294967295: '004800000000402073070090001030007600000008209009060000000000020180000900000003700',
  },
  BankLevel.hard: {
    0: '208004070600007008000000306000000000000000260407000900090060150065092000002810000',
    1: '340000085000608100000002000200006000000170003050030400500000070020004509070000000',
    499: '000070005000006009080000030900100080000040003130008020000400706274000900006000000',
    500: '408000000007920000000000000050400020043000000200850090000014780106007400000080605',
    4294967295: '000000000000500902080207400520000007730000000098020000600080030040010000100006080',
  },
};

void main() {
  test('deal vectors: fixed seeds give frozen puzzles per level', () {
    for (final MapEntry(key: level, value: bySeed) in _vectors.entries) {
      for (final MapEntry(key: seed, value: frozen) in bySeed.entries) {
        final deal = rules.deal(SudokuOptions(level: level), seed);
        expect(rules.encodeDeal(deal), frozen, reason: '${level.name} $seed');
      }
    }
  });

  test('a deal is bank puzzle seed % 500 disguised with Rng(seed)', () {
    for (final level in BankLevel.values) {
      for (final seed in [0, 3, 499, 500, 1234567, 4294967295]) {
        expect(
          rules.deal(SudokuOptions(level: level), seed).puzzle,
          Disguise.draw(Rng(seed)).apply(bankPuzzle(level, seed % 500)),
          reason: '${level.name} $seed',
        );
      }
    }
  });

  test('the deal JSON round trips', () {
    final deal = rules.deal(easy, 42);
    final json = rules.encodeDeal(deal);
    expect(json, isA<String>());
    expect(rules.decodeDeal(json).puzzle, deal.puzzle);
    expect(rules.decodeDeal('0' * 81).puzzle, everyElement(0));
  });

  test('decodeDeal accepts only 81 digits with no clashing givens', () {
    final row = '11${'0' * 79}';
    final column = '1${'0' * 8}1${'0' * 71}';
    final box = '1${'0' * 9}1${'0' * 70}';
    for (final json in <Object?>[
      null,
      42,
      [for (var i = 0; i < 81; i++) 0],
      '0' * 80,
      '0' * 82,
      '',
      'a${'0' * 80}',
      ' ${'0' * 80}',
      '-${'0' * 80}',
      '.${'0' * 80}',
      ':${'0' * 80}',
      '١${'0' * 80}', // an Arabic-Indic one
      row,
      column,
      box,
    ]) {
      expect(
        () => SudokuDeal.decode(json),
        throwsFormatException,
        reason: '$json',
      );
    }
    // The same two numbers where they don't see each other are fine.
    expect(SudokuDeal.decode('1${'0' * 11}1${'0' * 68}').puzzle[12], 1);
  });

  test('start: the deal as givens, no notes', () {
    final deal = rules.deal(easy, 9);
    final s = rules.start(easy, deal);
    expect(s.cells, deal.puzzle);
    for (var c = 0; c < 81; c++) {
      expect(s.isGiven(c), deal.puzzle[c] != 0);
    }
    expect(s.given.where((g) => g != 0), hasLength(36));
    expect(s.notes, everyElement(0));
  });
}
