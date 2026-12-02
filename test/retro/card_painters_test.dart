import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/retro/card_back.dart';
import 'package:plainsimplegames/retro/card_drawings.dart';
import 'package:plainsimplegames/retro/card_face.dart';
import 'package:plainsimplegames/retro/colors.dart';
import 'package:plainsimplegames/retro/grain.dart';

const _labels = [
  'A',
  '2',
  '3',
  '4',
  '5',
  '6',
  '7',
  '8',
  '9',
  '10',
  'J',
  'Q',
  'K',
];

/// The sheet's 48 × 68 card (look.md §6.1) and a larger one.
const _sizes = [Size(48, 68), Size(72, 102)];

/// Paints [painter] at [size], with room right and below for the edge strip and the shadow.
Future<Color Function(Offset)> _render(CustomPainter painter, Size size) async {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  final width = size.width.ceil() + 8;
  final image = await recorder.endRecording().toImage(
    width,
    size.height.ceil() + 12,
  );
  final bytes = (await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  ))!;
  image.dispose();
  return (Offset at) {
    final i = (at.dy.floor() * width + at.dx.floor()) * 4;
    return Color.fromARGB(
      bytes.getUint8(i + 3),
      bytes.getUint8(i),
      bytes.getUint8(i + 1),
      bytes.getUint8(i + 2),
    );
  };
}

