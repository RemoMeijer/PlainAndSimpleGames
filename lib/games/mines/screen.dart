import 'dart:async';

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
import '../../session/stats_panel.dart';
import '../../session/win_card.dart';
import 'board.dart';
import 'custom_picker.dart';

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

  @override
  void initState() {
    super.initState();
    _game.addListener(_onGameChanged);
    _runClock();
  }

  @override
  void dispose() {
    _game.removeListener(_onGameChanged);
    _clock?.cancel();
    super.dispose();
  }

  void _onGameChanged() {
    _runClock();
    setState(() {});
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
        state.mines - state.flags,
        clockText(l10n, _game.elapsedMs),
      ),
      color: colors.msHud,
    );
    final board = Padding(
      padding: const EdgeInsets.all(_inset),
      child: MinesBoard(state: state, onMove: _onMove, flagMode: _flagMode),
    );

    // Each group shrinks rather than overflow at large text or on a small screen.
    Widget fitted(Widget child, [Alignment align = Alignment.center]) => Align(
      alignment: align,
      child: FittedBox(fit: BoxFit.scaleDown, child: child),
    );
    Widget rail(List<Widget> top, List<Widget> bottom) => Padding(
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
              rail([home, settings, stats], const []),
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
                    stats,
                    const SizedBox(width: _gap),
                    settings,
                  ],
                ),
              ),
              Expanded(child: board),
              Padding(
                padding: const EdgeInsets.fromLTRB(_inset, 0, _inset, _gap),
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
            child: SafeArea(child: layout),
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
    final names = {
      'easy': l10n.minesEasy,
      'medium': l10n.minesMedium,
      'hard': l10n.minesHard,
      'expert': l10n.minesExpert,
    };
    MinesOptions sized(int width, int height, int mines) => MinesOptions(
      width: width,
      height: height,
      mines: mines,
      noGuess: now.noGuess,
    );
    return [
      SettingsRow<String>(
        label: l10n.minesSettingBoard,
        value: rules.statsKey(now),
        choices: [
          for (final (key, width, height, mines) in presets)
            (
              value: key,
              label: names[key]!,
              semanticLabel: l10n.minesPresetLabel(
                names[key]!,
                width,
                height,
                mines,
              ),
            ),
          (
            value: 'custom',
            label: l10n.minesCustom,
            semanticLabel: l10n.minesCustomLabel,
          ),
        ],
        onChanged: (key) async {
          if (key != 'custom') {
            final (_, width, height, mines) = presets.firstWhere(
              (p) => p.$1 == key,
            );
            settings.setOptions(rules, sized(width, height, mines));
            return;
          }
          final picked = await pickCustomBoard(
            this.context,
            now,
            onPress: _pressSound,
          );
          if (picked != null) {
            settings.setOptions(
              rules,
              sized(picked.width, picked.height, picked.mines),
            );
          }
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
        onChanged: (noGuess) => settings.setOptions(
          rules,
          MinesOptions(
            width: now.width,
            height: now.height,
            mines: now.mines,
            noGuess: noGuess,
          ),
        ),
      ),
    ];
  }

  static const _inset = 14.0;
  static const _gap = 8.0;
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
