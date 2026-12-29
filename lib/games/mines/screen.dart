import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/mines/deal.dart';
import 'package:plainsimplegames_core/games/mines/move.dart';
import 'package:plainsimplegames_core/games/mines/options.dart';
import 'package:plainsimplegames_core/games/mines/state.dart';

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
import 'board_picker.dart';
import 'layout.dart';
import 'sounds.dart';

typedef MinesController =
    SessionController<MinesOptions, MinesDeal, MinesState, MinesMove>;

/// The Minesweeper screen (docs/games/mines.md §9, §10; look.md §13.2): the board on the stone
/// table, the title with mines left and the clock, Home, settings and statistics chips, a
/// flag-mode chip and New game. No Undo (sheet §9).
///
/// It lies on the shared game frame (look.md §8.1): upright the rare chips sit in the top bar
/// and Flag and New game at the bottom; sideways they lie, labelled, in the rails, Flag at the
/// bottom of the left rail under the thumb, New game at the top of the right one.
///
/// It only listens to [controller], which `SessionHost` owns. Its constructor fits
/// `GameEntry`'s screen function: `MinesScreen.new`.
class MinesScreen extends StatefulWidget {
  const MinesScreen(this.controller, this.settings, this.sound, {super.key});

  final MinesController controller;

  final SettingsController settings;

  final SoundEffects sound;

  @override
  State<MinesScreen> createState() => _MinesScreenState();
}

class _MinesScreenState extends State<MinesScreen> {
  MinesController get _game => widget.controller;

  /// Whether a tap places a flag rather than opening a cell (sheet §7).
  bool _flagMode = false;

  /// Ticks the clock on screen once a second while the game is being played.
  Timer? _clock;

  late final AppLifecycleListener _lifecycle;

  /// False while the app is hidden: nothing is seen, so nothing ticks (ARCHITECTURE §9). The
  /// listener only reports changes, so it starts from what the binding already knows.
  bool _onScreen = switch (WidgetsBinding.instance.lifecycleState) {
    null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => false,
  };

  bool get _playing => _game.started && _game.outcome == Outcome.playing;

  /// The waiting card is up (sheet §4.4), and, later, with its hint that fewer mines are faster.
  bool _waiting = false;
  bool _slow = false;
  Timer? _waitTimer;
  Timer? _slowTimer;

  /// The state the last sounds were worked out from.
  late MinesState _heard;
  late int _heardSeed;

