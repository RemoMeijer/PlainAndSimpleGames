import 'bank.dart';

/// The options of a Sudoku game (docs/games/sudoku.md §2): only the level, which picks the
/// bank list the deal comes from. The level names are also the options JSON and the stats
/// keys, so they are stable forever.
///
/// No default here: the C4 default lives only in `SudokuRules.defaultOptions`, so a change of
/// default can never change what saved options mean.
final class SudokuOptions {
  const SudokuOptions({required this.level});

  final BankLevel level;
}
