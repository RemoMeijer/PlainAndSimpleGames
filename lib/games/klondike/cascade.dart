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

/// The trail keeps [trailSamples] positions of each card, taken [trailInterval] apart whatever
/// the frame rate, so it covers the same time on every screen (look.md §15.3).
const trailSamples = 20;
const trailInterval = Duration(microseconds: 33333);
const _trailSpan = Duration(microseconds: 33333 * trailSamples);

/// The physics of look.md §9, in sheet points per frame of 1/60 s.
const _gravity = .42;
const _bounceKeeps = .72;
const _floorGap = 6.0;
const _maxStep = 2.5;
const _frameMicros = 1e6 / 60;
const _trailKeeps = .91;

/// What a trail sample keeps of the alpha of the one after it: one interval is two frames.
const _sampleKeeps = _trailKeeps * _trailKeeps;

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

  /// By launch index: position, speed, and the trail, a ring of recent positions with the
  /// time (in microseconds) each was taken at.
  final _x = Float64List(52), _y = Float64List(52);
  final _vx = Float64List(52), _vy = Float64List(52);
  final _trail = Float32List(52 * trailSamples * 2);
  final _trailTime = Float64List(52 * trailSamples);
  final _count = Int32List(52), _head = Int32List(52);
  final _flying = List.filled(52, false);

  /// How many cards have set off.
  int launched = 0;
  Duration _time = Duration.zero;

  /// When the next trail sample is due, and when the last was taken.
  Duration _nextSample = Duration.zero;
  Duration _moved = Duration.zero;

  /// Whether every card has left and its trail has faded.
  bool get done => launched == order.length && _time - _moved >= _trailSpan;

  /// How many positions of the trail of the card that set off [index]th are still showing.
  @visibleForTesting
  int trailShowing(int index) {
    var n = 0;
    for (var j = 0; j < _count[index]; j++) {
      if (_age(index, j) < _trailSpan.inMicroseconds) n++;
    }
    return n;
  }

  /// The age in microseconds of the [j]th newest trail position of card [i].
  double _age(int i, int j) =>
      _time.inMicroseconds -
      _trailTime[i * trailSamples + (_head[i] - 1 - j) % trailSamples];

  /// Where the card that set off [index]th is.
  @visibleForTesting
  Offset at(int index) => Offset(_x[index], _y[index]);

  /// Moves on to [time] since the cascade started, one frame; returns the hard bounces.
  int advance(Duration time) {
    // The step follows the real time, capped, so it runs the same at any frame rate.
    final dt = math.min((time - _time).inMicroseconds / _frameMicros, _maxStep);
    _time = time;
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
      if (_x[i] + _card.width < 0 || _x[i] > _width) _flying[i] = false;
    }
    if (time >= _nextSample) {
      for (var i = 0; i < launched; i++) {
        if (_flying[i]) _sample(i);
      }
      // Skip the samples a long frame missed rather than take them all at once.
      while (_nextSample <= time) {
        _nextSample += trailInterval;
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
    }
    return hard;
  }

  double _unit() => _rng.nextUint32() / 0x100000000;

  void _sample(int i) {
    final slot = i * trailSamples + _head[i];
    _trail[slot * 2] = _x[i];
    _trail[slot * 2 + 1] = _y[i];
    _trailTime[slot] = _time.inMicroseconds.toDouble();
    _head[i] = (_head[i] + 1) % trailSamples;
    _count[i] = math.min(_count[i] + 1, trailSamples);
    _moved = _time;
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

  /// Every card face, drawn once: the trails from cells without a shadow, the flying cards
  /// themselves from cells with room around them for theirs.
  _Atlas? _trails, _heads;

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
      rail: f.rail,
    );
    _flight = CascadeFlight(won, placed, board, seed);
    final colors = RetroColors.of(context);
    final letters = rankLetters(AppLocalizations.of(context));
    final ratio = MediaQuery.devicePixelRatioOf(context);
    _release();
    _trails = _Atlas(placed.cardSize, 0, colors, letters, ratio);
    _heads = _Atlas(placed.cardSize, _shadowMargin, colors, letters, ratio);
    _bounced = -_bounceSoundGap;
    _risen = false;
    unawaited(_ticker.start());
  }

  /// Room around a flying card in its cell for its shadow.
  static const _shadowMargin = 12.0;

  /// Frees the atlases: they are several MB of GPU memory each.
  void _release() {
    _trails?.dispose();
    _heads?.dispose();
    _trails = _heads = null;
  }

  @visibleForTesting
  bool get hasAtlas => _trails != null || _heads != null;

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
    if (flight.done) {
      _ticker.stop();
      _release();
    }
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
    _release();
    hidden.value = const {};
    notifyListeners();
  }

  // The sprites of one frame, allocated once: transforms, source rects, colours.
  final _transforms = Float32List(52 * trailSamples * 4);
  final _sources = Float32List(52 * trailSamples * 4);
  final _colors = Int32List(52 * trailSamples);
  final _headTransforms = Float32List(52 * 4);
  final _headSources = Float32List(52 * 4);

  static final _paint = Paint()..filterQuality = FilterQuality.low;

  /// Paints every card's trail, oldest positions first, in one call, and the flying cards on
  /// top in another.
  void paint(Canvas canvas) {
    final (flight, trails, heads) = (_flight, _trails, _heads);
    if (flight == null || trails == null || heads == null) return;
    var n = 0, h = 0;
    for (var i = 0; i < flight.launched; i++) {
      final card = flight.order[i];
      for (var j = flight._count[i] - 1; j >= 0; j--) {
        final age = flight._age(i, j);
        if (age >= _trailSpan.inMicroseconds) continue;
        final k =
            (i * trailSamples + (flight._head[i] - 1 - j) % trailSamples) * 2;
        trails.place(
          _transforms,
          _sources,
          n,
          card,
          flight._trail[k],
          flight._trail[k + 1],
        );
        // A sample is worth one `_sampleKeeps` of the one after it.
        final alpha = math.pow(
          _sampleKeeps,
          age / trailInterval.inMicroseconds,
        );
        _colors[n] = (255 * alpha).round() << 24 | 0xFFFFFF;
        n++;
      }
      if (flight._flying[i]) {
        heads.place(
          _headTransforms,
          _headSources,
          h++,
          card,
          flight._x[i],
          flight._y[i],
        );
      }
    }
    if (n > 0) {
      canvas.drawRawAtlas(
        trails.image!,
        Float32List.sublistView(_transforms, 0, n * 4),
        Float32List.sublistView(_sources, 0, n * 4),
        Int32List.sublistView(_colors, 0, n),
        BlendMode.modulate,
        null,
        _paint,
      );
    }
    if (h > 0) {
      canvas.drawRawAtlas(
        heads.image!,
        Float32List.sublistView(_headTransforms, 0, h * 4),
        Float32List.sublistView(_headSources, 0, h * 4),
        null,
        null,
        null,
        _paint,
      );
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _release();
    hidden.dispose();
    super.dispose();
  }
}

