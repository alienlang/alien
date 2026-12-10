#!/usr/bin/env python3
"""Open-source DLRM bundle generator & PyTorch/TorchScript/ONNX Runtime CPU baselines.

Used by bench/ml/cpu_recsys/bench_serve_v2.aln (Serving v2.5) to:
  1. Generate SHA-256 verified single-file (26x4096) or sharded (26x1M) DLRM bundles.
  2. Run matched-thread CPU model-compute baselines (PyTorch eager FP32, PyTorch eager
     BF16 autocast, frozen TorchScript, ONNX Runtime CPU) on the exact same exported
     weights, controlled interactively by the Alien driver for true round-by-round
     interleaving and logit parity checks.

Interactive protocol (one command per stdin line, one reply per stdout line):
  RUN <engine> <B> <iters>   -> "OK <elapsed_ns>"
  LOGITS <engine> <B>        -> "OK <logit> ..."
  VERSION torch|ort          -> "OK <version>"
  QUIT
Engines: eager, eager_bf16, torchscript, ort.
"""

import argparse
import hashlib
import json
import os
import struct
import sys
import time
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
import onnx
from onnx import TensorProto, helper
import onnxruntime as ort
import torch
import torch.nn as nn


NUM_DENSE = 13
NUM_TABLES = 26
EMB_DIM = 32
DENSE_ARCH = [256, 128, 32]
OVER_ARCH = [256, 128, 1]
BAG_LEN = 2


def make_table_names() -> List[str]:
    return [f"c{i}" for i in range(NUM_TABLES)]


def write_safetensors(path: Path, tensors: Dict[str, np.ndarray]) -> str:
    """Writes a minimal F32 safetensors file and returns its SHA-256 hex digest."""
    header = {}
    chunks = []
    offset = 0
    for name in sorted(tensors.keys()):
        arr = np.ascontiguousarray(tensors[name], dtype=np.float32)
        raw = arr.tobytes()
        header[name] = {
            "dtype": "F32",
            "shape": list(arr.shape),
            "data_offsets": [offset, offset + len(raw)],
        }
        chunks.append(raw)
        offset += len(raw)
    hdr_bytes = json.dumps(header, separators=(",", ":")).encode("utf-8")
    pad = (-len(hdr_bytes)) % 8
    if pad:
        hdr_bytes += b" " * pad
    prefix = struct.pack("<Q", len(hdr_bytes))

    h = hashlib.sha256()
    with open(path, "wb") as f:
        f.write(prefix)
        h.update(prefix)
        f.write(hdr_bytes)
        h.update(hdr_bytes)
        for ch in chunks:
            f.write(ch)
            h.update(ch)
    return h.hexdigest()


def read_safetensors(path: Path) -> Dict[str, np.ndarray]:
    """Reads an F32 safetensors file into a dict of NumPy float32 arrays."""
    with open(path, "rb") as f:
        hlen = struct.unpack("<Q", f.read(8))[0]
        hdr = json.loads(f.read(hlen).decode("utf-8"))
        base = 8 + hlen
        out = {}
        for k, meta in hdr.items():
            if k == "__metadata__":
                continue
            s0, s1 = meta["data_offsets"]
            f.seek(base + s0)
            raw = f.read(s1 - s0)
            arr = np.frombuffer(raw, dtype=np.float32).reshape(meta["shape"]).copy()
            out[k] = arr
    return out


