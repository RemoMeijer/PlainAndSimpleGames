import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/storage.dart';

/// Watches the files AppStorage touches, and can hold one operation in flight,
/// without any test hook in the shipped class. Events are `+ write a.json=1`
/// when an operation starts and `- write a.json=1` when it ends.
final class _Spy extends IOOverrides {
  _Spy(this.root);

  final String root;
  final log = <String>[];
  final disk = <String>[];
  final _holds = <String, _Hold>{};
  final _failures = <String>{};

  /// Makes the operation named [event] wait until the returned hold is released.
  _Hold hold(String event) => _holds[event] = _Hold();

  /// Makes the operation named [event] fail once.
  void failOnce(String event) => _failures.add(event);

  List<String> get started => [
    for (final e in log)
      if (e.startsWith('+ ')) e.substring(2),
  ];

  @override
  File createFile(String path) => _SpyFile(super.createFile(path), this);

  Future<void> _around(String event, Future<void> Function() run) async {
    log.add('+ $event');
    final hold = _holds.remove(event);
    if (hold != null) {
      hold.entered.complete();
      await hold.release.future;
    }
    if (_failures.remove(event)) {
      throw const FileSystemException('simulated failure');
    }
    await run();
    log.add('- $event');
  }
}

final class _Hold {
  final entered = Completer<void>();
  final release = Completer<void>();
}

/// Reports the writes (to the `.tmp` file), renames and deletes of a real
/// [File]. Every other `File` member throws `NoSuchMethodError` inside
/// `spied()`, so a new kind of call in AppStorage fails loudly here.
final class _SpyFile implements File {
  _SpyFile(this._file, this._spy);

  final File _file;
  final _Spy _spy;

  String get _name => _file.path.substring(_spy.root.length + 1);

  @override
  String get path => _file.path;

  @override
  Directory get parent => _file.parent;

