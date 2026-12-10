#!/usr/bin/env python3
"""NumPy/mmh3/xxhash reference for bench_featprep.aln, with a deterministic fixture.

The timed phase uses resident inputs and produces the same buffers as the daemon.
The thread pool has the requested width; Python hash calls can be GIL-bound.
"""

import argparse
import os
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from time import perf_counter_ns

# The outer executor owns the full thread budget. These are elementwise ops,
# not BLAS calls; suppress extra library pools before importing NumPy.
for pool_env in ("OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS", "OMP_NUM_THREADS", "BLIS_NUM_THREADS"):
    os.environ[pool_env] = "1"

import mmh3
import numpy as np
import xxhash

SEED = 17
MASK = (1 << 64) - 1
BUCKETS = 1048576
ODD_BUCKETS = 1000003
I64 = np.dtype("<i8")
U64 = np.dtype("<u8")
F32 = np.dtype("<f4")


def generate(root, rows):
    """Write 13 dense, 23 ID inputs, 3 variable byte columns, and 2 CSR lists."""
    root.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(122561)
    for i in range(13):
        x = (rng.lognormal(1.5, 2.0, rows) - 10).astype(F32)
        x[::101] = np.nan
        x[1::311] = np.inf
        x.tofile(root / f"d{i}")
    for i in range(23):
        if i == 21:
            rng.integers(0, 65536, rows, dtype=I64).tofile(root / f"c{i}")
        else:
            rng.bit_generator.random_raw(rows).astype(U64, copy=False).tofile(root / f"c{i}")
    for i in range(3):
        lengths = rng.integers(0, 57, rows, dtype=I64)
        offsets = np.r_[0, lengths.cumsum()].astype(I64, copy=False)
        offsets.tofile(root / f"o{i}")
        (root / f"b{i}").write_bytes(rng.bytes(int(offsets[-1])))
    for i in range(2):
        lengths = rng.integers(0, 8, rows, dtype=I64)
        np.r_[0, lengths.cumsum()].astype(I64, copy=False).tofile(root / f"jo{i}")
        rng.integers(0, 64, int(lengths.sum()), dtype=I64).tofile(root / f"j{i}")


def hasher(alg):
    """Return the reference function for one wire algorithm and fixed seed."""
    if alg == 0:
        return lambda s: mmh3.hash(s, SEED, signed=False)
    if alg == 1:
        return lambda s: mmh3.hash64(s, SEED, signed=False)[0]
    return lambda s: xxhash.xxh64_intdigest(s, seed=SEED)


def hash_fixed(raw, width, alg):
    """Hash ordered, fixed-width little-endian byte keys without coercing to text."""
    h = hasher(alg)
    return np.fromiter((h(raw[p : p + width]) for p in range(0, len(raw), width)), U64, len(raw) // width)


def hash_var(raw, offsets, alg):
    """Hash variable-sized byte values, including empty rows and embedded NULs."""
    h = hasher(alg)
    return np.fromiter((h(raw[a:b]) for a, b in zip(offsets, offsets[1:])), U64, len(offsets) - 1)


def categorical(i, ids):
    """Apply one of the three hashes, a fitted vocabulary, or an ordered cross."""
    x = ids[i]
    if i == 21:
        oov = x >= 32768
        out = x.copy()
        out[oov] = 32768 + (hash_fixed(x[oov].tobytes(), 8, 2) % 16)
        return out
    if i == 22:
        keys = np.column_stack((ids[0], ids[22])).astype(I64, copy=False).tobytes()
        return hash_fixed(keys, 16, 2) % ODD_BUCKETS
    alg = 0 if i < 10 else 1 if i < 17 else 2
    return hash_fixed(x.tobytes(), 8, alg) % BUCKETS


def dense_column(col):
    """Mirror fill, clip, positive log1p, and z-score in f64 before f32 output."""
    x = np.where(np.isfinite(col), col, 1.25).astype(np.float64)
    np.clip(x, -8.0, 100.0, out=x)
    np.maximum(x, 0.0, out=x)
    np.log1p(x, out=x)
    return (x - 1.5) / 0.75


def list_slice(values, offsets, last):
    """Select three IDs before stable deduplication, then repack into CSR."""
    lower, upper = offsets[:-1], offsets[1:]
    start = np.maximum(lower, upper - 3) if last else lower
    indices = start[:, None] + np.arange(3)
    present = indices < upper[:, None]
    gathered = values[np.minimum(indices, len(values) - 1)]
    keep = present.copy()
    for j in range(1, 3):
        for k in range(j):
            keep[:, j] &= ~(present[:, k] & (gathered[:, j] == gathered[:, k]))
    lengths = keep.sum(axis=1)
    return np.r_[0, lengths.cumsum(), gathered[keep]].astype(I64, copy=False)


def resident(root):
    """Read all inputs before measuring compute, as with pre-uploaded tensors."""
    dense = [np.fromfile(root / f"d{i}", F32) for i in range(13)]
    ids = [np.fromfile(root / f"c{i}", I64) for i in range(23)]
    byte_cols = [((root / f"b{i}").read_bytes(), np.fromfile(root / f"o{i}", I64)) for i in range(3)]
    jagged = [(np.fromfile(root / f"j{i}", I64), np.fromfile(root / f"jo{i}", I64)) for i in range(2)]
    return dense, ids, byte_cols, jagged


def reference(root, threads, verify):
    """Measure one full transform and optionally check all Alien parity buffers."""
    dense, ids, byte_cols, jagged = resident(root)
    with ThreadPoolExecutor(max_workers=threads) as pool:
        t0 = perf_counter_ns()
        work = [pool.submit(dense_column, x) for x in dense]
        cats = [pool.submit(categorical, i, ids) for i in range(23)]
        strings = [pool.submit(hash_var, *args, i) for i, args in enumerate(byte_cols)]
        lists = [pool.submit(list_slice, *args, i == 1) for i, args in enumerate(jagged)]
        matrix = np.column_stack([x.result() for x in work]).astype(F32)
        outputs = [x.result() for x in cats] + [x.result() % ODD_BUCKETS for x in strings] + [x.result() for x in lists]
        elapsed = perf_counter_ns() - t0
    if verify:
        np.testing.assert_allclose(np.fromfile(root / "out-d", F32), matrix.ravel(), rtol=1e-6, atol=0)
        for i, expected in enumerate(outputs):
            np.testing.assert_array_equal(np.fromfile(root / f"out-{i}", U64), expected.view(U64))
        raw_ids = ids[0].tobytes()
        for i in range(3):
            np.testing.assert_array_equal(np.fromfile(root / f"raw-id-{i}", U64), hash_fixed(raw_ids, 8, i))
            np.testing.assert_array_equal(np.fromfile(root / f"raw-byte-{i}", U64), hash_var(*byte_cols[0], i))
    print(elapsed)


def main():
    """Expose fixture generation and one reference timing to the Alien driver."""
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=("generate", "run", "verify"))
    p.add_argument("root", type=Path)
    p.add_argument("value", type=int, help="row count for generate; thread count otherwise")
    args = p.parse_args()
    if args.mode == "generate":
        generate(args.root, args.value)
    else:
        reference(args.root, args.value, args.mode == "verify")


if __name__ == "__main__":
    main()
