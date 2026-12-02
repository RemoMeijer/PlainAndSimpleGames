import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs [body] with every read of a file whose path ends in [name] failing as a failing disk or
/// a missing permission would: the file is there, but cannot be read. Only the files made inside
/// [body] are affected, so writes and reads after it see the real file.
Future<T> withUnreadable<T>(String name, Future<T> Function() body) =>
    IOOverrides.runWithIOOverrides(body, _Unreadable(name));

/// The errors given to Flutter's error reporting during the test.
List<FlutterErrorDetails> reportedErrors() {
  final errors = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = errors.add;
  addTearDown(() => FlutterError.onError = previous);
  return errors;
}

final class _Unreadable extends IOOverrides {
  _Unreadable(this.name);

  final String name;

  @override
  File createFile(String path) =>
      path.endsWith('/$name') ? _UnreadableFile(path) : super.createFile(path);
}

/// Every read fails; any other member throws `NoSuchMethodError`, so a new kind of call fails
/// loudly here.
final class _UnreadableFile implements File {
  _UnreadableFile(this.path);

  @override
  final String path;

  FileSystemException get _error =>
      FileSystemException('simulated read error', path);

  @override
  Future<Uint8List> readAsBytes() => Future.error(_error);

  @override
  Future<String> readAsString({Encoding encoding = utf8}) =>
      Future.error(_error);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
