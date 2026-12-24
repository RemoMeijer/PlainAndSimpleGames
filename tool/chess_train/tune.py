#!/usr/bin/env python3
"""Fits the weights of the chess bot's evaluation to positions scored by Stockfish and writes
them into core/lib/games/chess/bot/weights.dart (docs/games/chess.md §8.5, §8.8).

    python3 tool/chess_train/tune.py FEATURES --source-manifest IN.tsv.manifest.json

from the repo root, about ten minutes on 6 cores. FEATURES is the OUT of export_features.dart,
IN.tsv its input from extract_evals.py; neither goes into the repo. Needs numpy and torch (dev
only; not part of the app). `--start` writes the hand-set start values back instead.

What it minimises, over the positions with |cp| up to --max-cp:

    (sigmoid(K * evaluation) - sigmoid(0.00368208 * cp)) ** 2

The second term is the winning chance lichess shows for a Stockfish score, fitted by lichess to
real games. K turns our centipawns into the same chance: it is fitted first with the hand-set
weights (the error to beat), then again together with the weights, because a K that has to
make up for poor weights comes out too low.

Held out: the positions whose FEN hashes into the first --held-out of 100 buckets. They never
enter the fit; the errors in the manifest are theirs (the mean of the square above).

Two things keep the numbers sane:

- Material is exact, never tuned (sheet §8.5), and it must not come back by the back door: a
  table with 50 more on every square is a dearer piece. So the average of each piece's table,
  over the squares where such pieces stand unmatched, stays at its hand-set value. This also
  takes out the worst bias of the data. They are positions people chose to analyse, not a cut
  through typical games: whoever is material down in them often has something for it
  (gambits, sound sacrifices). Left free, the fit prices a rook at 334 in the opening. Their
  mix of game phases needs no such care: it is close to that of real games (compared with 6,000
  games of players above 1800), with fewer openings, where the bot has its book.
- Every weight is pulled towards its hand-set value (start_weights.json) as if --prior more
  positions had voted for that value: nothing for a square used in a million positions, a lot
  for one that is hardly ever used.

The fit is Gauss-Newton: the evaluation is linear in the weights, so a handful of exact steps
reach the one best answer. There is no learning rate, no order of the data and no random seed,
and the same input and arguments give the same file.
"""

import argparse
import hashlib
import json
import os
import re

import numpy as np
import torch

HERE = os.path.dirname(os.path.abspath(__file__))
START = os.path.join(HERE, 'start_weights.json')
MANIFEST = os.path.join(HERE, 'weights.manifest.json')
WEIGHTS = os.path.join(HERE, '../../core/lib/games/chess/bot/weights.dart')

LICHESS_K = 0.00368208
MAX_PHASE = 24
CHUNK = 1 << 16
ROW = np.dtype([('cp', '<i2'), ('material', '<i2'), ('phase', 'u1'), ('bucket', 'u1'),
                ('features', 'u1'), ('zero', 'u1')])

# The features in the order of eval.dart, with the comments of weights.dart.
PIECES = ['pawn', 'knight', 'bishop', 'rook', 'queen', 'king']
TERMS = [
    'mobility: knight, per square', 'mobility: bishop', 'mobility: rook', 'mobility: queen',
    'pawn: doubled (each extra pawn on a file)', 'pawn: isolated', 'pawn: defended by a pawn',
    *(f'passed pawn on rank {rank}' for rank in range(2, 8)),
    'bishop pair', 'rook on an open file', 'rook on a half-open file',
    'king: shield pawn', 'king: open file beside it',
    'king zone attacked: by a knight, per square', 'king zone attacked: by a bishop',
    'king zone attacked: by a rook', 'king zone attacked: by a queen',
    'side to move',
]
SQUARES = 64 * len(PIECES)
FEATURES = SQUARES + len(TERMS)
PHASES = ['middlegame', 'endgame']


