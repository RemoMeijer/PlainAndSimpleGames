import 'dart:io';

import 'package:test/test.dart';

/// docs/ARCHITECTURE.md §3: `core` is pure Dart. In the pub workspace every package of the app is
/// importable from here (only a lint would complain), so this test allows a fixed set of
/// imports instead of banning a few.
const _allowedDartLibraries = {
  'core',
  'async',
  'collection',
  'convert',
  'math',
  'typed_data',
};

/// Time and randomness come in from outside: "now" is passed in, randomness is the engine's Rng.
final _bannedApis = <String, RegExp>{
  'the wall clock': RegExp(r'\bDateTime\s*\.\s*(now|timestamp)\s*\('),
  'a Stopwatch': RegExp(r'\bStopwatch\s*\('),
  "dart:math's Random": RegExp(r'\bRandom\s*(\.\s*secure\s*)?\('),
};

final _importLine = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
);

void main() {
  test('runs from the core package', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('name: plainsimplegames_core'),
      reason: 'run `dart test` from core/',
    );
  });

  test('core has no package dependencies', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('\ndependencies: {}\n'),
    );
  });

  test('core/lib imports only allowed dart: libraries and its own files', () {
    final problems = <String>[];
    for (final file in _sources()) {
      for (final (i, line) in file.readAsLinesSync().indexed) {
        final uri = _importLine.firstMatch(line)?.group(1);
        if (uri == null || _allowed(uri)) continue;
        problems.add('${file.path}:${i + 1} imports $uri');
      }
    }
    expect(problems, isEmpty);
  });

  test('core/lib uses no wall clock, Stopwatch or dart:math Random', () {
    final problems = <String>[];
    for (final file in _sources()) {
      for (final (i, line) in file.readAsLinesSync().indexed) {
        final code = line.split('//').first;
        for (final MapEntry(key: what, value: pattern) in _bannedApis.entries) {
          if (pattern.hasMatch(code)) {
            problems.add('${file.path}:${i + 1} uses $what');
          }
        }
      }
    }
    expect(problems, isEmpty);
  });
}

bool _allowed(String uri) {
  if (uri.startsWith('dart:')) {
    return _allowedDartLibraries.contains(uri.substring(5));
  }
  if (uri.startsWith('package:')) {
    return uri.startsWith('package:plainsimplegames_core/');
  }
  return true; // a relative import stays inside core/lib
}

Iterable<File> _sources() {
  final lib = Directory('lib');
  if (!lib.existsSync()) return const [];
  return lib
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));
}
