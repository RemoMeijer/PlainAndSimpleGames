// Turns the positions of tool/chess_train/extract_evals.py into what the chess bot's evaluation
// sees in them, for the tuner (tool/chess_train/tune.py; docs/games/chess.md §8.5, §8.8):
//
//   dart compile exe tool/chess_train/export_features.dart -o /tmp/export_features
//   /tmp/export_features IN.tsv OUT [--threads 4] [--max-cp 1000]     (about 1 min for 20M lines)
//
// IN.tsv holds `fen<TAB>cp<TAB>depth` lines: FEN without move counters, cp from White's side.
// Every number written comes from `trace` in core/lib/games/chess/bot/eval.dart, so the tuner
// fits exactly the evaluation the bot plays with. It keeps a position when
//
//   - it is no forced mate and |cp| is at most --max-cp: beyond that the winning chance is flat
//     and the score says nothing about where the pieces stand;
//   - it is quiet, as the positions the bot evaluates are: its quiescence search only trusts
//     the evaluation when no capture is better than standing still. So: the side to move is not
//     in check, and no line of captures or queen promotions wins it more than [_quietMargin]
//     of material (a search over material alone, [_Quiet]);
//   - either side can still win on material: without that the evaluation is 0 by rule.
//
// Output, little-endian, in the order of the input whatever the number of threads:
//
//   OUT.rows   8 bytes a position: int16 cp, int16 material, uint8 phase, uint8 bucket,
//              uint8 number of features, uint8 0. The bucket is a hash of the FEN mod 100
//              (FNV-1a; extract_evals.py samples by CRC-32, so the two don't interfere): the
//              tuner holds some buckets out.
//   OUT.feats  for each position its features that don't cancel out, a uint16 each:
//              feature index + 512 × (count + 64)
//   OUT.json   the filters and how many positions each one dropped
//
// The data never goes into the repo.
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:plainsimplegames_core/engine/fnv32.dart';
import 'package:plainsimplegames_core/games/chess/board.dart';
import 'package:plainsimplegames_core/games/chess/bot/eval.dart';
import 'package:plainsimplegames_core/games/chess/bot/weights.dart';
import 'package:plainsimplegames_core/games/chess/fen.dart';
import 'package:plainsimplegames_core/games/chess/pieces.dart';

/// Material a line of captures may win before a position is no longer quiet, in centipawns:
/// less than a pawn, more than a bishop for a knight.
const _quietMargin = 50;

/// What happened to a line, in the order of the counts in OUT.json.
enum _Fate {
  kept,
  badLine,
  refusedFen,
  mate,
  overCap,
  check,
  capture,
  noMaterial,
  tooMany,
}

Future<void> main(List<String> args) async {
  final options = {'--threads': 4, '--max-cp': 1000};
  final paths = <String>[];
  for (var i = 0; i < args.length; i++) {
    final value = i + 1 < args.length ? int.tryParse(args[i + 1]) : null;
    if (options.containsKey(args[i]) && value != null) {
      options[args[i++]] = value;
    } else {
      paths.add(args[i]);
    }
  }
  if (paths.length != 2 || paths.any((p) => p.startsWith('-'))) {
    stderr.writeln(
      'usage: export_features IN.tsv OUT [--threads N] [--max-cp N]',
    );
    exit(64);
  }
  final [source, out] = paths;
  final threads = options['--threads']!;
  final maxCp = options['--max-cp']!;

  final bytes = File(source).lengthSync();
  final counts = await Future.wait([
    for (var t = 0; t < threads; t++)
      Isolate.run(
        () => _exportRange(
          source,
          bytes * t ~/ threads,
          bytes * (t + 1) ~/ threads,
          '$out.part$t',
          maxCp,
        ),
      ),
  ]);
  for (final kind in ['rows', 'feats']) {
    final sink = File('$out.$kind').openWrite();
    for (var t = 0; t < threads; t++) {
      final part = File('$out.part$t.$kind');
      await sink.addStream(part.openRead());
      part.deleteSync();
    }
    await sink.close();
  }
  final summary = const JsonEncoder.withIndent('  ').convert({
    'source': source.split('/').last,
    'features': evalFeatureCount,
    'max_cp': maxCp,
    'quiet_margin': _quietMargin,
    'positions': {
      for (final fate in _Fate.values)
        fate.name: counts.fold(0, (sum, c) => sum + c[fate.index]),
    },
  });
  File('$out.json').writeAsStringSync('$summary\n');
  stdout.writeln(summary);
}

/// Exports the lines that start in bytes [from] ..< [to] of [source]; returns the number of
/// lines per [_Fate].
List<int> _exportRange(String source, int from, int to, String out, int maxCp) {
  final counts = List.filled(_Fate.values.length, 0);
  final rows = File('$out.rows').openSync(mode: FileMode.write);
  final feats = File('$out.feats').openSync(mode: FileMode.write);
  final export = _Export(maxCp);
  for (final line in _lines(source, from, to)) {
    counts[export.add(line).index]++;
    if (export.isFull) export.flush(rows, feats);
  }
  export.flush(rows, feats);
  rows.closeSync();
  feats.closeSync();
  return counts;
}