def gen_bundle(out_dir: Path, vocab_size: int, seed: int, sharded: bool) -> None:
    """Generates a deterministic SHA-256 verified DLRM bundle (single-file or sharded)."""
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(seed)
    table_names = make_table_names()
    table_sizes = [vocab_size] * NUM_TABLES
    over_in = EMB_DIM + (NUM_TABLES * (NUM_TABLES + 1)) // 2

    dense_tensors: Dict[str, np.ndarray] = {}
    in_d = NUM_DENSE
    for idx, out_d in enumerate(DENSE_ARCH):
        scale = np.float32(np.sqrt(2.0 / (in_d + out_d)))
        dense_tensors[f"dense.dense_arch.{idx}.w"] = (
            rng.standard_normal((out_d, in_d), dtype=np.float32) * scale
        )
        dense_tensors[f"dense.dense_arch.{idx}.b"] = (
            rng.standard_normal((out_d,), dtype=np.float32) * np.float32(0.05)
        )
        in_d = out_d

    in_d = over_in
    for idx, out_d in enumerate(OVER_ARCH):
        scale = np.float32(np.sqrt(2.0 / (in_d + out_d)))
        dense_tensors[f"dense.over_arch.{idx}.w"] = (
            rng.standard_normal((out_d, in_d), dtype=np.float32) * scale
        )
        dense_tensors[f"dense.over_arch.{idx}.b"] = (
            rng.standard_normal((out_d,), dtype=np.float32) * np.float32(0.05)
        )
        in_d = out_d

    cfg = {
        "num_dense_features": NUM_DENSE,
        "embedding_dim": EMB_DIM,
        "table_names": table_names,
        "table_sizes": table_sizes,
        "dense_arch_layers": DENSE_ARCH,
        "over_arch_layers": OVER_ARCH,
        "pooling_mode": "sum",
    }

    if not sharded:
        all_t = dict(dense_tensors)
        for nm in table_names:
            all_t[f"sparse.{nm}"] = (
                rng.standard_normal((vocab_size, EMB_DIM), dtype=np.float32) * np.float32(0.1)
            )
        sha = write_safetensors(out_dir / "weights.safetensors", all_t)
        manifest = {
            "format": "alien-infer-v1",
            "arch": "DLRM",
            "version": 1,
            "config": cfg,
            "weights_sha256": sha,
        }
    else:
        shards = []
        d_sha = write_safetensors(out_dir / "dense.safetensors", dense_tensors)
        shards.append({"file": "dense.safetensors", "sha256": d_sha})
        for ti, nm in enumerate(table_names):
            # Deterministic fast fill for 1M x 32 float32 (~128 MB/table) using compact pattern + RNG
            tbl = rng.standard_normal((vocab_size, EMB_DIM), dtype=np.float32) * np.float32(0.1)
            fname = f"sparse_{ti:02d}.safetensors"
            s_sha = write_safetensors(out_dir / fname, {f"sparse.{nm}": tbl})
            shards.append({"file": fname, "sha256": s_sha})
            del tbl
        manifest = {
            "format": "alien-infer-v1-sharded",
            "arch": "DLRM",
            "version": 1,
            "config": cfg,
            "weights_shards": shards,
        }

    with open(out_dir / "manifest.json", "w", encoding="utf-8") as f:
        json.dump(manifest, f, separators=(",", ":"))
    print(f"GENERATED_BUNDLE dir={out_dir} vocab={vocab_size} sharded={sharded}", flush=True)


def make_deterministic_batch(batch_size: int, vocab_size: int) -> Tuple[np.ndarray, np.ndarray]:
    """Generates exact same deterministic dense [B, 13] and sparse [B, 26, 2] inputs as Alien driver."""
    dense = np.empty((batch_size, NUM_DENSE), dtype=np.float32)
    sparse = np.empty((batch_size, NUM_TABLES, BAG_LEN), dtype=np.int64)
    for b in range(batch_size):
        for j in range(NUM_DENSE):
            k = (b * 31 + j * 17) % 41
            dense[b, j] = np.float32((k - 20) * 0.05)
        for t in range(NUM_TABLES):
            for l in range(BAG_LEN):
                sparse[b, t, l] = (b * 131 + t * 37 + l * 19) % vocab_size
    return dense, sparse


