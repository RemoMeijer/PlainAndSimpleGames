import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/chess/deal.dart';
import 'package:plainsimplegames_core/games/chess/move.dart';
import 'package:plainsimplegames_core/games/chess/options.dart';
import 'package:plainsimplegames_core/games/chess/rules.dart';
import 'package:plainsimplegames_core/games/chess/state.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/sound.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
import '../../retro/grain.dart';
import '../../session/confirm_card.dart';
import '../../session/game_frame.dart';
import '../../session/game_screen.dart';
import '../../session/game_title.dart';
import '../../session/session_controller.dart';
import '../../session/settings.dart';
import '../../session/settings_menu.dart';
import '../../session/sound_effects.dart';
import '../../session/stats_panel.dart';
import '../../session/win_card.dart';
import 'board.dart';
import 'computer.dart';
import 'level_picker.dart';
import 'move_list.dart';
import 'move_log.dart';
import 'side_row.dart';
import 'sounds.dart';

typedef ChessController =
    SessionController<ChessOptions, ChessDeal, ChessState, ChessMove>;

const _rules = ChessRules();

/// The chess screen (docs/games/chess.md §9–§11; look.md §13.4) on the shared game frame
/// (§8.1): the board between the two sides' rows, Undo and New game. Against the bot the
/// player's side is at the bottom and the bot's row shows its thinking mark while it finds
/// its move; between two players White is at the bottom and nothing turns. Sideways the board
/// lies between the rails at full height, the bottom side's row in the left rail above Undo and
/// the top side's in the right rail under the title. The moves played stand in a line under the
/// lower row, sideways in a table under the top side's.
///
/// It only listens to [controller], which `SessionHost` owns. Its constructor fits
/// `GameEntry`'s screen function: `ChessScreen.new`.
class ChessScreen extends StatefulWidget {
  const ChessScreen(this.controller, this.settings, this.sound, {super.key});

  final ChessController controller;
  final SettingsController settings;
  final SoundEffects sound;

  @override
  State<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends State<ChessScreen> {
  ChessController get _game => widget.controller;

  /// The game as the screen last showed it: its groups, its state and its deal number. A change
  /// that adds one group to the same deal is a move, either side's, and is heard; an undo or a
  /// new game is not.
  late List<List<ChessMove>> _groups;
  late ChessState _shown;
  late Outcome _outcome;
  late int _shownSeed;
  final _log = ChessMoveLog();

  @override
  void initState() {
    super.initState();
    _remember(_game.groups);
    _game.addListener(_onGameChanged);
    _game.thinking.addListener(_onThinking);
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _game.thinking.removeListener(_onThinking);
    super.dispose();
  }

  void _remember(List<List<ChessMove>> groups) {
    _groups = groups;
    _shown = _game.state;
    _outcome = _game.outcome;
    _shownSeed = _game.seed;
    _log.follow(_shown);
  }

  void _onGameChanged() {
    final groups = _game.groups;
    if (_game.seed == _shownSeed && groups.length == _groups.length + 1) {
      for (final effect in moveSounds(_shown, groups.last.last, _game.state)) {
        widget.sound.play(effect);
      }
    }
    if (_outcome == Outcome.playing && _game.outcome != Outcome.playing) {
      _closeCards();
    }
    setState(() => _remember(groups));
  }

  /// Closes a question, the level card or the statistics when the bot's move ends the game
  /// under them: the result is the one card over the table (look.md §8.8), and a question like
  /// "This game isn't finished" is no longer true. Closing one answers no. The settings menu
  /// closes itself (`GameScreen.inert`).
  void _closeCards() {
    final screen = ModalRoute.of(context);
    if (screen == null || !screen.isActive || screen.isCurrent) return;
    Navigator.of(context).popUntil((route) => route == screen);
  }

  void _onThinking() => setState(() {});

  /// The move that led to the position on the board: the last group's, or before any, the
  /// bot's first move from the deal (sheet §4).
  ChessMove? get _lastMove =>
      _groups.isEmpty ? _game.deal.first : _groups.last.last;

  /// Moves as chess counts them, White's and Black's together: the bot's first move from the
  /// deal is one, and the last move counts even when only White made it.
  int get _moves {
    final plies = _groups.length + (_game.deal.first == null ? 0 : 1);
    return (plies + 1) ~/ 2;
  }

  bool get _playing => _game.started && _game.outcome == Outcome.playing;

  /// Whether the game on the table counts in the statistics: two-player games don't, so their
  /// questions don't say they will count as lost (sheet §2, §6).
  bool get _counted => _game.rules.statsKey(_game.options) != null;

  void _pressSound() => widget.sound.play(SoundEffect.press);

  /// The board hands over only legal moves; the sound comes with the change it makes.
  void _onMove(ChessMove move) => _game.play([move]);

  Future<void> _newGame({bool asked = false}) async {
    // Leaving a game being played abandons it (sheet §6, resigning): ask first.
    if (!asked && _playing) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await confirmAbandon(
        context,
        title: l10n.chessTitle,
        action: l10n.chessNewGame,
        onPress: _pressSound,
        counted: _counted,
      );
      if (!confirmed || !mounted) return;
    }
    _game.newGame();
    widget.sound.play(SoundEffect.deal);
  }

