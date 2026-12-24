import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/notation.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/type.dart';
import 'colors.dart';

/// The game's moves in chess notation (docs/games/chess.md §11, look.md §13.4), the newest
/// one marked as the last move is on the board. Upright it is one line under the board's lower
/// row, which starts at the left and, once it is full, keeps the newest move in sight; earlier
/// ones are a swipe away. [stacked], in a sideways rail, it is a table: number, White, Black.
///
/// Only to read: a tap does nothing. Empty until the first move, but as tall as ever, so that
/// nothing moves when it comes.
class ChessMoveList extends StatefulWidget {
  const ChessMoveList({required this.notes, this.stacked = false, super.key});

  /// White's first move first.
  final List<MoveNotation> notes;
  final bool stacked;

  /// The table's width at most.
  static const maxTableWidth = 200.0;

  static const _fontSize = 13.0;

  /// Around a move's text, where its mark shows; the table and the line both space by it.
  static const _pad = EdgeInsets.symmetric(horizontal: 5, vertical: 1);

  static const _text = TextStyle(
    fontFamily: RetroType.fontFamily,
    fontSize: _fontSize,
    fontWeight: FontWeight.w700,
    height: 1.25,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// The height of the line, and of a row of the table, with [scaler], the system text scale.
  static double heightFor(TextScaler scaler) =>
      math.max(24, scaler.scale(_fontSize) * 1.25 + 8);

  @override
  State<ChessMoveList> createState() => _ChessMoveListState();
}

class _ChessMoveListState extends State<ChessMoveList> {
  /// Both lists are laid out from their end, so 0 is the newest move.
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(ChessMoveList old) {
    super.didUpdateWidget(old);
    // A change brings the newest move back into sight, wherever the player had swiped to.
    if (!identical(old.notes, widget.notes) && _scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = ChessColors.of(context);
    final row = ChessMoveList.heightFor(MediaQuery.textScalerOf(context));
    if (widget.notes.isEmpty) {
      return SizedBox(height: widget.stacked ? 0 : row);
    }
    final hairline = BorderSide(
      color: colors.retro.hudSoft.withValues(alpha: .3),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.chessMoves,
      child: widget.stacked
          ? ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ChessMoveList.maxTableWidth,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(border: Border(top: hairline)),
                child: _table(l10n, colors, row),
              ),
            )
          : Container(
              height: row,
              decoration: BoxDecoration(
                border: Border(top: hairline, bottom: hairline),
              ),
              alignment: Alignment.centerLeft,
              child: _line(l10n, colors),
            ),
    );
  }

  Widget _line(AppLocalizations l10n, ChessColors colors) {
    final count = widget.notes.length;
    return ListView.builder(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      reverse: true,
      // Only as wide as its moves, so that a short game starts at the left.
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      itemCount: count,
      itemBuilder: (context, i) {
        final ply = count - 1 - i;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (ply.isEven)
              Padding(
                padding: EdgeInsets.only(left: ply == 0 ? 0 : 6),
                child: _number(l10n, colors, ply ~/ 2 + 1),
              ),
            _move(l10n, colors, ply),
          ],
        );
      },
    );
  }

  Widget _table(AppLocalizations l10n, ChessColors colors, double height) {
    final rows = (widget.notes.length + 1) ~/ 2;
    Widget cell(int ply) => Align(
      alignment: Alignment.centerLeft,
      child: ply < widget.notes.length
          // Its own node: a row's two moves would be read as one.
          ? Semantics(
              container: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _move(l10n, colors, ply),
              ),
            )
          : null,
    );
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      shrinkWrap: true,
      padding: const EdgeInsets.only(top: 4),
      itemExtent: height,
      itemCount: rows,
      itemBuilder: (context, i) {
        final row = rows - 1 - i;
        return Row(
          children: [
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _number(l10n, colors, row + 1),
                ),
              ),
            ),
            Expanded(flex: 5, child: cell(2 * row)),
            Expanded(flex: 5, child: cell(2 * row + 1)),
          ],
        );
      },
    );
  }

  /// The number a pair of moves has; a screen reader hears it with each move instead.
  Widget _number(AppLocalizations l10n, ChessColors colors, int number) =>
      ExcludeSemantics(
        child: Text(
          l10n.chessMoveNumber(number),
          style: ChessMoveList._text.copyWith(color: colors.retro.hudSoft),
          maxLines: 1,
        ),
      );

  Widget _move(AppLocalizations l10n, ChessColors colors, int ply) {
    final note = widget.notes[ply];
    final newest = ply == widget.notes.length - 1;
    final text = Padding(
      padding: ChessMoveList._pad,
      child: Text(
        chessMoveText(l10n, note),
        semanticsLabel: chessMoveLabel(l10n, note, ply),
        style: ChessMoveList._text.copyWith(
          // Ink on the mark: at night the table's light text is too faint on it.
          color: newest ? colors.retro.ink : colors.retro.hud,
        ),
        maxLines: 1,
      ),
    );
    if (!newest) return text;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.lastMove,
        borderRadius: const BorderRadius.all(Radius.circular(4)),
      ),
      child: text,
    );
  }
}

/// The keywords of the piece types in the ARB texts; a pawn has a name but no letter.
const _pieceNames = [
  'none',
  'pawn',
  'knight',
  'bishop',
  'rook',
  'queen',
  'king',
];

String _file(AppLocalizations l10n, int square) =>
    l10n.chessFile(squareName(square)[0]);

String _square(AppLocalizations l10n, int square) =>
    '${_file(l10n, square)}${rankOf(square) + 1}';

/// [note] as it is printed: "Nf3", "exd5", "e8=Q", "O-O", with + or # behind it.
String chessMoveText(AppLocalizations l10n, MoveNotation note) {
  if (note.castling) {
    return l10n.chessCastlingText(note.long ? 'long' : 'short', note.mark.name);
  }
  return l10n.chessMoveText(
    l10n.chessPieceLetter(_pieceNames[note.piece]),
    '${note.showsFile ? _file(l10n, note.from) : ''}'
        '${note.showsRank ? rankOf(note.from) + 1 : ''}',
    '${note.takes}',
    _square(l10n, note.to),
    note.promotion == empty
        ? 'none'
        : l10n.chessPieceLetter(_pieceNames[note.promotion]),
    note.mark.name,
  );
}

/// [note], the game's move number [ply] from 0, as a screen reader says it.
String chessMoveLabel(AppLocalizations l10n, MoveNotation note, int ply) {
  final number = ply ~/ 2 + 1;
  final side = ply.isEven ? 'white' : 'black';
  if (note.castling) {
    final way = note.long ? 'long' : 'short';
    return l10n.chessCastlingLabel(number, side, way, note.mark.name);
  }
  return l10n.chessMoveLabel(
    number,
    side,
    _pieceNames[note.piece],
    _square(l10n, note.from),
    '${note.takes}',
    _square(l10n, note.to),
    _pieceNames[note.promotion],
    note.mark.name,
  );
}