class DlrmModel(nn.Module):
    """Exact PyTorch equivalent of Alien DLRM (sum pooling, dot interaction, ReLU MLPs)."""

    def __init__(self, weights: Dict[str, np.ndarray], vocab_size: int):
        super().__init__()
        self.num_tables = NUM_TABLES
        self.emb_dim = EMB_DIM
        self.vocab_size = vocab_size

        # Concatenate all 26 tables into one table + static row offsets for single-gather ONNX/PT parity
        embs = [weights[f"sparse.c{t}"] for t in range(NUM_TABLES)]
        cat_emb = np.concatenate(embs, axis=0)
        self.register_buffer("all_emb", torch.from_numpy(cat_emb))
        row_offs = torch.arange(NUM_TABLES, dtype=torch.int64) * vocab_size
        self.register_buffer("row_offs", row_offs.view(1, NUM_TABLES, 1))

        # Upper triangular indices matching rec/dlrm-triu-indices(26): pairs (i < j) in M=27
        m = 1 + NUM_TABLES
        triu = []
        for i in range(m):
            for j in range(i + 1, m):
                triu.append(i * m + j)
        self.register_buffer("triu_idx", torch.tensor(triu, dtype=torch.int64))

        # Dense bottom MLP
        dn_layers = []
        in_d = NUM_DENSE
        for idx, out_d in enumerate(DENSE_ARCH):
            lin = nn.Linear(in_d, out_d, bias=True)
            with torch.no_grad():
                lin.weight.copy_(torch.from_numpy(weights[f"dense.dense_arch.{idx}.w"]))
                lin.bias.copy_(torch.from_numpy(weights[f"dense.dense_arch.{idx}.b"]))
            dn_layers.append(lin)
            dn_layers.append(nn.ReLU())
            in_d = out_d
        self.dense_arch = nn.Sequential(*dn_layers)

        # Over MLP
        ov_layers = []
        in_d = EMB_DIM + len(triu)
        for idx, out_d in enumerate(OVER_ARCH):
            lin = nn.Linear(in_d, out_d, bias=True)
            with torch.no_grad():
                lin.weight.copy_(torch.from_numpy(weights[f"dense.over_arch.{idx}.w"]))
                lin.bias.copy_(torch.from_numpy(weights[f"dense.over_arch.{idx}.b"]))
            ov_layers.append(lin)
            if idx + 1 < len(OVER_ARCH):
                ov_layers.append(nn.ReLU())
            in_d = out_d
        self.over_arch = nn.Sequential(*ov_layers)

    def forward(self, dense_x: torch.Tensor, sparse_ids: torch.Tensor) -> torch.Tensor:
        # sparse_ids: [B, 26, 2] local indices -> global rows in [0, 26*V)
        g_ids = sparse_ids + self.row_offs
        gathered = torch.nn.functional.embedding(g_ids, self.all_emb)  # [B, 26, 2, D]
        sparse_emb = gathered.sum(dim=2)  # [B, 26, D]
        dense_emb = self.dense_arch(dense_x)  # [B, D]
        comb = torch.cat([dense_emb.unsqueeze(1), sparse_emb], dim=1)  # [B, 27, D]
        dots = torch.bmm(comb, comb.transpose(1, 2))  # [B, 27, 27]
        b = dense_x.shape[0]
        flat_dots = dots.reshape(b, -1)
        picked = torch.index_select(flat_dots, 1, self.triu_idx)  # [B, 351]
        inter = torch.cat([dense_emb, picked], dim=1)  # [B, 383]
        return self.over_arch(inter).squeeze(-1)


def load_bundle_weights(bundle_dir: Path) -> Tuple[Dict[str, np.ndarray], int]:
    manifest = json.loads((bundle_dir / "manifest.json").read_text(encoding="utf-8"))
    vocab_size = int(manifest["config"]["table_sizes"][0])
    weights: Dict[str, np.ndarray] = {}
    if "weights_shards" in manifest:
        for sh in manifest["weights_shards"]:
            weights.update(read_safetensors(bundle_dir / sh["file"]))
    else:
        weights.update(read_safetensors(bundle_dir / "weights.safetensors"))
    return weights, vocab_size


