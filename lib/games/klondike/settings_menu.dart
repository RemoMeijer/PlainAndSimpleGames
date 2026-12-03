import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:plainsimplegames_core/engine/rules.dart';
import 'package:plainsimplegames_core/games/klondike/deal.dart';
import 'package:plainsimplegames_core/games/klondike/move.dart';
import 'package:plainsimplegames_core/games/klondike/options.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/chip_button.dart';
import '../../retro/chip_switch.dart';
import '../../retro/colors.dart';
import '../../retro/printed_card.dart';
import '../../retro/shape.dart';
import '../../retro/type.dart';
import '../../session/settings.dart';

/// The settings chip (docs/look.md §8.1) and the menu it opens (§8.6): a printed card that
/// drops onto the table under the chip, with a switch for Draw (from the next deal, game sheet
/// §2) and one each for Sound and Look (both app-wide). A change applies and is saved at once. Tapping the chip
/// again or anywhere outside the menu closes it; there is no dimmed backdrop.
class SettingsButton extends StatefulWidget {
  const SettingsButton({
    required this.settings,
    required this.rules,
    required this.alignRight,
    super.key,
  });

  final SettingsController settings;

  /// The game whose default Draw the menu sets.
  final Rules<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove> rules;

  /// Whether the menu lies right-aligned under the chip, as at the top right of the upright
  /// screen; otherwise left-aligned, as at the top of the sideways screen's left gutter.
  final bool alignRight;

  /// Opening, and closing the same way backwards (§8.6).
  static const openDuration = Duration(milliseconds: 160);

  static const menuWidth = 260.0;

  /// How far below the chip's box the menu's top lies: past the chip's edge strip. Not given
  /// by the sheet.
  static const drop = 10.0;

  @override
  State<SettingsButton> createState() => _SettingsButtonState();
}

class _SettingsButtonState extends State<SettingsButton>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  late final _open =
      AnimationController(vsync: this, duration: SettingsButton.openDuration)
        ..addStatusListener((status) {
          if (status.isDismissed) _portal.hide();
        });
  late final _curve = CurvedAnimation(parent: _open, curve: Curves.ease);

  /// Open, or opening; false while it closes.
  bool _isOpen = false;

  @override
  void dispose() {
    _curve.dispose();
    _open.dispose();
    super.dispose();
  }

  void _toggle() => setState(() {
    _isOpen = !_isOpen;
    if (_isOpen) _portal.show();
    if (MediaQuery.disableAnimationsOf(context)) {
      _open.value = _isOpen ? 1 : 0;
    } else {
      unawaited(_isOpen ? _open.forward() : _open.reverse());
    }
  });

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
                  child: SettingsMenu(
                    settings: widget.settings,
                    rules: widget.rules,
                  ),
                ),
              ),
            ],
          ),
        ),
        child: CompositedTransformTarget(
          link: _link,
          child: RetroChipButton(
            semanticLabel: l10n.klondikeSettings,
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
  const SettingsMenu({required this.settings, required this.rules, super.key});

  final SettingsController settings;

  final Rules<KlondikeOptions, KlondikeDeal, KlondikeState, KlondikeMove> rules;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = RetroColors.of(context);
    final style = RetroType.chipLabel.copyWith(color: colors.ink);
    // At large text the control no longer fits beside its label: it drops under it, and shrinks
    // if it is still too wide (the Look switch has three chips).
    Widget row(String label, Widget control) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: RetroShape.minTouchTarget),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runAlignment: WrapAlignment.center,
        runSpacing: 4,
        children: [
          Text(label.toUpperCase(), style: style, maxLines: 1),
          ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: SettingsButton.menuWidth - 32,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: control,
            ),
          ),
        ],
      ),
    );
    return CustomPaint(
      painter: PrintedCardPainter(colors, radius: RetroShape.radiusLid),
      child: SizedBox(
        width: SettingsButton.menuWidth,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ListenableBuilder(
            listenable: settings,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                row(
                  l10n.klondikeSettingDraw,
                  RetroChipSwitch(
                    value: settings.optionsFor(rules).draw,
                    choices: [
                      (
                        value: DrawCount.one,
                        label: l10n.klondikeDrawOne,
                        semanticLabel: l10n.klondikeDrawOneCard,
                      ),
                      (
                        value: DrawCount.three,
                        label: l10n.klondikeDrawThree,
                        semanticLabel: l10n.klondikeDrawThreeCards,
                      ),
                    ],
                    onChanged: (draw) =>
                        settings.setOptions(rules, KlondikeOptions(draw: draw)),
                  ),
                ),
                const SizedBox(height: 8),
                row(
                  l10n.klondikeSettingSound,
                  RetroChipSwitch(
                    value: settings.settings.sound,
                    choices: [
                      (
                        value: true,
                        label: l10n.klondikeOn,
                        semanticLabel: l10n.klondikeSoundOn,
                      ),
                      (
                        value: false,
                        label: l10n.klondikeOff,
                        semanticLabel: l10n.klondikeSoundOff,
                      ),
                    ],
                    onChanged: (sound) => settings.settings = settings.settings
                        .copyWith(sound: sound),
                  ),
                ),
                const SizedBox(height: 8),
                row(
                  l10n.klondikeSettingLook,
                  RetroChipSwitch(
                    value: settings.settings.look,
                    choices: [
                      (
                        value: LookSetting.auto,
                        label: l10n.klondikeLookAuto,
                        semanticLabel: l10n.klondikeLookAutoLabel,
                      ),
                      (
                        value: LookSetting.day,
                        label: l10n.klondikeLookDay,
                        semanticLabel: l10n.klondikeLookDayLabel,
                      ),
                      (
                        value: LookSetting.night,
                        label: l10n.klondikeLookNight,
                        semanticLabel: l10n.klondikeLookNightLabel,
                      ),
                    ],
                    onChanged: (look) => settings.settings = settings.settings
                        .copyWith(look: look),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
