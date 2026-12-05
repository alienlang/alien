#!/usr/bin/env python3
"""Generate columnar fixtures or time PyArrow/NumPy/PyTorch streaming.

No Python reader or converter is used by the Alien runtime. This file is an
independent reference and fixture generator for the two Alien drivers.
"""

import argparse
from functools import lru_cache
import math
import os
from pathlib import Path
import random
import struct
from time import perf_counter_ns

for name in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"):
    os.environ[name] = "1"

import numpy as np
import pyarrow as pa
import pyarrow.ipc as ipc
import pyarrow.parquet as pq

SEED = 17
BUCKETS = 1048573
GROUP_ROWS = 65536
MASK64 = (1 << 64) - 1
MASK32 = (1 << 32) - 1


def rotate(x, r, width):
    """Rotate a bounded unsigned word left."""
    return ((x << r) | (x >> (width - r))) & ((1 << width) - 1)


@lru_cache(maxsize=65536)
def murmur32(key):
    """MurmurHash3 x86_32 for independent byte/bucket parity."""
    h = SEED
    for i in range(0, len(key), 4):
        word = key[i : i + 4]
        k = rotate((int.from_bytes(word, "little") * 0xCC9E2D51) & MASK32, 15, 32)
        h ^= (k * 0x1B873593) & MASK32
        if len(word) == 4:
            h = (rotate(h, 13, 32) * 5 + 0xE6546B64) & MASK32
    h ^= len(key)
    h = ((h ^ (h >> 16)) * 0x85EBCA6B) & MASK32
    h = ((h ^ (h >> 13)) * 0xC2B2AE35) & MASK32
    return h ^ (h >> 16)


@lru_cache(maxsize=65536)
def xxh64(key):
    """xxHash64 short-input path; reference keys have fewer than 32 bytes."""
    assert len(key) < 32
    p1, p2, p3 = 11400714785074694791, 14029467366897019727, 1609587929392839161
    p4, p5 = 9650029242287828579, 2870177450012600261
    h = (SEED + p5 + len(key)) & MASK64
    i = 0
    while i + 8 <= len(key):
        k = int.from_bytes(key[i : i + 8], "little")
        h ^= (rotate((k * p2) & MASK64, 31, 64) * p1) & MASK64
        h = (rotate(h, 27, 64) * p1 + p4) & MASK64
        i += 8
    if i + 4 <= len(key):
        h ^= (int.from_bytes(key[i : i + 4], "little") * p1) & MASK64
        h = (rotate(h, 23, 64) * p2 + p3) & MASK64
        i += 4
    for b in key[i:]:
        h ^= (b * p5) & MASK64
        h = (rotate(h, 11, 64) * p1) & MASK64
    h = ((h ^ (h >> 33)) * p2) & MASK64
    h = ((h ^ (h >> 29)) * p3) & MASK64
    return h ^ (h >> 32)


def oracle(dirpath, source):
    """Emit canonical byte arrays from a PyArrow-decoded file, one slice at a time."""
    for row in range(0, source.num_rows):
        if row % 7 not in (0, 4):
            continue
        t = source.slice(row, min(4, 7 - row % 7))
        p = lambda key: dirpath / f"want-{row}-{key}"
        x = t["x"].to_numpy()
        dense = [(math.log1p(max(0.0, min(3.0, x if math.isfinite(x) else 0.25))) - 0.5) / 0.75 for x in x]
        np.column_stack((dense, t["i"].to_numpy())).astype("<f4").tofile(p("dense"))
        for key, dtype in (("x", "<f4"), ("y", "<f8"), ("i", "<i4"), ("id", "<i8")):
            t[key].to_numpy().astype(dtype).tofile(p(key))
        data = {k: t[k].to_pylist() for k in ("l64", "l32", "tags", "cat name", "id", "i")}
        csr = {
            "l64": [v or [] for v in data["l64"]],
            "l32": [v or [] for v in data["l32"]],
            "tags": [[murmur32(s.encode()) % BUCKETS for s in v] for v in data["tags"]],
            "cat": [[xxh64(s.encode()) % BUCKETS] for s in data["cat name"]],
            "mod": [[v % BUCKETS] for v in data["id"]],
            "hashid": [[murmur32(struct.pack("<q", v)) % BUCKETS] for v in data["i"]],
        }
        for key, lists in csr.items():
            np.asarray([x for v in lists for x in v], dtype="<i8").tofile(p(f"{key}-val"))
            np.asarray([0, *np.cumsum([len(v) for v in lists])], dtype="<i8").tofile(p(f"{key}-off"))


