import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/sudoku/bank.dart';
import 'package:plainsimplegames_core/games/sudoku/deal.dart';
import 'package:plainsimplegames_core/games/sudoku/move.dart';
import 'package:plainsimplegames_core/games/sudoku/options.dart';
import 'package:plainsimplegames_core/games/sudoku/state.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/sound.dart';
import '../../retro/background.dart';
import '../../retro/chip_button.dart';
import '../../retro/colors.dart';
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
import 'board_painter.dart';
import 'input.dart';
import 'layout.dart';
import 'pad.dart';
import 'prefs.dart';
import 'sounds.dart';

typedef SudokuController =
    SessionController<SudokuOptions, SudokuDeal, SudokuState, SudokuMove>;

/// The Sudoku screen (docs/games/sudoku.md §7, §10; look.md §13.3) on the shared game frame
/// (§8.1): the board, the number pad, Pen | Pencil and Cell first | Number first, Undo and New
/// game. Upright the pad lies under the board, the toggles under it, and Undo and New game
/// in the bottom corners; sideways
/// the board lies between the rails, the pad in the right rail under the title, the toggles
/// in the left rail above Undo.
///
/// It only listens to [controller], which `SessionHost` owns. Its constructor fits
/// `GameEntry`'s screen function: `SudokuScreen.new`.
class SudokuScreen extends StatefulWidget {
  const SudokuScreen(this.controller, this.settings, this.sound, {super.key});

  final SudokuController controller;
  final SettingsController settings;
  final SoundEffects sound;

  @override
  State<SudokuScreen> createState() => _SudokuScreenState();
}

