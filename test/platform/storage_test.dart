import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plainsimplegames/platform/storage.dart';

void main() {
  late Directory dir;
  late AppStorage storage;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('storage_test');
    storage = AppStorage(dir);
  });

  tearDown(() => dir.deleteSync(recursive: true));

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

  test('queued writes land in order; the last one wins', () async {
    final writes = [
      for (var i = 0; i < 20; i++) storage.writeJson('n.json', i),
    ];
    await Future.wait(writes);
    expect(await storage.readJson('n.json'), 19);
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
    expect(() => storage.writeJson('../x.json', 1), throwsArgumentError);
    expect(() => storage.writeJson('/etc/x.json', 1), throwsArgumentError);
  });
}