def fixtures(root):
    """Write multiple physical encodings, adversarial inputs, and byte-exact oracles."""
    n = 23
    r = range(n)
    ids = [-2**63, 2**63 - 1, -99, 0, 2**52 + 5]
    table = pa.table({
        "x": pa.array(np.array([0x80000000, 0x7FC12345, 0x3F400000, 0x40800000, 0xBF800000] * 5,
                               dtype="<u4")[:n].view("<f4")),
        "y": pa.array([i * 0.125 - 1 for i in r], type=pa.float64()),
        "i": pa.array([i - 10 for i in r], type=pa.int32()),
        "id": pa.array([ids[i % 5] for i in r], type=pa.int64()),
        "l64": pa.array([None if i % 7 == 0 else [ids[i % 5]] * (i % 3) for i in r], type=pa.list_(pa.int64())),
        "l32": pa.array([[-32, i] if i % 2 else [] for i in r], type=pa.large_list(pa.int32())),
        "tags": pa.array([["a\0b", "猫", ""] if i % 3 else [] for i in r], type=pa.list_(pa.string())),
        "cat name": pa.array([["", "abc", "猫", "0\0a", "abcdefgh12345678xyz"][i % 5] for i in r], type=pa.large_string()),
        "train_x": pa.array([(i % 5) * 0.25 for i in r], type=pa.float32()),
        "train_y": pa.array([(i % 5) * 0.5 + 0.125 for i in r], type=pa.float32()),
    })
    for codec in ("none", "snappy"):
        for dictionary in (False, True):
            for v in ("1.0", "2.0"):
                pq.write_table(table, root / f"{codec}-{int(dictionary)}-{v}.parquet", compression=codec,
                               use_dictionary=dictionary, data_page_version=v, row_group_size=7,
                               data_page_size=32, write_batch_size=2)
    oracle(root, pq.read_table(root / "none-0-1.0.parquet"))
    pq.write_table(table, root / "gzip.parquet", compression="gzip", row_group_size=7)
    pq.write_table(table, root / "zstd.parquet", compression="zstd", row_group_size=7)
    pq.write_table(table, root / "delta.parquet", compression="none", use_dictionary=False,
                   column_encoding={"i": "DELTA_BINARY_PACKED"}, row_group_size=7)
    for key, writer in (("file", ipc.new_file), ("stream", ipc.new_stream)):
        with writer(root / f"{key}.arrow", table.schema) as out:
            out.write_table(table, max_chunksize=7)
    with ipc.new_stream(root / "legacy.arrow", table.schema,
                        options=ipc.IpcWriteOptions(use_legacy_format=True)) as out:
        out.write_table(table, max_chunksize=7)
    with ipc.new_file(root / "lz4.arrow", table.schema, options=ipc.IpcWriteOptions(compression="lz4")) as out:
        out.write_table(table, max_chunksize=7)
    pq.write_table(table.slice(0, 0), root / "empty.parquet")
    with ipc.new_stream(root / "empty.arrow", table.schema):
        pass
    for key, stem in (("parquet", "snappy-1-2.0.parquet"), ("arrow", "file.arrow")):
        src = (root / stem).read_bytes()
        (root / f"trunc.{key}").write_bytes(src[:-3])
        bad = bytearray(src)
        trailer = 8 if key == "parquet" else 10
        bad[-trailer : -trailer + 4] = struct.pack("<I", 0xFFFFFFFF)
        (root / f"bad-footer.{key}").write_bytes(bad)
        (root / f"noise.{key}").write_bytes(random.Random(44).randbytes(257))
    path = root / "snappy-1-2.0.parquet"
    src = bytearray(path.read_bytes())
    meta = pq.ParquetFile(path).metadata.row_group(0).column(0)
    src[meta.dictionary_page_offset] = 0  # stop before required header fields
    (root / "bad-page.parquet").write_bytes(src)
    src = bytearray(path.read_bytes())
    src[meta.dictionary_page_offset + 1 : meta.dictionary_page_offset + 11] = bytes((0x80,)) * 10
    (root / "bad-varint.parquet").write_bytes(src)
    # PyArrow dictionary PageHeader has five compact fields before its STOP.
    # Locate the unique Snappy block prefix for these five four-byte dictionary values.
    src = bytearray(path.read_bytes())
    lo, hi = meta.dictionary_page_offset, meta.data_page_offset
    needle = bytes((20, 19 << 2))  # not assumed: the writer may split literals
    if src.find(needle, lo, hi) < 0:
        needle = bytes((20,))
    start = src.find(needle, lo, hi)
    assert start >= lo
    src[start + 1 : start + 3] = bytes((1, 0))  # invalid Snappy copy from offset zero
    (root / "bad-snappy.parquet").write_bytes(src)
    path = root / "levels.parquet"
    pq.write_table(table.select(["x"]), path, compression="none", use_dictionary=False, data_page_version="2.0")
    src = bytearray(path.read_bytes())
    meta = pq.ParquetFile(path).metadata.row_group(0).column(0)
    pos = meta.data_page_offset + meta.total_compressed_size - 4 * n - 2
    assert src[pos : pos + 2] == bytes((2 * n, 1))
    src[pos] = 0  # an empty definition-level run
    (root / "bad-level.parquet").write_bytes(src)
    src = bytearray((root / "file.arrow").read_bytes())
    needle = table["l64"].slice(0, 7).combine_chunks().offsets.to_numpy().astype("<i4").tobytes()
    pos = src.index(needle)
    assert pos == src.rindex(needle)
    src[pos + 8 : pos + 12] = struct.pack("<i", -1)
    (root / "bad-offset.arrow").write_bytes(src)
    # Keep valid outer framing, then mutate near chunk/page headers or IPC metadata.
    rng = random.Random(124)
    for j in range(64):
        key, stem = ("parquet", "snappy-1-2.0.parquet") if j % 2 == 0 else ("arrow", "file.arrow")
        raw = bytearray((root / stem).read_bytes())
        for _ in range(1 + j % 4):
            i = rng.randrange(4, len(raw) - 10)
            raw[i] ^= 1 << rng.randrange(8)
        (root / f"fuzz-{j}.{key}").write_bytes(raw)