  static bool _same(ChessOptions a, ChessOptions b) =>
      (a.opponent, a.level, a.side) == (b.opponent, b.level, b.side);

  /// Saves [options] and uses them at once (D67): a game not being played starts again with
  /// them; one being played asks first, and keeps going if the player says no, the options
  /// waiting for the next game. Whether the question says the game counts as lost is the game
  /// on the table's, not the new options'. [menu] is the settings menu's context when it is
  /// open, so it closes before the question (one card at a time).
  Future<void> _applyOptions(ChessOptions options, {BuildContext? menu}) async {
    final rules = _game.rules;
    if (_same(widget.settings.optionsFor(rules), options)) return;
    widget.settings.setOptions(rules, options);
    // Back to the game on the table's own options (after a Cancel): nothing to ask or deal.
    if (_same(_game.options, options)) return;
    if (_playing) {
      if (menu != null) SettingsButton.close(menu);
      final l10n = AppLocalizations.of(context);
      final now = await confirmOptionsNow(
        context,
        title: l10n.chessTitle,
        action: l10n.chessNewGame,
        onPress: _pressSound,
        counted: _counted,
      );
      if (!now || !mounted) return;
    }
    await _newGame(asked: true);
  }

  void _home() => unawaited(Navigator.maybePop(context));