class _SudokuScreenState extends State<SudokuScreen>
    with TickerProviderStateMixin {
  SudokuController get _game => widget.controller;

  /// Pen each time the screen opens; the input order as the player last left it (sheet §7).
  late SudokuInput _input = SudokuInput(
    order: widget.settings.prefsFor(sudokuPrefs).input,
  );

  /// The small shake of a refused tap (look.md §10.5), and what it shakes.
  late final _shake = AnimationController(vsync: this, duration: shakeDuration);
  Refused? _refused;

  /// The win's box-by-box lift (look.md §13.3), then the win card's entrance (§9).
  late final _lift = AnimationController(vsync: this, duration: liftDuration)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _showWin();
    });
  late final _win = AnimationController(vsync: this, duration: winRise);

  /// Whether the win card is up, or rising.
  bool _cardUp = false;

  bool get _won => _game.outcome == Outcome.won;

  bool get _animate => !MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _game.addListener(_onGameChanged);
    // A game that is already won (it can't be loaded so, but a controller may hold one) shows
    // its card at once.
    if (_won) {
      _cardUp = true;
      _win.value = 1;
    }
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _shake.dispose();
    _lift.dispose();
    _win.dispose();
    super.dispose();
  }

  void _onGameChanged() {
    if (_won && !_cardUp && !_lift.isAnimating) {
      // The nine boxes lift and settle, then the card rises; reduced motion skips the lift.
      _animate ? unawaited(_lift.forward(from: 0)) : _showWin();
    } else if (!_won && (_cardUp || _lift.isAnimating)) {
      // A new game: the table comes back.
      _lift.reset();
      _win.value = 0;
      _cardUp = false;
    }
    setState(() {});
  }

  void _showWin() {
    if (_cardUp || !mounted) return;
    setState(() => _cardUp = true);
    widget.sound.play(SoundEffect.place);
    _animate ? unawaited(_win.forward(from: 0)) : _win.value = 1;
  }

  void _pressSound() => widget.sound.play(SoundEffect.press);

  void _onCellTap(int cell) => _handle(_input.tapCell(_game.state, cell));

  void _onKey(int key) => _handle(_input.tapKey(_game.state, key));

  /// Takes a tap's result: the new choices, then the move, or the shake and the "can't" sound.
  /// A refused tap never reaches the session (sheet §6).
  void _handle(SudokuTap tap) {
    setState(() => _input = tap.input);
    if (tap.move case final move?) {
      final before = _game.state;
      if (_game.play([move]) != null) {
        for (final effect in moveSounds(before, move, _game.state)) {
          widget.sound.play(effect);
        }
      }
    } else if (tap.refused case final refused?) {
      widget.sound.play(SoundEffect.cant);
      if (_animate) {
        setState(() => _refused = refused);
        unawaited(_shake.forward(from: 0));
      }
    }
  }

  void _setPencil(bool pencil) =>
      setState(() => _input = _input.withPencil(pencil));

  /// Remembered for the next time (sheet §2); switching clears the selection (§7).
  void _setOrder(InputOrder order) {
    if (order == _input.order) return;
    widget.settings.setPrefs(sudokuPrefs, SudokuPrefs(input: order));
    setState(() => _input = _input.withOrder(order));
  }

  /// The chip's press is its sound: the sheet gives undo none of its own (§6).
  void _undo() => _game.undo();

  bool get _playing => _game.started && _game.outcome == Outcome.playing;

  Future<void> _newGame({bool asked = false}) async {
    // Leaving a game being played abandons it and counts as lost (sheet §9): ask first.
    if (!asked && _playing) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await confirmAbandon(
        context,
        title: l10n.sudokuTitle,
        action: l10n.sudokuNewGame,
        onPress: _pressSound,
      );
      if (!confirmed || !mounted) return;
    }
    setState(() => _input = _input.cleared);
    _game.newGame();
    widget.sound.play(SoundEffect.deal);
  }

  /// Saves the level and uses it at once (D67): a game not being played is dealt again; one
  /// being played asks first, and keeps going if the player says no, the level waiting for the
  /// next game. [menu] is the settings menu's context, closed before the question.
  Future<void> _applyLevel(BankLevel level, BuildContext menu) async {
    final rules = _game.rules;
    if (widget.settings.optionsFor(rules).level == level) return;
    widget.settings.setOptions(rules, SudokuOptions(level: level));
    // Back to the game on the table's own level (after a Cancel): nothing to ask or deal.
    if (_game.options.level == level) return;
    if (_playing) {
      SettingsButton.close(menu);
      final l10n = AppLocalizations.of(context);
      final now = await confirmOptionsNow(
        context,
        title: l10n.sudokuTitle,
        action: l10n.sudokuNewGame,
        onPress: _pressSound,
      );
      if (!now || !mounted) return;
    }
    await _newGame(asked: true);
  }

  void _home() => unawaited(Navigator.maybePop(context));

  /// Where the board lies (look.md §8.1): sideways, between the rails at full height, on a
  /// screen wider than tall where that gives a bigger board than upright with its pad. The
  /// board takes its size first; the rails share the width left, the right one wide enough for
  /// three keys.
  FrameRails? _place(BoardRoom room) {
    final area = room.area;
    final upright = SudokuUprightLayout.boardIn(
      Size(area.width, area.height - room.top - room.bottom),
    );
    final rail = math.max(room.rail, SudokuSideways.padRail);
    const margin = SudokuSideways.margin;
    final sideways = math.min(
      area.height - 2 * margin,
      area.width - 2 * rail - 2 * margin,
    );
    if (area.width <= area.height || sideways <= upright) return null;
    final width = math.max(rail, (area.width - sideways - 2 * margin) / 2);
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
      chipLabels: [l10n.sudokuUndo, l10n.sudokuNewGame],
      place: _place,
    );
    final state = _game.state;
    final won = _won;
    // The level of the game on the table: the settings may already hold the next one's.
    final level = _game.rules.statsKey(_game.options)!;
    final undo = RetroChipButton(
      semanticLabel: l10n.sudokuUndo,
      label: l10n.sudokuUndo,
      alignStart: f.sideways,
      icon: const Icon(Icons.undo),
      onPressed: _game.canUndo && !won ? _undo : null,
    );
    final newGame = RetroChipButton(
      semanticLabel: l10n.sudokuNewGame,
      label: l10n.sudokuNewGame,
      alignStart: f.sideways,
      icon: const Icon(Icons.refresh),
      onPressed: () => unawaited(_newGame()),
    );
    final toggles = [
      SudokuToggle<bool>(
        value: _input.pencil,
        choices: [
          (
            value: false,
            label: l10n.sudokuPen,
            semanticLabel: l10n.sudokuPenLabel,
          ),
          (
            value: true,
            label: l10n.sudokuPencil,
            semanticLabel: l10n.sudokuPencilLabel,
          ),
        ],
        onChanged: _setPencil,
      ),
      SudokuToggle<InputOrder>(
        value: _input.order,
        choices: [
          (
            value: InputOrder.cellFirst,
            label: l10n.sudokuCellFirst,
            semanticLabel: l10n.sudokuCellFirstLabel,
          ),
          (
            value: InputOrder.numberFirst,
            label: l10n.sudokuNumberFirst,
            semanticLabel: l10n.sudokuNumberFirstLabel,
          ),
        ],
        onChanged: _setOrder,
      ),
    ];
    const gap = GameFrame.chipGap;
    // Sideways the toggles lie in the left rail; upright in a row of their own under the pad.
    final middle = f.sideways
        ? LayoutBuilder(
            // A window lower than any phone still shrinks them rather than covering Undo.
            builder: (context, box) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: box.maxWidth,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    toggles[0],
                    const SizedBox(height: gap),
                    toggles[1],
                  ],
                ),
              ),
            ),
          )
        : null;
    // The pad and the toggles are the game's chips: they fade out with them (§9).
    Widget fading(Widget child) => IgnorePointer(
      ignoring: _cardUp,
      child: Opacity(
        opacity: _cardUp ? chipsLeft(_win.value) : 1,
        child: child,
      ),
    );
    final counts = List.filled(9, 0);
    for (final n in state.cells) {
      if (n != 0) counts[n - 1]++;
    }
    Widget pad({required bool upright}) => SudokuPad(
      counts: counts,
      onKey: _onKey,
      upright: upright,
      picked: _input.order == InputOrder.numberFirst ? _input.picked : null,
      shakeKey: _refused?.key == true ? _refused?.at : null,
      shake: _shake,
    );
    final board = SudokuBoard(
      state: state,
      onCellTap: _onCellTap,
      selected: _input.order == InputOrder.cellFirst ? _input.selected : null,
      number: _input.highlighted(state),
      shakeCell: _refused?.key == false ? _refused?.at : null,
      shake: _shake,
      lift: _lift,
    );
    final box = f.boardBox;
    return ListenableBuilder(
      listenable: _win,
      builder: (context, _) => GameScreen(
        frame: f,
        name: l10n.sudokuTitle,
        background: BackgroundPainter.sudoku(colors, top: f.topBar),
        board: Padding(
          padding: EdgeInsets.fromLTRB(
            box.left,
            box.top,
            f.area.width - box.right,
            f.area.height - box.bottom,
          ),
          child: f.sideways
              ? Padding(
                  padding: const EdgeInsets.all(SudokuSideways.margin),
                  child: Center(child: board),
                )
              : LayoutBuilder(
                  builder: (context, room) {
                    final layout = SudokuUprightLayout.fit(room.biggest);
                    return Stack(
                      children: [
                        Positioned.fromRect(rect: layout.board, child: board),
                        Positioned.fromRect(
                          rect: layout.pad,
                          child: fading(pad(upright: true)),
                        ),
                        Positioned.fromRect(
                          rect: layout.toggles,
                          child: fading(
                            Row(
                              children: [
                                Expanded(child: toggles[0]),
                                const SizedBox(width: gap),
                                Expanded(child: toggles[1]),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
        title: GameTitle(
          title: l10n.sudokuTitle,
          status: _levelName(l10n, level),
          color: colors.hud,
          statusColor: colors.hudSoft,
        ),
        settings: widget.settings,
        settingsRows: _settingsRows,
        stats: (
          resetMessage: l10n.sudokuResetMessage,
          sections: _statsSections(l10n),
          read: () => _game.stats,
          reset: _game.clearStats,
          width: StatsPanel.defaultWidth,
        ),
        onHome: _home,
        onPress: _pressSound,
        start: undo,
        end: newGame,
        middle: middle,
        middleHeight: 2 * SudokuToggle.height + gap,
        railContent: f.sideways ? pad(upright: false) : null,
        // From the winning move on, so no menu or panel is open when the card rises.
        inert: won,
        ended: _cardUp,
        winProgress: _win.value,
        win: _cardUp
            ? WinCard(
                title: l10n.sudokuTitle,
                headline: l10n.sudokuWon,
                figures: [
                  WinFigure(
                    number: clockText(l10n, _game.elapsedMs),
                    label: l10n.sudokuWinTime,
                  ),
                  WinFigure(
                    number: _levelName(l10n, level),
                    label: l10n.sudokuWinLevel,
                  ),
                ],
                againLabel: l10n.sudokuNewGame,
                onHome: _home,
                onAgain: () => unawaited(_newGame()),
              )
            : null,
      ),
    );
  }

  static String _levelName(AppLocalizations l10n, String key) => switch (key) {
    'medium' => l10n.sudokuMedium,
    'hard' => l10n.sudokuHard,
    _ => l10n.sudokuEasy,
  };

  /// The statistics panel's blocks: one per level (sheet §2).
  List<StatsSection> _statsSections(AppLocalizations l10n) => [
    for (final level in BankLevel.values)
      StatsSection(
        heading: _levelName(l10n, level.name),
        game: _game.rules.id,
        key: _game.rules.statsKey(SudokuOptions(level: level))!,
      ),
  ];

  /// Sudoku's own row of the settings menu: Level, which applies at once (sheet §2, D67).
  List<SettingsRow<Object?>> _settingsRows(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rules = _game.rules;
    return [
      SettingsRow<BankLevel>(
        label: l10n.sudokuSettingLevel,
        value: widget.settings.optionsFor(rules).level,
        choices: [
          for (final level in BankLevel.values)
            (
              value: level,
              label: _levelName(l10n, level.name),
              semanticLabel: l10n.sudokuLevelLabel(
                _levelName(l10n, level.name),
              ),
            ),
        ],
        onChanged: (level) => unawaited(_applyLevel(level, context)),
      ),
    ];
  }
}
