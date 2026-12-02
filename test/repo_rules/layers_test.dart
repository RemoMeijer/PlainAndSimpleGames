import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'repo.dart';

/// ARCHITECTURE.md §2–3: where code may live and what it may import. A change to a rule here
/// needs the same change in ARCHITECTURE.md.
void main() {
  final sources = sourceFiles;

  test('the scan finds the source files', () {
    expect(sources, contains('lib/main.dart'));
  });

  test('code lives only in documented folders and root files', () {
    final problems = [
      for (final path in sources)
        if (moduleOf(path) case Module(kind: 'unknown', :final name))
          '$path: "$name" is not a documented place for code (ARCHITECTURE.md §2)',
    ];
    expect(problems, isEmpty);
  });

  test('imports follow the layer table', () {
    final problems = <String>[];
    for (final path in sources) {
      final from = moduleOf(path)!;
      for (final uri in importsOf(path)) {
        final target = resolveImport(path, uri);
        final to = target == null ? null : moduleOf(target);
        if (to != null && !mayImport(from, to)) {
          problems.add('$path imports $target: $from may not import $to');
        }
      }
    }
    expect(problems, isEmpty);
  });

  test('only lib/platform/ talks to the OS (dart:io, platform channels)', () {
    final outsidePlatform = sources.where(
      (p) => p.startsWith('lib/') && !p.startsWith('lib/platform/'),
    );
    final osAccess = RegExp(
      r'''import\s+['"]dart:io['"]|\b(MethodChannel|EventChannel|BasicMessageChannel)\b''',
    );
    expect(findLines(outsidePlatform, osAccess), isEmpty);
  });

  test('pubspec declares only the Nunito font, and assets only under assets/sounds/ and '
      'assets/images/', () {
    const nunito =
        '  fonts:\n'
        '    - family: Nunito\n'
        '      fonts:\n'
        '        - asset: assets/fonts/Nunito-Latin.ttf\n';
    final text = File('pubspec.yaml').readAsStringSync();
    expect(nunito.allMatches(text), hasLength(1), reason: 'the Nunito entry');
    final pubspec = text.replaceFirst(nunito, '').split('\n');
    final problems = <String>[];
    int? assetsIndent;
    for (final (i, line) in pubspec.indexed) {
      final indent = line.length - line.trimLeft().length;
      if (RegExp(r'^\s+(-\s+)?(fonts|family|asset):').hasMatch(line)) {
        problems.add('pubspec.yaml: "${line.trim()}": a font beyond Nunito');
      }
      if (RegExp(r'^\s+assets:').hasMatch(line)) {
        assetsIndent = indent;
      } else if (assetsIndent != null && line.trim().isNotEmpty) {
        if (indent <= assetsIndent && !line.trimLeft().startsWith('-')) {
          assetsIndent = null;
        } else if (!RegExp(r'^- assets/(sounds|images)/')
            .hasMatch(line.trim())) {
          problems.add(
            'pubspec.yaml:${i + 1}: asset outside assets/sounds|images/',
          );
        }
      }
    }
    expect(problems, isEmpty);
  });

  test('images only in assets/images/ (PNG/WebP), the look sheet\'s docs/look/ '
      '(WebP) or the launcher icon; one font, Nunito, with its licence', () {
    const media = {
      '.png',
      '.jpg',
      '.jpeg',
      '.gif',
      '.webp',
      '.svg',
      '.bmp',
      '.ico',
    };
    const fonts = {'.ttf', '.otf', '.woff', '.woff2'};
    final problems = [
      for (final path in repoFiles(['.'], {...media, ...fonts}))
        if (!path.startsWith('android/app/src/main/res/mipmap-') &&
            !path.startsWith('ios/Runner/Assets.xcassets/') &&
            !RegExp(r'^assets/images/.+\.(png|webp)$').hasMatch(path) &&
            !RegExp(r'^docs/look/[a-z0-9-]+\.webp$').hasMatch(path) &&
            path != 'assets/fonts/Nunito-Latin.ttf')
          path,
    ];
    expect(
      problems,
      isEmpty,
      reason:
          'only approved images, in assets/images/, and Nunito '
          '(ARCHITECTURE.md R5)',
    );
    expect(Directory('assets/fonts').listSync().map((f) => f.path).toSet(), {
      'assets/fonts/Nunito-Latin.ttf',
      'assets/fonts/OFL.txt',
    }, reason: 'the font ships with its licence, and nothing else');
  });

  test('only the documented Markdown files exist', () {
    const allowed = {
      'README.md',
      'ARCHITECTURE.md',
      'CONTRIBUTING.md',
      'AGENTS.md',
      'CLAUDE.md',
      'core/README.md',
      'docs/look.md',
      '.github/pull_request_template.md',
      'ios/Runner/Assets.xcassets/LaunchImage.imageset/README.md',
    };
    final problems = [
      for (final path in repoFiles(['.'], {'.md'}))
        if (!allowed.contains(path) &&
            !path.startsWith('.github/ISSUE_TEMPLATE/') &&
            !RegExp(r'^docs/games/[a-z]+\.md$').hasMatch(path))
          path,
    ];
    expect(
      problems,
      isEmpty,
      reason: 'no stray notes or summaries (CONTRIBUTING.md)',
    );
  });
}