  /// Where the board lies (look.md §8.1): sideways, between the rails at full height, on a
  /// screen wider than tall where that gives a bigger board than upright with its two rows.
  /// The board takes its size first; the rails share the width left.
  FrameRails? _place(BoardRoom room) {
    final area = room.area;
    final upright = ChessUprightLayout.fit(
      Size(area.width, area.height - room.top - room.bottom),
      ChessSideRow.heightFor(MediaQuery.textScalerOf(context)),
    ).board.width;
    const margin = ChessUprightLayout.sidewaysMargin;
    final sideways = math.min(
      area.height - 2 * margin,
      area.width - 2 * room.rail - 2 * margin,
    );
    if (area.width <= area.height || sideways <= upright) return null;
    final width = math.max(room.rail, (area.width - sideways - 2 * margin) / 2);
    return (
      left: Rect.fromLTWH(0, 0, width, area.height),
      right: Rect.fromLTWH(area.width - width, 0, width, area.height),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final f = GameFrame.of(
      context,
      chipLabels: [l10n.chessUndo, l10n.chessNewGame],
      place: _place,
    );
    final state = _game.state;
    final ended = _game.outcome != Outcome.playing;
    final thinking = _game.thinking.value;
    final human = state.human;
    // Against the bot the player's side is at the bottom; between two players White (C9).
    final bottom = human ?? ChessSide.white;
    final top = bottom == ChessSide.white ? ChessSide.black : ChessSide.white;
    final material = ChessMaterial.of(state.board);
    Widget row(ChessSide side, {required bool stacked}) => ChessSideRow(
      name: _sideName(l10n, side, human),
      captured: material.capturedBy(side),
      ahead: material.aheadOf(side),
      thinking: thinking && human != null && side != human,
      stacked: stacked,
    );
    final board = ChessBoard(
      state: state,
      onMove: _onMove,
      lastMove: _lastMove,
      flipped: bottom == ChessSide.black,
      // No premoves (sheet §9), and nothing after the end.
      enabled: !ended && !thinking && !chessBotToMove(state),
      onCant: (_) => widget.sound.play(SoundEffect.cant),
    );
    final undo = RetroChipButton(
      semanticLabel: l10n.chessUndo,
      label: l10n.chessUndo,
      alignStart: f.sideways,
      icon: const Icon(Icons.undo),
      // Also while the bot thinks: it stops it and takes back the player's move (sheet §9).
      onPressed: _game.canUndo && !ended ? () => _game.undo() : null,
    );
    final newGame = RetroChipButton(
      semanticLabel: l10n.chessNewGame,
      label: l10n.chessNewGame,
      alignStart: f.sideways,
      icon: const Icon(Icons.refresh),
      onPressed: () => unawaited(_newGame()),
    );
    final box = f.boardBox;
    final scaler = MediaQuery.textScalerOf(context);
    final rowHeight = ChessSideRow.heightFor(scaler);
    final listHeight = ChessMoveList.heightFor(scaler);
    // Between the top side's row and the move table in the right rail.
    const tableGap = 12.0;
    return GameScreen(
      frame: f,
      name: l10n.chessTitle,
      background: _TablePainter(colors.msTable),
      board: Padding(
        padding: EdgeInsets.fromLTRB(
          box.left,
          box.top,
          f.area.width - box.right,
          f.area.height - box.bottom,
        ),
        child: f.sideways
            ? Padding(
                padding: const EdgeInsets.all(
                  ChessUprightLayout.sidewaysMargin,
                ),
                child: Center(child: board),
              )
            : LayoutBuilder(
                builder: (context, room) {
                  final layout = ChessUprightLayout.fit(
                    room.biggest,
                    rowHeight,
                    list: listHeight,
                    left: f.left - f.edgeLeft + GameFrame.homeInset,
                    right: f.right - f.edgeRight + GameFrame.homeInset,
                  );
                  return Stack(
                    children: [
                      Positioned.fromRect(
                        rect: layout.top,
                        child: row(top, stacked: false),
                      ),
                      Positioned.fromRect(rect: layout.board, child: board),
                      Positioned.fromRect(
                        rect: layout.bottom,
                        child: row(bottom, stacked: false),
                      ),
                      if (layout.list case final list?)
                        Positioned.fromRect(
                          rect: list,
                          child: ChessMoveList(notes: _log.notes),
                        ),
                    ],
                  );
                },
              ),
      ),
      // Upright: the board itself keeps out of drags from the side zones.
      wideBoard: !f.sideways,
      title: GameTitle(
        title: l10n.chessTitle,
        status: _status(l10n),
        color: colors.hud,
        statusColor: colors.hudSoft,
      ),
      settings: widget.settings,
      settingsRows: _settingsRows,
      stats: (
        resetMessage: l10n.chessResetMessage,
        sections: _statsSections(l10n),
        read: () => _game.stats,
        reset: _game.clearStats,
        width: StatsPanel.defaultWidth,
      ),
      onHome: _home,
      onPress: _pressSound,
      start: undo,
      end: newGame,
      middle: f.sideways ? row(bottom, stacked: true) : null,
      railContent: f.sideways
          ? LayoutBuilder(
              builder: (context, room) {
                final side = row(top, stacked: true);
                final table =
                    room.maxHeight -
                    ChessSideRow.stackedHeightFor(scaler) -
                    tableGap;
                // Two rows of the table at least, or none: the side's row alone shrinks to a
                // low window.
                if (table < 2.5 * listHeight) return side;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    side,
                    const SizedBox(height: tableGap),
                    Flexible(
                      child: ChessMoveList(notes: _log.notes, stacked: true),
                    ),
                  ],
                );
              },
            )
          : null,
      // Only one card over the table (look.md §8.8): no menu or panel over the result.
      inert: ended,
      ended: ended,
      win: ended ? _resultCard(l10n, state) : null,
    );
  }

  /// The result on the shared win card (sheet §11): how the game ended as its caption, who won
  /// as its headline, and the number of moves; no time. The sheet's one line ("You won ·
  /// Checkmate") is 270–330 pt at the headline's size, wider than the card's 256.
  Widget _resultCard(AppLocalizations l10n, ChessState state) {
    final result = switch ((state.human, _game.outcome)) {
      (_, Outcome.drawn) => 'drawn',
      // Between two players the side to move is the one mated.
      (null, _) => state.whiteToMove ? 'black' : 'white',
      (_, Outcome.won) => 'won',
      _ => 'lost',
    };
    return WinCard(
      title: l10n.chessEnd(_rules.ending(state)!.name),
      headline: l10n.chessResult(result),
      figures: [WinFigure(number: '$_moves', label: l10n.chessWinMoves)],
      againLabel: l10n.chessNewGame,
      onHome: _home,
      onAgain: () => unawaited(_newGame()),
    );
  }

  /// Under the title: the level of the game on the table, or "2 players"; the settings may
  /// already hold the next game's.
  String _status(AppLocalizations l10n) => switch (_game.options) {
    ChessOptions(opponent: ChessOpponent.two) => l10n.chessTwoPlayers,
    final options => l10n.chessLevelLabel(options.level),
  };

  /// A side's row name: Bot and You against the bot, White and Black between two players.
  static String _sideName(
    AppLocalizations l10n,
    ChessSide side,
    ChessSide? human,
  ) => switch (human) {
    null => side == ChessSide.white ? l10n.chessWhite : l10n.chessBlack,
    _ => side == human ? l10n.chessYou : l10n.chessBot,
  };

  /// The statistics panel's blocks: one per bot level, with draws and no best time (sheet §2).
  List<StatsSection> _statsSections(AppLocalizations l10n) => [
    for (var level = minLevel; level <= maxLevel; level++)
      StatsSection(
        heading: l10n.chessLevelLabel(level),
        game: _game.rules.id,
        key: _game.rules.statsKey(
          ChessOptions(
            opponent: ChessOpponent.bot,
            level: level,
            side: ChessSidePick.white,
          ),
        )!,
        canDraw: true,
        keepsBestTime: false,
      ),
  ];

  /// Chess's own rows of the settings menu (sheet §2, §11): Opponent, then the bot's Level and
  /// Your side, which mean nothing between two players and are hidden then. Each applies at
  /// once (D67).
  List<SettingsRow<Object?>> _settingsRows(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = widget.settings.optionsFor(_game.rules);
    ChessOptions changed({
      ChessOpponent? opponent,
      int? level,
      ChessSidePick? side,
    }) => ChessOptions(
      opponent: opponent ?? now.opponent,
      level: level ?? now.level,
      side: side ?? now.side,
    );
    return [
      SettingsRow<ChessOpponent>(
        label: l10n.chessSettingOpponent,
        value: now.opponent,
        choices: [
          (
            value: ChessOpponent.bot,
            label: l10n.chessBot,
            semanticLabel: l10n.chessOpponentBotLabel,
          ),
          (
            value: ChessOpponent.two,
            label: l10n.chessTwoPlayers,
            semanticLabel: l10n.chessOpponentTwoLabel,
          ),
        ],
        onChanged: (opponent) => unawaited(
          _applyOptions(changed(opponent: opponent), menu: context),
        ),
      ),
      if (now.opponent == ChessOpponent.bot) ...[
        // An unlit chip with the level and a ›: it opens the level card.
        SettingsRow<int>.button(
          label: l10n.chessSettingLevel,
          value: now.level,
          buttonText: l10n.chessLevelNumber(now.level),
          buttonSemantics: l10n.chessLevelButton(now.level),
          onOpen: () async {
            SettingsButton.close(context);
            final picked = await pickLevel(
              this.context,
              now.level,
              onPress: _pressSound,
            );
            if (picked == null || !mounted) return;
            await _applyOptions(changed(level: picked));
          },
        ),
        SettingsRow<ChessSidePick>(
          label: l10n.chessSettingSide,
          value: now.side,
          choices: [
            (
              value: ChessSidePick.white,
              label: l10n.chessWhite,
              semanticLabel: l10n.chessSideWhiteLabel,
            ),
            (
              value: ChessSidePick.black,
              label: l10n.chessBlack,
              semanticLabel: l10n.chessSideBlackLabel,
            ),
            (
              value: ChessSidePick.random,
              label: l10n.chessSideRandom,
              semanticLabel: l10n.chessSideRandomLabel,
            ),
          ],
          onChanged: (side) =>
              unawaited(_applyOptions(changed(side: side), menu: context)),
        ),
      ],
    ];
  }
}

