import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:plainsimplegames_core/engine/rng.dart';
import 'package:plainsimplegames_core/games/klondike/cards.dart';
import 'package:plainsimplegames_core/games/klondike/state.dart';

import '../../l10n/app_localizations.dart';
import '../../retro/card_face.dart';
import '../../retro/colors.dart';
import 'card_names.dart';
import 'frame.dart';
import 'layout.dart';

/// How far apart the cards of the cascade set off, and when the win card rises after the
/// cascade starts (docs/look.md §9).
const cascadeGap = Duration(milliseconds: 125);
const winRiseAfter = Duration(milliseconds: 1600);

/// How many recent positions each card's trail keeps (look.md §15.3).
const trailLength = 40;

/// The physics of look.md §9, in sheet points per frame of 1/60 s.
const _gravity = .42;
const _bounceKeeps = .72;
const _floorGap = 6.0;
const _maxStep = 2.5;
const _frameMicros = 1e6 / 60;
const _trailKeeps = .91;

/// A bounce this fast (pt per frame) is a hard one, which taps: our choice, the sheet names
/// none. A card dropped from the foundations hits the floor at about 20.
const _hardBounce = 8.0;
const _bounceSoundGap = Duration(milliseconds: 60);

/// The cards of the cascade in flight (look.md §9): one leaves the top of a foundation every
/// [cascadeGap], cycling from the rightmost foundation to the left, thrown sideways at a seeded
/// random speed; it falls, bounces on the floor and ends when it leaves the board at a side.
/// Pure: the same [seed], layout and times give the same positions.
final class CascadeFlight {
  CascadeFlight(KlondikeState won, KlondikeLayout layout, Size board, int seed)
    : _rng = Rng(seed),
      _card = layout.cardSize,
      _point = layout.cardSize.width / 48,
      _width = board.width,
      _floor =
          board.height -
          layout.cardSize.height -
          _floorGap * layout.cardSize.width / 48 {
    // Rightmost first; sideways the foundations share a column, and spades go first.
    final piles = [for (var p = 0; p < 4; p++) firstFoundationPile + p]
      ..sort((a, b) {
        final byLeft = layout.slots[b].left.compareTo(layout.slots[a].left);
        return byLeft != 0 ? byLeft : b.compareTo(a);
      });
    for (var round = 1; round <= 13; round++) {
      for (final pile in piles) {
        final cards = won.piles[pile];
        if (round > cards.length) continue;
        final card = cards[cards.length - round];
        order.add(card);
        _from.add(layout.cards[card]!.rect.topLeft);
      }
    }
  }

  final Rng _rng;
  final Size _card;
  final double _point, _width, _floor;

  /// The cards in the order they set off.
  final order = <int>[];
  final _from = <Offset>[];

  /// By launch index: position, speed, and the trail, a ring of recent positions.
  final _x = Float64List(52), _y = Float64List(52);
  final _vx = Float64List(52), _vy = Float64List(52);
  final _trail = Float32List(52 * trailLength * 2);
  final _count = Int32List(52), _head = Int32List(52), _last = Int32List(52);
  final _flying = List.filled(52, false);

  /// How many cards have set off, and how many frames have passed.
  int launched = 0;
  int frame = 0;
  Duration _time = Duration.zero;

  /// The last frame any card moved in: a card in the air moves in every frame.
  int _moved = 0;

  /// Whether every card has left and its trail has faded.
  bool get done => launched == order.length && frame - _moved >= trailLength;

  /// Where the card that set off [index]th is.
  @visibleForTesting
  Offset at(int index) => Offset(_x[index], _y[index]);

  /// Moves on to [time] since the cascade started, one frame; returns the hard bounces.
  int advance(Duration time) {
    // The step follows the real time, capped, so it runs the same at any frame rate.
    final dt = math.min((time - _time).inMicroseconds / _frameMicros, _maxStep);
    _time = time;
    frame++;
    var hard = 0;
    for (var i = 0; i < launched; i++) {
      if (!_flying[i]) continue;
      _vy[i] += _gravity * dt;
      _x[i] += _vx[i] * _point * dt;
      _y[i] += _vy[i] * _point * dt;
      if (_y[i] > _floor) {
        _y[i] = _floor;
        if (_vy[i] > _hardBounce) hard++;
        _vy[i] *= -_bounceKeeps;
      }
      if (_x[i] + _card.width < 0 || _x[i] > _width) {
        _flying[i] = false;
      } else {
        _push(i);
      }
    }
    while (launched < order.length && cascadeGap * launched <= time) {
      final i = launched++;
      final sign = _rng.nextInt(2) == 0 ? -1 : 1;
      _vx[i] = sign * (1.4 + 3 * _unit());
      _vy[i] = -(1 + 5 * _unit());
      _x[i] = _from[i].dx;
      _y[i] = _from[i].dy;
      _flying[i] = true;
      _push(i);
    }
    return hard;
  }

