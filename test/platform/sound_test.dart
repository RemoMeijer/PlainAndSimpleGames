import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/sound.dart';

const _channel = MethodChannel('plainsimplegames/sound');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<FlutterErrorDetails> reported;
  late FlutterExceptionHandler? previousOnError;

  setUp(() {
    reported = [];
    previousOnError = FlutterError.onError;
    FlutterError.onError = reported.add;
  });

  tearDown(() {
    FlutterError.onError = previousOnError;
    messenger.setMockMethodCallHandler(_channel, null);
  });

  group('Sound', () {
    test('plays each clip by file name, taking variants in turn', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(_channel, (call) async {
        calls.add(call);
        return null;
      });
      Sound()
        ..play(SoundEffect.place)
        ..play(SoundEffect.place)
        ..play(SoundEffect.deal)
        ..play(SoundEffect.place)
        ..play(SoundEffect.place)
        ..play(SoundEffect.flip)
        ..play(SoundEffect.flip)
        ..play(SoundEffect.flip);
      await pumpEventQueue();
      expect(calls.map((c) => c.method).toSet(), {'play'});
      expect(calls.map((c) => c.arguments), [
        'place_1.wav',
        'place_2.wav',
        'deal.wav',
        'place_3.wav',
        'place_1.wav',
        'flip_1.wav',
        'flip_2.wav',
        'flip_1.wav',
      ]);
      expect(reported, isEmpty);
    });

    test('without a native sound channel it plays nothing and reports '
        'nothing', () async {
      Sound().play(SoundEffect.win);
      await pumpEventQueue();
      expect(reported, isEmpty);
    });

    test('a native failure is reported, never thrown', () async {
      messenger.setMockMethodCallHandler(
        _channel,
        (call) async => throw PlatformException(code: 'sound'),
      );
      Sound().play(SoundEffect.press);
      await pumpEventQueue();
      expect(reported, hasLength(1));
      expect(reported.single.exception, isA<PlatformException>());
      expect(reported.single.library, 'platform');
    });
  });

  group('assets/sounds/ (docs/look.md §11)', () {
    final expected = {for (final e in SoundEffect.values) ...e.files};
    final present = {
      for (final f in Directory('assets/sounds').listSync())
        f.path.split('/').last,
    };

    test('holds exactly the clips of SoundEffect', () {
      expect(present, expected);
    });

    test('is declared in pubspec.yaml', () {
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('\n  assets:\n    - assets/sounds/\n'),
      );
    });

    test('is small: under 120 KB together (look.md: about 100 KB)', () {
      final total = expected
          .map((f) => File('assets/sounds/$f').lengthSync())
          .reduce((a, b) => a + b);
      expect(total, lessThan(120 * 1024));
    });

    for (final name in expected) {
      test('$name is a short mono 16-bit PCM WAV', () {
        final bytes = File('assets/sounds/$name').readAsBytesSync();
        final data = ByteData.sublistView(bytes);
        String tag(int at) => String.fromCharCodes(bytes, at, at + 4);
        expect(tag(0), 'RIFF');
        expect(data.getUint32(4, Endian.little), bytes.length - 8);
        expect(tag(8), 'WAVE');
        expect(tag(12), 'fmt ');
        expect(data.getUint16(20, Endian.little), 1, reason: 'PCM');
        expect(data.getUint16(22, Endian.little), 1, reason: 'mono');
        expect(data.getUint32(24, Endian.little), 22050);
        expect(data.getUint16(34, Endian.little), 16, reason: 'bits');
        expect(tag(36), 'data');
        final samples = data.getUint32(40, Endian.little) ~/ 2;
        expect(44 + samples * 2, bytes.length);
        expect(samples / 22050, inInclusiveRange(0.02, 1.2), reason: 'seconds');
      });
    }
  });
}
