import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import '../retro/background.dart';
import '../retro/chip_button.dart';
import '../retro/shape.dart';
import 'frame_measures.dart';
import 'game_title.dart';

/// The rails at the left and right edge of a sideways board, in board coordinates: where the
/// chips and the title lie. A rail may be shorter than the board, where the game keeps the
/// rest of it for its own things (Solitaire's stock and waste).
typedef FrameRails = ({Rect left, Rect right});

/// What [GameFrame.of] asks a game, to place its board: the [area] between the insets and,
/// upright, the heights at its [top] and [bottom] kept for the top bar and the bottom chips;
/// sideways each rail must be at least [rail] wide.
typedef BoardRoom = ({Size area, double top, double bottom, double rail});

/// A game's answer to [BoardRoom]: null keeps the board upright, under the top bar; rails
/// make it lie sideways between them. The game picks whichever gives its board the bigger
/// cards or cells (look.md §8.1), and sizes the board first: the rails take the width left.
typedef PlaceBoard = FrameRails? Function(BoardRoom room);

/// The blueprint of every game screen (docs/look.md §8.1): the insets kept free, the upright
/// top bar and bottom chip row, the sideways rails, the board's box and where the win card
/// lies, for the screen's size, insets and text scale. [GameScreen] lays the shared chips out
/// on it; a game reads it to place its board and anything of its own in the free space.
///
/// The insets are the larger of the system's gesture zones and its padding (cutouts, bars) on
/// each side. Upright: a top bar of 78 pt with the status bar in it, grown for a taller status
/// bar or large text, Home at its left and Statistics and Settings at its right, the title
/// between; the game's chips 30 pt up from the bottom. Sideways: no top bar; Home, Settings and
/// Statistics at the top of the left rail, in one row where it is too low for the game's own
/// things; the game's last chip at the top of the right rail and the title under it; the
/// game's first chip at the bottom of a rail, under a thumb.
final class GameFrame {
  GameFrame._({
    required this.left,
    required this.right,
    required this.edgeLeft,
    required this.edgeRight,
    required this.top,
    required this.bottom,
    required this.area,
    required this.topBarBase,
    required this.uprightTop,
    required this.chipsBottom,
    required this.boardTop,
    required this.boardBottom,
    required this.rails,
    required this.rail,
    required this.screenHeight,
  });

  /// The frame of the screen [context] lies on, for a game whose own chips are labelled
  /// [chipLabels] and whose board [place] lies upright or sideways.
  factory GameFrame.of(
    BuildContext context, {
    required List<String> chipLabels,
    required PlaceBoard place,
  }) {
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
    // down so the Home chip stays clear, and large text so the title clears the board. The
    // bottom chips sit 30 pt up, or clear of a taller system inset.
    final topBarBase = math.max(_topBar, top + chipGap + chip);
    final uprightTop = math.max(
      topBarBase,
      topBarBase -
          _hudTop +
          GameTitle.heightFor(MediaQuery.textScalerOf(context)) +
          chipGap,
    );
    final chipsBottom = math.max(_bottomGap, bottom);
    // Upright the board keeps its top for the title bar and its bottom for the chips, as far
    // up from its own bottom as the sheet's 86 pt allow.
    final boardTop = uprightTop - top;
    final boardBottom = bottomReserve - _bottomGap + chipsBottom - bottom;
    final rail = railFor(AppLocalizations.of(context), chipLabels);
    return GameFrame._(
      left: left,
      right: right,
      edgeLeft: padding.left,
      edgeRight: padding.right,
      top: top,
      bottom: bottom,
      area: area,
      topBarBase: topBarBase,
      uprightTop: uprightTop,
      chipsBottom: chipsBottom,
      boardTop: boardTop,
      boardBottom: boardBottom,
      rails: place((
        area: area,
        top: boardTop,
        bottom: boardBottom,
        rail: rail,
      )),
      rail: rail,
      screenHeight: screen.height,
    );
  }

  /// The insets kept free on each side.
  final double left, right, top, bottom;

  /// What covers the screen at its sides (a cutout, a bar), without the gesture zones: as far
  /// as a board may reach that leaves drags from those zones to the system
  /// (`GameScreen.wideBoard`).
  final double edgeLeft, edgeRight;

  /// The board's area: the screen less the insets. Board coordinates start at its top left.
  final Size area;

  /// Upright: the bottom of the top bar, the Home and settings chips 8 pt above it.
  final double topBarBase;

  /// Upright: where the board begins, below the top bar and the title.
  final double uprightTop;

  /// Upright: how far up the bottom chips sit.
  final double chipsBottom;

  /// Upright: what the board keeps free at its top and bottom.
  final double boardTop, boardBottom;

  /// Sideways: the rails, in board coordinates; null upright.
  final FrameRails? rails;

  /// Sideways: the narrowest each rail may be, room for the widest labelled chip.
  final double rail;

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

  /// The board's own box, in board coordinates: upright between the top bar and the bottom
  /// chips, sideways between the rails.
  Rect get boardBox => switch (rails) {
    (:final left, :final right) => Rect.fromLTRB(
      left.right,
      0,
      right.left,
      area.height,
    ),
    null => Rect.fromLTRB(0, boardTop, area.width, area.height - boardBottom),
  };

  /// Sideways: how wide a rail is for the shared chips and a game's own chips labelled [chips]
  /// in [l10n]'s language (look.md §8.1), at 1× text: larger text shrinks the chips rather
  /// than the board. Measured once per language and game.
  static double railFor(AppLocalizations l10n, List<String> chips) {
    final labels = [
      l10n.sessionHome,
      l10n.sessionSettings,
      l10n.sessionStatistics,
      ...chips,
    ];
    return _rails[labels.join('\n')] ??= math.max(
      minRail,
      labels.map(RetroChipButton.widthWithLabel).reduce(math.max) + 2 * railPad,
    );
  }

  static final _rails = <String, double>{};

  /// Sideways, [child] at [align] in [box], a rect on the board, kept [railPad] from its
  /// edges and shrinking rather than running onto the board.
  Widget onBoard(Rect box, Alignment align, Widget child) {
    final b = box.shift(Offset(left, top));
    // On a tiny board a box can be empty or inside out: then it shows nothing, as scaling
    // to no size would place the child at NaN.
    final w = b.width - 2 * railPad, h = b.height - 2 * railPad;
    if (w <= 0 || h <= 0) return const SizedBox.shrink();
    return Positioned.fromRect(
      rect: Rect.fromLTWH(b.left + railPad, b.top + railPad, w, h),
      child: fitted(align, child),
    );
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

  /// The height an upright board keeps free at its bottom for the chips when they sit 30 pt
  /// from it (look.md §8.1).
  static const bottomReserve = frameBottomReserve;

  /// Sideways: the narrowest rail, room for a square 44 pt chip with its edge strip and shadow.
  static const minRail = frameMinRail;

  /// Sideways: how far chips and the title keep from a rail's edges and from each other, room
  /// for an edge strip and a shadow.
  static const railPad = frameRailPad;

  /// The title's top above the end of the top bar, as in the mockup: the title and status sit
  /// a little lower than the Home chip's middle.
  static const _hudTop = 44.0;

  /// Sideways: how much further below the chip above it the title sits than chips sit from
  /// each other's edges, clear of their shadows.
  static const titleGap = 12.0;
}