/// The lines of [path] that start in bytes [from] ..< [to].
Iterable<String> _lines(String path, int from, int to) sync* {
  const newline = 10;
  final file = File(path).openSync();
  // A line that starts exactly at `from` belongs here: look at the byte before it.
  file.setPositionSync(from == 0 ? 0 : from - 1);
  var at = from == 0 ? 0 : from - 1; // where `rest` starts in the file
  var rest = Uint8List(0);
  var skipping = from != 0;
  while (at < to) {
    final chunk = file.readSync(1 << 20);
    if (chunk.isEmpty) break;
    final buffer = Uint8List(rest.length + chunk.length)
      ..setAll(0, rest)
      ..setAll(rest.length, chunk);
    var start = 0;
    for (
      var end = buffer.indexOf(newline);
      end >= 0;
      end = buffer.indexOf(newline, start)
    ) {
      if (!skipping) {
        if (at + start >= to) break;
        yield String.fromCharCodes(buffer, start, end);
      }
      skipping = false;
      start = end + 1;
    }
    at += start;
    rest = Uint8List.sublistView(buffer, start);
  }
  file.closeSync();
}

/// Collects the kept positions of one range in the output's format.
final class _Export {
  _Export(this.maxCp);

  static const _room = 1 << 16;

  final int maxCp;
  final _quiet = _Quiet();
  final _rows = ByteData(_room * 8);
  final _feats = Uint16List(_room * 128);
  int _rowCount = 0;
  int _featCount = 0;

  bool get isFull => _rowCount == _room;

  _Fate add(String line) {
    final fields = line.split('\t');
    final cp = fields.length == 3 ? int.tryParse(fields[1]) : null;
    if (cp == null) return _Fate.badLine;
    if (cp.abs() == 3000) return _Fate.mate; // MATE_CP of extract_evals.py
    if (cp.abs() > maxCp) return _Fate.overCap;
    final Board board;
    try {
      board = boardFromFen('${fields[0]} 0 1');
    } on FormatException {
      return _Fate.refusedFen;
    }
    if (board.inCheck) return _Fate.check;
    if (!_quiet.isQuiet(board)) return _Fate.capture;
    final seen = trace(board);
    var features = 0;
    for (var i = 0; i < evalFeatureCount; i++) {
      final count = seen.counts[i];
      if (count == 0) continue;
      if (count < -64 || count > 63) return _Fate.tooMany;
      _feats[_featCount + features++] = i | (count + 64) << 9;
    }
    // Always at least the side to move, except where the evaluation is 0 by rule.
    if (features == 0) return _Fate.noMaterial;

    var hash = const Fnv32();
    for (final unit in fields[0].codeUnits) {
      hash = hash.byte(unit);
    }
    final at = _rowCount * 8;
    _rows
      ..setInt16(at, cp, Endian.little)
      ..setInt16(at + 2, seen.material, Endian.little)
      ..setUint8(at + 4, seen.phase)
      ..setUint8(at + 5, hash.value % 100)
      ..setUint8(at + 6, features)
      ..setUint8(at + 7, 0);
    _rowCount++;
    _featCount += features;
    return _Fate.kept;
  }

  void flush(RandomAccessFile rows, RandomAccessFile feats) {
    rows.writeFromSync(_rows.buffer.asUint8List(0, _rowCount * 8));
    feats.writeFromSync(_feats.buffer.asUint8List(0, _featCount * 2));
    _rowCount = 0;
    _featCount = 0;
  }
}

/// Whether the side to move can win material by captures and queen promotions alone: a
/// quiescence search like the bot's, but over material only, and only asking yes or no.
final class _Quiet {
  static const _maxPly = 32;

  /// Positions it looks at before it calls a position not quiet: a board that full of
  /// captures is no place to read off an evaluation.
  static const _maxNodes = 2000;

  final _moves = Int32List(maxMoves * (_maxPly + 1));
  int _nodes = 0;

  bool isQuiet(Board board) {
    _nodes = 0;
    return !_wins(board, 0, _quietMargin + 1) && _nodes <= _maxNodes;
  }

  /// Whether the side to move can come out at least [target] centipawns ahead of now, where it
  /// may stop capturing at any time, and so may its opponent.
  bool _wins(Board board, int ply, int target) {
    if (target <= 0) return true;
    if (ply == _maxPly || ++_nodes > _maxNodes) return false;
    final base = ply * maxMoves;
    final end = board.generate(_moves, base);
    // The most valuable victims first: they settle it soonest.
    for (var victim = queen; victim >= empty; victim--) {
      for (var i = base; i < end; i++) {
        final move = _moves[i];
        final taken = move & enPassantFlag != 0
            ? pawn
            : board.squares[(move >> 6) & 63] & 7;
        final promotion = (move >> 12) & 7;
        if (taken != victim || (promotion != 0 && promotion != 4)) continue;
        final gain =
            pieceValues[taken] +
            (promotion == 0 ? 0 : pieceValues[queen] - pieceValues[pawn]);
        // Even an answer that takes nothing back leaves it short of the target.
        if (gain < target) continue;
        board.make(move);
        final refuted = _wins(board, ply + 1, gain - target + 1);
        board.unmake();
        if (!refuted) return true;
      }
    }
    return false;
  }
}
