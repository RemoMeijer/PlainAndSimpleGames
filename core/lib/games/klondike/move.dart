import 'state.dart';

/// What a move does (docs/games/klondike.md §5). Each value's index is its code in bits 0–1,
/// so the order is stable forever. Kind bits 3 are never a valid move.
enum KlondikeMoveKind {
  /// The top `count` cards of pile `from` go onto pile `to`.
  move,

  /// `min(draw, stock length)` cards go from the stock onto the waste, one at a time.
  draw,

  /// The waste, reversed, becomes the stock.
  recycle,
}

const _fromShift = 2;
const _toShift = 6;
const _countShift = 10;
const _fieldMask = 0xF;
const _kindMask = 0x3;

/// Every valid code is below 2^14: four fields that fill bits 0–13 (sheet §5).
const _codeLimit = 1 << 14;

/// A run that moves is at most a whole suit, king down to ace.
const _maxCount = 13;

/// A Klondike move (docs/games/klondike.md §5): an extension type over its code, because saves
/// store that int and a move is just as cheap as one (docs/ARCHITECTURE.md §4).
///
/// The code is `kind | from << 2 | to << 6 | count << 10`, with draw exactly 1 and recycle
/// exactly 2. Saves store it, so the layout is stable forever.
///
/// Any int can be cast to a move, and the [KlondikeMove.move] constructor accepts piles that
/// can never be legal (from the stock, say), so a move value may be invalid: [isValid] says,
/// and `isLegal` checks it before anything else.
extension type const KlondikeMove._(int code) {
  /// The top [count] cards of pile [from] onto pile [to]. Each field must fit its 4 bits, or it
  /// would spill into the next field and mean another move.
  const KlondikeMove.move({
    required int from,
    required int to,
    required int count,
  }) : assert(from >= 0 && from <= _fieldMask),
       assert(to >= 0 && to <= _fieldMask),
       assert(count >= 0 && count <= _fieldMask),
       code = from << _fromShift | to << _toShift | count << _countShift;

  /// Stock → waste.
  const KlondikeMove.draw() : this._(1);

  /// Waste → stock.
  const KlondikeMove.recycle() : this._(2);

  /// The move with [code], or null when [code] is not one (sheet §5). Never throws, because
  /// codes come from saves that may be damaged.
  static KlondikeMove? decode(int code) =>
      _isValidCode(code) ? KlondikeMove._(code) : null;

  /// Whether this is one of the moves sheet §5 allows, whatever the position. Always true for
  /// a move from [decode]; an invalid move is never legal.
  bool get isValid => _isValidCode(code);

  /// The move's kind, from bits 0–1. Throws a [RangeError] for kind bits 3; check [isValid]
  /// first.
  KlondikeMoveKind get kind => KlondikeMoveKind.values[code & _kindMask];

  /// For a [KlondikeMoveKind.move]: the pile the cards come from.
  int get from => (code >> _fromShift) & _fieldMask;

  /// For a [KlondikeMoveKind.move]: the pile the cards go onto.
  int get to => (code >> _toShift) & _fieldMask;

  /// For a [KlondikeMoveKind.move]: how many cards move, from the top of [from].
  int get count => (code >> _countShift) & _fieldMask;
}

/// Sheet §5's list of codes that are never a move. Each field has exactly one meaning, so no
/// two codes decode to the same move and a save can be compared code by code.
bool _isValidCode(int code) {
  if (code < 0 || code >= _codeLimit) return false;
  final kind = code & _kindMask;
  // Draw and recycle carry no fields: any other bit set makes another code for the same move.
  if (kind != 0) return code == 1 || code == 2;
  final from = (code >> _fromShift) & _fieldMask;
  final to = (code >> _toShift) & _fieldMask;
  final count = (code >> _countShift) & _fieldMask;
  if (from == stockPile || from >= pileCount) return false;
  if (to == stockPile || to == wastePile || to >= pileCount) return false;
  if (from == to || count == 0 || count > _maxCount) return false;
  if (isFoundation(from) && isFoundation(to)) return false;
  // The waste and the foundations only ever give or take their top card.
  final singleCard =
      from == wastePile || isFoundation(from) || isFoundation(to);
  return count == 1 || !singleCard;
}