  @override
  Future<File> writeAsString(
    String contents, {
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) async {
    final name = _name.replaceFirst(RegExp(r'\.tmp$'), '');
    _spy.disk.add('write $_name flush=$flush');
    await _spy._around(
      'write $name=$contents',
      () => _file.writeAsString(
        contents,
        mode: mode,
        encoding: encoding,
        flush: flush,
      ),
    );
    return this;
  }

  @override
  Future<File> rename(String newPath) {
    _spy.disk.add('rename $_name');
    return _file.rename(newPath);
  }

  @override
  Future<Uint8List> readAsBytes() => _file.readAsBytes();

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    await _spy._around('delete $_name', () => _file.delete());
    return this;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory dir;
  late AppStorage storage;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('storage_test');
    storage = AppStorage(dir);
  });

  tearDown(() => dir.deleteSync(recursive: true));

  /// Runs [body] with a storage whose file operations are watched.
  Future<void> spied(Future<void> Function(AppStorage s, _Spy spy) body) {
    final spy = _Spy(dir.path);
    return IOOverrides.runWithIOOverrides(
      () => body(AppStorage(dir), spy),
      spy,
    );
  }

  test('a missing file reads as null', () async {
    expect(await storage.readJson('settings.json'), isNull);
  });

  test('writes and reads back JSON, creating sub-folders', () async {
    await storage.writeJson('saves/klondike.json', {
      'format': 1,
      'moves': [1, 2, 3],
    });
    expect(await storage.readJson('saves/klondike.json'), {
      'format': 1,
      'moves': [1, 2, 3],
    });
    expect(File('${dir.path}/saves/klondike.json.tmp').existsSync(), isFalse);
  });

  test('a broken file reads as null instead of throwing', () async {
    File('${dir.path}/stats.json').writeAsStringSync('{"played": 3,');
    expect(await storage.readJson('stats.json'), isNull);
  });

  test('a file that is not UTF-8 counts as broken and reads as null', () async {
    File('${dir.path}/stats.json').writeAsBytesSync([0x7b, 0xff, 0xfe, 0x7d]);
    expect(await storage.readJson('stats.json'), isNull);
  });

  test('a file that is there but cannot be read throws', () async {
    // A folder in its place: reading it fails, but not because nothing is there.
    Directory('${dir.path}/saves/k.json').createSync(recursive: true);
    await expectLater(
      storage.readJson('saves/k.json'),
      throwsA(
        isA<FileSystemException>().having(
          (e) => e is PathNotFoundException,
          'is PathNotFoundException',
          isFalse,
        ),
      ),
    );
  });

  test('a file in a missing folder reads as null', () async {
    expect(await storage.readJson('saves/none.json'), isNull);
  });

  test(
    'rapid writes to one file: the newest wins, with fewer flushes',
    () async {
      await spied((s, spy) async {
        final gate = spy.hold('write n.json=0');
        final first = s.writeJson('n.json', 0);
        await gate.entered.future;
        final rest = [for (var i = 1; i < 20; i++) s.writeJson('n.json', i)];
        gate.release.complete();
        await Future.wait([first, ...rest]);

        expect(spy.started, ['write n.json=0', 'write n.json=19']);
        expect(await s.readJson('n.json'), 19);
      });
    },
  );

  test(
    'a skipped write completes only when the newer one has finished',
    () async {
      await spied((s, spy) async {
        final gate0 = spy.hold('write a.json=0');
        final gate2 = spy.hold('write a.json=2');
        final w0 = s.writeJson('a.json', 0);
        await gate0.entered.future;
        final w1 = s.writeJson('a.json', 1);
        final w2 = s.writeJson('a.json', 2);
        var w1Done = false;
        unawaited(w1.then((_) => w1Done = true));

        gate0.release.complete();
        await w0;
        await gate2.entered.future;
        // The newest write is in flight, so the skipped caller must still wait.
        expect(w1Done, isFalse);

        gate2.release.complete();
        await w1;
        expect(await s.readJson('a.json'), 2);
        await w2;
      });
    },
  );

  test(
    'a write, a delete and a write for one file: only the last runs',
    () async {
      await spied((s, spy) async {
        final gate = spy.hold('write a.json=0');
        final w0 = s.writeJson('a.json', 0);
        await gate.entered.future;
        final del = s.delete('a.json');
        final w2 = s.writeJson('a.json', 2);
        gate.release.complete();
        await Future.wait([w0, del, w2]);

        expect(spy.started, ['write a.json=0', 'write a.json=2']);
        expect(await s.readJson('a.json'), 2);
      });
    },
  );

  test('a delete replaces a waiting write for the same file', () async {
    await spied((s, spy) async {
      final gate = spy.hold('write a.json=3');
      final w3 = s.writeJson('a.json', 3);
      await gate.entered.future;
      final w4 = s.writeJson('a.json', 4);
      final del = s.delete('a.json');
      gate.release.complete();
      await Future.wait([w3, w4, del]);

      expect(spy.started, ['write a.json=3', 'delete a.json']);
      expect(await s.readJson('a.json'), isNull);
    });
  });

  test(
    'files share one chain: each operation ends before the next starts',
    () async {
      await spied((s, spy) async {
        final gate = spy.hold('write saves/k.json=1');
        final save = s.writeJson('saves/k.json', 1);
        await gate.entered.future;
        final stats = s.writeJson('stats.json', 2);
        final del = s.delete('saves/k.json');
        gate.release.complete();
        await Future.wait([save, stats, del]);

        // Nothing runs in parallel, so a write lands only after every write
        // requested before it, whatever its file.
        expect(spy.log, [
          '+ write saves/k.json=1',
          '- write saves/k.json=1',
          '+ write stats.json=2',
          '- write stats.json=2',
          '+ delete saves/k.json',
          '- delete saves/k.json',
        ]);
        expect(await s.readJson('stats.json'), 2);
        expect(await s.readJson('saves/k.json'), isNull);
      });
    },
  );

  test('waiting operations for other files all run, in order', () async {
    await spied((s, spy) async {
      final gate = spy.hold('write settings.json=0');
      final settings = s.writeJson('settings.json', 0);
      await gate.entered.future;
      final save = s.writeJson('saves/k.json', 1);
      final stats = s.writeJson('stats.json', 2);
      final del = s.delete('saves/k.json');
      gate.release.complete();
      await Future.wait([settings, save, stats, del]);

      expect(spy.started, [
        'write settings.json=0',
        'write saves/k.json=1',
        'write stats.json=2',
        'delete saves/k.json',
      ]);
    });
  });

  test('the finished game is saved before the win is counted', () async {
    // Save 49 in flight; save 50, the won game, must land before the stats
    // and must not be replaced by the next game's save 51, or a kill could
    // leave save 49 plus the win, and the win would be counted twice
    // (docs/ARCHITECTURE.md section 6).
    await spied((s, spy) async {
      final gate = spy.hold('write saves/k.json=49');
      final save49 = s.writeJson('saves/k.json', 49);
      await gate.entered.future;
      final save50 = s.writeJson('saves/k.json', 50);
      final stats = s.writeJson('stats.json', 'won');
      final save51 = s.writeJson('saves/k.json', 51);
      gate.release.complete();
      await Future.wait([save49, save50, stats, save51]);

      expect(spy.started, [
        'write saves/k.json=49',
        'write saves/k.json=50',
        'write stats.json="won"',
        'write saves/k.json=51',
      ]);
    });
  });

  test('a skipped caller fails when the newer operation fails', () async {
    await spied((s, spy) async {
      final gate = spy.hold('write a.json=0');
      spy.failOnce('write a.json=2');
      final w0 = s.writeJson('a.json', 0);
      await gate.entered.future;
      final w1 = s.writeJson('a.json', 1);
      final w2 = s.writeJson('a.json', 2);
      final failures = Future.wait([
        expectLater(w1, throwsA(isA<FileSystemException>())),
        expectLater(w2, throwsA(isA<FileSystemException>())),
      ]);
      gate.release.complete();
      await w0;
      await failures;

      await s.writeJson('a.json', 3);
      expect(await s.readJson('a.json'), 3);
    });
  });

  test('a failed write does not block later writes', () async {
    await spied((s, spy) async {
      spy.failOnce('write a.json=1');
      await expectLater(
        s.writeJson('a.json', 1),
        throwsA(isA<FileSystemException>()),
      );
      await s.writeJson('c.json', 3);
      expect(await s.readJson('c.json'), 3);
    });
  });

  test('an ignored failed write is not an uncaught error', () async {
    await spied((s, spy) async {
      spy.failOnce('write b.json=2');
      unawaited(s.writeJson('b.json', 2));
      await s.writeJson('c.json', 3);
      expect(await s.readJson('c.json'), 3);
    });
  });

  test('a read waits for the write requested before it', () async {
    // Leaving a game queues its save; opening it again at once must read that
    // save, not the file as it was before.
    await spied((s, spy) async {
      final gate = spy.hold('write saves/k.json=1');
      final write = s.writeJson('saves/k.json', 1);
      await gate.entered.future;
      final read = s.readJson('saves/k.json');
      gate.release.complete();
      expect(await read, 1);
      await write;
    });
  });

  test('a read waits for the delete requested before it', () async {
    await spied((s, spy) async {
      await s.writeJson('saves/k.json', 1);
      final gate = spy.hold('delete saves/k.json');
      final delete = s.delete('saves/k.json');
      await gate.entered.future;
      final read = s.readJson('saves/k.json');
      gate.release.complete();
      expect(await read, isNull);
      await delete;
    });
  });

  test('a read after a failed write still reads the file', () async {
    await spied((s, spy) async {
      await s.writeJson('a.json', 1);
      spy.failOnce('write a.json=2');
      final write = s.writeJson('a.json', 2);
      final read = s.readJson('a.json');
      await expectLater(write, throwsA(isA<FileSystemException>()));
      expect(await read, 1);
    });
  });

  test('a write goes to a .tmp file, is flushed, then renamed', () async {
    await spied((s, spy) async {
      await s.writeJson('saves/k.json', 1);
      expect(spy.disk, [
        'write saves/k.json.tmp flush=true',
        'rename saves/k.json.tmp',
      ]);
    });
  });

  test('the value is encoded when writeJson is called', () async {
    final value = [1];
    final write = storage.writeJson('v.json', value);
    value.add(2);
    await write;
    expect(await storage.readJson('v.json'), [1]);
  });

  test('delete removes the file and ignores a missing one', () async {
    await storage.writeJson('saves/mines.json', 1);
    await storage.delete('saves/mines.json');
    await storage.delete('saves/mines.json');
    expect(await storage.readJson('saves/mines.json'), isNull);
  });

  test('names that leave the storage folder are rejected', () {
    for (final bad in ['', '/etc/x.json', '../x.json', 'a/../../x.json']) {
      expect(() => storage.writeJson(bad, 1), throwsArgumentError);
      expect(() => storage.delete(bad), throwsArgumentError);
    }
  });

  test('a value JSON cannot encode is rejected right away', () {
    expect(
      () => storage.writeJson('a.json', Object()),
      throwsA(isA<JsonUnsupportedObjectError>()),
    );
  });
}
