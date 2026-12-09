import 'dart:typed_data';

/// The 9 × 9 grid's geometry (docs/games/sudoku.md §3): cells are numbered `row * 9 + column`,
/// 0–80, row 0 at the top, column 0 on the left. This numbering is part of the save format and
/// fixed forever.
const cellCount = 81;

int rowOf(int cell) => cell ~/ 9;

int columnOf(int cell) => cell % 9;

/// Box `(row ~/ 3) * 3 + column ~/ 3`: boxes 0–2 across the top, 6–8 across the bottom.
int boxOf(int cell) => cell ~/ 27 * 3 + cell % 9 ~/ 3;

/// The 27 houses, each with its nine cells in increasing order: the rows are houses 0–8, the
/// columns 9–17 and the boxes 18–26. Solvers scan them in this order, so it is part of what
/// makes a grade reproducible.
final List<Uint8List> houses = List.unmodifiable([
  for (var house = 0; house < 27; house++)
    _cells((cell) => inHouse(house, cell)),
]);

/// Whether [cell] lies in [house], an index into [houses].
bool inHouse(int house, int cell) => switch (house) {
  < 9 => rowOf(cell) == house,
  < 18 => columnOf(cell) == house - 9,
  _ => boxOf(cell) == house - 18,
};

/// Each cell's 20 peers, the other cells of its row, column and box, in increasing order.
final List<Uint8List> peers = List.unmodifiable([
  for (var cell = 0; cell < cellCount; cell++)
    _cells((other) => _sharesHouse(cell, other)),
]);

/// Whether two different cells share a row, column or box. A cell does not see itself.
bool sees(int a, int b) => _sees[a * cellCount + b] != 0;

// Solvers ask this in their inner loops; one lookup beats three divisions.
final _sees = Uint8List.fromList([
  for (var a = 0; a < cellCount; a++)
    for (var b = 0; b < cellCount; b++) _sharesHouse(a, b) ? 1 : 0,
]);

bool _sharesHouse(int a, int b) =>
    a != b &&
    (rowOf(a) == rowOf(b) ||
        columnOf(a) == columnOf(b) ||
        boxOf(a) == boxOf(b));

Uint8List _cells(bool Function(int cell) test) => Uint8List.fromList([
  for (var cell = 0; cell < cellCount; cell++)
    if (test(cell)) cell,
]).asUnmodifiableView();

/// Whether the number in [cell] of [numbers] (81 numbers, 0 = empty) is also in one of its
/// peers: the clash the board marks (docs/games/sudoku.md §7). An empty cell never clashes.
bool clashes(List<int> numbers, int cell) {
  final n = numbers[cell];
  if (n == 0) return false;
  for (final peer in peers[cell]) {
    if (numbers[peer] == n) return true;
  }
  return false;
}