def name_of(weight):
    """What a weight is, in words."""
    phase, feature = PHASES[weight // FEATURES], weight % FEATURES
    if feature >= SQUARES:
        return f'{TERMS[feature - SQUARES]}, {phase}'
    square = feature % 64
    return f"{PIECES[feature // 64]} on {'abcdefgh'[square % 8]}{square // 8 + 1}, {phase}"


def start_weights():
    with open(START, encoding='utf-8') as f:
        start = json.load(f)
    weights = []
    for phase in PHASES:
        for piece in PIECES:
            weights += [w for rank in start[phase][piece] for w in rank]
        weights += start[phase]['terms']
    assert len(weights) == 2 * FEATURES
    return np.array(weights, dtype=np.float64)


def write_weights(weights):
    """Rewrites the block between the markers of weights.dart, and nothing else."""
    lines = ['const evalWeights = <int>[']
    for p, phase in enumerate(PHASES):
        lines.append(f'  // ---- {phase} ----')
        at = p * FEATURES
        for piece in PIECES:
            lines.append(f'  // {piece}, {phase}: rank 1 (a1 … h1) first')
            for _ in range(8):
                lines.append('  ' + ', '.join(str(w) for w in weights[at:at + 8]) + ',')
                at += 8
        lines += [f'  {weights[at + i]}, // {term}' for i, term in enumerate(TERMS)]
    lines.append('];')
    with open(WEIGHTS, encoding='utf-8') as f:
        source = f.read()
    block = re.compile(r'(// BEGIN GENERATED WEIGHTS\n).*(// END GENERATED WEIGHTS\n)', re.S)
    source, found = block.subn(lambda m: m[1] + '\n'.join(lines) + '\n' + m[2], source)
    assert found == 1, 'the markers of weights.dart'
    with open(WEIGHTS, 'w', encoding='utf-8') as f:
        f.write(source)


class Positions:
    """The exported positions, read from disk chunk by chunk."""

    def __init__(self, path, max_cp, held_out):
        self.rows = np.fromfile(path + '.rows', dtype=ROW)
        self.packed = np.memmap(path + '.feats', dtype='<u2', mode='r')
        self.starts = np.concatenate([[0], np.cumsum(self.rows['features'], dtype=np.int64)])
        assert self.starts[-1] == len(self.packed)
        used = np.abs(self.rows['cp']) <= max_cp
        self.held_out = used & (self.rows['bucket'] < held_out)
        self.train = used & ~self.held_out

    def chunks(self, chosen):
        """Of the chosen positions, for each chunk: the count each weight is multiplied with,
        the material and the target chance."""
        for a in range(0, len(self.rows), CHUNK):
            rows = self.rows[a:a + CHUNK]
            packed = self.packed[self.starts[a]:self.starts[a + len(rows)]].astype(np.int64)
            position = np.repeat(np.arange(len(rows)), rows['features'])
            counts = torch.zeros(len(rows) * FEATURES)
            counts[torch.from_numpy(position * FEATURES + (packed & 511))] = torch.from_numpy(
                ((packed >> 9) - 64).astype(np.float32))
            keep = np.flatnonzero(chosen[a:a + CHUNK])
            counts = counts.view(-1, FEATURES)[torch.from_numpy(keep)]
            rows = rows[keep]
            phase = torch.from_numpy(rows['phase'].astype(np.float32) / MAX_PHASE)[:, None]
            yield (torch.cat([counts * phase, counts * (1 - phase)], 1),
                   torch.from_numpy(rows['material'].astype(np.float32)),
                   torch.sigmoid(LICHESS_K * torch.from_numpy(rows['cp'].astype(np.float32))))

    def evaluate(self, weights, chosen):
        """The evaluation and the target chance of the chosen positions, in float64."""
        w = torch.from_numpy(weights.astype(np.float32))
        parts = [(m + x @ w, t) for x, m, t in self.chunks(chosen)]
        return (torch.cat([e for e, _ in parts]).double(), torch.cat([t for _, t in parts]).double())


def fit_k(evaluation, target):
    k = LICHESS_K
    for _ in range(20):
        p = torch.sigmoid(k * evaluation)
        slope = evaluation * p * (1 - p)
        k -= float(((p - target) @ slope) / (slope @ slope))
    return k


def error(evaluation, target, k):
    return float(((torch.sigmoid(k * evaluation) - target) ** 2).mean())


def fit(positions, start, k, prior):
    """The weights and the K with the smallest error on the training positions."""
    n = 2 * FEATURES
    weights = start.copy()
    pins = None
    for step in range(12):
        w = torch.from_numpy(weights.astype(np.float32))
        # One unknown more than weights: the logarithm of K.
        curvature = torch.zeros(n + 1, n + 1, dtype=torch.float64)
        gradient = torch.zeros(n + 1, dtype=torch.float64)
        squares = slopes = count = 0
        use = torch.zeros(n, dtype=torch.float64)
        for x, material, target in positions.chunks(positions.train):
            evaluation = material + x @ w
            p = torch.sigmoid(k * evaluation)
            slope = k * p * (1 - p)
            if pins is None:
                use += x.abs().sum(0).double()
            jacobian = torch.cat([x, evaluation[:, None]], 1).mul_(slope[:, None])
            curvature += (jacobian.T @ jacobian).double()
            gradient += (jacobian.T @ (p - target)).double()
            squares += float(((p - target) ** 2).sum())
            slopes += float((slope ** 2).sum())
            count += len(target)
        if pins is None:
            # One row per piece (kings always match) and phase: the use of each of its squares.
            pins = torch.zeros(2 * (len(PIECES) - 1), n + 1, dtype=torch.float64)
            for i in range(len(pins)):
                at = i // 2 * 64 + i % 2 * FEATURES
                pins[i, at:at + 64] = use[at:at + 64] / use[at:at + 64].sum()
        pull = prior * slopes / count
        curvature[range(n), range(n)] += pull
        gradient[:n] += pull * torch.from_numpy(weights - start)
        # The step that keeps the pinned averages where they are, by Lagrange multipliers.
        scale = float(curvature.diagonal().mean())
        corner = torch.zeros(len(pins), len(pins), dtype=torch.float64)
        system = torch.cat([torch.cat([curvature / scale, pins.T], 1),
                            torch.cat([pins, corner], 1)])
        right = torch.cat([-gradient / scale, torch.zeros(len(pins), dtype=torch.float64)])
        change = torch.linalg.solve(system, right)[:n + 1].numpy()
        weights += change[:n]
        k *= float(np.exp(change[n]))
        largest = float(np.abs(change[:n]).max())
        print(f'step {step + 1}: error {squares / count:.6f} before it, K {k:.6f} after it, '
              f'largest change {largest:.2f}', flush=True)
        if largest < 0.05:
            break
    return weights, k


def sha256_of(path):
    with open(path, 'rb') as f:
        return hashlib.sha256(f.read()).hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('features', nargs='?', help='the OUT of export_features.dart')
    ap.add_argument('--source-manifest', help='the manifest extract_evals.py wrote')
    ap.add_argument('--start', action='store_true', help='write the hand-set values and stop')
    ap.add_argument('--max-cp', type=int, default=1000)
    ap.add_argument('--held-out', type=int, default=5, help='buckets of 100 to hold out')
    ap.add_argument('--prior', type=int, default=5000, help='positions a hand-set value is worth')
    ap.add_argument('--clip', type=int, default=200, help='the largest weight either way')
    ap.add_argument('--threads', type=int, default=6)
    args = ap.parse_args()
    start = start_weights()
    if args.start:
        write_weights(start.astype(int))
        return
    if not args.features or not args.source_manifest:
        ap.error('FEATURES and --source-manifest are needed')

    torch.set_num_threads(args.threads)
    positions = Positions(args.features, args.max_cp, args.held_out)
    start_k = fit_k(*positions.evaluate(start, positions.train))
    fitted, k = fit(positions, start, start_k, args.prior)
    clipped = int((np.abs(fitted) > args.clip).sum())
    weights = np.clip(np.rint(fitted), -args.clip, args.clip).astype(int)
    write_weights(weights)

    with open(args.source_manifest, encoding='utf-8') as f:
        source = json.load(f)
    with open(args.features + '.json', encoding='utf-8') as f:
        export = json.load(f)
    before, target = positions.evaluate(start, positions.held_out)
    after, _ = positions.evaluate(weights.astype(np.float64), positions.held_out)
    manifest = {
        'positions': {
            'source': source['source'],
            'source_sha256': source['source_sha256'],
            'licence': source['licence'],
            'manifest_sha256': sha256_of(args.source_manifest),
        },
        'export': export,
        'tuner': {
            'max_cp': args.max_cp,
            'held_out_percent': args.held_out,
            'prior': args.prior,
            'clip': args.clip,
            'random_seed': None,
        },
        'train_positions': int(positions.train.sum()),
        'held_out_positions': int(positions.held_out.sum()),
        'k': {'target': LICHESS_K, 'before': round(start_k, 6), 'after': round(k, 6)},
        'held_out_error': {
            'before': round(error(before, target, start_k), 6),
            'after': round(error(after, target, k), 6),
        },
        'clipped_weights': clipped,
    }
    with open(MANIFEST, 'w', encoding='utf-8') as f:
        json.dump(manifest, f, indent=2)
        f.write('\n')
    print(json.dumps(manifest, indent=2))
    print('the biggest changes:')
    change = weights - start.astype(int)
    for i in np.argsort(-np.abs(change), kind='stable')[:10]:
        print(f'  {name_of(int(i))}: {int(start[i])} -> {weights[i]}')


if __name__ == '__main__':
    main()
