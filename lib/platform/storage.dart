import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// The app's private folder, and the small JSON files inside it (docs/ARCHITECTURE.md §7).
///
/// - Writes are atomic: the text goes to `<name>.tmp` first (flushed to disk),
///   which is then renamed over `<name>`. A crash mid-write leaves the old file.
/// - Writes and deletes run one at a time, in the order they were requested.
///   Only an operation that is still the newest in the queue (not started, and
///   no operation for another file requested after it) is replaced by a newer
///   one for the same file. So rapid saves to one file merge, and the disk only
///   ever passes through states that the request order would have produced.
/// - A read waits for every write and delete requested before it, so leaving a
///   game and opening it again at once reads the save the leaving one queued.
/// - A missing or broken file reads as `null`. The app never crashes on a bad
///   file; a broken file counts as no file. A file that is there but cannot be
///   read throws instead: it may hold a good game, so nobody may write over it.
class AppStorage {
  AppStorage(this.directory);

  /// The folder that holds every file this app writes.
  final Directory directory;

  static const _channel = MethodChannel('plainsimplegames/storage');

  /// Asks the OS for the app's private folder, once at startup.
  ///
  /// Android: `filesDir`. iOS: Application Support, excluded from backups.
  /// Both are implemented in a few lines of native code (MainActivity.kt,
  /// AppDelegate.swift), so no plugin package is needed.
  static Future<AppStorage> open() async {
    final path = await _channel.invokeMethod<String>('directory');
    if (path == null || path.isEmpty) {
      throw StateError('The platform returned no storage directory.');
    }
    return AppStorage(Directory(path));
  }

  Future<void> _lastWrite = Future<void>.value();

  /// The newest operation, while it has not started.
  _Op? _waiting;

  /// Reads `name` (a path relative to [directory], e.g. `saves/klondike.json`)
  /// and decodes it as JSON. Returns `null` if the file is missing or broken
  /// (not UTF-8 or not JSON). Any other error reading it, e.g. no permission or
  /// a failing disk, is thrown as a [FileSystemException]: that file may be
  /// readable next time, and treating it as missing would get it written over.
  ///
  /// It first waits for the writes and deletes requested before it, failed ones
  /// included. A write requested later may replace one still waiting (see
  /// [writeJson]), so the read can see a newer state, never an older one.
  Future<Object?> readJson(String name) async {
    final file = _file(name);
    await _lastWrite;
    try {
      // Bytes, not readAsString: that reports bad UTF-8 as a FileSystemException, which would
      // look like a read error, not a broken file.
      return jsonDecode(utf8.decode(await file.readAsBytes()));
    } on PathNotFoundException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Encodes [value] as JSON and writes it atomically to `name`.
  ///
  /// [value] is encoded right away, so later changes to it are not written.
  /// If this is still the newest operation in the queue when a newer write or
  /// delete for `name` arrives (it has not started, and nothing for another
  /// file was requested after it), this one is skipped, and the returned future
  /// completes when the newer one finishes (and fails if it fails). So once you
  /// have awaited `writeJson(x)`, the file holds x or a newer state.
  Future<void> writeJson(String name, Object? value) {
    final file = _file(name);
    final text = jsonEncode(value);
    return _enqueue(file, () async {
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(text, flush: true);
      await tmp.rename(file.path);
    });
  }

  /// Deletes `name` if it exists, in order with the writes.
  ///
  /// Skipped like a write, when it is still the newest operation in the queue
  /// and a newer write or delete for `name` arrives: the returned future then
  /// completes when the newer one finishes (and fails if it fails).
  Future<void> delete(String name) {
    final file = _file(name);
    return _enqueue(file, () async {
      try {
        await file.delete();
      } on PathNotFoundException {
        // Already gone: nothing to do.
      }
    });
  }

  Future<void> _enqueue(File file, Future<void> Function() run) {
    final last = _waiting;
    // Only the newest operation is replaced: no other file changed after it
    // was requested, so skipping it leaves no state the request order would
    // not have produced.
    if (last != null && last.path == file.path) {
      last.run = run;
      return last.done.future;
    }
    final op = _waiting = _Op(file.path, run);
    _lastWrite = _lastWrite.then((_) {
      if (identical(_waiting, op)) _waiting = null;
      op.done.complete(op.run());
      // A failed write must not block the ones queued after it.
      return op.done.future.then((_) {}, onError: (Object _) {});
    });
    return op.done.future;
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

final class _Op {
  _Op(this.path, this.run);

  final String path;
  Future<void> Function() run;
  final done = Completer<void>();
}