def export_dlrm_onnx_external(model: DlrmModel, onnx_dir: Path) -> Path:
    """Exports exact DlrmModel weights to ONNX with external raw data (supports >2 GiB tables)."""
    onnx_dir.mkdir(parents=True, exist_ok=True)
    onnx_path = onnx_dir / "dlrm.onnx"
    ext_name = "dlrm_weights.bin"
    ext_path = onnx_dir / ext_name

    inits = []
    offset = 0

    def add_init(name: str, arr: np.ndarray, f_ext) -> None:
        nonlocal offset
        if arr.dtype == np.float32:
            dt = TensorProto.FLOAT
            c_arr = np.ascontiguousarray(arr, dtype=np.float32)
        elif arr.dtype == np.int64:
            dt = TensorProto.INT64
            c_arr = np.ascontiguousarray(arr, dtype=np.int64)
        else:
            raise ValueError(f"unsupported dtype {arr.dtype}")
        raw = c_arr.tobytes()
        nbytes = len(raw)
        if nbytes >= 1024 * 1024:
            f_ext.write(raw)
            t = onnx.TensorProto()
            t.name = name
            t.data_type = dt
            t.dims.extend(c_arr.shape)
            t.data_location = TensorProto.EXTERNAL
            kv_loc = t.external_data.add()
            kv_loc.key = "location"
            kv_loc.value = ext_name
            kv_off = t.external_data.add()
            kv_off.key = "offset"
            kv_off.value = str(offset)
            kv_len = t.external_data.add()
            kv_len.key = "length"
            kv_len.value = str(nbytes)
            offset += nbytes
            inits.append(t)
        else:
            inits.append(helper.make_tensor(name, dt, list(c_arr.shape), raw, raw=True))

    nodes = []
    with open(ext_path, "wb") as f_ext:
        add_init("all_emb", model.all_emb.numpy(), f_ext)
        add_init("row_offs", model.row_offs.numpy(), f_ext)
        add_init("triu_idx", model.triu_idx.numpy(), f_ext)
        add_init("axis_2", np.array([2], dtype=np.int64), f_ext)
        add_init("axis_1", np.array([1], dtype=np.int64), f_ext)
        add_init("axis_m1", np.array([-1], dtype=np.int64), f_ext)
        add_init("flat_shape", np.array([0, (1 + NUM_TABLES) * (1 + NUM_TABLES)], dtype=np.int64), f_ext)

        # 1. Sparse embedding gather + sum over bag dim
        nodes.append(helper.make_node("Add", ["sparse_ids", "row_offs"], ["g_ids"]))
        nodes.append(helper.make_node("Gather", ["all_emb", "g_ids"], ["gathered"], axis=0))
        nodes.append(helper.make_node("ReduceSum", ["gathered", "axis_2"], ["sparse_emb"], keepdims=0))

        # 2. Bottom dense MLP (Linear + ReLU for all layers)
        cur = "dense_x"
        lin_idx = 0
        for mod in model.dense_arch:
            if isinstance(mod, nn.Linear):
                wn = f"dn_w_{lin_idx}"
                bn = f"dn_b_{lin_idx}"
                add_init(wn, mod.weight.detach().numpy(), f_ext)
                add_init(bn, mod.bias.detach().numpy(), f_ext)
                out_lin = f"dn_lin_{lin_idx}"
                out_act = f"dn_act_{lin_idx}"
                nodes.append(helper.make_node("Gemm", [cur, wn, bn], [out_lin], transB=1))
                nodes.append(helper.make_node("Relu", [out_lin], [out_act]))
                cur = out_act
                lin_idx += 1
        dense_emb = cur

        # 3. Dot interaction
        nodes.append(helper.make_node("Unsqueeze", [dense_emb, "axis_1"], ["dense_emb_3d"]))
        nodes.append(helper.make_node("Concat", ["dense_emb_3d", "sparse_emb"], ["comb"], axis=1))
        nodes.append(helper.make_node("Transpose", ["comb"], ["comb_t"], perm=[0, 2, 1]))
        nodes.append(helper.make_node("MatMul", ["comb", "comb_t"], ["dots"]))
        nodes.append(helper.make_node("Reshape", ["dots", "flat_shape"], ["flat_dots"]))
        nodes.append(helper.make_node("Gather", ["flat_dots", "triu_idx"], ["picked"], axis=1))
        nodes.append(helper.make_node("Concat", [dense_emb, "picked"], ["inter"], axis=1))

        # 4. Over MLP
        cur = "inter"
        ov_linears = [m for m in model.over_arch if isinstance(m, nn.Linear)]
        for i, mod in enumerate(ov_linears):
            wn = f"ov_w_{i}"
            bn = f"ov_b_{i}"
            add_init(wn, mod.weight.detach().numpy(), f_ext)
            add_init(bn, mod.bias.detach().numpy(), f_ext)
            out_lin = f"ov_lin_{i}"
            nodes.append(helper.make_node("Gemm", [cur, wn, bn], [out_lin], transB=1))
            if i + 1 < len(ov_linears):
                out_act = f"ov_act_{i}"
                nodes.append(helper.make_node("Relu", [out_lin], [out_act]))
                cur = out_act
            else:
                nodes.append(helper.make_node("Squeeze", [out_lin, "axis_m1"], ["logits"]))

    graph = helper.make_graph(
        nodes,
        "dlrm_cpu_bench",
        [
            helper.make_tensor_value_info("dense_x", TensorProto.FLOAT, ["B", NUM_DENSE]),
            helper.make_tensor_value_info("sparse_ids", TensorProto.INT64, ["B", NUM_TABLES, BAG_LEN]),
        ],
        [helper.make_tensor_value_info("logits", TensorProto.FLOAT, ["B"])],
        initializer=inits,
    )
    model_proto = helper.make_model(graph, opset_imports=[helper.make_opsetid("", 17)])
    onnx.save_model(model_proto, str(onnx_path))
    return onnx_path


def run_engine(engine: str, model, ts_model, ort_sess, dn_t, sp_t, dn_n, sp_n):
    """Runs one forward pass on the named engine and returns the output (tensor or ndarray)."""
    if engine == "eager":
        with torch.no_grad():
            return model(dn_t, sp_t)
    if engine == "eager_bf16":
        with torch.no_grad(), torch.autocast("cpu", dtype=torch.bfloat16):
            return model(dn_t, sp_t)
    if engine == "torchscript":
        with torch.no_grad():
            return ts_model(dn_t, sp_t)
    if engine == "ort":
        return ort_sess.run(None, {"dense_x": dn_n, "sparse_ids": sp_n})[0]
    raise KeyError(engine)


