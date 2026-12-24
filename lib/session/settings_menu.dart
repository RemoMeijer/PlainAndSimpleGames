import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../retro/chip_button.dart';
import '../retro/chip_switch.dart';
import '../retro/colors.dart';
import '../retro/printed_card.dart';
import '../retro/shape.dart';
import '../retro/type.dart';
import 'screen_space.dart';
import 'settings.dart';

/// One row of the settings menu (docs/look.md §8.6): a label, an optional screen-reader [hint]
/// and a switch of [choices], the one whose value is [value] lit. A game gives its own rows;
/// the menu adds the app-wide ones.
final class SettingsRow<T> {
  const SettingsRow({
    required this.label,
    required this.value,
    required this.choices,
    required this.onChanged,
    this.hint,
  }) : buttonText = null,
       buttonSemantics = null,
       onOpen = null;

  /// A row whose control is one unlit chip as wide as the switches, reading [buttonText] with a
  /// ›: it opens something (a card) rather than choosing between values, so it must not look lit
  /// like a switch's chosen chip.
  const SettingsRow.button({
    required this.label,
    required String this.buttonText,
    required VoidCallback this.onOpen,
    required String this.buttonSemantics,
    required this.value,
    this.hint,
  }) : choices = const [],
       onChanged = _ignore;

  static void _ignore(Object? _) {}

  final String? buttonText;
  final String? buttonSemantics;
  final VoidCallback? onOpen;

  final String label;
  final String? hint;
  final T value;
  final List<RetroSwitchChoice<T>> choices;

  /// Gets the value of the chip tapped, also when it is the lit one.
  final ValueChanged<T> onChanged;

  /// The row's switch, its chips [tileWidth] wide with [labelPadding] beside their labels, or
  /// its button, [width] wide. Built here, where [T] is known: the menu
  /// holds rows of several types as `SettingsRow<Object?>`, and reading [onChanged] through
  /// that type would fail its runtime type check.
  Widget _control({
    required double tileWidth,
    required double labelPadding,
    required double width,
  }) => switch (onOpen) {
    final open? => SizedBox(
      // As wide as the switches (the menu makes room for its text), the › at its far end.
      width: width,
      child: RetroChipButton(
        label: buttonText,
        trailing: const Icon(Icons.chevron_right),
        semanticLabel: buttonSemantics!,
        alignStart: true,
        onPressed: open,
      ),
    ),
    null => RetroChipSwitch<T>(
      value: value,
      choices: choices,
      tileWidth: tileWidth,
      labelPadding: labelPadding,
      onChanged: onChanged,
    ),
  };
}

/// The game's own rows of the settings menu, read from [SettingsController] each time the menu
/// builds, so they show the values of the moment. Give each row its type argument
/// (`SettingsRow<DrawCount>(…)`): in a list of `SettingsRow<Object?>` it is inferred as
/// `Object?` otherwise.
typedef SettingsRows = List<SettingsRow<Object?>> Function(
  BuildContext context,
);

/// The settings chip of a game screen (docs/look.md §8.1) and the menu it opens (§8.6): a
/// printed card that drops onto the table under the chip, with the game's own rows, then under
/// a thin line the app-wide Sound and Look, every switch equally wide and, while they fit, in
/// a second column beside the labels. A change applies and is saved at once. Tapping the chip
/// again, anywhere outside the menu or system back closes it; there is no dimmed backdrop.
class SettingsButton extends StatefulWidget {
  const SettingsButton({
    required this.settings,
    required this.gameRows,
    required this.alignRight,
    this.label,
    this.alignStart = false,
    this.inert = false,
    super.key,
  });

  final SettingsController settings;

  /// The game's own rows, above the line.
  final SettingsRows gameRows;

  /// Whether the menu lies right-aligned under the chip, as at the top right of an upright
  /// screen; otherwise left-aligned, as at the top of a sideways screen's left rail.
  final bool alignRight;

  /// The chip's visible label, from the ARB files; none shows the icon alone.
  final String? label;

