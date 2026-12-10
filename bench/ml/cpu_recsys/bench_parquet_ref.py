#!/usr/bin/env python3
"""Generate columnar fixtures or time PyArrow/NumPy/PyTorch streaming.

No Python reader or converter is used by the Alien runtime. This file is an
independent reference and fixture generator for the two Alien drivers.
"""

import argparse
from decimal import Decimal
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


def arrow_record_vector(raw, frame, slot):
    """Locate a RecordBatch metadata vector in a standard Arrow stream frame."""
    def field(table, index):
        vtable = table - struct.unpack_from("<i", raw, table)[0]
        return table + struct.unpack_from("<H", raw, vtable + 4 + 2 * index)[0]

    def target(at):
        return at + struct.unpack_from("<I", raw, at)[0]

    message = target(frame + 8)
    batch = target(field(message, 2))
    return target(field(batch, slot)) + 4


def edit_parquet_footer(path, dest, edit):
    """Rewrite metadata while keeping stable in-file page offsets."""
    raw = path.read_bytes()
    meta_size = struct.unpack_from("<I", raw, len(raw) - 8)[0]
    meta_at = len(raw) - 8 - meta_size
    footer = edit(raw[meta_at:-8])
    dest.write_bytes(raw[:meta_at] + footer + struct.pack("<I", len(footer)) + b"PAR1")


