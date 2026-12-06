import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../retro/background.dart';
import '../../retro/shape.dart';
import 'hud.dart';
import 'layout.dart';

/// Where the board, the chips and the title lie on the Solitaire screen (docs/look.md §8.1),
/// for the screen's size, insets and text scale and the deck's side. Upright the chips keep
/// their places whichever side the deck is on; sideways they lie in the rails at the edges,
/// where only Undo changes side with the deck and the title sits above stock and waste.
final class TableFrame {
  TableFrame._({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required this.topBarBase,
    required this.uprightTop,
    required this.chipsBottom,
    required this.boardTop,
    required this.boardBottom,
    required this.rails,
    required this.deck,
    required this.halfWidth,
    required this.screenHeight,
  });

  factory TableFrame.of(BuildContext context, {required DeckSide deck}) {
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final gestures = MediaQuery.systemGestureInsetsOf(context);
    // The system's gesture zones stay free (docs/ARCHITECTURE.md §8), and so do a display cutout
    // and the system bars. Both are measured from the screen's edge, so the larger one counts.
    final left = math.max(gestures.left, padding.left);
    final right = math.max(gestures.right, padding.right);
    final top = math.max(gestures.top, padding.top);
    final bottom = math.max(gestures.bottom, padding.bottom);
    final area = Size(
      screen.width - left - right,
      screen.height - top - bottom,
    );
    // Upright: the top bar is 78 pt with the status bar in it; a taller status bar pushes it
    // down so the Home chip stays clear, and large text so the title clears the cards. The
    // bottom chips sit 30 pt up, or clear of a taller system inset.
    final topBarBase = math.max(_topBar, top + chipGap + chip);
    final uprightTop = math.max(
      topBarBase,
      topBarBase -
          _hudTop +
          KlondikeHud.heightFor(MediaQuery.textScalerOf(context)) +
          chipGap,
    );
    final chipsBottom = math.max(_bottomGap, bottom);
    // The board is the area between the insets; upright it keeps its top for the title bar and
    // its bottom for the chips, as far up from its own bottom as the sheet's 86 pt allow.
    final boardTop = uprightTop - top;
    final boardBottom = bottomReserve - _bottomGap + chipsBottom - bottom;
    return TableFrame._(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      topBarBase: topBarBase,
      uprightTop: uprightTop,
      chipsBottom: chipsBottom,
      boardTop: boardTop,
      boardBottom: boardBottom,
      // The layout picks the way that gives the bigger cards; sideways it has rails.
      rails: sidewaysRails(
        area,
        deck: deck,
        top: boardTop,
        bottom: boardBottom,
      ),
      deck: deck,
      halfWidth: area.width / 2 - bottomInset - chipGap / 2,
      screenHeight: screen.height,
    );
  }

  /// The insets kept free on each side.
  final double left, right, top, bottom;

  /// Upright: the bottom of the top bar, the Home and settings chips 8 pt above it.
  final double topBarBase;

  /// Upright: where the board's cards begin, below the top bar and the title.
  final double uprightTop;

  /// Upright: how far up the bottom chips sit.
  final double chipsBottom;

  /// What the board keeps free at its top and bottom (`layout`'s `top` and `bottom`).
  final double boardTop, boardBottom;

  /// Sideways: the rails at the board's edges and the title's strip, on the board; null
  /// upright.
  final Rails? rails;

  final DeckSide deck;

  /// Upright: the width each bottom chip keeps to.
  final double halfWidth;

  final double screenHeight;

  bool get sideways => rails != null;

  /// The table's top bar: none sideways.
  double get topBar => sideways ? top : uprightTop;

  /// Upright: the title's top.
  double get hudTop => topBarBase - _hudTop;

  /// Upright: the Home and settings chips' top.
  double get chipTop => topBarBase - chipGap - chip;

  /// The win card's top: 190 pt down the sheet's 766 pt board (§9), scaled with the board.
  double get winTop => 190 / 766 * (screenHeight - topBar - bottom);

  /// Sideways, [child] at [align] in the top or bottom half of the board's [strip], shrinking
  /// rather than running onto the cards.
  Widget inRail(Rect strip, bool upper, Alignment align, Widget child) =>
      Positioned.fromRect(
        rect: Rect.fromLTRB(
          strip.left,
          upper ? strip.top : strip.center.dy,
          strip.right,
          upper ? strip.center.dy : strip.bottom,
        ).shift(Offset(left, top)).deflate(_railPad),
        child: fitted(align, child),
      );

  /// The Home, statistics and settings chips, the title ([hud]) and, unless null, the Undo and Deal again
  /// chips, each placed on the screen's [Stack].
  List<Widget> chipsAndTitle({
    required Widget home,
    required Widget settings,
    required Widget stats,
    required Widget hud,
    required Widget? undo,
    required Widget? dealAgain,
  }) {
    const inset = homeInset;
    // Sideways the chips lie in the rails: the rare ones at the top, Undo at the bottom under
    // the thumb that is not busy with the stock, and the title above stock and waste.
    if (rails case (:final left, :final right, :final title)) {
      return [
        inRail(
          left,
          true,
          Alignment.topCenter,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              home,
              const SizedBox(height: chipGap),
              settings,
              const SizedBox(height: chipGap),
              stats,
            ],
          ),
        ),
        if (dealAgain != null)
          inRail(right, true, Alignment.topCenter, dealAgain),
        inRail(title, true, Alignment.topCenter, hud),
        if (undo != null)
          inRail(
            deck == DeckSide.right ? left : right,
            false,
            Alignment.bottomCenter,
            undo,
          ),
      ];
    }
    return [
      // Between the Home chip and the statistics chip, so large text shrinks the title rather than
      // running it under a chip.
      Positioned(
        top: hudTop,
        left: left + inset + chip + chipGap,
        right: right + inset + 2 * (chip + chipGap),
        child: fitted(Alignment.topCenter, hud),
      ),
      Positioned(top: chipTop, left: left + inset, child: home),
      Positioned(top: chipTop, right: right + inset, child: settings),
      Positioned(
        top: chipTop,
        right: right + inset + chip + chipGap,
        child: stats,
      ),
      // Each chip keeps to its half, so large text shrinks the labels rather than running one
      // chip into the other.
      if (undo != null)
        Positioned(
          left: left + bottomInset,
          width: halfWidth,
          bottom: chipsBottom,
          child: fitted(Alignment.bottomLeft, undo),
        ),
      if (dealAgain != null)
        Positioned(
          right: right + bottomInset,
          width: halfWidth,
          bottom: chipsBottom,
          child: fitted(Alignment.bottomRight, dealAgain),
        ),
    ];
  }

  /// [child] at [align], shrinking to fit its box.
  static Widget fitted(Alignment align, Widget child) => Align(
    alignment: align,
    child: FittedBox(fit: BoxFit.scaleDown, child: child),
  );

  // Positions of look.md §8.1, in points.
  static const _topBar = BackgroundPainter.topBar;
  static const chip = RetroShape.minTouchTarget;
  static const chipGap = 8.0;
  static const homeInset = 14.0;
  static const bottomInset = 18.0;
  static const _bottomGap = 30.0;

  /// The title's top above the end of the top bar, as in the mockup: the title and count sit
  /// a little lower than the Home chip's middle.
  static const _hudTop = 44.0;

  /// Sideways: how far chips and title keep from the edges of their rail half, room for a
  /// chip's edge strip and shadow too: a 44 pt chip in the 68 pt rail.
  static const _railPad = 12.0;
}
