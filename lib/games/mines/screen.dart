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
import '../../retro/system_bars.dart';
import '../../retro/type.dart';
import '../../session/confirm_card.dart';
import '../../session/session_controller.dart';
import '../../session/settings.dart';
import '../../session/settings_menu.dart';
import '../../session/sound_effects.dart';
import 'sounds.dart';
import '../../session/stats_panel.dart';
import '../../session/win_card.dart';
import 'board.dart';
import 'board_picker.dart';

typedef MinesController =
    SessionController<MinesOptions, MinesDeal, MinesState, MinesMove>;

/// The Minesweeper screen (docs/games/mines.md §9, §10; look.md §13.2): the board on the stone
/// table, the title with mines left and the clock, Home, settings and statistics chips, a
/// flag-mode chip and New game. No Undo (sheet §9).
///
/// Upright the rare chips sit in a top bar and Flag and New game at the bottom; sideways they
/// lie, labelled, in rails left and right of the board, as on the Solitaire screen (§8.1).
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
    _runClock();
    _onGenerating();
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _game.generating.removeListener(_onGenerating);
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
    } else if (_waiting || _slow) {
      setState(() => _waiting = _slow = false);
    }
  }

  void _runClock() {
    if (!_playing) {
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final size = MediaQuery.sizeOf(context);
    final sideways = size.width > size.height;
    String? railLabel(String label) => sideways ? label : null;

    final home = RetroChipButton(
      semanticLabel: l10n.sessionHome,
      label: railLabel(l10n.sessionHome),
      alignStart: sideways,
      icon: const Icon(Icons.home_outlined),
      onPressed: _home,
    );
    final won = _game.outcome == Outcome.won;
    final settings = SettingsButton(
      settings: widget.settings,
      gameRows: _settingsRows,
      alignRight: !sideways,
      label: railLabel(l10n.sessionSettings),
      alignStart: sideways,
    );
    final stats = RetroChipButton(
      semanticLabel: l10n.sessionStatistics,
      label: railLabel(l10n.sessionStatistics),
      alignStart: sideways,
      icon: const StatsIcon(),
      onPressed: () => unawaited(
        showStatsPanel(
          context,
          title: l10n.minesTitle,
          resetMessage: l10n.minesResetMessage,
          sections: _statsSections(l10n),
          read: () => _game.stats,
          reset: _game.clearStats,
          onPress: _pressSound,
          // Five blocks: a wider card, up to the screen's width less a margin.
          width: math.min(360, MediaQuery.sizeOf(context).width - 48),
        ),
      ),
    );
    final flag = Semantics(
      toggled: _flagMode,
      child: RetroChipButton(
        semanticLabel: l10n.minesFlagModeLabel,
        label: l10n.minesFlagMode,
        alignStart: sideways,
        accent: _flagMode,
        icon: const Icon(Icons.flag_outlined),
        onPressed: () => setState(() => _flagMode = !_flagMode),
      ),
    );
    final newGame = RetroChipButton(
      semanticLabel: l10n.minesNewGame,
      label: l10n.minesNewGame,
      alignStart: sideways,
      icon: const Icon(Icons.refresh),
      onPressed: () => unawaited(_newGame()),
    );
    final state = _game.state;
    final hud = _MinesHud(
      status: l10n.minesStatus(
        // After a win every mine shows flagged (§9), so none are left.
        _game.outcome == Outcome.won ? 0 : state.mines - state.flags,
        clockText(l10n, _game.elapsedMs),
      ),
      color: colors.msHud,
    );
    final board = Padding(
      padding: const EdgeInsets.all(_inset),
      child: MinesBoard(state: state, onMove: _onMove, flagMode: _flagMode),
    );
    // Only one card over the table (look.md §8.8): the waiting card and the win card lie over
    // the board, and no menu or panel opens over the win card.
    final Widget? card = won
        ? TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : winRise,
            builder: (context, progress, card) => LayoutBuilder(
              // Centred over the board on a tall screen, never higher than on Solitaire.
              builder: (context, box) => WinEntrance(
                progress: progress,
                top: math.max(_winTop, box.maxHeight / 2 - _winHalfHeight),
                child: card!,
              ),
            ),
            child: WinCard(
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
            ),
          )
        : _waiting
        ? Center(
            child: ConfirmCard(
              title: l10n.minesTitle,
              question: l10n.minesWaitQuestion,
              message: _slow
                  ? l10n.minesWaitSlowMessage
                  : l10n.minesWaitMessage,
              action: l10n.minesPlayWithoutCheck,
              room: l10n.minesWaitSlowMessage,
              onAnswer: (play) =>
                  play ? _game.playWithoutCheck() : _game.cancel(),
            ),
          )
        : null;

    // Each group shrinks rather than overflow at large text or on a small screen.
    Widget fitted(Widget child, [Alignment align = Alignment.center]) => Align(
      alignment: align,
      child: FittedBox(fit: BoxFit.scaleDown, child: child),
    );
    // As wide as the widest labelled chip at 1× text: larger text shrinks the chips, not the
    // board (as Solitaire's rails, look.md §8.1).
    final railWidth =
        [
          l10n.sessionHome,
          l10n.sessionSettings,
          l10n.sessionStatistics,
          l10n.minesNewGame,
          l10n.minesFlagMode,
        ].map(RetroChipButton.widthWithLabel).reduce(math.max) +
        2 * _inset;
    Widget rail(List<Widget> top, List<Widget> bottom) => Container(
      width: railWidth,
      padding: const EdgeInsets.all(_inset),
      child: fitted(
        IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, w) in top.indexed) ...[
                if (i > 0) const SizedBox(height: _gap),
                w,
              ],
              const SizedBox(height: 3 * _gap),
              for (final (i, w) in bottom.indexed) ...[
                if (i > 0) const SizedBox(height: _gap),
                w,
              ],
            ],
          ),
        ),
        Alignment.topCenter,
      ),
    );

    final Widget layout = sideways
        ? Row(
            children: [
              rail([
                home,
                IgnorePointer(ignoring: won || _waiting, child: settings),
                IgnorePointer(ignoring: won || _waiting, child: stats),
              ], const []),
              Expanded(child: board),
              rail([newGame, flag], [hud]),
            ],
          )
        : Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(_inset, _gap, _inset, 0),
                child: Row(
                  children: [
                    home,
                    Expanded(child: fitted(hud)),
                    IgnorePointer(ignoring: won || _waiting, child: stats),
                    const SizedBox(width: _gap),
                    IgnorePointer(ignoring: won || _waiting, child: settings),
                  ],
                ),
              ),
              Expanded(child: board),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  _inset,
                  0,
                  _inset,
                  _bottomGap,
                ),
                child: Row(
                  children: [
                    Expanded(child: fitted(flag, Alignment.centerLeft)),
                    const SizedBox(width: _gap),
                    Expanded(child: fitted(newGame, Alignment.centerRight)),
                  ],
                ),
              ),
            ],
          );

    return RetroPressSound(
      onPress: _pressSound,
      child: RetroSystemBars(
        child: DefaultTextStyle(
          style: const TextStyle(),
          child: CustomPaint(
            painter: _StonePainter(colors.msTable),
            child: SafeArea(
              child: Stack(fit: StackFit.expand, children: [layout, ?card]),
            ),
          ),
        ),
      ),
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
    final key = rules.statsKey(now);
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

  /// How far down the screen the win card lies: over the board, as on Solitaire (look.md §9).
  static const _winTop = 130.0;

  /// About half the win card's height, to centre it.
  static const _winHalfHeight = 190.0;

  static const _inset = 14.0;
  static const _gap = 8.0;

  /// Upright, the bottom chips sit this far above the safe area, clear of the gesture bar (as on
  /// Solitaire).
  static const _bottomGap = 26.0;
}

/// The title and, under it, mines left and the clock (look.md §5), centred.
class _MinesHud extends StatelessWidget {
  const _MinesHud({required this.status, required this.color});

  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget label(String text, TextStyle style) => Padding(
      padding: EdgeInsets.only(left: style.letterSpacing!),
      child: Text(
        text.toUpperCase(),
        style: style.copyWith(color: color),
        maxLines: 1,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        label(AppLocalizations.of(context).minesTitle, RetroType.screenTitle),
        const SizedBox(height: 5),
        label(status, RetroType.moveCount),
      ],
    );
  }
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