def compat_fixtures(root):
    """Write focused type, cache recovery, and legacy writer fixtures."""
    mixed = pa.table({
        "u8": pa.array([255, 7], type=pa.uint8()),
        "u16": pa.array([65535, 7], type=pa.uint16()),
        "u32": pa.array([3000000000, 4294967295], type=pa.uint32()),
        "u64": pa.array([2**63 + 5, 2**64 - 1], type=pa.uint64()),
        "flag": pa.array([True, None]),
        "ts": pa.array([1, 2], type=pa.timestamp("ns")),
        "day": pa.array([1, 2], type=pa.date32()),
        "date": pa.array([0, 86400000], type=pa.date64()),
        "decimal": pa.array([Decimal("1.25"), Decimal("-2.50")], type=pa.decimal128(8, 2)),
        "time32": pa.array([1, 2], type=pa.time32("ms")),
        "time64": pa.array([1, None], type=pa.time64("us")),
        "duration": pa.array([1, 2], type=pa.duration("ns")),
        "fixed": pa.array([b"abc", None], type=pa.binary(3)),
        "nothing": pa.nulls(2),
        "x": pa.array([2**60 + 2**36 + 1, -(2**60 + 2**36 + 1)], type=pa.int64()),
    })
    path = root / "types.parquet"
    pq.write_table(mixed, path)

    def independent_integer_annotations(footer):
        # Exercise each annotation without the other masking a parsing bug.
        # UINT32: omit converted_type (field 6), update the delta to field 10.
        both32 = b"\x18\x03u32\x25\x1a\x4c\xac\x13\x20\x12\x00\x00\x00"
        logical32 = b"\x18\x03u32\x6c\xac\x13\x20\x12\x00\x00\x00"
        # UINT64: retain only converted_type, as in a legacy schema.
        both64 = b"\x18\x03u64\x25\x1c\x4c\xac\x13\x40\x12\x00\x00\x00"
        converted64 = b"\x18\x03u64\x25\x1c\x00"
        assert footer.count(both32) == footer.count(both64) == 1
        return footer.replace(both32, logical32).replace(both64, converted64)

    edit_parquet_footer(path, path, independent_integer_annotations)
    # Arrow intervals have no PyArrow Parquet writer. Place them and a List<Null>
    # before the supported column to exercise both FieldNode and buffer traversal.
    x = mixed["x"]
    arrow = mixed.drop(["x"]).append_column("interval", pa.array([(1, 2, 3), None], type=pa.month_day_nano_interval()))
    arrow = arrow.append_column("null_list", pa.array([[None], []], type=pa.list_(pa.null())))
    arrow = arrow.append_column("zero_fixed", pa.array([b"", b""], type=pa.binary(0))).append_column("x", x)
    with ipc.new_file(root / "types.arrow", arrow.schema) as w:
        w.write_table(arrow)
    x.to_numpy().astype("<f4").tofile(root / "want-dense-round")
    nulls = pa.table({"x": pa.array([1, None], type=pa.int32())})
    pq.write_table(nulls, root / "null.parquet")
    with ipc.new_file(root / "null.arrow", nulls.schema) as w:
        w.write_table(nulls)

    # Use equal-size batches and reject the second column's short data extent.
    # The first column must still be read from the first batch after the error.
    table = pa.table({"x": np.arange(8, dtype="<i8") + 1000, "y": np.arange(8, dtype="<i8")})
    sink = pa.BufferOutputStream()
    with ipc.new_stream(sink, table.schema) as w:
        w.write_table(table, max_chunksize=4)
    data = sink.getvalue()
    source = pa.BufferReader(data)
    ipc.read_message(source)
    first = source.tell()
    ipc.read_message(source)
    second = source.tell()
    raw = bytearray(data)
    struct.pack_into("<q", raw, arrow_record_vector(raw, second, 2) + 3 * 16 + 8, 8)
    (root / "cache-retry.arrow").write_bytes(raw)
    table["x"].to_numpy()[:4].tofile(root / "want-cache-first")
    raw = bytearray(data)
    struct.pack_into("<q", raw, arrow_record_vector(raw, first, 2) + 2 * 16, 0)
    (root / "empty-buffer.arrow").write_bytes(raw)
    table["y"].to_numpy()[:4].tofile(root / "want-empty-buffer")

    def compact_offset(n):
        n *= 2  # Parquet metadata uses zigzag-encoded signed offsets.
        out = bytearray()
        while n >= 128:
            out.append(128 | (n & 127))
            n >>= 7
        return bytes(out) + bytes((n,))

    path = root / "dict-source.parquet"
    pq.write_table(table.select(["x"]), path)
    col = pq.ParquetFile(path).metadata.row_group(0).column(0)
    dict_at = compact_offset(col.dictionary_page_offset)
    needle = b"\x26" + compact_offset(col.data_page_offset) + b"\x26" + dict_at

    def legacy_offsets(footer):
        assert footer.count(needle) == 1 and footer[-1] == 0
        # Field 9 points directly at the dictionary; field 11 uses legacy absent=0.
        footer = footer.replace(needle, b"\x26" + dict_at + b"\x26\x00")
        # Unknown field 99: a compact list of bools using the legacy false=0 byte.
        return footer[:-1] + b"\x09\xc6\x01\x11\x00\x00"

    edit_parquet_footer(path, root / "inline-dict.parquet", legacy_offsets)


def large_fixtures(root):
    """Exercise PyArrow-default wide groups and a group beyond the old row limit."""
    n = 1048576
    ids = np.arange(n, dtype="<i8") - n // 2
    dense = ids.astype("<f4")
    table = pa.table({**{f"d{i}": dense for i in range(13)}, **{f"c{i}": ids for i in range(26)}})
    path = root / "wide-default.parquet"
    pq.write_table(table, path)
    assert pq.ParquetFile(path).metadata.row_group(0).num_rows == n
    (root / "want-wide-seek").write_bytes(np.tile(dense[65536:65540, None], (1, 13)).astype("<f4").tobytes())
    (root / "want-wide-id").write_bytes(ids[65536:65540].tobytes())
    n = 9000000
    values = np.arange(n, dtype="<i4")
    path = root / "large-group.parquet"
    pq.write_table(pa.table({"x": values}), path, row_group_size=n)
    assert pq.ParquetFile(path).metadata.row_group(0).num_rows == n
    values[-4:].tofile(root / "want-large-tail")

    # Mixed list lengths, null lists and tails on both sides of a window edge.
    n = 65540
    lists = pa.table({"l": pa.array([None if i % 7 == 0 else list(range(i % 5)) for i in range(n)],
                                    type=pa.list_(pa.int64()))})
    for version in ("1.0", "2.0"):
        pq.write_table(lists, root / f"large-lists-{version}.parquet", data_page_version=version,
                       use_dictionary=version == "1.0", data_page_size=1792, write_batch_size=41)
    for row, length in ((65532, 4), (65536, 4), (0, 4)):
        vals = [v or [] for v in lists["l"].slice(row, length).to_pylist()]
        np.asarray([x for v in vals for x in v], dtype="<i8").tofile(root / f"want-l{row}-l-val")
        np.asarray([0, *np.cumsum([len(v) for v in vals])], dtype="<i8").tofile(root / f"want-l{row}-l-off")


