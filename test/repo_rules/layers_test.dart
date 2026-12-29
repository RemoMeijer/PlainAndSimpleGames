import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'repo.dart';

/// docs/ARCHITECTURE.md §2–3: where code may live and what it may import. A change to a rule here
/// needs the same change in docs/ARCHITECTURE.md.
void main() {
  final sources = sourceFiles;

  test('the scan finds the source files', () {
    expect(sources, contains('lib/main.dart'));
  });

  test('code lives only in documented folders and root files', () {
    final problems = [
      for (final path in sources)
        if (moduleOf(path) case Module(kind: 'unknown', :final name))
          '$path: "$name" is not a documented place for code (docs/ARCHITECTURE.md §2)',
    ];
    expect(problems, isEmpty);
  });

  test('imports follow the layer table', () {
    final problems = <String>[];
    for (final path in sources) {
      for (final uri in importsOf(path)) {
        final target = resolveImport(path, uri);
        if (target != null && !importAllowed(path, target)) {
          problems.add(
            '$path imports $target: ${moduleOf(path)} may not import '
            '${moduleOf(target)}',
          );
        }
      }
    }
    expect(problems, isEmpty);
  });

  test(
    'the registry holds the lists only: no look but the cover type, no shell',
    () {
      bool allowed(String to) => importAllowed('lib/registry.dart', to);
      expect(allowed('lib/retro/background.dart'), isFalse);
      expect(allowed('lib/retro/chip_button.dart'), isFalse);
      expect(allowed('lib/shell/home_screen.dart'), isFalse);
      expect(allowed('lib/retro/cover_art.dart'), isTrue);
      expect(allowed('lib/session/session_host.dart'), isTrue);
      expect(allowed('lib/games/klondike/screen.dart'), isTrue);
      expect(allowed('lib/l10n/app_localizations.dart'), isTrue);
    },
  );

  test(
    'the cover data file declares no widgets (the registry may import it)',
    () {
      final text = File('lib/retro/cover_art.dart').readAsStringSync();
      expect(text, isNot(contains('Widget')));
      expect(text, isNot(contains('package:flutter/widgets.dart')));
    },
  );

  test('the session layer may use the look and the words', () {
    expect(
      importAllowed(
        'lib/session/load_failed_page.dart',
        'lib/retro/colors.dart',
      ),
      isTrue,
    );
    expect(
      importAllowed(
        'lib/session/load_failed_page.dart',
        'lib/l10n/app_localizations.dart',
      ),
      isTrue,
    );
    expect(
      importAllowed(
        'lib/session/load_failed_page.dart',
        'lib/shell/home_screen.dart',
      ),
      isFalse,
    );
  });

  test('only lib/platform/ talks to the OS (dart:io, platform channels)', () {
    final outsidePlatform = sources.where(
      (p) => p.startsWith('lib/') && !p.startsWith('lib/platform/'),
    );
    final osAccess = RegExp(
      r'''(import|export)\s+['"]dart:io['"]|\b(MethodChannel|OptionalMethodChannel|EventChannel|BasicMessageChannel)\b''',
    );
    for (final line in [
      "import 'dart:io';",
      "export 'dart:io' show File;",
      "const MethodChannel('x')",
      "const OptionalMethodChannel('x')",
    ]) {
      expect(osAccess.hasMatch(line), isTrue, reason: line);
    }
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
                .hasMatch(line.trim()) &&
            line.trim() != '- assets/fonts/OFL.txt') {
          problems.add(
            'pubspec.yaml:${i + 1}: asset outside assets/sounds|images/ and the font licence',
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
            // Store listing images (icon, banner, screenshots); they never ship in the app.
            !RegExp(
              r'^fastlane/metadata/android/[a-zA-Z-]+/images/[a-zA-Z/]+[0-9]*\.png$',
            ).hasMatch(path) &&
            path != 'assets/fonts/Nunito-Latin.ttf')
          path,
    ];
    expect(
      problems,
      isEmpty,
      reason:
          'only approved images, in assets/images/, and Nunito '
          '(docs/ARCHITECTURE.md R5)',
    );
    expect(Directory('assets/fonts').listSync().map((f) => f.path).toSet(), {
      'assets/fonts/Nunito-Latin.ttf',
      'assets/fonts/OFL.txt',
    }, reason: 'the font ships with its licence, and nothing else');
  });

  test('the images in assets/images/ total at most 300 KB (R5)', () {
    final folder = Directory('assets/images');
    // Not there until the first image is approved.
    final files = folder.existsSync()
        ? folder.listSync(recursive: true).whereType<File>()
        : const <File>[];
    final bytes = files.fold(0, (sum, file) => sum + file.lengthSync());
    expect(bytes, lessThanOrEqualTo(300 * 1024));
  });

  test('only the documented Markdown files exist', () {
    const allowed = {
      'README.md',
      'PRIVACY.md',
      'docs/ARCHITECTURE.md',
      'docs/CONTRIBUTING.md',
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
      reason: 'no stray notes or summaries (docs/CONTRIBUTING.md)',
    );
  });
}
