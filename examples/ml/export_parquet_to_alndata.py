#!/usr/bin/env python3
"""Open-source Parquet / Arrow / NumPy -> Alien-ML ALNDATA1 columnar binary shard converter.

Converts standard tabular + variable-length list (jagged CSR) datasets from Apache Parquet
(via pyarrow) or NumPy arrays into zero-copy ALNDATA1 binary shards readable by
`exp.ml.data/alndata-open`.

Usage:
  python3 examples/ml/export_parquet_to_alndata.py --parquet input.parquet --out shard.alndata \
      --dense float_features labels --jagged cat_0 cat_1
  python3 examples/ml/export_parquet_to_alndata.py --demo --out /tmp/demo.alndata
"""

import argparse
import json
import os
import struct
from typing import Dict, List, Optional, Tuple
import numpy as np

MAX_HEADER_BYTES = 64 * 1024 * 1024
SUPPORTED_DTYPES = {
    np.dtype("float32"): "f32",
    np.dtype("float64"): "f64",
    np.dtype("int32"): "i32",
    np.dtype("int64"): "i64",
}


def write_alndata_shard(
    out_path: str,
    num_rows: int,
    dense_cols: Dict[str, np.ndarray],
    jagged_cols: Dict[str, Tuple[np.ndarray, np.ndarray, Optional[np.ndarray]]],
) -> None:
    """Writes dense arrays (num_rows,) or (num_rows, dim>0) and jagged CSR tuples atomically to ALNDATA1."""
    if num_rows < 0:
        raise ValueError(f"num_rows must be non-negative, got {num_rows}")

    payload_parts: List[bytes] = []
    cur_off = 0
    dense_meta = {}
    for name, arr in sorted(dense_cols.items()):
        arr = np.ascontiguousarray(arr)
        if arr.dtype not in SUPPORTED_DTYPES:
            raise ValueError(
                f"Dense column '{name}' has unsupported dtype {arr.dtype} "
                f"(supported: float32, float64, int32, int64)"
            )
        if arr.ndim == 1:
            if arr.shape[0] != num_rows:
                raise ValueError(f"Dense column '{name}': expected {num_rows} rows, got {arr.shape[0]}")
            dim = 0
        elif arr.ndim == 2:
            if arr.shape[0] != num_rows:
                raise ValueError(f"Dense column '{name}': expected {num_rows} rows, got {arr.shape[0]}")
            if arr.shape[1] <= 0:
                raise ValueError(f"Dense column '{name}': 2D column width must be positive, got {arr.shape[1]}")
            dim = int(arr.shape[1])
        else:
            raise ValueError(f"Dense column '{name}' must be 1D or 2D, got shape {arr.shape}")
        raw = arr.tobytes()
        dense_meta[name] = {
            "dtype": SUPPORTED_DTYPES[arr.dtype],
            "dim": dim,
            "offset": cur_off,
            "nbytes": len(raw),
        }
        payload_parts.append(raw)
        cur_off += len(raw)

    jagged_meta = {}
    for name, (offs, vals, weights) in sorted(jagged_cols.items()):
        offs = np.ascontiguousarray(offs)
        if offs.dtype not in (np.dtype("int32"), np.dtype("int64")):
            raise ValueError(f"Jagged column '{name}': offsets must be int32/int64, got {offs.dtype}")
        offs = offs.astype(np.int64, copy=False)
        vals = np.ascontiguousarray(vals)
        if vals.dtype not in (np.dtype("int32"), np.dtype("int64")):
            raise ValueError(f"Jagged column '{name}': values must be int32/int64, got {vals.dtype}")
        if offs.ndim != 1 or offs.shape[0] != num_rows + 1:
            raise ValueError(f"Jagged column '{name}': expected {num_rows + 1} offsets, got shape {offs.shape}")
        if int(offs[0]) != 0 or int(offs[-1]) != vals.shape[0] or bool(np.any(np.diff(offs) < 0)):
            raise ValueError(f"Jagged column '{name}': CSR offsets must start at 0, be monotonic, and end at len(values)")
        ob = offs.tobytes()
        vb = vals.tobytes()
        o_off = cur_off
        v_off = cur_off + len(ob)
        payload_parts.extend([ob, vb])
        cur_off = v_off + len(vb)
        w_off = -1
        w_nb = 0
        if weights is not None:
            w = np.ascontiguousarray(weights)
            if w.dtype != np.dtype("float32"):
                raise ValueError(f"Jagged column '{name}': weights must be float32, got {w.dtype}")
            if w.ndim != 1 or w.shape[0] != vals.shape[0]:
                raise ValueError(f"Jagged column '{name}': weights length mismatch")
            wb = w.tobytes()
            w_off = cur_off
            w_nb = len(wb)
            payload_parts.append(wb)
            cur_off += w_nb
        jagged_meta[name] = {
            "values_dtype": SUPPORTED_DTYPES[vals.dtype],
            "offsets_offset": o_off,
            "offsets_nbytes": len(ob),
            "values_offset": v_off,
            "values_nbytes": len(vb),
            "weights_offset": w_off,
            "weights_nbytes": w_nb,
        }

    header = json.dumps(
        {"num_rows": int(num_rows), "dense": dense_meta, "jagged": jagged_meta},
        separators=(",", ":"),
    ).encode("utf-8")
    if len(header) > MAX_HEADER_BYTES:
        raise ValueError(f"ALNDATA1 JSON header exceeds limit ({len(header)} > {MAX_HEADER_BYTES})")

    tmp_path = out_path + ".tmp"
    with open(tmp_path, "wb") as f:
        f.write(b"ALNDATA1")
        f.write(struct.pack("<Q", len(header)))
        f.write(header)
        for part in payload_parts:
            f.write(part)
    os.replace(tmp_path, out_path)