def list_scan_fixture(root, name, rows, cols, items, batch):
    """Write a single group and exact CSR bytes independently decoded by PyArrow."""
    offsets = np.arange(rows + 1, dtype="<i4") * items
    # Shift each column's view of one backing array to distinguish projections
    # without allocating all their values at once. Every row has distinct IDs.
    values = pa.array(np.arange(rows * items + cols, dtype="<i8"))
    table = pa.table({f"l{i}": pa.ListArray.from_arrays(offsets + i, values) for i in range(cols)})
    path = root / f"{name}.parquet"
    pq.write_table(table, path, row_group_size=rows)
    with pq.ParquetFile(path) as file:
        assert file.metadata.num_row_groups == 1
        row = 0
        for record in file.iter_batches(batch_size=batch, use_threads=False):
            for i, col in enumerate(record.columns):
                off = col.offsets.to_numpy().astype("<i8")
                prefix = root / f"want-{name}-{row}-l{i}"
                col.values.slice(int(off[0]), int(off[-1] - off[0])).to_numpy().astype("<i8", copy=False).tofile(f"{prefix}-val")
                (off - off[0]).tofile(f"{prefix}-off")
            row += record.num_rows
        assert row == rows


def large_dictionary_fixture(root):
    """Six real 40 MiB dictionaries must not crowd out a one-row read."""
    rows = 5 << 20
    values = np.arange(rows + 6, dtype="<i8")
    table = pa.table({f"d{i}": values[i:i + rows] for i in range(6)})
    path = root / "large-dicts.parquet"
    pq.write_table(table, path, row_group_size=rows, compression="none", dictionary_pagesize_limit=48 << 20)
    with pq.ParquetFile(path) as file:
        group = file.metadata.row_group(0)
        for i in range(6):
            col = group.column(i)
            assert (40 << 20) <= col.data_page_offset - col.dictionary_page_offset < (48 << 20)
        for row, batch in zip((0, GROUP_ROWS), file.iter_batches(batch_size=GROUP_ROWS, use_threads=False)):
            for i, col in enumerate(batch.columns):
                col.slice(0, 1).to_numpy().astype("<i8", copy=False).tofile(root / f"want-dict-{row}-d{i}")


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
    # Change one PLAIN value without invalidating the page header or file footer.
    path = root / "page-crc.parquet"
    values = [787, 13, -7, 25]
    pq.write_table(pa.table({"x": pa.array(values, type=pa.int32())}), path,
                   compression="none", use_dictionary=False, write_page_checksum=True)
    plain = struct.pack("<4i", *values)
    (root / "want-page-crc").write_bytes(plain)
    src = bytearray(path.read_bytes())
    pos = src.index(plain, 4)
    src[pos] ^= 1
    (root / "bad-page-crc.parquet").write_bytes(src)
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
    compat_fixtures(root)
    large_fixtures(root)
    # The full Parquet column is larger than the reader budget, but each
    # requested batch fits. 256 and 8192 both divide the reader's row ceiling.
    list_scan_fixture(root, "long-list", 66000, 1, 600, 256)
    list_scan_fixture(root, "wide-list-1x", 140000, 6, 100, 8192)
    list_scan_fixture(root, "wide-list-2x", 280000, 6, 100, 8192)
    list_scan_fixture(root, "many-lists", 53248, 40, 20, 256)
    large_dictionary_fixture(root)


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
