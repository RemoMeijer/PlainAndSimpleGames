/// The smallest and largest board side (docs/games/mines.md §2, C1).
const minSide = 5;
const maxSide = 40;

/// The most mines a [width] × [height] board may hold: 25 % of its cells, rounded down (C1).
int maxMines(int width, int height) => width * height ~/ 4;

/// The options of a Minesweeper game (docs/games/mines.md §2): what the board is, not which
/// button made it. `start` copies the size and count into the state.
///
/// Build them only from the presets below or `MinesRules.decodeOptions`, which checks the limits.
final class MinesOptions {
  const MinesOptions({
    required this.width,
    required this.height,
    required this.mines,
    required this.noGuess,
  });

  final int width;
  final int height;
  final int mines;

  /// Whether the deal must be solvable without a guess (C2). Doesn't change the stats key.
  final bool noGuess;

  /// Whether the size and count are within the limits of sheet §2.
  bool get isValid =>
      width >= minSide &&
      width <= maxSide &&
      height >= minSide &&
      height <= maxSide &&
      mines >= 1 &&
      mines <= maxMines(width, height);
}

/// The four presets (sheet §2) as (stats key, width, height, mines). Stats keys are stable
/// forever.
const presets = [
  ('easy', 9, 9, 10),
  ('medium', 16, 16, 40),
  ('hard', 30, 16, 99),
  ('expert', 30, 24, 150),
];
