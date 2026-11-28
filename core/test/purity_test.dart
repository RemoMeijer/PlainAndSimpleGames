import 'dart:io';

import 'package:test/test.dart';

/// PLAN §9.1: `core` stays pure. The compiler already rejects Flutter imports
/// (this package does not depend on Flutter), but `dart:io`, `DateTime.now()`
/// and `dart:math`'s `Random()` all compile fine. This test catches those.
final _forbidden = <String, RegExp>{
  'a Flutter import': RegExp(r'''import\s+['"]package:flutter'''),
  'an I/O or platform library': RegExp(
    r'''import\s+['"]dart:(io|ui|isolate|ffi|html|js_interop)['"]''',
  ),
  'the wall clock (DateTime.now)': RegExp(r'DateTime\s*\.\s*now\s*\('),
  "dart:math's Random (use the engine's Rng)": RegExp(
    r'\bRandom\s*(\.\s*secure\s*)?\(',
  ),
};

void main() {
  test('core/lib uses no Flutter, I/O, wall clock or dart:math Random', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty, reason: 'run `dart test` from core/');

    final problems = <String>[];
    for (final file in files) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//') || line.startsWith('*')) {
          continue; // comments may name the forbidden APIs
        }
        for (final MapEntry(key: what, value: pattern) in _forbidden.entries) {
          if (pattern.hasMatch(line)) {
            problems.add('${file.path}:${i + 1} uses $what');
          }
        }
      }
    }
    expect(problems, isEmpty);
  });
}