/// Where the board and the two sides' rows lie upright in the frame's board box (sheet §11):
/// the top side's row, the board square, full width less the margins, the bottom side's row and
/// the move list, together in the middle of the box's height. The board reaches further out than
/// the rest, which lines up with the Home and settings chips, clear of the gesture zones.
@immutable
final class ChessUprightLayout {
  /// For a box of [size], rows [row] high (see [ChessSideRow.heightFor]) and a move list
  /// [list] high. The board comes first: in a box so low that the list would take more than a
  /// tenth of it (a split screen), there is no list. The rows and the list keep [left] and
  /// [right] from the box's sides, or lie as wide as a board that is narrower than that.
  factory ChessUprightLayout.fit(
    Size size,
    double row, {
    double list = 0,
    double left = 0,
    double right = 0,
  }) {
    double boardOver(double extra) => math.max(
      0,
      math.min(
        size.width - 2 * side,
        size.height - 2 * margin - 2 * row - above - below - extra,
      ),
    );
    var extra = list == 0 ? 0.0 : beforeList + list;
    if (boardOver(extra) < .9 * boardOver(0)) extra = 0;
    final board = boardOver(extra);
    final y = math.max(
      0.0,
      (size.height - 2 * row - above - below - board - extra) / 2,
    );
    final x = (size.width - board) / 2;
    final rowX = math.max(x, left);
    final width = math.max(0.0, size.width - rowX - math.max(x, right));
    final bottom = y + row + above + board + below;
    return ChessUprightLayout._(
      top: Rect.fromLTWH(rowX, y, width, row),
      board: Rect.fromLTWH(x, y + row + above, board, board),
      bottom: Rect.fromLTWH(rowX, bottom, width, row),
      list: extra == 0
          ? null
          : Rect.fromLTWH(rowX, bottom + row + beforeList, width, list),
    );
  }

