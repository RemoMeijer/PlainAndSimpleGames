import 'package:flutter/widgets.dart';

import '../retro/type.dart';

/// A game screen's title and, 5 pt under it, its status line (Solitaire's move count,
/// Minesweeper's mines left and clock), centred (look.md §5, §8.1). Its height is fixed by the
/// text scale, so the game frame knows it before laying it out: large text grows the top bar.
class GameTitle extends StatelessWidget {
  const GameTitle({
    required this.title,
    required this.status,
    required this.color,
    required this.statusColor,
    super.key,
  });

  final String title;
  final String status;
  final Color color;
  final Color statusColor;

  /// The line height of both labels, as a multiple of the font size.
  static const _lineHeight = 1.4;
  static const _gap = 5.0;

  /// How tall the title and status are with [scaler], the system text scale.
  static double heightFor(TextScaler scaler) =>
      scaler.scale(RetroType.screenTitle.fontSize!) * _lineHeight +
      _gap +
      scaler.scale(RetroType.moveCount.fontSize!) * _lineHeight;

  @override
  Widget build(BuildContext context) {
    // Tracking adds space after the last letter; the same on the left keeps the label centred.
    Widget label(String text, TextStyle style, Color color) => Padding(
      padding: EdgeInsets.only(left: style.letterSpacing!),
      child: Text(
        text.toUpperCase(),
        style: style.copyWith(color: color, height: _lineHeight),
        maxLines: 1,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        label(title, RetroType.screenTitle, color),
        const SizedBox(height: _gap),
        label(status, RetroType.moveCount, statusColor),
      ],
    );
  }
}
