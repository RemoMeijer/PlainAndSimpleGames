import 'package:flutter/foundation.dart';

import '../platform/storage.dart';

/// Reads [name] for a controller that must start whatever the file holds: the settings and the
/// stats. Missing or broken, the file gives null, as [AppStorage.readJson] reads it. A file that
/// is there but cannot be read (see [AppStorage.readJson]) also gives null, its error goes to
/// Flutter's error reporting, and [writable] is false: that file may hold years of stats, and
/// writing the defaults over it would lose them for good. So the caller then keeps its changes
/// in memory only, and the next start reads the file again.
Future<({Object? json, bool writable})> readOrReport(
  AppStorage storage,
  String name,
) async {
  try {
    return (json: await storage.readJson(name), writable: true);
  } on Exception catch (exception, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: exception,
        stack: stack,
        library: 'session',
        context: ErrorDescription('while reading $name'),
      ),
    );
    return (json: null, writable: false);
  }
}