  const ChessUprightLayout._({
    required this.top,
    required this.board,
    required this.bottom,
    required this.list,
  });

  /// In the box's coordinates.
  final Rect top, board, bottom;

  /// The move list's, or null where it has no room.
  final Rect? list;

  /// At the board's sides: a 374 pt board on a 390 pt phone (look.md §13.4).
  static const side = 8.0;

  /// Above the top row and under the bottom one, at least.
  static const margin = 10.0;

  /// Between the top row and the board.
  static const above = 6.0;

  /// Under the board, past its edge strip and shadow, before the bottom row.
  static const below = 10.0;

  /// Between the bottom row and the move list.
  static const beforeList = 8.0;

  /// Sideways: around the board between the rails.
  static const sidewaysMargin = 10.0;
}

/// The table: Minesweeper's stone (look.md §13.4, a placeholder until the product owner picks
/// chess's own, §17) with the paper grain over it.
class _TablePainter extends CustomPainter {
  _TablePainter(Color color)
    : _fill = Paint()..color = color,
      super(repaint: RetroGrain.tile);

  final Paint _fill;

  @override
  void paint(Canvas canvas, Size size) {
    final field = Offset.zero & size;
    canvas.drawRect(field, _fill);
    if (RetroGrain.paint case final grain?) canvas.drawRect(field, grain);
  }

  @override
  bool shouldRepaint(_TablePainter old) => old._fill.color != _fill.color;
}
