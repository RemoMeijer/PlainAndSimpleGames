import 'package:flutter/widgets.dart';

import 'background.dart';
import 'colors.dart';
import 'system_bars.dart';
import 'type.dart';

/// A page that only says something: the empty table, [message] in the middle and, unless null,
/// [action] under it. The app's error pages share it so they keep one look.
class RetroMessagePage extends StatelessWidget {
  const RetroMessagePage({super.key, required this.message, this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = RetroColors.of(context);
    final action = this.action;
    return RetroSystemBars(
      child: CustomPaint(
        painter: BackgroundPainter.table(colors),
        // Not under a Material: replace the app's fallback text style (§15.1), as Home does.
        child: DefaultTextStyle(
          style: const TextStyle(fontFamily: RetroType.fontFamily),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: RetroType.screenTitle.copyWith(color: colors.hud),
                    ),
                    if (action != null) ...[const SizedBox(height: 24), action],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
