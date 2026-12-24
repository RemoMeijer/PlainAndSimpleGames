#!/usr/bin/env python3
"""Samples Stockfish-scored positions from the lichess evaluation database for the chess
bot's evaluation tuner (docs/games/chess.md §8.8; notes on the method in the tuner).

Input: `lichess_db_eval.jsonl.zst` from https://database.lichess.org (CC0), downloaded by hand;
this script never fetches anything. One JSON object per line: a FEN without move counters and
one or more evaluations, each with its depth and principal variations, best first. Scores are
from White's point of view.

Output: a tab-separated file `fen<TAB>cp<TAB>depth`, one position per line, with cp from White's
point of view (a forced mate becomes +/- MATE_CP), plus a manifest JSON next to it that names
the input (size, sha256), the filters and the count, so the same sample can be made again.

Sampling is by a hash of the FEN, not by position in the file: a position is kept when
CRC-32(fen) mod 1000 is below `--per-mille`. The same input and arguments always give the same
sample, and a larger sample contains the smaller one. With `--fens FILE` it keeps exactly the
positions listed there instead (the opening book's, see tool/chess_book.dart). The FEN is cut from the line before any
JSON is parsed, so the 95 % that are skipped cost almost nothing (the file has ~419M lines).

    python3 tool/chess_train/extract_evals.py IN.jsonl.zst OUT.tsv --per-mille 50 --min-depth 20

Needs the `zstandard` package (dev only; not part of the app).
"""

import argparse
import hashlib
import io
import json
import os
import sys
import zlib

import zstandard

MATE_CP = 3000  # a forced mate: far above any material count, still a finite target


FEN_START = len('{"fen":"')


def fen_of(line):
    """The FEN of a line, cut out without parsing JSON (every line starts with it)."""
    return line[FEN_START:line.index('"', FEN_START)]


def best_score(evals, min_depth):
    """The first variation of the deepest evaluation, as White's centipawns, or None."""
    deepest = max(evals, key=lambda e: e.get('depth', 0))
    depth = deepest.get('depth', 0)
    if depth < min_depth or not deepest.get('pvs'):
        return None, depth
    pv = deepest['pvs'][0]
    if 'mate' in pv:
        return (MATE_CP if pv['mate'] > 0 else -MATE_CP), depth
    return pv['cp'], depth


def sha256_of(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 22), b''):
            h.update(chunk)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('source')
    ap.add_argument('out')
    ap.add_argument('--per-mille', type=int, default=50, help='keep about this many of every 1000')
    ap.add_argument('--fens', help='keep the positions listed in this file, not a sample')
    ap.add_argument('--min-depth', type=int, default=20)
    ap.add_argument('--limit', type=int, default=0, help='stop after this many kept (0 = all)')
    ap.add_argument('--no-checksum', action='store_true', help='skip hashing the input (tests)')
    args = ap.parse_args()

    wanted = None
    if args.fens:
        with open(args.fens, encoding='utf-8') as f:
            wanted = {line.strip() for line in f}
    kept = seen = shallow = 0
    with open(args.source, 'rb') as raw, open(args.out, 'w', encoding='utf-8') as out:
        reader = io.TextIOWrapper(
            zstandard.ZstdDecompressor().stream_reader(raw), encoding='utf-8')
        try:
            for line in reader:
                seen += 1
                fen = fen_of(line)
                if wanted is not None:
                    if fen not in wanted:
                        continue
                elif zlib.crc32(fen.encode()) % 1000 >= args.per_mille:
                    continue
                obj = json.loads(line)
                cp, depth = best_score(obj['evals'], args.min_depth)
                if cp is None:
                    shallow += 1
                    continue
                out.write(f'{fen}\t{cp}\t{depth}\n')
                kept += 1
                if kept % 1_000_000 == 0:
                    print(f'{kept:,} kept of {seen:,} read', file=sys.stderr)
                if args.limit and kept >= args.limit:
                    break
        except zstandard.ZstdError as e:  # a file still downloading ends mid-frame
            print(f'stopped at a broken frame after {seen:,} lines: {e}', file=sys.stderr)

    manifest = {
        'source': os.path.basename(args.source),
        'source_bytes': os.path.getsize(args.source),
        'source_sha256': None if args.no_checksum else sha256_of(args.source),
        'licence': 'CC0 (database.lichess.org)',
        'per_mille': None if wanted else args.per_mille,
        'fens': len(wanted) if wanted else None,
        'min_depth': args.min_depth,
        'limit': args.limit,
        'lines_read': seen,
        'kept': kept,
        'too_shallow': shallow,
        'mate_cp': MATE_CP,
    }
    with open(args.out + '.manifest.json', 'w', encoding='utf-8') as f:
        json.dump(manifest, f, indent=2)
        f.write('\n')
    print(json.dumps(manifest, indent=2), file=sys.stderr)


if __name__ == '__main__':
    main()