def convert_parquet(parquet_path: str, out_path: str, dense_names: List[str], jagged_names: List[str]) -> None:
    import pyarrow.parquet as pq  # optional dependency

    table = pq.read_table(parquet_path)
    num_rows = table.num_rows
    available = set(table.column_names)
    dense_cols = {}
    for name in dense_names:
        if name not in available:
            raise ValueError(f"Missing dense column '{name}' in {parquet_path}")
        col_chunk = table[name]
        if col_chunk.null_count > 0:
            raise ValueError(f"Dense column '{name}' contains {col_chunk.null_count} nulls (fill before export)")
        arr = np.asarray(col_chunk.to_pylist())
        if arr.dtype.kind == "f":
            arr = arr.astype(np.float32)
        elif arr.dtype.kind == "i":
            arr = arr.astype(np.int64)
        elif arr.dtype.kind == "u":
            if arr.size > 0 and int(arr.max()) >= (1 << 63):
                raise ValueError(f"Dense column '{name}' contains unsigned value >= 2^63")
            arr = arr.astype(np.int64)
        else:
            raise ValueError(f"Dense column '{name}' has unsupported Parquet element kind '{arr.dtype.kind}'")
        dense_cols[name] = arr
    jagged_cols = {}
    for name in jagged_names:
        if name not in available:
            raise ValueError(f"Missing jagged column '{name}' in {parquet_path}")
        lists = table[name].to_pylist()
        offs = [0]
        vals: List[int] = []
        for row_idx, row in enumerate(lists):
            if row is None:
                raise ValueError(f"Jagged column '{name}' has null list at row {row_idx}")
            for x in row:
                if isinstance(x, bool) or not isinstance(x, (int, np.integer)):
                    raise ValueError(f"Jagged column '{name}' row {row_idx} contains non-integer element {x!r}")
                iv = int(x)
                if iv < -(1 << 63) or iv >= (1 << 63):
                    raise ValueError(f"Jagged column '{name}' row {row_idx} integer out of int64 range")
                vals.append(iv)
            offs.append(len(vals))
        jagged_cols[name] = (np.asarray(offs, dtype=np.int64), np.asarray(vals, dtype=np.int64), None)
    write_alndata_shard(out_path, num_rows, dense_cols, jagged_cols)


def main() -> None:
    ap = argparse.ArgumentParser(description="Convert Parquet/demo RecSys data to ALNDATA1 binary shard.")
    ap.add_argument("--parquet", type=str, default=None)
    ap.add_argument("--out", type=str, required=True)
    ap.add_argument("--dense", nargs="*", default=[])
    ap.add_argument("--jagged", nargs="*", default=[])
    ap.add_argument("--demo", action="store_true", help="Write a synthetic RecSys ALNDATA1 shard (vocab=32)")
    args = ap.parse_args()
    if args.demo:
        rng = np.random.default_rng(42)
        n = 16
        dense = {
            "dense_x": rng.standard_normal((n, 6)).astype(np.float32),
            "labels": rng.integers(0, 2, size=(n, 1)).astype(np.float32),
        }
        offs = [0]
        vals = []
        for _ in range(n):
            k = int(rng.integers(0, 4))
            vals.extend(rng.integers(0, 32, size=k).tolist())
            offs.append(len(vals))
        jagged = {"cat0": (np.asarray(offs, dtype=np.int64), np.asarray(vals, dtype=np.int64), None)}
        write_alndata_shard(args.out, n, dense, jagged)
    elif args.parquet:
        convert_parquet(args.parquet, args.out, args.dense, args.jagged)
    else:
        raise SystemExit("Specify --parquet <path> or --demo")


if __name__ == "__main__":
    main()
