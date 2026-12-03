import 'dart:io';

/// Helpers for the repo-rules tests: finding files, reading imports, and the layer table of
/// docs/ARCHITECTURE.md §3. Paths are relative to the repo root (where `flutter test` runs).

/// Folders never scanned: tool output, caches and git internals.
const _skipDirs = {
  '.git',
  '.dart_tool',
  'build',
  '.idea',
  '.claude',
  '.gradle',
  'Pods',
};

/// Every file under [roots] (folders or single files) whose name ends with one of
/// [extensions], without generated code and without the rules tests themselves.
List<String> repoFiles(List<String> roots, Set<String> extensions) {
  final found = <String>[];
  void walk(FileSystemEntity entity) {
    final path = entity.path.startsWith('./')
        ? entity.path.substring(2)
        : entity.path;
    final name = path.split('/').last;
    if (entity is Directory) {
      if (_skipDirs.contains(name) || path == 'test/repo_rules') return;
      for (final child in entity.listSync()) {
        walk(child);
      }
    } else if (entity is File &&
        extensions.any(path.endsWith) &&
        !path.startsWith('lib/l10n/app_localizations')) {
      found.add(path);
    }
  }

  for (final root in roots) {
    final type = FileSystemEntity.typeSync(root);
    if (type == FileSystemEntityType.directory) walk(Directory(root));
    if (type == FileSystemEntityType.file) walk(File(root));
  }
  return found..sort();
}

/// Hand-written Dart in the app and in core.
List<String> get sourceFiles => repoFiles(['lib', 'core/lib'], {'.dart'});

/// Tests of the app and of core.
List<String> get testFiles => repoFiles(['test', 'core/test'], {'.dart'});

/// Every `path:line: text` in [paths] whose line matches [pattern]. [part] picks the part of
/// a line to look at (default: all of it).
List<String> findLines(
  Iterable<String> paths,
  RegExp pattern, {
  String? Function(String path, String line)? part,
}) => [
  for (final path in paths)
    for (final (i, line) in File(path).readAsLinesSync().indexed)
      if ((part == null ? line : part(path, line)) case final text?
          when pattern.hasMatch(text))
        '$path:${i + 1}: ${line.trim()}',
];

/// The comment on a line (after `//`, or `#` for shell and YAML files), or null if none.
String? commentOf(String path, String line) {
  final marker =
      path.endsWith('.sh') || path.endsWith('.yml') || path.endsWith('.yaml')
      ? '#'
      : '//';
  final at = line.indexOf(marker);
  return at < 0 ? null : line.substring(at);
}

/// [source] with `//` comments blanked out, keeping line numbers.
String withoutComments(String source) =>
    source.split('\n').map((line) => line.split('//').first).join('\n');

/// The 1-based line of [offset] in [text].
int lineAt(String text, int offset) =>
    '\n'.allMatches(text.substring(0, offset)).length + 1;

/// Where a file belongs: its layer ([kind]) and, for games and kits, which one ([name]).
class Module {
  const Module(this.kind, [this.name]);

  final String kind;
  final String? name;

  @override
  String toString() => name == null ? kind : '$kind/$name';
}

const _appFolders = {'shell', 'session', 'retro', 'platform', 'l10n'};
const _appRootFiles = {'main.dart', 'app.dart', 'registry.dart'};

/// The module of a repo-relative path, or null for paths outside `lib/` and `core/lib/`.
/// Undocumented places get the kind `unknown`.
Module? moduleOf(String path) {
  final parts = path.split('/');
  if (parts.first == 'lib') {
    if (parts.length == 2) {
      if (!_appRootFiles.contains(parts[1])) return Module('unknown', parts[1]);
      return Module(parts[1] == 'registry.dart' ? 'registry' : 'root');
    }
    final folder = parts[1];
    if (_appFolders.contains(folder)) return Module(folder);
    if (folder == 'games' || folder == 'kits') {
      return parts.length > 3
          ? Module(folder, parts[2])
          : Module('unknown', path);
    }
    return Module('unknown', folder);
  }
  if (parts.length > 2 && parts[0] == 'core' && parts[1] == 'lib') {
    if (parts.length == 3) return Module('unknown', parts[2]);
    final folder = parts[2];
    if (folder == 'engine') return const Module('engine');
    if (folder == 'games' || folder == 'kits') {
      return parts.length > 4
          ? Module('core-$folder', parts[3])
          : Module('unknown', path);
    }
    return Module('unknown', folder);
  }
  return null;
}

/// The layer table of docs/ARCHITECTURE.md §3.
bool mayImport(Module from, Module to) {
  if (from.kind == to.kind && from.name == to.name) return true;
  bool oneOf(Set<String> kinds) => kinds.contains(to.kind);
  return switch (from.kind) {
    'root' => true,
    // The lists and GameEntry only: no look (retro), no shell. The one retro file it may
    // name, for the cover type, is allowed by [importAllowed].
    'registry' => oneOf({
      'games',
      'session',
      'platform',
      'l10n',
      'engine',
      'core-games',
      'core-kits',
    }),
    'shell' => oneOf({
      'registry',
      'session',
      'kits',
      'retro',
      'platform',
      'l10n',
      'engine',
    }),
    'games' =>
      oneOf({
            'session',
            'kits',
            'retro',
            'platform',
            'l10n',
            'engine',
            'core-kits',
          }) ||
          (to.kind == 'core-games' && to.name == from.name),
    'kits' => oneOf({
      'kits',
      'retro',
      'platform',
      'l10n',
      'engine',
      'core-kits',
    }),
    'session' => oneOf({'platform', 'l10n', 'retro', 'engine'}),
    'retro' => oneOf({'l10n'}),
    'core-kits' => oneOf({'core-kits', 'engine'}),
    'core-games' => oneOf({'core-kits', 'engine'}),
    _ => false, // platform, l10n, engine: nothing outside themselves
  };
}

/// The retro file `lib/registry.dart` may import: [GameEntry] hands out a `CoverArt`, which is
/// data, not a widget.
const _registryRetroFile = 'lib/retro/cover_art.dart';

/// Whether the file [fromPath] may import the file [toPath]: [mayImport] on their modules, plus
/// the one file `lib/registry.dart` may take from `lib/retro/`.
bool importAllowed(String fromPath, String toPath) {
  final from = moduleOf(fromPath)!;
  final to = moduleOf(toPath);
  if (to == null) return true;
  return mayImport(from, to) ||
      (from.kind == 'registry' && toPath == _registryRetroFile);
}

final _importLine = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
);

/// The URIs [path] imports, exports or includes as parts.
Iterable<String> importsOf(String path) sync* {
  for (final line in File(path).readAsLinesSync()) {
    if (_importLine.firstMatch(line) case final match?) yield match.group(1)!;
  }
}

/// The repo-relative path an import points to, or null for SDK and third-party packages.
String? resolveImport(String from, String uri) {
  const app = 'package:plainsimplegames/';
  const core = 'package:plainsimplegames_core/';
  if (uri.startsWith(app)) return 'lib/${uri.substring(app.length)}';
  if (uri.startsWith(core)) return 'core/lib/${uri.substring(core.length)}';
  if (uri.contains(':')) return null;
  return Uri.parse('file:///$from').resolve(uri).path.substring(1);
}
