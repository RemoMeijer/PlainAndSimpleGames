import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// The app's private folder, and the small JSON files inside it (PLAN §5).
///
/// - Writes are atomic: the text goes to `<name>.tmp` first (flushed to disk),
///   which is then renamed over `<name>`. A crash mid-write leaves the old file.
/// - Writes run one at a time, in the order they were requested.
/// - A missing or broken file reads as `null`. The app never crashes on a bad
///   file; a broken file counts as no file.
class AppStorage {
  AppStorage(this.directory);

  /// The folder that holds every file this app writes.
  final Directory directory;

  static const _channel = MethodChannel('plainsimplegames/storage');

  /// Asks the OS for the app's private folder, once at startup.
  ///
  /// Android: `filesDir`. iOS: Application Support, excluded from backups.
  /// Both are implemented in a few lines of native code (MainActivity.kt,
  /// AppDelegate.swift), so no plugin package is needed (PLAN §2.2, §5.4).
  static Future<AppStorage> open() async {
    final path = await _channel.invokeMethod<String>('directory');
    if (path == null || path.isEmpty) {
      throw StateError('The platform returned no storage directory.');
    }
    return AppStorage(Directory(path));
  }

  Future<void> _lastWrite = Future<void>.value();

  /// Reads `name` (a path relative to [directory], e.g. `saves/klondike.json`)
  /// and decodes it as JSON. Returns `null` if the file is missing or broken.
  Future<Object?> readJson(String name) async {
    try {
      return jsonDecode(await _file(name).readAsString());
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Encodes [value] as JSON and writes it atomically to `name`.
  ///
  /// [value] is encoded right away, so later changes to it are not written.
  Future<void> writeJson(String name, Object? value) {
    final text = jsonEncode(value);
    final write = _lastWrite.then((_) => _writeNow(name, text));
    // A failed write must not block the writes queued after it.
    _lastWrite = write.then((_) {}, onError: (Object _) {});
    return write;
  }

  /// Deletes `name` if it exists, after any queued writes.
  Future<void> delete(String name) {
    final delete = _lastWrite.then((_) async {
      try {
        await _file(name).delete();
      } on PathNotFoundException {
        // Already gone: nothing to do.
      }
    });
    _lastWrite = delete.then((_) {}, onError: (Object _) {});
    return delete;
  }

  Future<void> _writeNow(String name, String text) async {
    final file = _file(name);
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(file.path);
  }

  File _file(String name) {
    if (name.isEmpty ||
        name.startsWith('/') ||
        name.split('/').contains('..')) {
      throw ArgumentError.value(
        name,
        'name',
        'must be a relative path inside the storage folder',
      );
    }
    return File('${directory.path}/$name');
  }
}