  double _unit() => _rng.nextUint32() / 0x100000000;

  void _push(int i) {
    final at = (i * trailLength + _head[i]) * 2;
    _trail[at] = _x[i];
    _trail[at + 1] = _y[i];
    _head[i] = (_head[i] + 1) % trailLength;
    _count[i] = math.min(_count[i] + 1, trailLength);
    _last[i] = _moved = frame;
  }
}

/// The scale to draw the card atlas, of [size] points, at: the screen's [devicePixelRatio],
/// unless the image would then be wider or taller than [maxTextureSide] pixels. A large Android
/// tablet at about 2.8× or more would need more than some GPUs take; the flying cards are then a
/// little softer instead.
@visibleForTesting
double atlasScale(Size size, double devicePixelRatio) =>
    math.min(devicePixelRatio, maxTextureSide / size.longestSide);

/// The largest texture side to ask for. Vulkan guarantees 4096 and Metal more; OpenGL ES 3.0,
/// which Flutter falls back to on some Android devices, guarantees only 2048, but its GPUs take
/// at least 4096 in practice.
const maxTextureSide = 4096;

/// The cascade on screen: [start] runs it with a ticker that stops when it ends or on [skip]
/// (look.md §15.3: nothing ticks once it is over); a skipped one stays as it was. It calls
/// [onBounce] on hard bounces, at most every 60 ms, and [onRise] 1.6 s in.
final class Cascade extends ChangeNotifier {
  Cascade({
    required TickerProvider vsync,
    required this.onBounce,
    required this.onRise,
  }) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  final VoidCallback onBounce;
  final VoidCallback onRise;

  /// The cards that have left the foundations: the board no longer shows them.
  final hidden = ValueNotifier<Set<int>>(const {});

  CascadeFlight? _flight;
  CascadeFlight? get flight => _flight;
  Duration _bounced = Duration.zero;
  bool _risen = false;

  /// Every card face, drawn once into one image, and its cells' size and scale.
  ui.Image? _atlas;
  Size _cell = Size.zero;
  double _scale = 1;

  /// Room around a card in its cell for its shadow.
  static const _margin = 12.0;
  static const _columns = 8;

  /// Throws the cards of [won], the board on screen with the [deck] on its side, from their
  /// foundations; [seed] picks the throws, so a game's cascade is the same every time.
  void start(
    BuildContext context,
    KlondikeState won,
    int seed, {
    required DeckSide deck,
  }) {
    final f = TableFrame.of(context, deck: deck);
    final screen = MediaQuery.sizeOf(context);
    final board = Size(
      screen.width - f.left - f.right,
      screen.height - f.top - f.bottom,
    );
    final placed = layout(
      won,
      board,
      deck: deck,
      top: f.boardTop,
      bottom: f.boardBottom,
    );
    _flight = CascadeFlight(won, placed, board, seed);
    _drawAtlas(
      placed.cardSize,
      RetroColors.of(context),
      rankLetters(AppLocalizations.of(context)),
      MediaQuery.devicePixelRatioOf(context),
    );
    _bounced = -_bounceSoundGap;
    _risen = false;
    unawaited(_ticker.start());
  }