def run_interactive_server(bundle_dir: Path, threads: int, onnx_dir: Path) -> None:
    """Loads PyTorch eager (FP32 + BF16 autocast), TorchScript, and ONNX Runtime once and serves timed RUN commands."""
    torch.set_num_threads(threads)
    try:
        torch.set_num_interop_threads(1)
    except RuntimeError:
        pass

    weights, vocab_size = load_bundle_weights(bundle_dir)
    model = DlrmModel(weights, vocab_size).eval()
    del weights

    # Pre-prepare batches for B in {1, 32, 256}
    batches_np: Dict[int, Tuple[np.ndarray, np.ndarray]] = {}
    batches_pt: Dict[int, Tuple[torch.Tensor, torch.Tensor]] = {}
    for b in (1, 32, 256):
        dn, sp = make_deterministic_batch(b, vocab_size)
        batches_np[b] = (dn, sp)
        batches_pt[b] = (torch.from_numpy(dn), torch.from_numpy(sp))

    # Build TorchScript traced module
    with torch.no_grad():
        ts_model = torch.jit.trace(model, batches_pt[32])
        ts_model = torch.jit.freeze(ts_model)

    # Export exact same weights to ONNX with external raw data (handles >2 GiB tables)
    onnx_path = export_dlrm_onnx_external(model, onnx_dir)

    sess_opts = ort.SessionOptions()
    sess_opts.intra_op_num_threads = threads
    sess_opts.inter_op_num_threads = 1
    sess_opts.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
    ort_sess = ort.InferenceSession(str(onnx_path), sess_opts, providers=["CPUExecutionProvider"])

    engines = ("eager", "eager_bf16", "torchscript", "ort")
    # Warmup every engine once per batch size
    for b in (1, 32, 256):
        dn_t, sp_t = batches_pt[b]
        dn_n, sp_n = batches_np[b]
        for eng in engines:
            run_engine(eng, model, ts_model, ort_sess, dn_t, sp_t, dn_n, sp_n)

    print("REF_READY", flush=True)

    for raw_line in sys.stdin:
        line = raw_line.strip()
        if not line or line == "QUIT":
            break
        parts = line.split()
        cmd = parts[0]
        if cmd == "RUN":
            engine = parts[1]
            b = int(parts[2])
            iters = int(parts[3])
            if engine not in engines:
                print(f"ERR unknown engine {engine}", flush=True)
                continue
            dn_t, sp_t = batches_pt[b]
            dn_n, sp_n = batches_np[b]
            t0 = time.perf_counter_ns()
            for _ in range(iters):
                run_engine(engine, model, ts_model, ort_sess, dn_t, sp_t, dn_n, sp_n)
            dt_ns = time.perf_counter_ns() - t0
            print(f"OK {dt_ns}", flush=True)
        elif cmd == "LOGITS":
            engine = parts[1]
            b = int(parts[2])
            if engine not in engines:
                print(f"ERR unknown engine {engine}", flush=True)
                continue
            dn_t, sp_t = batches_pt[b]
            dn_n, sp_n = batches_np[b]
            out = run_engine(engine, model, ts_model, ort_sess, dn_t, sp_t, dn_n, sp_n)
            if isinstance(out, torch.Tensor):
                arr = out.float().numpy().reshape(-1)
            else:
                arr = np.asarray(out, dtype=np.float32).reshape(-1)
            print("OK " + " ".join(f"{float(v):.8f}" for v in arr), flush=True)
        elif cmd == "VERSION":
            lib = parts[1] if len(parts) > 1 else ""
            if lib == "torch":
                print(f"OK {torch.__version__}", flush=True)
            elif lib == "ort":
                print(f"OK {ort.__version__}", flush=True)
            else:
                print(f"ERR unknown library {lib}", flush=True)
        else:
            print(f"ERR unknown cmd {cmd}", flush=True)


def main() -> None:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="sub", required=True)

    g = sub.add_parser("gen-bundle")
    g.add_argument("--out-dir", required=True)
    g.add_argument("--vocab", type=int, required=True)
    g.add_argument("--seed", type=int, default=42)
    g.add_argument("--sharded", action="store_true")

    s = sub.add_parser("serve-bench")
    s.add_argument("--bundle-dir", required=True)
    s.add_argument("--threads", type=int, default=4)
    s.add_argument("--onnx-dir", required=True)

    args = ap.parse_args()
    if args.sub == "gen-bundle":
        gen_bundle(Path(args.out_dir), args.vocab, args.seed, args.sharded)
    elif args.sub == "serve-bench":
        run_interactive_server(Path(args.bundle_dir), args.threads, Path(args.onnx_dir))


if __name__ == "__main__":
    main()