  @override
  void initState() {
    super.initState();
    _heard = _game.state;
    _heardSeed = _game.seed;
    _game.addListener(_onGameChanged);
    _game.generating.addListener(_onGenerating);
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _onScreen = false;
        _runClock();
      },
      onShow: () {
        _onScreen = true;
        _runClock();
        // At once, not on the first tick.
        setState(() {});
      },
    );
    _runClock();
    _onGenerating();
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _game.generating.removeListener(_onGenerating);
    _lifecycle.dispose();
    _clock?.cancel();
    _waitTimer?.cancel();
    _slowTimer?.cancel();
    super.dispose();
  }

  void _onGameChanged() {
    final after = _game.state;
    // A new game or a cancel brings a new seed and makes no sound; the first move keeps its seed
    // and is heard when its deal arrives, from the empty board it was played on.
    if (after.dealt && _game.seed == _heardSeed) {
      for (final effect in moveSounds(_heard, after)) {
        widget.sound.play(effect);
      }
    }
    _heard = after;
    _heardSeed = _game.seed;
    _runClock();
    setState(() {});
  }

  /// A quick deal shows no card; a slow one shows it after ~0.5 s, with its hint after ~15 s,
  /// until the deal arrives or the player stops it (sheet §4.4).
  void _onGenerating() {
    _waitTimer?.cancel();
    _slowTimer?.cancel();
    if (_game.generating.value) {
      _waitTimer = Timer(
        const Duration(milliseconds: 500),
        () => setState(() => _waiting = true),
      );
      _slowTimer = Timer(
        const Duration(seconds: 15),
        () => setState(() => _slow = true),
      );
    } else {
      _waiting = _slow = false;
    }
    // The chips are inert from the first moment of a deal, before any card shows.
    setState(() {});
  }

  void _runClock() {
    if (!_playing || !_onScreen) {
      _clock?.cancel();
      _clock = null;
    } else {
      _clock ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    }
  }

  void _pressSound() => widget.sound.play(SoundEffect.press);

  /// The board gives only legal groups; the controller makes the deal on the first one.
  void _onMove(List<MinesMove> group) => _game.play(group);

  Future<void> _newGame() async {
    // Leaving a game being played abandons it and counts as lost (sheet §9): ask first.
    if (_playing) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await confirmAbandon(
        context,
        title: l10n.minesTitle,
        action: l10n.minesNewGame,
        onPress: _pressSound,
      );
      if (!confirmed || !mounted) return;
    }
    _game.newGame();
  }

  /// Saves [options] and uses them at once: a game not being played is dealt again; one being
  /// played asks first (it would count as lost), and keeps going if the player says no, the
  /// options waiting for the next game. [menu] is the settings menu's context when it is open,
  /// so it closes before the question (one card at a time).
  Future<void> _applyOptions(MinesOptions options, {BuildContext? menu}) async {
    final rules = _game.rules;
    final was = widget.settings.optionsFor(rules);
    if ((was.width, was.height, was.mines, was.noGuess) ==
        (options.width, options.height, options.mines, options.noGuess)) {
      return;
    }
    widget.settings.setOptions(rules, options);
    // Back to the game on the table's own options (after a Cancel): nothing to ask or deal.
    final table = _game.options;
    if ((table.width, table.height, table.mines, table.noGuess) ==
        (options.width, options.height, options.mines, options.noGuess)) {
      return;
    }
    if (_playing) {
      if (menu != null) SettingsButton.close(menu);
      final l10n = AppLocalizations.of(context);
      final now = await confirmOptionsNow(
        context,
        title: l10n.minesTitle,
        action: l10n.minesNewGame,
        onPress: _pressSound,
      );
      if (!now || !mounted) return;
    }
    _game.newGame();
  }

  void _home() => unawaited(Navigator.maybePop(context));

  /// Where the board lies (look.md §8.1, the shared frame): sideways, between the rails, on a
  /// screen wider than tall where that gives bigger cells than upright, under the top bar. The
  /// board takes its size first; the rails share the width left, never narrower than [room]'s.
  FrameRails? _place(BoardRoom room) {
    final MinesState(:width, :height) = _game.state;
    // The board's padding and the room for its shadow, on each side.
    const pad = _inset + MinesBoard.margin;
    MinesLayout fit(double w, double h) =>
        MinesLayout.fit(width, height, Size(w - 2 * pad, h - 2 * pad));
    final area = room.area;
    final upright = fit(area.width, area.height - room.top - room.bottom);
    final sideways = fit(area.width - 2 * room.rail, area.height);
    if (area.width <= area.height || sideways.cell <= upright.cell) return null;
    final rail = math.max(
      room.rail,
      (area.width - sideways.size.width - 2 * pad) / 2,
    );
    return (
      left: Rect.fromLTWH(0, 0, rail, area.height),
      right: Rect.fromLTWH(area.width - rail, 0, rail, area.height),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final f = GameFrame.of(
      context,
      chipLabels: [l10n.minesFlagMode, l10n.minesNewGame],
      place: _place,
    );
    final won = _game.outcome == Outcome.won;
    final flag = Semantics(
      toggled: _flagMode,
      child: RetroChipButton(
        semanticLabel: l10n.minesFlagModeLabel,
        label: l10n.minesFlagMode,
        alignStart: f.sideways,
        accent: _flagMode,
        icon: const Icon(Icons.flag_outlined),
        onPressed: () => setState(() => _flagMode = !_flagMode),
      ),
    );
    final newGame = RetroChipButton(
      semanticLabel: l10n.minesNewGame,
      label: l10n.minesNewGame,
      alignStart: f.sideways,
      icon: const Icon(Icons.refresh),
      onPressed: () => unawaited(_newGame()),
    );
    final state = _game.state;
    final box = f.boardBox;
    return GameScreen(
      frame: f,
      name: l10n.minesTitle,
      background: _StonePainter(colors.msTable),
      board: Padding(
        padding: EdgeInsets.fromLTRB(
          box.left + _inset,
          box.top + _inset,
          f.area.width - box.right + _inset,
          f.area.height - box.bottom + _inset,
        ),
        child: MinesBoard(state: state, onMove: _onMove, flagMode: _flagMode),
      ),
      title: GameTitle(
        title: l10n.minesTitle,
        status: l10n.minesStatus(
          // After a win every mine shows flagged (§9), so none are left.
          won ? 0 : state.mines - state.flags,
          clockText(l10n, _game.elapsedMs),
        ),
        color: colors.msHud,
        statusColor: colors.msHud,
      ),
      settings: widget.settings,
      settingsRows: _settingsRows,
      stats: (
        resetMessage: l10n.minesResetMessage,
        sections: _statsSections(l10n),
        read: () => _game.stats,
        reset: _game.clearStats,
        // Five blocks: a wider card, up to the screen's width less a margin.
        width: math.min(360, MediaQuery.sizeOf(context).width - 48),
      ),
      onHome: _home,
      onPress: _pressSound,
      start: flag,
      end: newGame,
      // Only one card over the table (look.md §8.8): no menu or panel opens over the win card,
      // or while a deal is made, as its waiting card may come up over them. Inert chips look
      // the same, so a quick deal shows nothing.
      inert: won || _game.generating.value,
      ended: won,
      win: won
          ? WinCard(
              title: l10n.minesTitle,
              headline: l10n.minesWon,
              figures: [
                WinFigure(
                  number: clockText(l10n, _game.elapsedMs),
                  label: l10n.minesWinTime,
                ),
                WinFigure(
                  number: l10n.minesWinSize(state.width, state.height),
                  label: l10n.minesWinMines(state.mines),
                ),
              ],
              againLabel: l10n.minesNewGame,
              onHome: _home,
              onAgain: () => unawaited(_newGame()),
            )
          : null,
      waiting: _waiting
          ? ConfirmCard(
              title: l10n.minesTitle,
              question: l10n.minesWaitQuestion,
              message: _slow
                  ? l10n.minesWaitSlowMessage
                  : l10n.minesWaitMessage,
              action: l10n.minesPlayWithoutCheck,
              room: l10n.minesWaitSlowMessage,
              onAnswer: (play) =>
                  play ? _game.playWithoutCheck() : _game.cancel(),
            )
          : null,
    );
  }

  /// The statistics panel's blocks: one per stats key (sheet §2).
  List<StatsSection> _statsSections(AppLocalizations l10n) => [
    for (final (key, heading) in [
      ('easy', l10n.minesEasy),
      ('medium', l10n.minesMedium),
      ('hard', l10n.minesHard),
      ('expert', l10n.minesExpert),
      ('custom', l10n.minesCustom),
    ])
      StatsSection(heading: heading, game: _game.rules.id, key: key),
  ];

  /// Minesweeper's own rows of the settings menu: the board and No guessing, both rules that
  /// count from the next game (sheet §2).
  List<SettingsRow<Object?>> _settingsRows(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = widget.settings;
    final rules = _game.rules;
    final now = settings.optionsFor(rules);
    final key = rules.statsKey(now)!;
    return [
      // An unlit chip naming the board, with a ›: it opens the board card (with the sizes).
      SettingsRow<String>.button(
        label: l10n.minesSettingBoard,
        value: key,
        buttonText: boardName(l10n, key),
        buttonSemantics: l10n.minesBoardLabel(boardName(l10n, key)),
        onOpen: () async {
          SettingsButton.close(context);
          final picked = await pickBoard(
            this.context,
            now,
            onPress: _pressSound,
          );
          if (picked != null) await _applyOptions(picked);
        },
      ),
      SettingsRow<bool>(
        label: l10n.minesSettingNoGuess,
        value: now.noGuess,
        choices: [
          (
            value: true,
            label: l10n.sessionOn,
            semanticLabel: l10n.minesNoGuessOn,
          ),
          (
            value: false,
            label: l10n.sessionOff,
            semanticLabel: l10n.minesNoGuessOff,
          ),
        ],
        onChanged: (noGuess) => unawaited(
          _applyOptions(
            MinesOptions(
              width: now.width,
              height: now.height,
              mines: now.mines,
              noGuess: noGuess,
            ),
            menu: context,
          ),
        ),
      ),
    ];
  }

  /// The board's padding inside its box.
  static const _inset = 14.0;
}

/// The stone table (look.md §13.2): `ms-table` with the paper grain over it.
class _StonePainter extends CustomPainter {
  _StonePainter(Color color)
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
  bool shouldRepaint(_StonePainter old) => old._fill.color != _fill.color;
}