  void _drawAtlas(
    Size card,
    RetroColors colors,
    List<String> letters,
    double devicePixelRatio,
  ) {
    _cell = Size(card.width + 2 * _margin, card.height + 2 * _margin);
    final scale = atlasScale(
      Size(_cell.width * _columns, _cell.height * (52 / _columns).ceil()),
      devicePixelRatio,
    );
    _scale = scale;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    for (var c = 0; c < 52; c++) {
      canvas
        ..save()
        ..translate(_cellOf(c).left + _margin, _cellOf(c).top + _margin);
      CardFacePainter(
        rank: rankOf(c),
        suit: suitOf(c),
        rankLabel: letters[rankOf(c)],
        colors: colors,
      ).paint(canvas, card);
      canvas.restore();
    }
    final picture = recorder.endRecording();
    _atlas?.dispose();
    _atlas = picture.toImageSync(
      (_cell.width * _columns * scale).ceil(),
      (_cell.height * (52 / _columns).ceil() * scale).ceil(),
    );
    picture.dispose();
    for (var c = 0; c < 52; c++) {
      final r = _cellOf(c);
      _rects.setAll(c * 4, [
        r.left * scale,
        r.top * scale,
        r.right * scale,
        r.bottom * scale,
      ]);
    }
  }

  Rect _cellOf(int card) =>
      Offset(card % _columns * _cell.width, card ~/ _columns * _cell.height) &
      _cell;

  void _tick(Duration elapsed) {
    final flight = _flight!;
    if (flight.advance(elapsed) > 0 && elapsed - _bounced >= _bounceSoundGap) {
      _bounced = elapsed;
      onBounce();
    }
    if (hidden.value.length != flight.launched) {
      hidden.value = {...flight.order.take(flight.launched)};
    }
    if (!_risen && elapsed >= winRiseAfter) {
      _risen = true;
      onRise();
    }
    if (flight.done) _ticker.stop();
    notifyListeners();
  }

  /// Stops the cascade where it is; returns whether it was playing.
  bool skip() {
    if (!_ticker.isActive) return false;
    _ticker.stop();
    return true;
  }

  /// Takes the cascade away: a new game.
  void clear() {
    _ticker.stop();
    _flight = null;
    hidden.value = const {};
    notifyListeners();
  }

  // The sprites of one frame, allocated once: transforms, source rects, colours.
  final _transforms = Float32List(52 * trailLength * 4);
  final _sources = Float32List(52 * trailLength * 4);
  final _colors = Int32List(52 * trailLength);
  final _rects = Float32List(52 * 4);

  /// A trail position [age] frames old shows at 91 % of the alpha of the one after it.
  static final _alphas = Int32List.fromList([
    for (var age = 0; age < trailLength; age++)
      (255 * math.pow(_trailKeeps, age)).round() << 24 | 0xFFFFFF,
  ]);
  static final _paint = Paint()..filterQuality = FilterQuality.low;

  /// Paints every card's trail, oldest positions first, in one call.
  void paint(Canvas canvas) {
    final (flight, atlas) = (_flight, _atlas);
    if (flight == null || atlas == null) return;
    var n = 0;
    for (var i = 0; i < flight.launched; i++) {
      final card = flight.order[i];
      final since = flight.frame - flight._last[i];
      for (
        var j = math.min(flight._count[i], trailLength - since) - 1;
        j >= 0;
        j--
      ) {
        final k =
            (i * trailLength + (flight._head[i] - 1 - j) % trailLength) * 2;
        _transforms
          ..[n * 4] = 1 / _scale
          ..[n * 4 + 1] = 0
          ..[n * 4 + 2] = flight._trail[k] - _margin
          ..[n * 4 + 3] = flight._trail[k + 1] - _margin;
        for (var e = 0; e < 4; e++) {
          _sources[n * 4 + e] = _rects[card * 4 + e];
        }
        _colors[n] = _alphas[since + j];
        n++;
      }
    }
    if (n == 0) return;
    canvas.drawRawAtlas(
      atlas,
      Float32List.sublistView(_transforms, 0, n * 4),
      Float32List.sublistView(_sources, 0, n * 4),
      Int32List.sublistView(_colors, 0, n),
      BlendMode.modulate,
      null,
      _paint,
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _atlas?.dispose();
    hidden.dispose();
    super.dispose();
  }
}

/// Paints [cascade] on every frame it plays.
class CascadePainter extends CustomPainter {
  CascadePainter(this.cascade) : super(repaint: cascade);

  final Cascade cascade;

  @override
  void paint(Canvas canvas, Size size) => cascade.paint(canvas);

  @override
  bool shouldRepaint(CascadePainter old) => !identical(old.cascade, cascade);
}