double _distance(Color a, Color b) =>
    (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();

/// Opaque and equal to [expected] up to the faint grain on top.
Matcher _near(Color expected) => predicate<Color>(
  (actual) => actual.a == 1 && _distance(actual, expected) < 0.15,
  'within the grain of $expected',
);

/// The centre of the disc on a card of [size] (look.md §6.2).
Offset _disc(Size size) =>
    Offset(size.width / 2, size.height * 0.40 + size.width * 0.3125);

void main() {
  setUpAll(() async {
    // The real rank font, so widths below are the app's, not the test font's.
    final font = File('assets/fonts/Nunito-Latin.ttf').readAsBytesSync();
    await (FontLoader(
      'Nunito',
    )..addFont(Future.value(ByteData.sublistView(font)))).load();
    final tile = RetroGrain.tile;
    while (tile.value == null) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  });

  test('every face and the back paint in light and night at two sizes', () {
    for (final colors in [RetroColors.light, RetroColors.night]) {
      for (final size in _sizes) {
        final painters = [
          for (var suit = 0; suit < 4; suit++)
            for (var rank = 0; rank < 13; rank++)
              CardFacePainter(
                rank: rank,
                suit: suit,
                rankLabel: _labels[rank],
                colors: colors,
              ),
          CardBackPainter(colors: colors),
        ];
        for (final painter in painters) {
          final recorder = ui.PictureRecorder();
          painter.paint(Canvas(recorder), size);
          final picture = recorder.endRecording();
          expect(picture.approximateBytesUsed, greaterThan(0));
          picture.dispose();
        }
      }
    }
  });

  test('a red face: paper, edge strip, rose disc and a red pip', () async {
    for (final colors in [RetroColors.light, RetroColors.night]) {
      for (final size in _sizes) {
        final w = size.width;
        final pixel = await _render(
          CardFacePainter(rank: 0, suit: 2, rankLabel: 'A', colors: colors),
          size,
        );
        expect(pixel(_disc(size)), _near(colors.red), reason: 'heart pip');
        expect(
          pixel(_disc(size).translate(0, -w * 0.28)),
          _near(colors.tintRed),
        );
        expect(pixel(Offset(w / 2, size.height - 2)), _near(colors.paper));
        // The edge strip scales with the card: 2 pt at a 48 pt card (look.md §6.1).
        expect(
          pixel(Offset(w / 2, size.height + w / 48)),
          _near(colors.paperEdge),
        );
      }
    }
  });

  test('a black face: an ink pip on the teal-mist disc', () async {
    for (final colors in [RetroColors.light, RetroColors.night]) {
      for (final size in _sizes) {
        final pixel = await _render(
          CardFacePainter(rank: 0, suit: 3, rankLabel: 'A', colors: colors),
          size,
        );
        expect(pixel(_disc(size)), _near(colors.ink), reason: 'spade pip');
        expect(
          pixel(_disc(size).translate(0, -size.width * 0.28)),
          _near(colors.tintBlack),
        );
      }
    }
  });

  test('a king shows the crown, stroked in its ink, not filled', () async {
    // Large, so the 7-unit stroke covers whole pixels.
    const size = Size(144, 204);
    const colors = RetroColors.light;
    final pixel = await _render(
      CardFacePainter(rank: 12, suit: 0, rankLabel: 'K', colors: colors),
      size,
    );
    final side = size.width * 22 / 48;
    final box = Rect.fromCenter(center: _disc(size), width: side, height: side);
    Offset at(double x, double y) => box.topLeft + Offset(x, y) * side / 100;
    // The crown's base line runs from (26, 78) to (74, 78); no jack or queen stroke is there.
    expect(pixel(at(65, 78)), _near(colors.ink));
    expect(pixel(at(50, 55)), _near(colors.tintBlack));
  });

  test('a back: base, edge strip, big circle and centre dot', () async {
    for (final colors in [RetroColors.light, RetroColors.night]) {
      for (final size in _sizes) {
        final pt = size.width / 48;
        final pixel = await _render(CardBackPainter(colors: colors), size);
        final centre = size.center(Offset.zero);
        expect(pixel(centre), _near(colors.back), reason: 'dot');
        expect(pixel(centre.translate(10.5 * pt, 0)), _near(colors.backMark));
        expect(pixel(centre.translate(0, 24 * pt)), _near(colors.back));
        expect(
          pixel(Offset(size.width / 2, size.height + pt)),
          _near(colors.backEdge),
        );
      }
    }
  });

  test('a card casts a short soft shadow down and right', () async {
    const size = Size(48, 68);
    const colors = RetroColors.light;
    for (final painter in [
      CardFacePainter(rank: 4, suit: 1, rankLabel: '5', colors: colors),
      CardBackPainter(colors: colors),
    ]) {
      final pixel = await _render(painter, size);
      // Below the 2 pt edge strip and right of the card there is only the shadow.
      expect(pixel(const Offset(24, 71.5)).a, inExclusiveRange(0, 1));
      expect(pixel(const Offset(49.5, 40)).a, inExclusiveRange(0, 1));
      expect(pixel(const Offset(24, 79.5)).a, 0);
    }
  });

  test('a face carries the paper grain', () async {
    const colors = RetroColors.light;
    final pixel = await _render(
      CardFacePainter(rank: 4, suit: 1, rankLabel: '5', colors: colors),
      const Size(48, 68),
    );
    // A plain strip below the disc: the grain makes it vary around the paper colour.
    final strip = {for (var x = 8; x < 40; x++) pixel(Offset(x + .5, 62.5))};
    expect(strip.length, greaterThan(1));
    expect(strip, everyElement(_near(colors.paper)));
  });

  test('a painter repaints only for another card, label or token set', () {
    CardFacePainter face({
      int rank = 9,
      int suit = 3,
      String label = '10',
      RetroColors colors = RetroColors.light,
    }) => CardFacePainter(
      rank: rank,
      suit: suit,
      rankLabel: label,
      colors: colors,
    );
    final old = face();
    expect(face().shouldRepaint(old), isFalse);
    expect(face(rank: 8).shouldRepaint(old), isTrue);
    expect(face(suit: 2).shouldRepaint(old), isTrue);
    expect(face(label: 'Z').shouldRepaint(old), isTrue);
    expect(face(colors: RetroColors.night).shouldRepaint(old), isTrue);

    final back = CardBackPainter(colors: RetroColors.light);
    expect(
      CardBackPainter(colors: RetroColors.light).shouldRepaint(back),
      isFalse,
    );
    expect(
      CardBackPainter(colors: RetroColors.night).shouldRepaint(back),
      isTrue,
    );
  });

  test('a rank is laid out once per label, colour and card size', () {
    const ink = Color(0xFF23252A);
    final ten = CardRankText.of('10', ink, 48);
    expect(CardRankText.of('10', ink, 48), same(ten));
    expect(CardRankText.of('10', RetroColors.light.red, 48), isNot(same(ten)));
    expect(CardRankText.of('J', ink, 48), isNot(same(ten)));
    final tenHeight = ten.height;
    final larger = CardRankText.of('10', ink, 72);
    expect(larger, isNot(same(ten)));
    expect(larger.height, greaterThan(tenHeight));
  });

  test('the corner index fits the top of a card a column shows', () {
    for (final size in _sizes) {
      final index = cardIndex(size);
      // A face-up card in a squeezed column still shows its top 0.29 h (look.md §8.4), so the
      // whole index stays readable.
      final shown = size.height * 0.29;
      for (final label in _labels) {
        for (final ink in [RetroColors.light.ink, RetroColors.light.red]) {
          final rank = CardRankText.of(label, ink, size.width);
          expect(index.rank.dy + rank.height, lessThanOrEqualTo(shown));
          // "10" must fit beside the suit (look.md §6.2).
          expect(index.rank.dx + rank.width, lessThan(index.suit.left));
        }
      }
      expect(index.suit.top, greaterThanOrEqualTo(0));
      expect(index.suit.bottom, lessThanOrEqualTo(shown));
      expect(index.suit.right, lessThan(size.width));
    }
  });

  test('suit and court drawings fit the 100-unit box of the sheet', () {
    const box = Rect.fromLTWH(0, 0, 100, 100);
    for (final path in [...suitPaths, ...courtPaths]) {
      final bounds = path.getBounds();
      expect(box.contains(bounds.topLeft), isTrue);
      expect(box.contains(bounds.bottomRight), isTrue);
    }
    expect(suitPaths, hasLength(4));
    expect(courtPaths, hasLength(3));
    expect(suitPaths[2].contains(const Offset(50, 50)), isTrue);
    expect(suitPaths[0].contains(const Offset(50, 80)), isTrue);
  });
}
