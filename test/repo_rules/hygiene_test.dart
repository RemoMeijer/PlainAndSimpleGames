import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'repo.dart';

/// docs/ARCHITECTURE.md §9 and docs/CONTRIBUTING.md "Code that gets rejected": the hygiene rules that are
/// cheap to check. A change to a rule here needs the same change in those documents.
void main() {
  final sources = sourceFiles;
  final tests = testFiles;
  final appSources = sources.where((p) => p.startsWith('lib/')).toList();

  test('source files have at most 800 lines', () {
    final problems = [
      for (final path in sources)
        if (File(path).readAsLinesSync().length case final n when n > 800)
          '$path has $n lines: split it along a real seam (docs/ARCHITECTURE.md §9)',
    ];
    expect(problems, isEmpty);
  });

  test('no ignore comments', () {
    expect(
      findLines([...sources, ...tests], RegExp(r'//\s*ignore(_for_file)?\s*:')),
      isEmpty,
    );
  });

  test('TODO, FIXME and HACK comments name their issue, as TODO(#123)', () {
    final files = repoFiles(
      [
        'lib',
        'core/lib',
        'test',
        'core/test',
        'tool',
        '.github',
        'android/app/src',
        'ios/Runner',
        'android/app/build.gradle.kts',
        'android/build.gradle.kts',
        'android/settings.gradle.kts',
        'pubspec.yaml',
        'core/pubspec.yaml',
        'l10n.yaml',
      ],
      {'.dart', '.kt', '.kts', '.swift', '.sh', '.yml', '.yaml'},
    );
    final marker = RegExp(r'\b(TODO|FIXME|HACK)\b(?!\(#\d+\))');
    expect(findLines(files, marker, part: commentOf), isEmpty);
  });

  test('no debug output in shipped code', () {
    final debug = RegExp(
      r'''\bdebugPrint\s*\(|import\s+['"]dart:developer['"]''',
    );
    expect(findLines(sources, debug), isEmpty);
  });

  test('no skipped tests', () {
    expect(
      findLines(
        tests,
        RegExp(r'''\bskip:\s*(true|['"])|@Skip\('''),
        part: _code,
      ),
      isEmpty,
    );
  });

  test(
    'no UI text literals: every string comes from the ARB files (heuristic)',
    () {
      final uiText = RegExp(
        r'''\bText\(\s*['"]|\bannounce\(\s*['"]|'''
        r'''\b(tooltip|semanticLabel|semanticsLabel|semanticsHint|label|labelText|hint|'''
        r'''hintText|helperText|errorText|title|message|text)\s*:\s*['"]''',
      );
      final problems = <String>[];
      for (final path in appSources) {
        final code = withoutComments(File(path).readAsStringSync());
        for (final match in uiText.allMatches(code)) {
          problems.add(
            '$path:${lineAt(code, match.start)}: ${match[0]!.trim()}…',
          );
        }
      }
      expect(problems, isEmpty);
    },
  );

  group('ARB keys (docs/CONTRIBUTING.md "Lanes")', () {
    final arb = jsonDecode(
      File('lib/l10n/app_en.arb').readAsStringSync(),
    ) as Map<String, Object?>;
    final keys = arb.keys.where((k) => !k.startsWith('@')).toList();
    final lanePrefixes = {
      'shell',
      'retro',
      'session',
      'platform',
      ..._folders('lib/games'),
      ..._folders('lib/kits'),
    };

    test('every key has a description', () {
      bool described(String key) => switch (arb['@$key']) {
        {'description': final String d} => d.isNotEmpty,
        _ => false,
      };
      expect([
        for (final key in keys)
          if (!described(key)) key,
      ], isEmpty);
    });

    test("every key starts with its lane's prefix", () {
      final prefixed = RegExp('^(${lanePrefixes.join('|')})[A-Z]');
      expect([
        for (final key in keys)
          if (!prefixed.hasMatch(key)) key,
      ], isEmpty);
    });

    test('every key is used in lib/', () {
      final code = [
        for (final path in appSources) File(path).readAsStringSync(),
      ].join('\n');
      expect(_unusedKeys(keys, code), isEmpty);
    });

    test('a key named only in a comment counts as unused', () {
      const code = 'final a = l10n.shellUsed; // l10n.shellOnlyInComment\n';
      expect(_unusedKeys(['shellUsed', 'shellOnlyInComment'], code), [
        'shellOnlyInComment',
      ]);
    });
  });
}

/// The [keys] that no code in [source] reads as `.key`; comments do not count.
List<String> _unusedKeys(List<String> keys, String source) {
  final code = withoutComments(source);
  return [
    for (final key in keys)
      if (!RegExp('\\.$key\\b').hasMatch(code)) key,
  ];
}

/// A line without its `//` comment.
String _code(String path, String line) => line.split('//').first;

/// The names of the subfolders of [path], if it exists.
Iterable<String> _folders(String path) => Directory(path).existsSync()
    ? Directory(path)
          .listSync()
          .whereType<Directory>()
          .map((d) => d.path.split('/').last)
    : const [];