/// The 52 card faces drawn once into one image, in cells with [margin] around each card.
final class _Atlas {
  _Atlas(
    Size card,
    this.margin,
    RetroColors colors,
    List<String> letters,
    double devicePixelRatio,
  ) : _cell = Size(card.width + 2 * margin, card.height + 2 * margin) {
    const rows = 7;
    final scale = _scale = atlasScale(
      Size(_cell.width * _columns, _cell.height * rows),
      devicePixelRatio,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    for (var c = 0; c < 52; c++) {
      final r = _cellOf(c);
      canvas
        ..save()
        ..translate(r.left + margin, r.top + margin);
      CardFacePainter(
        rank: rankOf(c),
        suit: suitOf(c),
        rankLabel: letters[rankOf(c)],
        colors: colors,
        shadow: margin > 0,
      ).paint(canvas, card);
      canvas.restore();
      _rects.setAll(c * 4, [
        r.left * scale,
        r.top * scale,
        r.right * scale,
        r.bottom * scale,
      ]);
    }
    final picture = recorder.endRecording();
    image = picture.toImageSync(
      (_cell.width * _columns * scale).ceil(),
      (_cell.height * rows * scale).ceil(),
    );
    picture.dispose();
  }

  static const _columns = 8;

  final double margin;
  final Size _cell;
  late final double _scale;
  final _rects = Float32List(52 * 4);
  ui.Image? image;

  Rect _cellOf(int card) =>
      Offset(card % _columns * _cell.width, card ~/ _columns * _cell.height) &
      _cell;

  /// Sets sprite [n] of a draw call to [card] with its top left at ([x], [y]).
  void place(
    Float32List transforms,
    Float32List sources,
    int n,
    int card,
    double x,
    double y,
  ) {
    transforms
      ..[n * 4] = 1 / _scale
      ..[n * 4 + 1] = 0
      ..[n * 4 + 2] = x - margin
      ..[n * 4 + 3] = y - margin;
    for (var e = 0; e < 4; e++) {
      sources[n * 4 + e] = _rects[card * 4 + e];
    }
  }

  void dispose() => image?.dispose();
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