  /// See [RetroChipButton.alignStart].
  final bool alignStart;

  /// Whether another card is up. An open menu closes when this turns true (§8.8): a game's bot
  /// can end the game while the player is in the menu.
  final bool inert;

  /// Opening, and closing the same way backwards (§8.6).
  static const openDuration = Duration(milliseconds: 160);

  /// The card's width (§8.6); a switch of three or more choices may widen it (see
  /// [SettingsMenu]).
  static const menuWidth = 270.0;

  /// How far below the chip's box the menu's top lies: past the chip's edge strip. Not given
  /// by the sheet.
  static const drop = 10.0;

  /// What stays free between a wide menu and the side of the screen it reaches towards.
  static const sideMargin = 14.0;

  /// Closes the menu [context] lies in, if any: a row that opens a card of its own calls it
  /// first, so only one card lies over the table at a time (§8.8).
  static void close(BuildContext context) {
    final button = context.findAncestorStateOfType<_SettingsButtonState>();
    if (button != null && button._isOpen) button._toggle();
  }

  @override
  State<SettingsButton> createState() => _SettingsButtonState();
}

class _SettingsButtonState extends State<SettingsButton>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _chip = GlobalKey();
  late final _open =
      AnimationController(vsync: this, duration: SettingsButton.openDuration)
        ..addStatusListener((status) {
          if (status.isDismissed) _portal.hide();
        });
  late final _curve = CurvedAnimation(parent: _open, curve: Curves.ease);

  /// Open, or opening; false while it closes.
  bool _isOpen = false;

  /// The most room the menu may take, worked out as it opens.
  Size _room = Size.infinite;

  @override
  void didUpdateWidget(SettingsButton old) {
    super.didUpdateWidget(old);
    if (!widget.inert || old.inert) return;
    // Not during the build: the overlay's portal can't be hidden there.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.inert && _isOpen) _toggle();
    });
  }

  @override
  void dispose() {
    _curve.dispose();
    _open.dispose();
    super.dispose();
  }

  void _toggle() => setState(() {
    _isOpen = !_isOpen;
    if (_isOpen) {
      _room = _roomUnderChip();
      _portal.show();
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _open.value = _isOpen ? 1 : 0;
    } else {
      unawaited(_isOpen ? _open.forward() : _open.reverse());
    }
  });

  /// How high: from the menu's top down to the screen's bottom inset, keeping as far from it as
  /// the menu lies below the chip. Stacked rows (large text) can need more on a sideways phone:
  /// the menu then scrolls rather than run off the screen. How wide: from the chip's edge it
  /// hangs from to as far from the screen's other side, so that upright a wide card runs from
  /// the Home chip to this one. A card of the usual width may come closer, up to
  /// [SettingsButton.sideMargin], where the system's gesture zones push the chip far in.
  Size _roomUnderChip() {
    final chip = _chip.currentContext!.findRenderObject()! as RenderBox;
    final corner = chip.localToGlobal(
      Offset(widget.alignRight ? chip.size.width : 0, chip.size.height),
      ancestor: appScreen(context),
    );
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final (toSide, inset) = widget.alignRight
        ? (corner.dx - padding.left, screen.width - corner.dx)
        : (screen.width - padding.right - corner.dx, corner.dx);
    final most = math.max(0.0, toSide - SettingsButton.sideMargin);
    final even = screen.width - 2 * inset;
    return Size(
      math.min(most, math.max(SettingsButton.menuWidth, even)),
      math.max(
        0,
        screen.height - padding.bottom - corner.dy - 2 * SettingsButton.drop,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final right = widget.alignRight;
    // System back closes an open menu first, like a tap outside it, rather than leaving the
    // screen with the menu still drawn over the fading route.
    return PopScope(
      canPop: !_isOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isOpen) _toggle();
      },
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => Positioned.fill(
          child: Stack(
            children: [
              if (_isOpen)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _toggle,
                  ),
                ),
              CompositedTransformFollower(
                link: _link,
                targetAnchor: right
                    ? Alignment.bottomRight
                    : Alignment.bottomLeft,
                followerAnchor: right ? Alignment.topRight : Alignment.topLeft,
                offset: const Offset(0, SettingsButton.drop),
                child: AnimatedBuilder(
                  animation: _curve,
                  // It lifts in from 8 pt higher, scale 0.97 → 1, opacity 0 → 1 (§8.6).
                  builder: (context, menu) => Opacity(
                    opacity: _curve.value,
                    child: Transform.translate(
                      offset: Offset(0, -8 * (1 - _curve.value)),
                      child: Transform.scale(
                        scale: .97 + .03 * _curve.value,
                        child: menu,
                      ),
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints.loose(_room),
                    child: SettingsMenu(
                      settings: widget.settings,
                      gameRows: widget.gameRows,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        child: CompositedTransformTarget(
          key: _chip,
          link: _link,
          child: RetroChipButton(
            semanticLabel: l10n.sessionSettings,
            label: widget.label,
            alignStart: widget.alignStart,
            icon: const Icon(Icons.tune),
            onPressed: _toggle,
          ),
        ),
      ),
    );
  }
}

/// The printed card of the menu: `paper` + grain, radius `radiusLid`, the win card's edge and
/// shadow, 16 pt padding, one switch per row (§8.6).
class SettingsMenu extends StatelessWidget {
  const SettingsMenu({
    required this.settings,
    required this.gameRows,
    super.key,
  });

  final SettingsController settings;

  final SettingsRows gameRows;

  /// The gap between the label column and the switches.
  static const _gap = 12.0;

  /// Stacked: a label lies closer to its own switch than to the row above it.
  static const _underLabel = 6.0, _stackedGap = 14.0;

  /// Stacked: the least room beside a label in its chip, before the whole switch shrinks.
  static const _leastPadding = 4.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: PrintedCardPainter(
      RetroColors.of(context),
      radius: RetroShape.radiusLid,
    ),
    child: ListenableBuilder(
      listenable: settings,
      builder: (context, _) => LayoutBuilder(
        builder: (context, room) =>
            _rows(context, gameRows(context), _appRows(context), room.maxWidth),
      ),
    ),
  );

  /// Sound and Look, in every game's menu: there is no settings chip on the home screen.
  List<SettingsRow<Object?>> _appRows(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = settings.settings;
    return [
      SettingsRow<bool>(
        label: l10n.sessionSettingSound,
        value: now.sound,
        choices: [
          (
            value: true,
            label: l10n.sessionOn,
            semanticLabel: l10n.sessionSoundOn,
          ),
          (
            value: false,
            label: l10n.sessionOff,
            semanticLabel: l10n.sessionSoundOff,
          ),
        ],
        onChanged: (sound) =>
            settings.settings = settings.settings.copyWith(sound: sound),
      ),
      SettingsRow<LookSetting>(
        label: l10n.sessionSettingLook,
        hint: l10n.sessionLookHint,
        value: now.look,
        choices: [
          (
            value: LookSetting.day,
            label: l10n.sessionLookDay,
            semanticLabel: l10n.sessionLookDayLabel,
          ),
          (
            value: LookSetting.night,
            label: l10n.sessionLookNight,
            semanticLabel: l10n.sessionLookNightLabel,
          ),
        ],
        // Auto lights neither tile; tapping the lit one again turns it off.
        onChanged: (look) => settings.settings = settings.settings.copyWith(
          look: look == settings.settings.look ? LookSetting.auto : look,
        ),
      ),
    ];
  }

  Widget _rows(
    BuildContext context,
    List<SettingsRow<Object?>> game,
    List<SettingsRow<Object?>> app,
    double room,
  ) {
    final colors = RetroColors.of(context);
    final style = RetroType.chipLabel.copyWith(color: colors.ink);
    final scaler = MediaQuery.textScalerOf(context);
    double textWidth(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text.toUpperCase(), style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final all = [...game, ...app];
    // A row's widest label, with the tracking the chip adds on its left.
    double widestLabel(SettingsRow<Object?> row) =>
        [for (final choice in row.choices) textWidth(choice.label)]
            .fold(0.0, math.max) +
        style.letterSpacing!;
    // Every tile of every row is as wide as the widest label, so the switches match.
    final tile = math.max(
      RetroShape.minTouchTarget,
      all.map(widestLabel).reduce(math.max) + 2 * RetroChipButton.padding,
    );
    // A button row's chip: its label, the › and the chip's padding.
    double buttonNeeds(String text) =>
        textWidth(text) +
        2 * RetroChipButton.padding +
        style.letterSpacing! +
        RetroShape.minTouchTarget;
    final switchWidth = [
      for (final row in all)
        row.choices.length * tile + 2 * RetroChipSwitch.inset,
      for (final row in all)
        if (row.buttonText case final text?) buttonNeeds(text),
    ].reduce(math.max);
    final labelWidth = [for (final row in all) textWidth(row.label)]
        .reduce(math.max);
    // A switch of three or more choices (Sudoku's Level) widens the card, as far as there is
    // room beside the chip.
    final widest = [
      0.0,
      for (final row in all)
        if (row.choices.length > 2)
          row.choices.length * tile + 2 * RetroChipSwitch.inset + 32,
    ].reduce(math.max);
    final width = math.min(room, math.max(SettingsButton.menuWidth, widest));
    final inside = width - 32;
    // At large text, or with three choices, the switches no longer fit beside their labels: all
    // of them drop under theirs together, each as wide as the card, so both edges line up.
    final stacked = labelWidth + _gap + switchWidth > inside;
    Widget controlOf(SettingsRow<Object?> row) {
      if (!stacked) {
        return row._control(
          tileWidth: tile,
          labelPadding: RetroChipButton.padding,
          width: switchWidth,
        );
      }
      if (row.buttonText case final text?) {
        return row._control(
          tileWidth: tile,
          labelPadding: RetroChipButton.padding,
          width: math.max(inside, buttonNeeds(text)),
        );
      }
      final label = widestLabel(row);
      final share = (inside - 2 * RetroChipSwitch.inset) / row.choices.length;
      final own = math.max(share, label + 2 * _leastPadding);
      return row._control(
        tileWidth: own,
        labelPadding: math.min(RetroChipButton.padding, (own - label) / 2),
        width: inside,
      );
    }

    Widget row(SettingsRow<Object?> row) {
      // Shrinks if even alone on its line it is too wide (at the largest text).
      final control = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: inside),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: controlOf(row),
        ),
      );
      final text = Semantics(
        hint: row.hint,
        child: Text(row.label.toUpperCase(), style: style, maxLines: 1),
      );
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: RetroShape.minTouchTarget),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  text,
                  const SizedBox(height: _underLabel),
                  control,
                ],
              )
            : Row(
                children: [
                  SizedBox(width: labelWidth + _gap, child: text),
                  control,
                ],
              ),
      );
    }

    List<Widget> spaced(List<SettingsRow<Object?>> rows) => [
      for (final (i, r) in rows.indexed) ...[
        if (i > 0) SizedBox(height: stacked ? _stackedGap : 8),
        row(r),
      ],
    ];

    final rows = Column(
      mainAxisSize: MainAxisSize.min,
      // The labels share one left edge, stacked too (§8.6).
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...spaced(game),
        // The game's own settings above, the app-wide ones below; no headings.
        if (game.isNotEmpty) ...[
          SizedBox(height: stacked ? _stackedGap : 10),
          SizedBox(
            height: 1,
            width: double.infinity,
            child: ColoredBox(color: colors.paperEdge),
          ),
          SizedBox(height: stacked ? _stackedGap : 10),
        ],
        ...spaced(app),
      ],
    );
    return SizedBox(
      width: width,
      // Scrolls only when it is given less height than it needs (see SettingsButton).
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: rows,
      ),
    );
  }
}