def generate(root, rows):
    """Generate 13 dense plus 26 sparse RecSys columns with long-tailed IDs."""
    rng = np.random.default_rng(9127)
    data = {}
    for j in range(13):
        x = (rng.lognormal(1.5, 1.75, rows) - 5).astype("<f4")
        x[::1511] = np.nan
        data[f"d{j}"] = pa.array(x)
    for j in range(16):
        data[f"c{j}"] = pa.array(rng.zipf(1.35, rows).astype("<i8") % (1 << (10 + j % 7)))
    for j in range(6):
        sizes = np.minimum(rng.geometric(0.42, rows) - 1, 12)
        offsets = np.r_[0, sizes.cumsum()].astype("<i4")
        values = rng.zipf(1.23, int(offsets[-1])).astype("<i8") % (1 << (12 + j))
        data[f"j{j}"] = pa.ListArray.from_arrays(offsets, values)
    for j in range(4):
        vocab = pa.array([f"tag-{j}-{i:05x}" for i in range(16384)])
        data[f"s{j}"] = vocab.take(pa.array(rng.zipf(1.38, rows) % len(vocab)))
    table = pa.table(data)
    pq.write_table(table, root / "rec.parquet", compression="snappy", row_group_size=GROUP_ROWS,
                   use_dictionary=[f"s{j}" for j in range(4)], data_page_version="2.0")
    with ipc.new_file(root / "rec.arrow", table.schema) as w:
        w.write_table(table, max_chunksize=GROUP_ROWS)


def collate(batch):
    """Emit the same f32 dense and i64 CSR buffers as the native projection."""
    dense = np.column_stack([batch.column(j).to_numpy() for j in range(13)]).astype(np.float64)
    dense[~np.isfinite(dense)] = 0.25
    np.clip(dense, 0.0, 100.0, out=dense)
    dense = ((np.log1p(dense) - 0.5) / 0.75).astype("<f4")
    identity = np.arange(len(batch) + 1, dtype="<i8")
    bags = [(batch.column(13 + j).to_numpy() % BUCKETS, identity) for j in range(16)]
    for j in range(6):
        col = batch.column(29 + j)
        off = col.offsets.to_numpy().astype("<i8")
        vals = col.values.slice(int(off[0]), int(off[-1] - off[0])).to_numpy()
        bags.append((vals % BUCKETS, off - off[0]))
    for j in range(4):
        h = murmur32 if j % 2 == 0 else xxh64
        vals = np.fromiter((h(s.encode()) % BUCKETS for s in batch.column(35 + j).to_pylist()),
                           dtype="<i8", count=len(batch))
        bags.append((vals, identity))
    return dense, bags


def reference(root, fmt, batch_size):
    """Measure open, decode, feature prep and DataLoader collation, excluding process startup."""
    import torch
    torch.set_num_threads(1)
    torch.set_num_interop_threads(1)
    pa.set_cpu_count(1)

    class Dataset(torch.utils.data.IterableDataset):
        def __iter__(self):
            if fmt == "parquet":
                with pq.ParquetFile(root / "rec.parquet", memory_map=True) as p:
                    yield from p.iter_batches(batch_size=batch_size, use_threads=False)
            else:
                with pa.memory_map(str(root / "rec.arrow")) as f:
                    inp = ipc.open_file(f)
                    for i in range(inp.num_record_batches):
                        b = inp.get_batch(i)
                        for j in range(0, len(b), batch_size):
                            yield b.slice(j, batch_size)

    def torch_collate(batch):
        dense, csr = collate(batch)
        return torch.from_numpy(dense), [(torch.from_numpy(v), torch.from_numpy(o)) for v, o in csr]

    t0 = perf_counter_ns()
    n = 0
    for x, csr in torch.utils.data.DataLoader(Dataset(), batch_size=None, num_workers=0, collate_fn=torch_collate):
        assert x.shape[1] == 13 and len(csr) == 26
        n += len(x)
    print(n, perf_counter_ns() - t0)


def main():
    """Select fixture generation or one timed reference pass."""
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=("fixture", "generate", "parquet", "arrow"))
    p.add_argument("root", type=Path)
    p.add_argument("value", type=int, nargs="?")
    args = p.parse_args()
    if args.mode == "fixture":
        fixtures(args.root)
    elif args.mode == "generate":
        generate(args.root, args.value)
    else:
        reference(args.root, args.mode, args.value)


if __name__ == "__main__":
    main()
