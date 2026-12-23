#!/usr/bin/env python3
"""bench/ml/ops/bench_cpu_oss_frameworks.py -- Open-source CPU ML framework baselines.

Provides strongest native AVX-512 CPU baselines alongside Alien-ML:
  1. ONNX Runtime (CPUExecutionProvider, ORT_ENABLE_ALL, sequential mode,
     pre-allocated io_binding, FP32, static/dynamic INT8, and 4-bit MatMulNBits).
  2. JAX (XLA CPU jax.jit with Eigen intra-op threadpool tuned to T threads,
     FP32 and BF16, static KV-cache fori_loop decode).
  3. Upstream llama.cpp (ggml AVX-512 + VNNI + BF16 via llama-bench and greedy
     reference on identical deterministic GGUF v3 weights).

Subcommands (--mode):
  build-gguf   Generate deterministic Llama-3 BF16/Q8_0/Q4_0 GGUF v3 files
  core-ort     Run Core ML suite on ONNX Runtime
  core-jax     Run Core ML suite on JAX (XLA CPU)
  llm-ort      Run Llama-3 (mini/1b/3b) prefill + decode on ONNX Runtime
  llm-jax      Run Llama-3 (mini/1b/3b) prefill + decode on JAX (XLA CPU)
  llm-llamacpp Run Llama-3 GGUF prefill + decode on upstream llama.cpp
  check-parity Compute cosine similarity and max abs diff of two .f32 dumps
  aggregate    Assemble results_cpu_oss_frameworks.json from a sweep work dir
  sweep        Run every suite on every framework end to end, then aggregate

End-to-end reproduction (from repo root, after building llama.cpp, the alien-ml-rt daemon,
and the bench ELF from bench_cpu_oss_frameworks.aln):
  python3 bench/ml/ops/bench_cpu_oss_frameworks.py --mode sweep --work-dir W --out-dir GGUF \
    --alien-bench BENCH_ELF --rt-bin RT_BIN --llama-bench LLAMA_BENCH --llama-quantize LLAMA_QUANTIZE \
    --cpu-pool auto --rounds 3 --warmup 5 --iters 11 --reps 5 --json-out bench/ml/results/results_cpu_oss_frameworks.json
"""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import resource
import statistics
import struct
import subprocess
import sys
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import format_compact_json, write_compact_json


def _configure_env_before_imports() -> None:
    """Sets threadpool environment variables before numpy/jax/ort load."""
    threads = None
    for idx, tok in enumerate(sys.argv):
        if tok == "--threads" and idx + 1 < len(sys.argv):
            threads = sys.argv[idx + 1]
            break
    if threads is not None:
        for var in ("OMP_NUM_THREADS", "MKL_NUM_THREADS", "OPENBLAS_NUM_THREADS"):
            os.environ[var] = threads
        xla_flag = (
            f"--xla_cpu_multi_thread_eigen=true "
            f"intra_op_parallelism_threads={threads}"
        )
        cur = os.environ.get("XLA_FLAGS", "").strip()
        if "intra_op_parallelism_threads" not in cur:
            os.environ["XLA_FLAGS"] = f"{cur} {xla_flag}".strip()


_configure_env_before_imports()

import numpy as np  # noqa: E402


# ---------------------------------------------------------------------------
# Model presets and shared deterministic generators (exact match with Alien-ML)
# ---------------------------------------------------------------------------

LCG_MULT = 1664525
LCG_INC = 1013904223
LCG_MASK = 0x7FFFFFFF


@dataclass(frozen=True)
class LlamaConfig:
    """Llama-3 architecture hyperparameters shared by every framework arm and the GGUF writer."""

    name: str
    d_model: int
    n_layers: int
    n_heads: int
    n_kv_heads: int
    head_dim: int
    d_ff: int
    vocab_size: int
    max_seq_len: int
    norm_eps: float
    rope_theta: float


PRESETS: Dict[str, LlamaConfig] = {
    "mini": LlamaConfig(
        name="llama3-mini",
        d_model=128,
        n_layers=2,
        n_heads=4,
        n_kv_heads=2,
        head_dim=32,
        d_ff=256,
        vocab_size=256,
        max_seq_len=512,
        norm_eps=1e-5,
        rope_theta=500000.0,
    ),
    "blk1b": LlamaConfig(
        name="llama3-1b-1layer",
        d_model=2048,
        n_layers=1,
        n_heads=32,
        n_kv_heads=8,
        head_dim=64,
        d_ff=8192,
        vocab_size=256,
        max_seq_len=256,
        norm_eps=1e-5,
        rope_theta=500000.0,
    ),
    "1b": LlamaConfig(
        name="Llama-3.2-1B",
        d_model=2048,
        n_layers=16,
        n_heads=32,
        n_kv_heads=8,
        head_dim=64,
        d_ff=8192,
        vocab_size=128256,
        max_seq_len=2048,
        norm_eps=1e-5,
        rope_theta=500000.0,
    ),
    "3b": LlamaConfig(
        name="Llama-3.2-3B",
        d_model=3072,
        n_layers=28,
        n_heads=24,
        n_kv_heads=8,
        head_dim=128,
        d_ff=8192,
        vocab_size=128256,
        max_seq_len=2048,
        norm_eps=1e-5,
        rope_theta=500000.0,
    ),
}


def safe_div(num: float, den: float) -> float:
    """Returns num / den, or 0.0 when den <= 0."""
    return (num / den) if den > 0.0 else 0.0


def peak_rss_bytes() -> int:
    """Returns process peak RSS in bytes on Linux."""
    return int(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss) * 1024


def make_det_f32(shape: Tuple[int, ...], scale: float, offset: float) -> np.ndarray:
    """Matches bench_ml.aln make-det-f32 exact periodic pattern."""
    n = int(math.prod(shape))
    idx = np.arange(n, dtype=np.int64)
    m = ((idx * 7 + 3) % 19) - 9
    vals = (offset + scale * m.astype(np.float64)).astype(np.float32)
    return vals.reshape(shape)


def _lcg_init(base_seed: int, key_id: int) -> int:
    """Seeds the shared 31-bit LCG for one tensor (matches the Alien-ML generator)."""
    return (base_seed * 131071 + key_id * 65537 + 12345) & LCG_MASK


def lcg_f32_array(
    n: int, base_seed: int, key_id: int, scale: float, bias: float = 0.0
) -> np.ndarray:
    """Generates n deterministic f32 values matching Alien-ML's 31-bit LCG."""
    s = _lcg_init(base_seed, key_id)
    out = np.empty(n, dtype=np.float32)
    mult = LCG_MULT
    inc = LCG_INC
    mask = LCG_MASK
    for i in range(n):
        s = (s * mult + inc) & mask
        u = (s / 2147483648.0) * 2.0 - 1.0
        out[i] = np.float32(bias + u * scale)
    return out


def det_norm_weight(d: int, seed: int, key_id: int, bias: float = 1.0) -> np.ndarray:
    """Generates deterministic 1D RMSNorm weight [d]."""
    return lcg_f32_array(d, seed, key_id, scale=0.05, bias=bias)


def det_np2d(rows: int, cols: int, seed: int, key_id: int, scale: float) -> np.ndarray:
    """Generates full-rank non-periodic [rows, cols] f32 weight: sin(a*b)*scale."""
    a = lcg_f32_array(rows, seed, key_id, scale=50.0, bias=0.0)
    b = lcg_f32_array(cols, seed, key_id + 100000, scale=50.0, bias=0.0)
    return (np.sin(a[:, None] * b[None, :]) * np.float32(scale)).astype(np.float32)


def make_prompt_tokens(prompt_len: int, vocab: int, start: int = 1) -> List[int]:
    """Builds deterministic prompt token sequence matching bench_llm_scale_cpu.aln."""
    if vocab > 4:
        m = min(vocab - 2, 200)
    elif vocab > 1:
        m = vocab - 1
    else:
        m = 1
    return [1 + ((start + i) % m) for i in range(prompt_len)]


def build_rope_tables(
    max_seq: int, head_dim: int, theta: float
) -> Tuple[np.ndarray, np.ndarray]:
    """Builds NeoX/HF half-split RoPE cos/sin tables [max_seq, head_dim] in f32."""
    half = head_dim // 2
    di = np.arange(0, half, dtype=np.float64)
    inv_freq = 1.0 / (theta ** (2.0 * di / float(head_dim)))
    pos = np.arange(0, max_seq, dtype=np.float64)
    angles = pos[:, None] * inv_freq[None, :]
    c = np.cos(angles).astype(np.float32)
    s = np.sin(angles).astype(np.float32)
    return np.concatenate([c, c], axis=-1), np.concatenate([s, s], axis=-1)


def f32_to_bf16_u16(arr: np.ndarray) -> np.ndarray:
    """Rounds float32 array to IEEE bfloat16 uint16 (round-to-nearest-even)."""
    u32 = np.ascontiguousarray(arr, dtype=np.float32).view(np.uint32)
    lsb = (u32 >> np.uint32(16)) & np.uint32(1)
    rounding_bias = np.uint32(0x7FFF) + lsb
    return ((u32 + rounding_bias) >> np.uint32(16)).astype(np.uint16)


def bf16_roundtrip_f32(arr: np.ndarray) -> np.ndarray:
    """Converts f32 -> bf16 -> f32 so weights match GGUF BF16 exactly."""
    u16 = f32_to_bf16_u16(arr)
    return (u16.astype(np.uint32) << np.uint32(16)).view(np.float32)


def dump_f32(dump_dir: Optional[str], name: str, arr: np.ndarray) -> None:
    """Writes a contiguous float32 binary file for cross-framework parity."""
    if not dump_dir:
        return
    os.makedirs(dump_dir, exist_ok=True)
    path = os.path.join(dump_dir, f"{name}.f32")
    np.ascontiguousarray(arr, dtype=np.float32).tofile(path)


def check_parity_files(path_a: str, path_b: str) -> Dict[str, Any]:
    """Computes cosine similarity and max_abs_diff between two .f32 dumps."""
    a = np.fromfile(path_a, dtype=np.float32).astype(np.float64)
    b = np.fromfile(path_b, dtype=np.float32).astype(np.float64)
    if a.size != b.size or a.size == 0:
        return {"ok": False, "error": f"size mismatch: {a.size} vs {b.size}"}
    na = float(np.linalg.norm(a))
    nb = float(np.linalg.norm(b))
    cos = float(np.dot(a, b) / (na * nb)) if (na > 0.0 and nb > 0.0) else 0.0
    diff = np.abs(a - b)
    return {
        "ok": True,
        "numel": int(a.size),
        "cosine": cos,
        "max_abs_diff": float(np.max(diff)),
        "mean_abs_diff": float(np.mean(diff)),
    }


def llama_layer_scales(cfg: LlamaConfig) -> Tuple[float, float, float, float]:
    """Returns (attn_sc, o_sc, mlp_in_sc, down_sc) matching Alien-ML."""
    d = float(cfg.d_model)
    ff = float(cfg.d_ff)
    nl = float(max(cfg.n_layers, 1))
    return (
        1.0 / math.sqrt(d),
        1.2 / math.sqrt(d * nl),
        1.2 / math.sqrt(d),
        1.2 / math.sqrt(ff * nl),
    )


def gen_llama_layer_f32(
    cfg: LlamaConfig, li: int, seed: int
) -> Dict[str, np.ndarray]:
    """Generates one Llama layer's f32 weights matching Alien-ML keys."""
    d = cfg.d_model
    ff = cfg.d_ff
    kvd = cfg.n_kv_heads * cfg.head_dim
    attn_sc, o_sc, mlp_in_sc, down_sc = llama_layer_scales(cfg)
    kb = 100 + li * 16
    return {
        "n1": det_norm_weight(d, seed, kb + 0, 1.0),
        "n2": det_norm_weight(d, seed, kb + 1, 1.0),
        "wq": det_np2d(d, d, seed, kb + 2, attn_sc),
        "wk": det_np2d(kvd, d, seed, kb + 3, attn_sc),
        "wv": det_np2d(kvd, d, seed, kb + 4, attn_sc),
        "wo": det_np2d(d, d, seed, kb + 5, o_sc),
        "wg": det_np2d(ff, d, seed, kb + 6, mlp_in_sc),
        "wu": det_np2d(ff, d, seed, kb + 7, mlp_in_sc),
        "wd": det_np2d(d, ff, seed, kb + 8, down_sc),
    }


# ---------------------------------------------------------------------------
# GGUF v3 deterministic writer (shared weights for Alien-ML and llama.cpp)
# ---------------------------------------------------------------------------


def _gguf_str(s: str) -> bytes:
    """Encodes a GGUF string: u64 little-endian byte length followed by UTF-8 bytes."""
    b = s.encode("utf-8")
    return struct.pack("<Q", len(b)) + b


def _gguf_kv(key: str, vtype: int, payload: bytes) -> bytes:
    """Encodes one GGUF metadata entry: key string, u32 value type, then the encoded value."""
    return _gguf_str(key) + struct.pack("<I", vtype) + payload


def _gguf_perm_qk_rows(w: np.ndarray, n_heads: int) -> np.ndarray:
    """Permutes HF NeoX Q/K rows into llama.cpp interleaved RoPE order."""
    n_rows, cols = w.shape
    hd = n_rows // n_heads
    w4 = w.reshape(n_heads, 2, hd // 2, cols)
    return np.ascontiguousarray(w4.transpose(0, 2, 1, 3).reshape(n_rows, cols))


def _gguf_metadata_bytes(cfg: LlamaConfig) -> Tuple[int, bytes]:
    """Encodes Llama-3 GGUF v3 metadata + minimal valid tokenizer."""
    kvs: List[bytes] = [
        _gguf_kv("general.architecture", 8, _gguf_str("llama")),
        _gguf_kv("general.name", 8, _gguf_str(cfg.name)),
        _gguf_kv("llama.block_count", 4, struct.pack("<I", cfg.n_layers)),
        _gguf_kv("llama.embedding_length", 4, struct.pack("<I", cfg.d_model)),
        _gguf_kv("llama.feed_forward_length", 4, struct.pack("<I", cfg.d_ff)),
        _gguf_kv("llama.attention.head_count", 4, struct.pack("<I", cfg.n_heads)),
        _gguf_kv("llama.attention.head_count_kv", 4, struct.pack("<I", cfg.n_kv_heads)),
        _gguf_kv("llama.context_length", 4, struct.pack("<I", cfg.max_seq_len)),
        _gguf_kv("llama.vocab_size", 4, struct.pack("<I", cfg.vocab_size)),
        _gguf_kv("llama.rope.dimension_count", 4, struct.pack("<I", cfg.head_dim)),
        _gguf_kv("llama.rope.freq_base", 6, struct.pack("<f", cfg.rope_theta)),
        _gguf_kv("llama.attention.layer_norm_rms_epsilon", 6, struct.pack("<f", cfg.norm_eps)),
        _gguf_kv("tokenizer.ggml.model", 8, _gguf_str("gpt2")),
        _gguf_kv("tokenizer.ggml.pre", 8, _gguf_str("llama-bpe")),
        _gguf_kv("tokenizer.ggml.bos_token_id", 4, struct.pack("<I", 1)),
        _gguf_kv("tokenizer.ggml.eos_token_id", 4, struct.pack("<I", 2)),
    ]
    toks = [b"<unk>", b"<s>", b"</s>"] + [
        f"t{i}".encode("ascii") for i in range(3, cfg.vocab_size)
    ]
    tok_buf = bytearray(struct.pack("<IQ", 8, cfg.vocab_size))
    for tb in toks:
        tok_buf += struct.pack("<Q", len(tb)) + tb
    kvs.append(_gguf_kv("tokenizer.ggml.tokens", 9, bytes(tok_buf)))
    ttypes = np.ones(cfg.vocab_size, dtype=np.int32)
    ttypes[0:3] = 3
    kvs.append(
        _gguf_kv(
            "tokenizer.ggml.token_type",
            9,
            struct.pack("<IQ", 5, cfg.vocab_size) + ttypes.tobytes(),
        )
    )
    kvs.append(_gguf_kv("tokenizer.ggml.merges", 9, struct.pack("<IQ", 8, 0)))
    return len(kvs), b"".join(kvs)


def _gguf_tensor_specs(cfg: LlamaConfig) -> List[Tuple[str, Tuple[int, ...], int, int]]:
    """Lists (name, gguf_dims_innermost_first, ggml_type, nbytes) for BF16 GGUF."""
    d, ff, v = cfg.d_model, cfg.d_ff, cfg.vocab_size
    kvd = cfg.n_kv_heads * cfg.head_dim
    specs: List[Tuple[str, Tuple[int, ...], int, int]] = [
        ("token_embd.weight", (d, v), 30, v * d * 2),
        ("output_norm.weight", (d,), 0, d * 4),
    ]
    for li in range(cfg.n_layers):
        p = f"blk.{li}."
        specs.extend([
            (p + "attn_norm.weight", (d,), 0, d * 4),
            (p + "ffn_norm.weight", (d,), 0, d * 4),
            (p + "attn_q.weight", (d, d), 30, d * d * 2),
            (p + "attn_k.weight", (d, kvd), 30, kvd * d * 2),
            (p + "attn_v.weight", (d, kvd), 30, kvd * d * 2),
            (p + "attn_output.weight", (d, d), 30, d * d * 2),
            (p + "ffn_gate.weight", (d, ff), 30, ff * d * 2),
            (p + "ffn_up.weight", (d, ff), 30, ff * d * 2),
            (p + "ffn_down.weight", (ff, d), 30, d * ff * 2),
        ])
    return specs


def _write_aligned(f: Any, data: bytes) -> None:
    """Writes data to f and zero-pads it to the 32-byte GGUF tensor alignment."""
    f.write(data)
    rem = len(data) % 32
    if rem:
        f.write(b"\x00" * (32 - rem))


def write_bf16_gguf(cfg: LlamaConfig, out_path: str, seed: int) -> None:
    """Streams a deterministic Llama-3 BF16 GGUF v3 file with low peak memory."""
    specs = _gguf_tensor_specs(cfg)
    n_kvs, meta = _gguf_metadata_bytes(cfg)
    infos = bytearray()
    off = 0
    for name, dims, gtype, nb in specs:
        infos += _gguf_str(name) + struct.pack("<I", len(dims))
        for dim in dims:
            infos += struct.pack("<Q", dim)
        infos += struct.pack("<IQ", gtype, off)
        off = ((off + nb + 31) // 32) * 32
    header = (
        b"GGUF"
        + struct.pack("<IQQ", 3, len(specs), n_kvs)
        + meta
        + bytes(infos)
    )
    pad = (32 - (len(header) % 32)) % 32
    with open(out_path, "wb") as f:
        f.write(header)
        if pad:
            f.write(b"\x00" * pad)
        emb = det_np2d(cfg.vocab_size, cfg.d_model, seed, 0, 1.0 / math.sqrt(cfg.d_model))
        _write_aligned(f, f32_to_bf16_u16(emb).tobytes())
        del emb
        fnorm = det_norm_weight(cfg.d_model, seed, 1, -1.0)
        _write_aligned(f, np.ascontiguousarray(fnorm, dtype=np.float32).tobytes())
        for li in range(cfg.n_layers):
            lw = gen_llama_layer_f32(cfg, li, seed)
            _write_aligned(f, np.ascontiguousarray(lw["n1"], dtype=np.float32).tobytes())
            _write_aligned(f, np.ascontiguousarray(lw["n2"], dtype=np.float32).tobytes())
            _write_aligned(f, f32_to_bf16_u16(_gguf_perm_qk_rows(lw["wq"], cfg.n_heads)).tobytes())
            _write_aligned(f, f32_to_bf16_u16(_gguf_perm_qk_rows(lw["wk"], cfg.n_kv_heads)).tobytes())
            _write_aligned(f, f32_to_bf16_u16(lw["wv"]).tobytes())
            _write_aligned(f, f32_to_bf16_u16(lw["wo"]).tobytes())
            _write_aligned(f, f32_to_bf16_u16(lw["wg"]).tobytes())
            _write_aligned(f, f32_to_bf16_u16(lw["wu"]).tobytes())
            _write_aligned(f, f32_to_bf16_u16(lw["wd"]).tobytes())


def cmd_build_gguf(args: argparse.Namespace) -> Dict[str, Any]:
    """Builds BF16, Q8_0, and Q4_0 deterministic GGUF files for preset."""
    cfg = PRESETS[args.preset]
    os.makedirs(args.out_dir, exist_ok=True)
    bf16_path = os.path.join(args.out_dir, f"llama3_{args.preset}_bf16.gguf")
    t0 = time.perf_counter()
    if args.force or not os.path.exists(bf16_path):
        write_bf16_gguf(cfg, bf16_path, args.seed)
    res: Dict[str, Any] = {
        "preset": args.preset,
        "bf16_gguf": bf16_path,
        "bf16_bytes": os.path.getsize(bf16_path),
        "build_sec": round(time.perf_counter() - t0, 3),
    }
    if args.llama_quantize:
        for qname, qflag in (("q8_0", "Q8_0"), ("q4_0", "Q4_0")):
            qpath = os.path.join(args.out_dir, f"llama3_{args.preset}_{qname}.gguf")
            if args.force or not os.path.exists(qpath):
                cmd = [args.llama_quantize, "--pure", bf16_path, qpath, qflag]
                proc = subprocess.run(cmd, capture_output=True, text=True)
                if proc.returncode != 0:
                    raise RuntimeError(f"llama-quantize {qflag} failed: {proc.stderr}")
            res[f"{qname}_gguf"] = qpath
            res[f"{qname}_bytes"] = os.path.getsize(qpath)
    return res


# ---------------------------------------------------------------------------
# ONNX Runtime helpers (CPUExecutionProvider, ORT_ENABLE_ALL, io_binding)
# ---------------------------------------------------------------------------


def _ort_session_options(threads: int) -> Any:
    """Builds ORT SessionOptions: t intra-op threads, sequential mode, ORT_ENABLE_ALL graph opts."""
    import onnxruntime as ort

    so = ort.SessionOptions()
    so.intra_op_num_threads = threads
    so.inter_op_num_threads = 1
    so.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
    so.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
    return so


def _ort_make_session(model_or_path: Any, threads: int) -> Any:
    """Creates a CPUExecutionProvider InferenceSession from a path, bytes, or in-memory ModelProto."""
    import onnxruntime as ort

    so = _ort_session_options(threads)
    payload = (
        model_or_path
        if isinstance(model_or_path, (str, bytes))
        else model_or_path.SerializeToString()
    )
    return ort.InferenceSession(payload, so, providers=["CPUExecutionProvider"])


def _ort_bench_iobind(
    sess: Any,
    inputs: Dict[str, np.ndarray],
    out_specs: List[Tuple[str, Tuple[int, ...], Any]],
    warmup: int,
    iters: int,
) -> Tuple[List[float], Dict[str, np.ndarray]]:
    """Benchmarks an ORT session using pre-allocated CPU io_binding buffers."""
    iob = sess.io_binding()
    for name, arr in inputs.items():
        c_arr = np.ascontiguousarray(arr)
        iob.bind_cpu_input(name, c_arr)
    outs: Dict[str, np.ndarray] = {}
    for name, shape, dtype in out_specs:
        buf = np.empty(shape, dtype=dtype)
        outs[name] = buf
        iob.bind_output(name, "cpu", 0, dtype, list(shape), buf.ctypes.data)
    for _ in range(warmup):
        sess.run_with_iobinding(iob)
    samples: List[float] = []
    for _ in range(iters):
        t0 = time.perf_counter_ns()
        sess.run_with_iobinding(iob)
        t1 = time.perf_counter_ns()
        samples.append((t1 - t0) / 1e6)
    return samples, outs


def _onnx_tensor(name: str, arr: np.ndarray) -> Any:
    """Wraps a numpy array as a named ONNX initializer TensorProto with raw little-endian data."""
    from onnx import TensorProto, helper

    dt_map = {
        np.dtype(np.float32): TensorProto.FLOAT,
        np.dtype(np.int8): TensorProto.INT8,
        np.dtype(np.uint8): TensorProto.UINT8,
        np.dtype(np.int64): TensorProto.INT64,
        np.dtype(np.int32): TensorProto.INT32,
    }
    c_arr = np.ascontiguousarray(arr)
    return helper.make_tensor(
        name, dt_map[c_arr.dtype], list(c_arr.shape), c_arr.tobytes(), raw=True
    )


def _onnx_build_rmsnorm_gelu_model() -> Any:
    """Builds exact 13-op RMSNorm+GELU/SiLU/Tanh/ReLU residual block (64, 256)."""
    from onnx import TensorProto, helper

    x = helper.make_tensor_value_info("x", TensorProto.FLOAT, [64, 256])
    w = helper.make_tensor_value_info("w", TensorProto.FLOAT, [256])
    b = helper.make_tensor_value_info("b", TensorProto.FLOAT, [256])
    res = helper.make_tensor_value_info("res", TensorProto.FLOAT, [64, 256])
    out = helper.make_tensor_value_info("out", TensorProto.FLOAT, [64, 256])
    nodes = [
        helper.make_node("SimplifiedLayerNormalization", ["x", "w"], ["h0"], axis=-1, epsilon=1e-5),
        helper.make_node("Add", ["h0", "b"], ["t1"]),
        helper.make_node("Gelu", ["t1"], ["t2"]),
        helper.make_node("Add", ["t2", "res"], ["t3"]),
        helper.make_node("Mul", ["t3", "x"], ["t4"]),
        helper.make_node("Add", ["t4", "b"], ["t5"]),
        helper.make_node("Sigmoid", ["t5"], ["t5_sig"]),
        helper.make_node("Mul", ["t5", "t5_sig"], ["t6"]),
        helper.make_node("Add", ["t6", "t3"], ["t7"]),
        helper.make_node("Tanh", ["t7"], ["t8"]),
        helper.make_node("Mul", ["t8", "t2"], ["t9"]),
        helper.make_node("Add", ["t9", "res"], ["t10"]),
        helper.make_node("Relu", ["t10"], ["t11"]),
        helper.make_node("Add", ["t11", "x"], ["out"]),
    ]
    g = helper.make_graph(nodes, "rmsnorm_gelu_13op", [x, w, b, res], [out])
    return helper.make_model(g, opset_imports=[helper.make_opsetid("", 20)])


def _onnx_add_linear(
    nodes: List[Any],
    inits: List[Any],
    prefix: str,
    x_name: str,
    w_nk: np.ndarray,
    out_name: str,
    dtype: str,
) -> None:
    """Appends an FP32, dynamic INT8, or Q4 MatMulNBits linear node y = x @ W^T."""
    from onnx import TensorProto, helper

    n, k = w_nk.shape
    if dtype == "fp32":
        wt = np.ascontiguousarray(w_nk.T, dtype=np.float32)
        wn = f"{prefix}_wt"
        inits.append(_onnx_tensor(wn, wt))
        nodes.append(helper.make_node("MatMul", [x_name, wn], [out_name]))
    elif dtype == "int8":
        amax = np.max(np.abs(w_nk), axis=1)
        scales = np.maximum(amax / 127.0, 1e-8).astype(np.float32)
        wq = np.clip(np.round(w_nk / scales[:, None]), -127, 127).astype(np.int8)
        wqt = np.ascontiguousarray(wq.T)
        inits.append(_onnx_tensor(f"{prefix}_wq", wqt))
        inits.append(_onnx_tensor(f"{prefix}_ws", scales))
        inits.append(_onnx_tensor(f"{prefix}_wzp", np.array(0, dtype=np.int8)))
        nodes.extend([
            helper.make_node("DynamicQuantizeLinear", [x_name], [f"{prefix}_xq", f"{prefix}_xs", f"{prefix}_xzp"]),
            helper.make_node("MatMulInteger", [f"{prefix}_xq", f"{prefix}_wq", f"{prefix}_xzp", f"{prefix}_wzp"], [f"{prefix}_zi"]),
            helper.make_node("Cast", [f"{prefix}_zi"], [f"{prefix}_zf"], to=TensorProto.FLOAT),
            helper.make_node("Mul", [f"{prefix}_xs", f"{prefix}_ws"], [f"{prefix}_sc"]),
            helper.make_node("Mul", [f"{prefix}_zf", f"{prefix}_sc"], [out_name]),
        ])
    elif dtype == "q4":
        blk = 32
        w_blk = w_nk.reshape(n, k // blk, blk)
        amax = np.max(np.abs(w_blk), axis=-1, keepdims=True)
        scales = np.maximum(amax / 7.0, 1e-8).astype(np.float32)
        q = np.clip(np.round(w_blk / scales) + 8, 0, 15).astype(np.uint8)
        packed = np.ascontiguousarray(q[:, :, 0::2] | (q[:, :, 1::2] << 4), dtype=np.uint8)
        inits.append(_onnx_tensor(f"{prefix}_bq", packed))
        inits.append(_onnx_tensor(f"{prefix}_bs", scales.reshape(n, k // blk)))
        nodes.append(
            helper.make_node(
                "MatMulNBits",
                [x_name, f"{prefix}_bq", f"{prefix}_bs"],
                [out_name],
                domain="com.microsoft",
                K=k,
                N=n,
                bits=4,
                block_size=blk,
            )
        )
    else:
        raise ValueError(f"Unsupported ORT linear dtype: {dtype}")


def _onnx_add_rope(
    nodes: List[Any],
    inits: List[Any],
    prefix: str,
    x_name: str,
    cos_name: str,
    sin_name: str,
    head_dim: int,
    out_name: str,
) -> None:
    """Appends NeoX half-split RoPE on (1, H, S, Dh) tensor."""
    from onnx import helper

    half = head_dim // 2
    inits.extend([
        _onnx_tensor(f"{prefix}_s0", np.array([0], dtype=np.int64)),
        _onnx_tensor(f"{prefix}_sh", np.array([half], dtype=np.int64)),
        _onnx_tensor(f"{prefix}_sd", np.array([head_dim], dtype=np.int64)),
        _onnx_tensor(f"{prefix}_ax", np.array([3], dtype=np.int64)),
    ])
    nodes.extend([
        helper.make_node("Slice", [x_name, f"{prefix}_s0", f"{prefix}_sh", f"{prefix}_ax"], [f"{prefix}_x1"]),
        helper.make_node("Slice", [x_name, f"{prefix}_sh", f"{prefix}_sd", f"{prefix}_ax"], [f"{prefix}_x2"]),
        helper.make_node("Neg", [f"{prefix}_x2"], [f"{prefix}_nx2"]),
        helper.make_node("Concat", [f"{prefix}_nx2", f"{prefix}_x1"], [f"{prefix}_rot"], axis=3),
        helper.make_node("Mul", [x_name, cos_name], [f"{prefix}_xc"]),
        helper.make_node("Mul", [f"{prefix}_rot", sin_name], [f"{prefix}_rs"]),
        helper.make_node("Add", [f"{prefix}_xc", f"{prefix}_rs"], [out_name]),
    ])


def _onnx_add_llama_layer(
    nodes: List[Any],
    inits: List[Any],
    cfg: LlamaConfig,
    li: int,
    x_in: str,
    k_in: str,
    v_in: str,
    cos_n: str,
    sin_n: str,
    mask_n: str,
    seq_len: int,
    kv_len: int,
    lw: Dict[str, np.ndarray],
    dtype: str,
    is_decode: bool,
) -> Tuple[str, str, str]:
    """Appends one Llama-3 GQA + NeoX RoPE + SwiGLU layer to an ONNX graph."""
    from onnx import helper

    p = f"l{li}"
    h, nkv, dh, d = cfg.n_heads, cfg.n_kv_heads, cfg.head_dim, cfg.d_model
    gqa = h // nkv
    inits.append(_onnx_tensor(f"{p}_n1w", lw["n1"]))
    inits.append(_onnx_tensor(f"{p}_n2w", lw["n2"]))
    inits.append(_onnx_tensor(f"{p}_qsh", np.array([1, seq_len, h, dh], dtype=np.int64)))
    inits.append(_onnx_tensor(f"{p}_kvsh", np.array([1, seq_len, nkv, dh], dtype=np.int64)))
    inits.append(_onnx_tensor(f"{p}_msh", np.array([seq_len, d], dtype=np.int64)))
    inits.append(_onnx_tensor(f"{p}_inv_sd", np.array(1.0 / math.sqrt(dh), dtype=np.float32)))
    nodes.append(helper.make_node("SimplifiedLayerNormalization", [x_in, f"{p}_n1w"], [f"{p}_h1"], axis=-1, epsilon=cfg.norm_eps))
    _onnx_add_linear(nodes, inits, f"{p}_q", f"{p}_h1", lw["wq"], f"{p}_qf", dtype)
    _onnx_add_linear(nodes, inits, f"{p}_k", f"{p}_h1", lw["wk"], f"{p}_kf", dtype)
    _onnx_add_linear(nodes, inits, f"{p}_v", f"{p}_h1", lw["wv"], f"{p}_vf", dtype)
    nodes.extend([
        helper.make_node("Reshape", [f"{p}_qf", f"{p}_qsh"], [f"{p}_q4"]),
        helper.make_node("Transpose", [f"{p}_q4"], [f"{p}_qt"], perm=[0, 2, 1, 3]),
        helper.make_node("Reshape", [f"{p}_kf", f"{p}_kvsh"], [f"{p}_k4"]),
        helper.make_node("Transpose", [f"{p}_k4"], [f"{p}_kt"], perm=[0, 2, 1, 3]),
        helper.make_node("Reshape", [f"{p}_vf", f"{p}_kvsh"], [f"{p}_v4"]),
        helper.make_node("Transpose", [f"{p}_v4"], [f"{p}_vt"], perm=[0, 2, 1, 3]),
    ])
    _onnx_add_rope(nodes, inits, f"{p}_rq", f"{p}_qt", cos_n, sin_n, dh, f"{p}_qr")
    _onnx_add_rope(nodes, inits, f"{p}_rk", f"{p}_kt", cos_n, sin_n, dh, f"{p}_kr")
    if is_decode:
        k_out, v_out = f"{p}_k_out", f"{p}_v_out"
        nodes.append(helper.make_node("ScatterND", [k_in, "kv_idx", f"{p}_kr"], [k_out]))
        nodes.append(helper.make_node("ScatterND", [v_in, "kv_idx", f"{p}_vt"], [v_out]))
        k_use, v_use = k_out, v_out
    else:
        k_out, v_out = f"{p}_kr", f"{p}_vt"
        k_use, v_use = k_out, v_out
    if gqa > 1:
        inits.append(_onnx_tensor(f"{p}_g5", np.array([1, nkv, 1, kv_len, dh], dtype=np.int64)))
        inits.append(_onnx_tensor(f"{p}_gtile", np.array([1, 1, gqa, 1, 1], dtype=np.int64)))
        inits.append(_onnx_tensor(f"{p}_g4", np.array([1, h, kv_len, dh], dtype=np.int64)))
        for src, tag in ((k_use, "ke"), (v_use, "ve")):
            nodes.extend([
                helper.make_node("Reshape", [src, f"{p}_g5"], [f"{p}_{tag}5"]),
                helper.make_node("Tile", [f"{p}_{tag}5", f"{p}_gtile"], [f"{p}_{tag}t"]),
                helper.make_node("Reshape", [f"{p}_{tag}t", f"{p}_g4"], [f"{p}_{tag}"]),
            ])
        k_att, v_att = f"{p}_ke", f"{p}_ve"
    else:
        k_att, v_att = k_use, v_use
    nodes.extend([
        helper.make_node("Transpose", [k_att], [f"{p}_katt_t"], perm=[0, 1, 3, 2]),
        helper.make_node("MatMul", [f"{p}_qr", f"{p}_katt_t"], [f"{p}_sc0"]),
        helper.make_node("Mul", [f"{p}_sc0", f"{p}_inv_sd"], [f"{p}_sc1"]),
        helper.make_node("Add", [f"{p}_sc1", mask_n], [f"{p}_sc2"]),
        helper.make_node("Softmax", [f"{p}_sc2"], [f"{p}_pr"], axis=-1),
        helper.make_node("MatMul", [f"{p}_pr", v_att], [f"{p}_av"]),
        helper.make_node("Transpose", [f"{p}_av"], [f"{p}_avt"], perm=[0, 2, 1, 3]),
        helper.make_node("Reshape", [f"{p}_avt", f"{p}_msh"], [f"{p}_am"]),
    ])
    _onnx_add_linear(nodes, inits, f"{p}_o", f"{p}_am", lw["wo"], f"{p}_ao", dtype)
    nodes.append(helper.make_node("Add", [x_in, f"{p}_ao"], [f"{p}_x1"]))
    nodes.append(helper.make_node("SimplifiedLayerNormalization", [f"{p}_x1", f"{p}_n2w"], [f"{p}_h2"], axis=-1, epsilon=cfg.norm_eps))
    _onnx_add_linear(nodes, inits, f"{p}_g", f"{p}_h2", lw["wg"], f"{p}_gf", dtype)
    _onnx_add_linear(nodes, inits, f"{p}_u", f"{p}_h2", lw["wu"], f"{p}_uf", dtype)
    nodes.extend([
        helper.make_node("Sigmoid", [f"{p}_gf"], [f"{p}_gsig"]),
        helper.make_node("Mul", [f"{p}_gf", f"{p}_gsig"], [f"{p}_gsilu"]),
        helper.make_node("Mul", [f"{p}_gsilu", f"{p}_uf"], [f"{p}_mlp_mid"]),
    ])
    _onnx_add_linear(nodes, inits, f"{p}_d", f"{p}_mlp_mid", lw["wd"], f"{p}_do", dtype)
    x_out = f"{p}_x2"
    nodes.append(helper.make_node("Add", [f"{p}_x1", f"{p}_do"], [x_out]))
    return x_out, k_out, v_out


def _ort_bench_core_gemms(
    threads: int, warmup: int, iters: int, dump_dir: Optional[str]
) -> Dict[str, Any]:
    """Benchmarks FP32 256x256/8x256x256 and 128x2048x2048 FP32/INT8 GEMMs on ORT."""
    from onnx import TensorProto, helper

    a = make_det_f32((256, 256), 0.05, 0.0)
    b = make_det_f32((256, 256), 0.05, 0.01)
    m1 = helper.make_model(
        helper.make_graph(
            [helper.make_node("MatMul", ["A", "B"], ["C"])],
            "gemm256",
            [helper.make_tensor_value_info("A", TensorProto.FLOAT, [256, 256]),
             helper.make_tensor_value_info("B", TensorProto.FLOAT, [256, 256])],
            [helper.make_tensor_value_info("C", TensorProto.FLOAT, [256, 256])],
        ),
        opset_imports=[helper.make_opsetid("", 20)],
    )
    s_ms, s_out = _ort_bench_iobind(_ort_make_session(m1, threads), {"A": a, "B": b}, [("C", (256, 256), np.float32)], warmup, iters)
    dump_f32(dump_dir, "ort_gemm_f32_256", s_out["C"])
    ba = make_det_f32((8, 256, 256), 0.05, 0.0)
    bb = make_det_f32((8, 256, 256), 0.05, 0.01)
    mb = helper.make_model(
        helper.make_graph(
            [helper.make_node("MatMul", ["A", "B"], ["C"])],
            "bmm256",
            [helper.make_tensor_value_info("A", TensorProto.FLOAT, [8, 256, 256]),
             helper.make_tensor_value_info("B", TensorProto.FLOAT, [8, 256, 256])],
            [helper.make_tensor_value_info("C", TensorProto.FLOAT, [8, 256, 256])],
        ),
        opset_imports=[helper.make_opsetid("", 20)],
    )
    b_ms, b_out = _ort_bench_iobind(_ort_make_session(mb, threads), {"A": ba, "B": bb}, [("C", (8, 256, 256), np.float32)], warmup, iters)
    dump_f32(dump_dir, "ort_bmm_f32_256", b_out["C"])
    x128 = det_np2d(128, 2048, 42, 900, 0.25)
    w2k = det_np2d(2048, 2048, 42, 901, 1.0 / math.sqrt(2048.0))
    res_l: Dict[str, Any] = {}
    for dt in ("fp32", "int8", "q4"):
        nodes: List[Any] = []
        inits: List[Any] = []
        _onnx_add_linear(nodes, inits, "g", "X", w2k, "Y", dt)
        ops = [helper.make_opsetid("", 20)]
        if dt == "q4":
            ops.append(helper.make_opsetid("com.microsoft", 1))
        mg = helper.make_model(
            helper.make_graph(
                nodes, f"gemm_{dt}",
                [helper.make_tensor_value_info("X", TensorProto.FLOAT, [128, 2048])],
                [helper.make_tensor_value_info("Y", TensorProto.FLOAT, [128, 2048])],
                inits,
            ),
            opset_imports=ops,
        )
        ms, out = _ort_bench_iobind(_ort_make_session(mg, threads), {"X": x128}, [("Y", (128, 2048), np.float32)], warmup, iters)
        med = float(statistics.median(ms))
        dump_f32(dump_dir, f"ort_gemm128_{dt}", out["Y"])
        res_l[dt] = {"median_ms": med, "min_ms": float(min(ms)), "gflops": safe_div(2.0 * 128 * 2048 * 2048, med * 1e6)}
    # Static QLinearMatMul INT8
    xs = float(np.max(np.abs(x128)) / 127.0)
    xq = np.clip(np.round(x128 / xs) + 128, 0, 255).astype(np.uint8)
    ws = np.maximum(np.max(np.abs(w2k), axis=1) / 127.0, 1e-8).astype(np.float32)
    wq = np.clip(np.round(w2k / ws[:, None]), -127, 127).astype(np.int8)
    ref_y = x128 @ w2k.T
    ys = float(max(np.max(np.abs(ref_y)) / 127.0, 1e-8))
    qi = [
        _onnx_tensor("as", np.array(xs, dtype=np.float32)),
        _onnx_tensor("azp", np.array(128, dtype=np.uint8)),
        _onnx_tensor("B", np.ascontiguousarray(wq.T)),
        _onnx_tensor("bs", ws),
        _onnx_tensor("bzp", np.array(0, dtype=np.int8)),
        _onnx_tensor("ys", np.array(ys, dtype=np.float32)),
        _onnx_tensor("yzp", np.array(128, dtype=np.uint8)),
    ]
    mq = helper.make_model(
        helper.make_graph(
            [helper.make_node("QLinearMatMul", ["A", "as", "azp", "B", "bs", "bzp", "ys", "yzp"], ["Y"])],
            "qlinear",
            [helper.make_tensor_value_info("A", TensorProto.UINT8, [128, 2048])],
            [helper.make_tensor_value_info("Y", TensorProto.UINT8, [128, 2048])],
            qi,
        ),
        opset_imports=[helper.make_opsetid("", 20)],
    )
    qms, qout = _ort_bench_iobind(_ort_make_session(mq, threads), {"A": xq}, [("Y", (128, 2048), np.uint8)], warmup, iters)
    qmed = float(statistics.median(qms))
    dump_f32(dump_dir, "ort_gemm128_qlinear_int8", (qout["Y"].astype(np.float32) - 128.0) * ys)
    res_l["qlinear_int8"] = {"median_ms": qmed, "min_ms": float(min(qms)), "gflops": safe_div(2.0 * 128 * 2048 * 2048, qmed * 1e6)}
    s_med, b_med = float(statistics.median(s_ms)), float(statistics.median(b_ms))
    return {
        "gemm_f32_256": {
            "median_ms": s_med,
            "min_ms": float(min(s_ms)),
            "gflops": safe_div(2.0 * 256**3, s_med * 1e6),
            "batch_median_ms": b_med,
            "batch_min_ms": float(min(b_ms)),
            "batch_gflops": safe_div(8.0 * 2.0 * 256**3, b_med * 1e6),
        },
        "gemm_128x2048x2048": res_l,
    }


def _ort_bench_core_blocks(
    threads: int, warmup: int, iters: int, dump_dir: Optional[str]
) -> Dict[str, Any]:
    """Benchmarks RMSNorm+GELU, RMSNorm+SwiGLU, 1-layer prefill/decode, and cold compile on ORT."""
    from onnx import TensorProto, helper

    # 1. 13-op RMSNorm+GELU block (64, 256)
    rg_model = _onnx_build_rmsnorm_gelu_model()
    rg_bytes = rg_model.SerializeToString()
    cold_samples: List[float] = []
    for _ in range(iters):
        t0 = time.perf_counter_ns()
        _ = _ort_make_session(rg_bytes, threads)
        t1 = time.perf_counter_ns()
        cold_samples.append((t1 - t0) / 1e6)
    rg_in = {
        "x": make_det_f32((64, 256), 0.1, 0.05),
        "w": make_det_f32((256,), 0.05, 1.0),
        "b": make_det_f32((256,), 0.05, 0.0),
        "res": make_det_f32((64, 256), 0.1, -0.05),
    }
    rg_ms, rg_out = _ort_bench_iobind(_ort_make_session(rg_bytes, threads), rg_in, [("out", (64, 256), np.float32)], warmup, iters)
    dump_f32(dump_dir, "ort_rmsnorm_gelu", rg_out["out"])

    # 2. RMSNorm+SwiGLU block (128, 2048, 8192)
    cfg = PRESETS["blk1b"]
    lw = gen_llama_layer_f32(cfg, 0, 42)
    x_blk = det_np2d(128, 2048, 42, 910, 0.25)
    sn: List[Any] = []
    si: List[Any] = [_onnx_tensor("nw", lw["n2"])]
    sn.append(helper.make_node("SimplifiedLayerNormalization", ["X", "nw"], ["h"], axis=-1, epsilon=1e-5))
    _onnx_add_linear(sn, si, "g", "h", lw["wg"], "gf", "fp32")
    _onnx_add_linear(sn, si, "u", "h", lw["wu"], "uf", "fp32")
    sn.extend([
        helper.make_node("Sigmoid", ["gf"], ["gs"]),
        helper.make_node("Mul", ["gf", "gs"], ["gl"]),
        helper.make_node("Mul", ["gl", "uf"], ["mid"]),
    ])
    _onnx_add_linear(sn, si, "d", "mid", lw["wd"], "do", "fp32")
    sn.append(helper.make_node("Add", ["X", "do"], ["Y"]))
    msw = helper.make_model(
        helper.make_graph(
            sn, "rmsnorm_swiglu",
            [helper.make_tensor_value_info("X", TensorProto.FLOAT, [128, 2048])],
            [helper.make_tensor_value_info("Y", TensorProto.FLOAT, [128, 2048])],
            si,
        ),
        opset_imports=[helper.make_opsetid("", 20)],
    )
    sw_ms, sw_out = _ort_bench_iobind(_ort_make_session(msw, threads), {"X": x_blk}, [("Y", (128, 2048), np.float32)], warmup, iters)
    dump_f32(dump_dir, "ort_rmsnorm_swiglu", sw_out["Y"])

    # 3. 1-layer Transformer block prefill (S=128)
    cos_t, sin_t = build_rope_tables(256, cfg.head_dim, cfg.rope_theta)
    pf_mask = np.where(np.triu(np.ones((128, 128), dtype=bool), 1), -1e9, 0.0).astype(np.float32)[None, None, :, :]
    pn: List[Any] = []
    pi: List[Any] = [
        _onnx_tensor("cos", cos_t[:128][None, None, :, :]),
        _onnx_tensor("sin", sin_t[:128][None, None, :, :]),
        _onnx_tensor("mask", pf_mask),
    ]
    px, pk, pv = _onnx_add_llama_layer(pn, pi, cfg, 0, "X", "", "", "cos", "sin", "mask", 128, 128, lw, "fp32", False)
    mpf = helper.make_model(
        helper.make_graph(
            pn, "xform_prefill",
            [helper.make_tensor_value_info("X", TensorProto.FLOAT, [128, 2048])],
            [helper.make_tensor_value_info(px, TensorProto.FLOAT, [128, 2048]),
             helper.make_tensor_value_info(pk, TensorProto.FLOAT, [1, 8, 128, 64]),
             helper.make_tensor_value_info(pv, TensorProto.FLOAT, [1, 8, 128, 64])],
            pi,
        ),
        opset_imports=[helper.make_opsetid("", 20)],
    )
    pf_ms, pf_out = _ort_bench_iobind(
        _ort_make_session(mpf, threads),
        {"X": x_blk},
        [(px, (128, 2048), np.float32), (pk, (1, 8, 128, 64), np.float32), (pv, (1, 8, 128, 64), np.float32)],
        warmup,
        iters,
    )
    dump_f32(dump_dir, "ort_xform_prefill_s128", pf_out[px])

    # 4. 1-layer Transformer block decode step (B=1, kv_len=128)
    dn: List[Any] = []
    di: List[Any] = [
        _onnx_tensor("cos", cos_t[127:128][None, None, :, :]),
        _onnx_tensor("sin", sin_t[127:128][None, None, :, :]),
        _onnx_tensor("mask", np.zeros((1, 1, 1, 128), dtype=np.float32)),
    ]
    dx, dk, dv = _onnx_add_llama_layer(dn, di, cfg, 0, "X", "K_in", "V_in", "cos", "sin", "mask", 1, 128, lw, "fp32", True)
    k_idx = np.array([[[[0, h_i, 127]] for h_i in range(8)]], dtype=np.int64).reshape(1, 8, 1, 3)
    mdc = helper.make_model(
        helper.make_graph(
            dn, "xform_decode",
            [helper.make_tensor_value_info("X", TensorProto.FLOAT, [1, 2048]),
             helper.make_tensor_value_info("K_in", TensorProto.FLOAT, [1, 8, 128, 64]),
             helper.make_tensor_value_info("V_in", TensorProto.FLOAT, [1, 8, 128, 64]),
             helper.make_tensor_value_info("kv_idx", TensorProto.INT64, [1, 8, 1, 3])],
            [helper.make_tensor_value_info(dx, TensorProto.FLOAT, [1, 2048]),
             helper.make_tensor_value_info(dk, TensorProto.FLOAT, [1, 8, 128, 64]),
             helper.make_tensor_value_info(dv, TensorProto.FLOAT, [1, 8, 128, 64])],
            di,
        ),
        opset_imports=[helper.make_opsetid("", 20)],
    )
    dc_in = {"X": x_blk[127:128], "K_in": pf_out[pk], "V_in": pf_out[pv], "kv_idx": k_idx}
    dc_ms, dc_out = _ort_bench_iobind(
        _ort_make_session(mdc, threads),
        dc_in,
        [(dx, (1, 2048), np.float32), (dk, (1, 8, 128, 64), np.float32), (dv, (1, 8, 128, 64), np.float32)],
        warmup,
        iters,
    )
    dump_f32(dump_dir, "ort_xform_decode_s128", dc_out[dx])
    return {
        "fused_rmsnorm_gelu_block": {"median_ms": float(statistics.median(rg_ms)), "min_ms": float(min(rg_ms))},
        "fused_rmsnorm_swiglu_block": {"fp32_median_ms": float(statistics.median(sw_ms)), "fp32_min_ms": float(min(sw_ms))},
        "xform_block_prefill_s128": {"fp32_median_ms": float(statistics.median(pf_ms)), "fp32_min_ms": float(min(pf_ms))},
        "xform_block_decode_s128": {"fp32_median_ms": float(statistics.median(dc_ms)), "fp32_min_ms": float(min(dc_ms))},
        "cold_compile_time": {"median_ms": float(statistics.median(cold_samples)), "min_ms": float(min(cold_samples))},
    }


def cmd_core_ort(args: argparse.Namespace) -> Dict[str, Any]:
    """Runs the full Core ML suite on ONNX Runtime."""
    import onnxruntime as ort

    g = _ort_bench_core_gemms(args.threads, args.warmup, args.iters, args.dump_dir)
    b = _ort_bench_core_blocks(args.threads, args.warmup, args.iters, args.dump_dir)
    out = {**g, **b}
    return {
        "framework": "onnxruntime",
        "version": ort.__version__,
        "threads": args.threads,
        "peak_rss_bytes": peak_rss_bytes(),
        "workloads": out,
    }


# ---------------------------------------------------------------------------
# JAX (XLA CPU) Core ML Suite
# ---------------------------------------------------------------------------


def _jax_time(fn: Any, args_t: Tuple[Any, ...], warmup: int, iters: int) -> Tuple[List[float], Any]:
    """Times a jax.jit compiled callable with block_until_ready."""
    out = None
    for _ in range(warmup):
        out = fn(*args_t)
        if isinstance(out, tuple):
            out[0].block_until_ready()
        else:
            out.block_until_ready()
    samples: List[float] = []
    for _ in range(iters):
        t0 = time.perf_counter_ns()
        out = fn(*args_t)
        if isinstance(out, tuple):
            out[0].block_until_ready()
        else:
            out.block_until_ready()
        t1 = time.perf_counter_ns()
        samples.append((t1 - t0) / 1e6)
    return samples, out


def _jax_rmsnorm(jnp: Any, x: Any, w: Any, eps: float = 1e-5) -> Any:
    """RMSNorm over the last axis with f32 statistics, cast back to the input dtype, times w."""
    xf = x.astype(jnp.float32)
    rms = jnp.reciprocal(jnp.sqrt(jnp.mean(xf * xf, axis=-1, keepdims=True) + eps))
    return (xf * rms).astype(x.dtype) * w.astype(x.dtype)


def _jax_neox_rope(jnp: Any, x: Any, cos: Any, sin: Any) -> Any:
    """Applies NeoX-style (half-split) rotary position embedding to x."""
    half = x.shape[-1] // 2
    x1, x2 = x[..., :half], x[..., half:]
    rot = jnp.concatenate([-x2, x1], axis=-1)
    return x * cos + rot * sin


def _jax_bench_core_gemms(
    threads: int, warmup: int, iters: int, dump_dir: Optional[str]
) -> Dict[str, Any]:
    """Benchmarks FP32 256x256/8x256x256 and 128x2048x2048 FP32/BF16 GEMMs on JAX."""
    import jax
    import jax.numpy as jnp

    mm = jax.jit(lambda x, y: jnp.matmul(x, y))
    a = jnp.asarray(make_det_f32((256, 256), 0.05, 0.0))
    b = jnp.asarray(make_det_f32((256, 256), 0.05, 0.01))
    s_ms, s_out = _jax_time(mm, (a, b), warmup, iters)
    dump_f32(dump_dir, "jax_gemm_f32_256", np.asarray(s_out))
    ba = jnp.asarray(make_det_f32((8, 256, 256), 0.05, 0.0))
    bb = jnp.asarray(make_det_f32((8, 256, 256), 0.05, 0.01))
    b_ms, b_out = _jax_time(mm, (ba, bb), warmup, iters)
    dump_f32(dump_dir, "jax_bmm_f32_256", np.asarray(b_out))
    x128_np = det_np2d(128, 2048, 42, 900, 0.25)
    w2k_t_np = np.ascontiguousarray(det_np2d(2048, 2048, 42, 901, 1.0 / math.sqrt(2048.0)).T)
    res_l: Dict[str, Any] = {}
    for name, dt in (("fp32", jnp.float32), ("bf16", jnp.bfloat16)):
        xj = jnp.asarray(x128_np, dtype=dt)
        wtj = jnp.asarray(w2k_t_np, dtype=dt)
        ms, out = _jax_time(mm, (xj, wtj), warmup, iters)
        med = float(statistics.median(ms))
        dump_f32(dump_dir, f"jax_gemm128_{name}", np.asarray(out, dtype=np.float32))
        res_l[name] = {"median_ms": med, "min_ms": float(min(ms)), "gflops": safe_div(2.0 * 128 * 2048 * 2048, med * 1e6)}
    s_med, b_med = float(statistics.median(s_ms)), float(statistics.median(b_ms))
    return {
        "gemm_f32_256": {
            "median_ms": s_med,
            "min_ms": float(min(s_ms)),
            "gflops": safe_div(2.0 * 256**3, s_med * 1e6),
            "batch_median_ms": b_med,
            "batch_min_ms": float(min(b_ms)),
            "batch_gflops": safe_div(8.0 * 2.0 * 256**3, b_med * 1e6),
        },
        "gemm_128x2048x2048": res_l,
    }


def _jax_llama_block_step(
    jnp: Any, jax: Any, x: Any, lw: Dict[str, Any], k_cache: Any, v_cache: Any,
    cos: Any, sin: Any, mask: Any, pos: Any, cfg: LlamaConfig, is_decode: bool
) -> Tuple[Any, Any, Any]:
    """Single Llama-3 GQA + NeoX RoPE + SwiGLU block in JAX (pre-transposed weights)."""
    seq_len = x.shape[0]
    h, nkv, dh, d = cfg.n_heads, cfg.n_kv_heads, cfg.head_dim, cfg.d_model
    h1 = _jax_rmsnorm(jnp, x, lw["n1"], cfg.norm_eps)
    q = jnp.matmul(h1, lw["wq"]).reshape(1, seq_len, h, dh).transpose(0, 2, 1, 3)
    k = jnp.matmul(h1, lw["wk"]).reshape(1, seq_len, nkv, dh).transpose(0, 2, 1, 3)
    v = jnp.matmul(h1, lw["wv"]).reshape(1, seq_len, nkv, dh).transpose(0, 2, 1, 3)
    q = _jax_neox_rope(jnp, q, cos, sin)
    k = _jax_neox_rope(jnp, k, cos, sin)
    if is_decode:
        k_use = jax.lax.dynamic_update_slice(k_cache, k, (0, 0, pos, 0))
        v_use = jax.lax.dynamic_update_slice(v_cache, v, (0, 0, pos, 0))
    else:
        k_use, v_use = k, v
    gqa = h // nkv
    k_att = jnp.repeat(k_use, gqa, axis=1) if gqa > 1 else k_use
    v_att = jnp.repeat(v_use, gqa, axis=1) if gqa > 1 else v_use
    sc = jnp.matmul(q.astype(jnp.float32), k_att.astype(jnp.float32).transpose(0, 1, 3, 2))
    sc = sc * np.float32(1.0 / math.sqrt(dh)) + mask
    pr = jax.nn.softmax(sc, axis=-1).astype(x.dtype)
    av = jnp.matmul(pr, v_att).transpose(0, 2, 1, 3).reshape(seq_len, d)
    x1 = x + jnp.matmul(av, lw["wo"])
    h2 = _jax_rmsnorm(jnp, x1, lw["n2"], cfg.norm_eps)
    mlp = jnp.matmul(jax.nn.silu(jnp.matmul(h2, lw["wg"])) * jnp.matmul(h2, lw["wu"]), lw["wd"])
    return x1 + mlp, k_use, v_use


def _jax_bench_core_blocks(
    warmup: int, iters: int, dump_dir: Optional[str]
) -> Dict[str, Any]:
    """Benchmarks RMSNorm+GELU, RMSNorm+SwiGLU, 1-layer prefill/decode, and cold compile on JAX."""
    import jax
    import jax.numpy as jnp

    def rg_fn(x: Any, w: Any, b: Any, res: Any) -> Any:
        """The 13-op RMSNorm + GELU block, op for op as the Alien-ML and ORT arms."""
        h0 = _jax_rmsnorm(jnp, x, w, 1e-5)
        t1 = h0 + b
        t2 = jax.nn.gelu(t1, approximate=False)
        t3 = t2 + res
        t4 = t3 * x
        t5 = t4 + b
        t6 = jax.nn.silu(t5)
        t7 = t6 + t3
        t8 = jnp.tanh(t7)
        t9 = t8 * t2
        t10 = t9 + res
        t11 = jax.nn.relu(t10)
        return t11 + x

    rx = jnp.asarray(make_det_f32((64, 256), 0.1, 0.05))
    rw = jnp.asarray(make_det_f32((256,), 0.05, 1.0))
    rb = jnp.asarray(make_det_f32((256,), 0.05, 0.0))
    rr = jnp.asarray(make_det_f32((64, 256), 0.1, -0.05))
    cold_ms: List[float] = []
    for _ in range(iters):
        jax.clear_caches()
        t0 = time.perf_counter_ns()
        _ = jax.jit(rg_fn).lower(rx, rw, rb, rr).compile()
        t1 = time.perf_counter_ns()
        cold_ms.append((t1 - t0) / 1e6)
    rg_jit = jax.jit(rg_fn)
    rg_ms, rg_out = _jax_time(rg_jit, (rx, rw, rb, rr), warmup, iters)
    dump_f32(dump_dir, "jax_rmsnorm_gelu", np.asarray(rg_out))

    cfg = PRESETS["blk1b"]
    lw_np = gen_llama_layer_f32(cfg, 0, 42)
    x_np = det_np2d(128, 2048, 42, 910, 0.25)
    cos_t, sin_t = build_rope_tables(256, cfg.head_dim, cfg.rope_theta)
    pf_mask = jnp.asarray(np.where(np.triu(np.ones((128, 128), dtype=bool), 1), -1e9, 0.0).astype(np.float32)[None, None, :, :])
    dc_mask = jnp.zeros((1, 1, 1, 128), dtype=jnp.float32)

    sw_res: Dict[str, Any] = {}
    pf_res: Dict[str, Any] = {}
    dc_res: Dict[str, Any] = {}
    for name, dt in (("fp32", jnp.float32), ("bf16", jnp.bfloat16)):
        lw = {
            k: jnp.asarray(np.ascontiguousarray(v.T) if v.ndim == 2 else v, dtype=dt)
            for k, v in lw_np.items()
        }
        xj = jnp.asarray(x_np, dtype=dt)
        sw_fn = jax.jit(lambda x, n2, wg, wu, wd: x + jnp.matmul(jax.nn.silu(jnp.matmul(_jax_rmsnorm(jnp, x, n2, 1e-5), wg)) * jnp.matmul(_jax_rmsnorm(jnp, x, n2, 1e-5), wu), wd))
        sms, sout = _jax_time(sw_fn, (xj, lw["n2"], lw["wg"], lw["wu"], lw["wd"]), warmup, iters)
        dump_f32(dump_dir, f"jax_rmsnorm_swiglu_{name}", np.asarray(sout, dtype=np.float32))
        sw_res[f"{name}_median_ms"] = float(statistics.median(sms))
        sw_res[f"{name}_min_ms"] = float(min(sms))

        c_pf = jnp.asarray(cos_t[:128][None, None, :, :], dtype=dt)
        s_pf = jnp.asarray(sin_t[:128][None, None, :, :], dtype=dt)
        pf_fn = jax.jit(lambda x: _jax_llama_block_step(jnp, jax, x, lw, None, None, c_pf, s_pf, pf_mask, 0, cfg, False))
        pms, pout = _jax_time(pf_fn, (xj,), warmup, iters)
        dump_f32(dump_dir, f"jax_xform_prefill_s128_{name}", np.asarray(pout[0], dtype=np.float32))
        pf_res[f"{name}_median_ms"] = float(statistics.median(pms))
        pf_res[f"{name}_min_ms"] = float(min(pms))

        c_dc = jnp.asarray(cos_t[127:128][None, None, :, :], dtype=dt)
        s_dc = jnp.asarray(sin_t[127:128][None, None, :, :], dtype=dt)
        dc_fn = jax.jit(lambda x, kc, vc: _jax_llama_block_step(jnp, jax, x, lw, kc, vc, c_dc, s_dc, dc_mask, 127, cfg, True))
        dms, dout = _jax_time(dc_fn, (xj[127:128], pout[1], pout[2]), warmup, iters)
        dump_f32(dump_dir, f"jax_xform_decode_s128_{name}", np.asarray(dout[0], dtype=np.float32))
        dc_res[f"{name}_median_ms"] = float(statistics.median(dms))
        dc_res[f"{name}_min_ms"] = float(min(dms))

    return {
        "fused_rmsnorm_gelu_block": {"median_ms": float(statistics.median(rg_ms)), "min_ms": float(min(rg_ms))},
        "fused_rmsnorm_swiglu_block": sw_res,
        "xform_block_prefill_s128": pf_res,
        "xform_block_decode_s128": dc_res,
        "cold_compile_time": {"median_ms": float(statistics.median(cold_ms)), "min_ms": float(min(cold_ms))},
    }


def cmd_core_jax(args: argparse.Namespace) -> Dict[str, Any]:
    """Runs the full Core ML suite on JAX (XLA CPU)."""
    import jax

    g = _jax_bench_core_gemms(args.threads, args.warmup, args.iters, args.dump_dir)
    b = _jax_bench_core_blocks(args.warmup, args.iters, args.dump_dir)
    return {
        "framework": "jax",
        "version": jax.__version__,
        "threads": args.threads,
        "peak_rss_bytes": peak_rss_bytes(),
        "workloads": {**g, **b},
    }


# ---------------------------------------------------------------------------
# Full Llama-3 LLM Inference: ONNX Runtime (FP32 / INT8 / Q4 MatMulNBits)
# ---------------------------------------------------------------------------


def _build_ort_llama_graph(
    cfg: LlamaConfig,
    dtype: str,
    seq_len: int,
    max_ctx: int,
    seed: int,
    is_decode: bool,
    out_onnx: str,
) -> None:
    """Builds and saves an ONNX Llama-3 prefill or decode graph with external data."""
    import onnx
    from onnx import TensorProto, helper

    emb = det_np2d(cfg.vocab_size, cfg.d_model, seed, 0, 1.0 / math.sqrt(cfg.d_model))
    fnorm = det_norm_weight(cfg.d_model, seed, 1, -1.0)
    nodes: List[Any] = []
    inits: List[Any] = [
        _onnx_tensor("emb_w", emb),
        _onnx_tensor("fnorm_w", fnorm),
    ]
    g_ins = [
        helper.make_tensor_value_info("tok_ids", TensorProto.INT64, [seq_len]),
        helper.make_tensor_value_info("cos", TensorProto.FLOAT, [1, 1, seq_len, cfg.head_dim]),
        helper.make_tensor_value_info("sin", TensorProto.FLOAT, [1, 1, seq_len, cfg.head_dim]),
        helper.make_tensor_value_info("mask", TensorProto.FLOAT, [1, 1, seq_len, max_ctx if is_decode else seq_len]),
    ]
    if is_decode:
        g_ins.append(helper.make_tensor_value_info("kv_idx", TensorProto.INT64, [1, cfg.n_kv_heads, 1, 3]))
    nodes.append(helper.make_node("Gather", ["emb_w", "tok_ids"], ["x0"], axis=0))
    cur = "x0"
    g_outs: List[Any] = []
    kv_len = max_ctx if is_decode else seq_len
    for li in range(cfg.n_layers):
        lw = gen_llama_layer_f32(cfg, li, seed)
        ki, vi = f"k_in_{li}", f"v_in_{li}"
        if is_decode:
            g_ins.append(helper.make_tensor_value_info(ki, TensorProto.FLOAT, [1, cfg.n_kv_heads, max_ctx, cfg.head_dim]))
            g_ins.append(helper.make_tensor_value_info(vi, TensorProto.FLOAT, [1, cfg.n_kv_heads, max_ctx, cfg.head_dim]))
        cur, ko, vo = _onnx_add_llama_layer(
            nodes, inits, cfg, li, cur, ki, vi, "cos", "sin", "mask",
            seq_len, kv_len, lw, dtype, is_decode,
        )
        g_outs.append(helper.make_tensor_value_info(ko, TensorProto.FLOAT, [1, cfg.n_kv_heads, kv_len, cfg.head_dim]))
        g_outs.append(helper.make_tensor_value_info(vo, TensorProto.FLOAT, [1, cfg.n_kv_heads, kv_len, cfg.head_dim]))
    # Slice last token row for lm_head
    inits.extend([
        _onnx_tensor("last_s", np.array([seq_len - 1], dtype=np.int64)),
        _onnx_tensor("last_e", np.array([seq_len], dtype=np.int64)),
        _onnx_tensor("last_ax", np.array([0], dtype=np.int64)),
    ])
    nodes.append(helper.make_node("Slice", [cur, "last_s", "last_e", "last_ax"], ["h_last"]))
    nodes.append(helper.make_node("SimplifiedLayerNormalization", ["h_last", "fnorm_w"], ["h_norm"], axis=-1, epsilon=cfg.norm_eps))
    # Tied lm_head uses fp32/int8/q4 matching dtype (fp32 for head on fp32/int8/q4 or matched)
    _onnx_add_linear(nodes, inits, "lm_head", "h_norm", emb, "logits", dtype)
    g_outs.insert(0, helper.make_tensor_value_info("logits", TensorProto.FLOAT, [1, cfg.vocab_size]))
    ops = [helper.make_opsetid("", 20)]
    if dtype == "q4":
        ops.append(helper.make_opsetid("com.microsoft", 1))
    model = helper.make_model(helper.make_graph(nodes, f"llama_{cfg.name}_{dtype}", g_ins, g_outs, inits), opset_imports=ops)
    data_name = os.path.basename(out_onnx) + ".data"
    data_path = os.path.join(os.path.dirname(out_onnx), data_name)
    if os.path.exists(data_path):
        os.remove(data_path)
    onnx.save_model(
        model,
        out_onnx,
        save_as_external_data=True,
        all_tensors_to_one_file=True,
        location=data_name,
        size_threshold=1024,
    )


def _ort_bind_out(iob: Any, name: str, arr: np.ndarray) -> None:
    """Binds a pre-allocated contiguous float32 CPU array as an io_binding output (zero copy)."""
    iob.bind_output(name, "cpu", 0, np.float32, list(arr.shape), arr.ctypes.data)


def _ort_prefill_iobind(
    pf_sess: Any, cfg: LlamaConfig, prompt_ids: np.ndarray, cos_t: np.ndarray, sin_t: np.ndarray,
) -> Tuple[float, np.ndarray, List[np.ndarray]]:
    """Runs one timed ORT prefill on io_binding with pre-allocated logits and per-layer K/V outputs.

    Returns (ms, logits [vocab], [k_0, v_0, k_1, v_1, ...] each [1, n_kv, plen, head_dim])."""
    plen = int(prompt_ids.shape[0])
    ins = {
        "tok_ids": np.ascontiguousarray(prompt_ids, dtype=np.int64),
        "cos": np.ascontiguousarray(cos_t[:plen][None, None, :, :], dtype=np.float32),
        "sin": np.ascontiguousarray(sin_t[:plen][None, None, :, :], dtype=np.float32),
        "mask": np.where(np.triu(np.ones((plen, plen), dtype=bool), 1), -1e9, 0.0).astype(np.float32)[None, None, :, :],
    }
    iob = pf_sess.io_binding()
    for name, arr in ins.items():
        iob.bind_cpu_input(name, arr)
    logits = np.empty((1, cfg.vocab_size), dtype=np.float32)
    _ort_bind_out(iob, "logits", logits)
    kv = [np.empty((1, cfg.n_kv_heads, plen, cfg.head_dim), dtype=np.float32) for _ in range(2 * cfg.n_layers)]
    out_names = [o.name for o in pf_sess.get_outputs()]
    for i, arr in enumerate(kv):
        _ort_bind_out(iob, out_names[1 + i], arr)
    t0 = time.perf_counter_ns()
    pf_sess.run_with_iobinding(iob)
    t1 = time.perf_counter_ns()
    return (t1 - t0) / 1e6, logits.reshape(-1), kv


def _ort_run_llm_once(
    pf_sess: Any,
    dc_sess: Any,
    cfg: LlamaConfig,
    prompt_ids: np.ndarray,
    cos_t: np.ndarray,
    sin_t: np.ndarray,
    max_ctx: int,
    gen: int,
) -> Tuple[float, float, np.ndarray, List[int]]:
    """Runs one ORT prefill (S=plen) + greedy decode (gen steps), both on io_binding.

    Decode keeps pre-allocated ping-pong static KV caches [1, n_kv, max_ctx, head_dim] per layer and
    two fully bound IOBindings (set A -> set B through the graph's ScatterND, and B -> A), so a step
    allocates, copies and binds nothing: the token, RoPE row, mask and scatter index are zero-copy
    OrtValues over persistent arrays that each step updates in place."""
    import onnxruntime as ort

    plen = int(prompt_ids.shape[0])
    pf_ms, first_logits, pf_kv = _ort_prefill_iobind(pf_sess, cfg, prompt_ids, cos_t, sin_t)
    tok = int(np.argmax(first_logits))
    gen_ids = [tok]
    shape = (1, cfg.n_kv_heads, max_ctx, cfg.head_dim)
    sets = [[np.zeros(shape, dtype=np.float32) for _ in range(2 * cfg.n_layers)] for _ in range(2)]
    for i, src in enumerate(pf_kv):
        sets[0][i][:, :, :plen, :] = src
    tok_a = np.zeros((1,), dtype=np.int64)
    cos_a = np.zeros((1, 1, 1, cfg.head_dim), dtype=np.float32)
    sin_a = np.zeros((1, 1, 1, cfg.head_dim), dtype=np.float32)
    kv_idx = np.zeros((1, cfg.n_kv_heads, 1, 3), dtype=np.int64)
    kv_idx[0, :, 0, 1] = np.arange(cfg.n_kv_heads)
    dc_mask = np.full((1, 1, 1, max_ctx), -1e9, dtype=np.float32)
    dc_mask[0, 0, 0, :plen] = 0.0
    logits = np.empty((1, cfg.vocab_size), dtype=np.float32)
    small = {"tok_ids": tok_a, "cos": cos_a, "sin": sin_a, "mask": dc_mask, "kv_idx": kv_idx}
    small_ov = {k: ort.OrtValue.ortvalue_from_numpy(v, "cpu", 0) for k, v in small.items()}
    kv_ov = [[ort.OrtValue.ortvalue_from_numpy(a, "cpu", 0) for a in kv] for kv in sets]
    out_names = [o.name for o in dc_sess.get_outputs()]
    iobs = []
    for src, dst in ((kv_ov[0], kv_ov[1]), (kv_ov[1], kv_ov[0])):
        iob = dc_sess.io_binding()
        for name, ov in small_ov.items():
            iob.bind_ortvalue_input(name, ov)
        for li in range(cfg.n_layers):
            iob.bind_ortvalue_input(f"k_in_{li}", src[2 * li])
            iob.bind_ortvalue_input(f"v_in_{li}", src[2 * li + 1])
            iob.bind_ortvalue_output(out_names[1 + 2 * li], dst[2 * li])
            iob.bind_ortvalue_output(out_names[2 + 2 * li], dst[2 * li + 1])
        _ort_bind_out(iob, "logits", logits)
        iobs.append(iob)
    t2 = time.perf_counter_ns()
    for step in range(gen - 1):
        pos = plen + step
        tok_a[0] = tok
        cos_a[0, 0, 0, :] = cos_t[pos]
        sin_a[0, 0, 0, :] = sin_t[pos]
        kv_idx[0, :, 0, 2] = pos
        dc_mask[0, 0, 0, pos] = 0.0
        dc_sess.run_with_iobinding(iobs[step % 2])
        tok = int(np.argmax(logits.reshape(-1)))
        gen_ids.append(tok)
    t3 = time.perf_counter_ns()
    return pf_ms, (t3 - t2) / 1e6, first_logits, gen_ids


def cmd_llm_ort(args: argparse.Namespace) -> Dict[str, Any]:
    """Benchmarks full Llama-3 prefill + decode on ONNX Runtime."""
    import onnxruntime as ort

    cfg = PRESETS[args.preset]
    plen, gen = args.prompt_len, args.gen
    max_ctx = plen + gen + 8
    os.makedirs(args.work_dir, exist_ok=True)
    pf_onnx = os.path.join(args.work_dir, f"ort_{args.preset}_{args.dtype}_pf{plen}.onnx")
    dc_onnx = os.path.join(args.work_dir, f"ort_{args.preset}_{args.dtype}_dc{max_ctx}.onnx")
    if args.force or not os.path.exists(pf_onnx):
        _build_ort_llama_graph(cfg, args.dtype, plen, max_ctx, args.seed, False, pf_onnx)
    if args.force or not os.path.exists(dc_onnx):
        _build_ort_llama_graph(cfg, args.dtype, 1, max_ctx, args.seed, True, dc_onnx)
    pf_sess = _ort_make_session(pf_onnx, args.threads)
    dc_sess = _ort_make_session(dc_onnx, args.threads)
    prompt_ids = np.array(make_prompt_tokens(plen, cfg.vocab_size, 1), dtype=np.int64)
    cos_t, sin_t = build_rope_tables(max_ctx + 8, cfg.head_dim, cfg.rope_theta)
    # Warmup
    _, _, first_logits, gen_ids = _ort_run_llm_once(pf_sess, dc_sess, cfg, prompt_ids, cos_t, sin_t, max_ctx, gen)
    if args.dump_logits:
        np.ascontiguousarray(first_logits, dtype=np.float32).tofile(args.dump_logits)
    pf_ms_list: List[float] = []
    dc_ms_list: List[float] = []
    for _ in range(args.reps):
        p_ms, d_ms, _, _ = _ort_run_llm_once(pf_sess, dc_sess, cfg, prompt_ids, cos_t, sin_t, max_ctx, gen)
        pf_ms_list.append(p_ms)
        dc_ms_list.append(d_ms)
    pf_med = float(statistics.median(pf_ms_list))
    dc_med = float(statistics.median(dc_ms_list))
    tpot_ms = safe_div(dc_med, float(max(gen - 1, 1)))
    return {
        "framework": "onnxruntime",
        "version": ort.__version__,
        "preset": args.preset,
        "model": cfg.name,
        "dtype": args.dtype,
        "threads": args.threads,
        "prompt_len": plen,
        "gen": gen,
        "prefill_ttft_ms": pf_med,
        "prefill_tok_per_sec": safe_div(float(plen) * 1000.0, pf_med),
        "decode_tpot_ms": tpot_ms,
        "decode_tok_per_sec": safe_div(1000.0, tpot_ms),
        "gen_ids_prefix": gen_ids[:8],
        "peak_rss_bytes": peak_rss_bytes(),
    }


# ---------------------------------------------------------------------------
# Full Llama-3 LLM Inference: JAX (XLA CPU jax.jit + lax.fori_loop decode)
# ---------------------------------------------------------------------------


def _jax_build_llama_params(cfg: LlamaConfig, dt: Any, seed: int) -> Dict[str, Any]:
    """Stacks all pre-transposed Llama-3 layer weights for jax.lax.scan / fori_loop."""
    import jax.numpy as jnp

    emb_np = det_np2d(cfg.vocab_size, cfg.d_model, seed, 0, 1.0 / math.sqrt(cfg.d_model))
    emb = jnp.asarray(emb_np, dtype=dt)
    emb_t = jnp.asarray(np.ascontiguousarray(emb_np.T), dtype=dt)
    fnorm = jnp.asarray(det_norm_weight(cfg.d_model, seed, 1, -1.0), dtype=dt)
    keys = ("n1", "n2", "wq", "wk", "wv", "wo", "wg", "wu", "wd")
    per_layer = [gen_llama_layer_f32(cfg, li, seed) for li in range(cfg.n_layers)]
    stacked = {
        k: jnp.stack(
            [
                jnp.asarray(np.ascontiguousarray(lw[k].T) if lw[k].ndim == 2 else lw[k], dtype=dt)
                for lw in per_layer
            ],
            axis=0,
        )
        for k in keys
    }
    return {"emb": emb, "emb_t": emb_t, "fnorm": fnorm, "layers": stacked}


def _jax_make_llama_fns(cfg: LlamaConfig, dt: Any, max_ctx: int) -> Tuple[Any, Any]:
    """Returns compiled (prefill_fn, decode_loop_fn) using jax.lax.scan + fori_loop."""
    import jax
    import jax.numpy as jnp

    h, nkv, dh, d = cfg.n_heads, cfg.n_kv_heads, cfg.head_dim, cfg.d_model
    gqa = h // nkv
    inv_sd = np.float32(1.0 / math.sqrt(dh))

    def layer_body(carry: Any, lw: Dict[str, Any], cos: Any, sin: Any, mask: Any, pos: Any, is_dec: bool) -> Any:
        """One Llama-3 decoder layer (GQA attention + SwiGLU MLP); returns the new hidden state and K/V."""
        x = carry
        seq_len = x.shape[0]
        h1 = _jax_rmsnorm(jnp, x, lw["n1"], cfg.norm_eps)
        q = jnp.matmul(h1, lw["wq"]).reshape(1, seq_len, h, dh).transpose(0, 2, 1, 3)
        k = jnp.matmul(h1, lw["wk"]).reshape(1, seq_len, nkv, dh).transpose(0, 2, 1, 3)
        v = jnp.matmul(h1, lw["wv"]).reshape(1, seq_len, nkv, dh).transpose(0, 2, 1, 3)
        q = _jax_neox_rope(jnp, q, cos, sin)
        k = _jax_neox_rope(jnp, k, cos, sin)
        if is_dec:
            k_use = jax.lax.dynamic_update_slice(lw["kc"], k, (0, 0, pos, 0))
            v_use = jax.lax.dynamic_update_slice(lw["vc"], v, (0, 0, pos, 0))
        else:
            k_use, v_use = k, v
        k_att = jnp.repeat(k_use, gqa, axis=1) if gqa > 1 else k_use
        v_att = jnp.repeat(v_use, gqa, axis=1) if gqa > 1 else v_use
        sc = jnp.matmul(q.astype(jnp.float32), k_att.astype(jnp.float32).transpose(0, 1, 3, 2)) * inv_sd + mask
        pr = jax.nn.softmax(sc, axis=-1).astype(dt)
        av = jnp.matmul(pr, v_att).transpose(0, 2, 1, 3).reshape(seq_len, d)
        x1 = x + jnp.matmul(av, lw["wo"])
        h2 = _jax_rmsnorm(jnp, x1, lw["n2"], cfg.norm_eps)
        mlp = jnp.matmul(jax.nn.silu(jnp.matmul(h2, lw["wg"])) * jnp.matmul(h2, lw["wu"]), lw["wd"])
        return x1 + mlp, (k_use, v_use)

    @jax.jit
    def prefill_fn(params: Dict[str, Any], tok_ids: Any, cos: Any, sin: Any, mask: Any) -> Any:
        """Full-prompt forward over all layers (lax.scan); returns last-row logits and per-layer K/V."""
        x0 = params["emb"][tok_ids]
        x_end, (ks, vs) = jax.lax.scan(
            lambda c, lw: layer_body(c, lw, cos, sin, mask, 0, False), x0, params["layers"]
        )
        hn = _jax_rmsnorm(jnp, x_end[-1:], params["fnorm"], cfg.norm_eps)
        logits = jnp.matmul(hn, params["emb_t"]).astype(jnp.float32)[0]
        pad_len = max_ctx - tok_ids.shape[0]
        k_pad = jnp.pad(ks, ((0, 0), (0, 0), (0, 0), (0, pad_len), (0, 0)))
        v_pad = jnp.pad(vs, ((0, 0), (0, 0), (0, 0), (0, pad_len), (0, 0)))
        return logits, k_pad, v_pad

    def decode_loop_raw(
        params: Dict[str, Any], first_tok: Any, k_pad: Any, v_pad: Any,
        cos_all: Any, sin_all: Any, start_pos: int, n_steps: int
    ) -> Any:
        """Greedy decode of n_steps tokens from first_tok on padded static K/V caches (lax.fori_loop)."""
        pos_idx = jnp.arange(max_ctx, dtype=jnp.int32)[None, None, None, :]

        def step_fn(i: Any, state: Any) -> Any:
            """One greedy decode step: embeds the token, runs every layer on the static cache, argmaxes."""
            tok, kc, vc, gen_arr = state
            pos = start_pos + i
            x0 = params["emb"][tok[None]]
            c_i = jax.lax.dynamic_slice(cos_all, (pos, 0), (1, dh))[None, None, :, :]
            s_i = jax.lax.dynamic_slice(sin_all, (pos, 0), (1, dh))[None, None, :, :]
            mask = jnp.where(pos_idx <= pos, np.float32(0.0), np.float32(-1e9))
            lw_in = {**params["layers"], "kc": kc, "vc": vc}
            x_end, (kc2, vc2) = jax.lax.scan(
                lambda c, lw: layer_body(c, lw, c_i, s_i, mask, pos, True), x0, lw_in
            )
            hn = _jax_rmsnorm(jnp, x_end, params["fnorm"], cfg.norm_eps)
            logits = jnp.matmul(hn, params["emb_t"]).astype(jnp.float32)[0]
            nxt = jnp.argmax(logits).astype(jnp.int32)
            gen_arr = gen_arr.at[i].set(nxt)
            return (nxt, kc2, vc2, gen_arr)

        init_gen = jnp.zeros((n_steps,), dtype=jnp.int32)
        _, _, _, gen_out = jax.lax.fori_loop(0, n_steps, step_fn, (first_tok, k_pad, v_pad, init_gen))
        return gen_out

    decode_loop_fn = jax.jit(decode_loop_raw, static_argnums=(7,))
    return prefill_fn, decode_loop_fn


def cmd_llm_jax(args: argparse.Namespace) -> Dict[str, Any]:
    """Benchmarks full Llama-3 prefill + decode on JAX (XLA CPU)."""
    import jax
    import jax.numpy as jnp

    cfg = PRESETS[args.preset]
    dt = jnp.bfloat16 if args.dtype == "bf16" else jnp.float32
    plen, gen = args.prompt_len, args.gen
    max_ctx = plen + gen + 8
    params = _jax_build_llama_params(cfg, dt, args.seed)
    pf_fn, dc_fn = _jax_make_llama_fns(cfg, dt, max_ctx)
    prompt_ids = jnp.asarray(make_prompt_tokens(plen, cfg.vocab_size, 1), dtype=jnp.int32)
    cos_t, sin_t = build_rope_tables(max_ctx + 8, cfg.head_dim, cfg.rope_theta)
    cos_pf = jnp.asarray(cos_t[:plen][None, None, :, :], dtype=dt)
    sin_pf = jnp.asarray(sin_t[:plen][None, None, :, :], dtype=dt)
    cos_all = jnp.asarray(cos_t, dtype=dt)
    sin_all = jnp.asarray(sin_t, dtype=dt)
    pf_mask = jnp.asarray(np.where(np.triu(np.ones((plen, plen), dtype=bool), 1), -1e9, 0.0).astype(np.float32)[None, None, :, :])
    # Warmup (includes XLA compilation)
    logits, kc, vc = pf_fn(params, prompt_ids, cos_pf, sin_pf, pf_mask)
    logits.block_until_ready()
    first_tok = jnp.argmax(logits).astype(jnp.int32)
    g_out = dc_fn(params, first_tok, kc, vc, cos_all, sin_all, plen, max(gen - 1, 1))
    g_out.block_until_ready()
    if args.dump_logits:
        np.ascontiguousarray(np.asarray(logits, dtype=np.float32)).tofile(args.dump_logits)
    pf_ms_list: List[float] = []
    dc_ms_list: List[float] = []
    for _ in range(args.reps):
        t0 = time.perf_counter_ns()
        lg, kc_r, vc_r = pf_fn(params, prompt_ids, cos_pf, sin_pf, pf_mask)
        lg.block_until_ready()
        t1 = time.perf_counter_ns()
        ft = jnp.argmax(lg).astype(jnp.int32)
        t2 = time.perf_counter_ns()
        go = dc_fn(params, ft, kc_r, vc_r, cos_all, sin_all, plen, max(gen - 1, 1))
        go.block_until_ready()
        t3 = time.perf_counter_ns()
        pf_ms_list.append((t1 - t0) / 1e6)
        dc_ms_list.append((t3 - t2) / 1e6)
    pf_med = float(statistics.median(pf_ms_list))
    dc_med = float(statistics.median(dc_ms_list))
    tpot_ms = safe_div(dc_med, float(max(gen - 1, 1)))
    gen_ids = [int(first_tok)] + [int(x) for x in np.asarray(g_out)[:7]]
    return {
        "framework": "jax",
        "version": jax.__version__,
        "preset": args.preset,
        "model": cfg.name,
        "dtype": args.dtype,
        "threads": args.threads,
        "prompt_len": plen,
        "gen": gen,
        "prefill_ttft_ms": pf_med,
        "prefill_tok_per_sec": safe_div(float(plen) * 1000.0, pf_med),
        "decode_tpot_ms": tpot_ms,
        "decode_tok_per_sec": safe_div(1000.0, tpot_ms),
        "gen_ids_prefix": gen_ids,
        "peak_rss_bytes": peak_rss_bytes(),
    }


# ---------------------------------------------------------------------------
# Upstream llama.cpp (llama-bench + greedy parity helper)
# ---------------------------------------------------------------------------


def cmd_llm_llamacpp(args: argparse.Namespace) -> Dict[str, Any]:
    """Runs upstream llama-bench on an identical GGUF model."""
    cmd: List[str] = []
    if args.cpus and os.path.exists("/usr/bin/taskset"):
        cmd.extend(["/usr/bin/taskset", "-c", args.cpus])
    cmd.extend([
        args.llama_bench,
        "-m", args.gguf,
        "-t", str(args.threads),
        "-p", str(args.prompt_len),
        "-n", str(args.gen),
        "-r", str(args.reps),
        "-o", "json",
    ])
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0:
        raise RuntimeError(f"llama-bench failed ({proc.returncode}): {proc.stderr}")
    rows = json.loads(proc.stdout)
    pp_ts = 0.0
    tg_ts = 0.0
    pp_samples: List[float] = []
    tg_samples: List[float] = []
    build_commit = ""
    for row in rows:
        build_commit = str(row.get("build_commit", build_commit))
        np_val = int(row.get("n_prompt", 0))
        ng_val = int(row.get("n_gen", 0))
        samples_ns = row.get("samples_ns", [])
        if np_val > 0 and ng_val == 0:
            if samples_ns:
                pp_samples = [float(np_val) * 1e9 / float(ns) for ns in samples_ns if ns > 0]
                pp_ts = float(statistics.median(pp_samples))
            else:
                pp_ts = float(row.get("avg_ts", 0.0))
        elif ng_val > 0 and np_val == 0:
            if samples_ns:
                tg_samples = [float(ng_val) * 1e9 / float(ns) for ns in samples_ns if ns > 0]
                tg_ts = float(statistics.median(tg_samples))
            else:
                tg_ts = float(row.get("avg_ts", 0.0))
    return {
        "framework": "llama.cpp",
        "build_commit": build_commit,
        "gguf": os.path.basename(args.gguf),
        "threads": args.threads,
        "prompt_len": args.prompt_len,
        "gen": args.gen,
        "prefill_tok_per_sec": pp_ts,
        "prefill_ttft_ms": safe_div(float(args.prompt_len) * 1000.0, pp_ts),
        "decode_tok_per_sec": tg_ts,
        "decode_tpot_ms": safe_div(1000.0, tg_ts),
        "pp_samples_tok_s": pp_samples,
        "tg_samples_tok_s": tg_samples,
    }


# ---------------------------------------------------------------------------
# End-to-end sweep driver and results aggregation (results_cpu_oss_frameworks.json)
# ---------------------------------------------------------------------------

SCORE_THRESHOLD_PCT = 3.0
ALN_LLM_PRECS = ("bf16", "q8_0", "q4_0")
ISA_FEATURES = ("avx512f", "avx512dq", "avx512bw", "avx512vl", "avx512_vnni", "avx512_bf16")

# Core ML scorecard rows: (workload, alien key path, precision, [(opponent, opponent key path)]).
# Every row compares median_ms (lower is better) at one thread count.
CORE_CELLS: List[Tuple[str, Tuple[str, ...], str, List[Tuple[str, Tuple[str, ...]]]]] = [
    ("gemm_f32_256_single", ("gemm_f32_256", "median_ms"), "fp32",
     [("onnxruntime", ("gemm_f32_256", "median_ms")), ("jax", ("gemm_f32_256", "median_ms"))]),
    ("gemm_f32_256_batch8", ("gemm_f32_256", "batch_median_ms"), "fp32",
     [("onnxruntime", ("gemm_f32_256", "batch_median_ms")), ("jax", ("gemm_f32_256", "batch_median_ms"))]),
    ("gemm_128x2048x2048", ("gemm_128x2048x2048", "fp32", "median_ms"), "fp32",
     [("onnxruntime", ("gemm_128x2048x2048", "fp32", "median_ms")), ("jax", ("gemm_128x2048x2048", "fp32", "median_ms"))]),
    ("gemm_128x2048x2048", ("gemm_128x2048x2048", "bf16", "median_ms"), "bf16",
     [("jax", ("gemm_128x2048x2048", "bf16", "median_ms"))]),
    ("gemm_128x2048x2048", ("gemm_128x2048x2048", "q8_vnni", "median_ms"), "int8_dyn",
     [("onnxruntime", ("gemm_128x2048x2048", "int8", "median_ms"))]),
    ("gemm_128x2048x2048", ("gemm_128x2048x2048", "q8_vnni", "median_ms"), "int8_static",
     [("onnxruntime", ("gemm_128x2048x2048", "qlinear_int8", "median_ms"))]),
    ("gemm_128x2048x2048", ("gemm_128x2048x2048", "q4_g32", "median_ms"), "q4",
     [("onnxruntime", ("gemm_128x2048x2048", "q4", "median_ms"))]),
    ("fused_rmsnorm_gelu_13op", ("fused_rmsnorm_gelu_block", "median_ms"), "fp32",
     [("onnxruntime", ("fused_rmsnorm_gelu_block", "median_ms")), ("jax", ("fused_rmsnorm_gelu_block", "median_ms"))]),
    ("fused_rmsnorm_swiglu", ("fused_rmsnorm_swiglu_block", "fp32_median_ms"), "fp32",
     [("onnxruntime", ("fused_rmsnorm_swiglu_block", "fp32_median_ms")), ("jax", ("fused_rmsnorm_swiglu_block", "fp32_median_ms"))]),
    ("fused_rmsnorm_swiglu", ("fused_rmsnorm_swiglu_block", "bf16_median_ms"), "bf16",
     [("jax", ("fused_rmsnorm_swiglu_block", "bf16_median_ms"))]),
    ("xform_block_prefill_s128", ("xform_block_prefill_s128", "fp32_median_ms"), "fp32",
     [("onnxruntime", ("xform_block_prefill_s128", "fp32_median_ms")), ("jax", ("xform_block_prefill_s128", "fp32_median_ms"))]),
    ("xform_block_prefill_s128", ("xform_block_prefill_s128", "bf16_median_ms"), "bf16",
     [("jax", ("xform_block_prefill_s128", "bf16_median_ms"))]),
    ("xform_block_decode_s128", ("xform_block_decode_s128", "fp32_median_ms"), "fp32",
     [("onnxruntime", ("xform_block_decode_s128", "fp32_median_ms")), ("jax", ("xform_block_decode_s128", "fp32_median_ms"))]),
    ("xform_block_decode_s128", ("xform_block_decode_s128", "bf16_median_ms"), "bf16",
     [("jax", ("xform_block_decode_s128", "bf16_median_ms"))]),
    ("cold_compile_time", ("cold_compile_time", "median_ms"), "fp32",
     [("onnxruntime", ("cold_compile_time", "median_ms")), ("jax", ("cold_compile_time", "median_ms"))]),
]

# LLM scorecard rows per workload after the llama.cpp block:
# (precision label, opponent, opponent framework key, opponent precision key, alien precision key).
LLM_OSS_CELLS: List[Tuple[str, str, str, str, str]] = [
    ("bf16", "jax", "jax", "bf16", "bf16"),
    ("int8_q8", "onnxruntime", "onnxruntime", "int8", "q8_0"),
    ("q4", "onnxruntime", "onnxruntime", "q4", "q4_0"),
    ("bf16_vs_ort_fp32", "onnxruntime", "onnxruntime", "fp32", "bf16"),
]

# Parity checks: (name, file a, file b, cosine threshold); files are relative to the work dir.
PARITY_SPECS: List[Tuple[str, str, str, float]] = [
    ("gemm_f32_256_aln_vs_ort", "dumps/aln_gemm_f32_256.f32", "dumps/ort_gemm_f32_256.f32", 0.9999),
    ("gemm_f32_256_aln_vs_jax", "dumps/aln_gemm_f32_256.f32", "dumps/jax_gemm_f32_256.f32", 0.9999),
    ("bmm_f32_256_aln_vs_ort", "dumps/aln_bmm_f32_256.f32", "dumps/ort_bmm_f32_256.f32", 0.9999),
    ("bmm_f32_256_aln_vs_jax", "dumps/aln_bmm_f32_256.f32", "dumps/jax_bmm_f32_256.f32", 0.9999),
    ("gemm_128_fp32_aln_vs_ort", "dumps/aln_gemm128_f32.f32", "dumps/ort_gemm128_fp32.f32", 0.9999),
    ("gemm_128_fp32_aln_vs_jax", "dumps/aln_gemm128_f32.f32", "dumps/jax_gemm128_fp32.f32", 0.9999),
    ("gemm_128_bf16_aln_vs_jax", "dumps/aln_gemm128_bf16.f32", "dumps/jax_gemm128_bf16.f32", 0.999),
    ("gemm_128_int8_aln_vs_ort", "dumps/aln_gemm128_q8_vnni.f32", "dumps/ort_gemm128_int8.f32", 0.999),
    ("gemm_128_q4_aln_vs_ort", "dumps/aln_gemm128_q4_g32.f32", "dumps/ort_gemm128_q4.f32", 0.999),
    ("rmsnorm_gelu_aln_vs_ort", "dumps/aln_rmsnorm_gelu.f32", "dumps/ort_rmsnorm_gelu.f32", 0.9999),
    ("rmsnorm_gelu_aln_vs_jax", "dumps/aln_rmsnorm_gelu.f32", "dumps/jax_rmsnorm_gelu.f32", 0.9999),
    ("rmsnorm_swiglu_fp32_aln_vs_ort", "dumps/aln_rmsnorm_swiglu_f32.f32", "dumps/ort_rmsnorm_swiglu.f32", 0.9999),
    ("rmsnorm_swiglu_fp32_aln_vs_jax", "dumps/aln_rmsnorm_swiglu_f32.f32", "dumps/jax_rmsnorm_swiglu_fp32.f32", 0.9999),
    ("rmsnorm_swiglu_bf16_aln_vs_jax", "dumps/aln_rmsnorm_swiglu_bf16.f32", "dumps/jax_rmsnorm_swiglu_bf16.f32", 0.999),
    ("xform_prefill_s128_fp32_aln_vs_ort", "dumps/aln_xform_prefill_s128_f32.f32", "dumps/ort_xform_prefill_s128.f32", 0.9999),
    ("xform_prefill_s128_fp32_aln_vs_jax", "dumps/aln_xform_prefill_s128_f32.f32", "dumps/jax_xform_prefill_s128_fp32.f32", 0.9999),
    ("xform_prefill_s128_bf16_aln_vs_jax", "dumps/aln_xform_prefill_s128_bf16.f32", "dumps/jax_xform_prefill_s128_bf16.f32", 0.999),
    ("xform_decode_s128_fp32_aln_vs_ort", "dumps/aln_xform_decode_s128_f32.f32", "dumps/ort_xform_decode_s128.f32", 0.9999),
    ("xform_decode_s128_fp32_aln_vs_jax", "dumps/aln_xform_decode_s128_f32.f32", "dumps/jax_xform_decode_s128_fp32.f32", 0.9999),
    ("xform_decode_s128_bf16_aln_vs_jax", "dumps/aln_xform_decode_s128_bf16.f32", "dumps/jax_xform_decode_s128_bf16.f32", 0.999),
    ("llm_1b_bf16_aln_vs_jax_128k_logits", "logits/aln_1b_bf16.f32", "logits/jax_1b_bf16.f32", 0.999),
    ("llm_1b_q8_0_aln_vs_jax_bf16_128k_logits", "logits/aln_1b_q8_0.f32", "logits/jax_1b_bf16.f32", 0.999),
    ("llm_1b_int8_ort_vs_aln_q8_0_128k_logits", "logits/ort_1b_int8.f32", "logits/aln_1b_q8_0.f32", 0.995),
]


def _dig(obj: Any, path: Tuple[str, ...]) -> Optional[float]:
    """Returns the float at key path in nested dicts, or None when any key is missing."""
    cur = obj
    for key in path:
        if not isinstance(cur, dict) or key not in cur:
            return None
        cur = cur[key]
    return float(cur) if isinstance(cur, (int, float)) else None


def score_cell(suite: str, threads: int, workload: str, precision: str, opponent: str,
               metric: str, alien_val: float, opp_val: float) -> Dict[str, Any]:
    """Builds one scorecard cell; speedup > 1 favors Alien-ML (ms: opp/alien, tok/s: alien/opp)."""
    lower_better = metric == "median_ms"
    speedup = safe_div(opp_val, alien_val) if lower_better else safe_div(alien_val, opp_val)
    thr = SCORE_THRESHOLD_PCT / 100.0
    verdict = "WIN" if speedup >= 1.0 + thr else ("LOSS" if speedup <= 1.0 - thr else "TIE")
    return {
        "suite": suite,
        "threads": threads,
        "workload": workload,
        "precision": precision,
        "opponent": opponent,
        "metric": metric,
        "alien_val": round(alien_val, 4),
        "opponent_val": round(opp_val, 4),
        "alien_speedup_x": round(speedup, 3),
        "verdict": verdict,
    }


def _core_cells(core_ml: Dict[str, Any], threads: List[int]) -> List[Dict[str, Any]]:
    """Scores every CORE_CELLS row present in core_ml at each thread count."""
    cells: List[Dict[str, Any]] = []
    for t in threads:
        fw = core_ml.get(f"{t}t", {})
        aln = fw.get("alien_ml", {}).get("workloads", {})
        for workload, apath, prec, opps in CORE_CELLS:
            a = _dig(aln, apath)
            for opp, opath in opps:
                o = _dig(fw.get(opp, {}).get("workloads", {}), opath)
                if a is not None and o is not None:
                    cells.append(score_cell("core_ml", t, workload, prec, opp, "median_ms", a, o))
    return cells


def _llm_cells(llm: Dict[str, Any], threads: List[int]) -> List[Dict[str, Any]]:
    """Scores llama.cpp (same GGUF) and JAX / ONNX Runtime LLM rows (tok/s, higher is better)."""
    cells: List[Dict[str, Any]] = []
    wls = ("prefill_tok_per_sec", "decode_tok_per_sec")
    for preset in sorted(llm):
        suite = f"llama3_2_{preset}"
        for t in threads:
            fw = llm[preset].get(f"{t}t", {})
            aln = fw.get("alien_ml", {})
            for prec in ALN_LLM_PRECS:
                for wl in wls:
                    a, o = _dig(aln, (prec, wl)), _dig(fw.get("llamacpp", {}), (prec, wl))
                    if a is not None and o is not None:
                        cells.append(score_cell(suite, t, wl, prec, "llama.cpp", "tok_per_sec", a, o))
            for wl in wls:
                for label, opp, fkey, okey, akey in LLM_OSS_CELLS:
                    a, o = _dig(aln, (akey, wl)), _dig(fw.get(fkey, {}), (okey, wl))
                    if a is not None and o is not None:
                        cells.append(score_cell(suite, t, wl, label, opp, "tok_per_sec", a, o))
    return cells


def _load_json(path: str) -> Optional[Dict[str, Any]]:
    """Loads a JSON object from path, or None when the file does not exist."""
    if not os.path.exists(path):
        return None
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def _collect_core(work: str, threads: List[int]) -> Dict[str, Any]:
    """Collects core_{aln,ort,jax}_t{T}.json raw results into the core_ml section."""
    out: Dict[str, Any] = {}
    for t in threads:
        sec: Dict[str, Any] = {}
        for tag, key in (("aln", "alien_ml"), ("ort", "onnxruntime"), ("jax", "jax")):
            d = _load_json(os.path.join(work, f"core_{tag}_t{t}.json"))
            if d is not None:
                sec[key] = d
        out[f"{t}t"] = sec
    return out


def _collect_llm(work: str, threads: List[int], presets: List[str]) -> Dict[str, Any]:
    """Collects llm_{fw}_{preset}_{prec}_t{T}.json raw results into the llm_inference section."""
    fws = (("aln", "alien_ml", ALN_LLM_PRECS), ("llamacpp", "llamacpp", ALN_LLM_PRECS),
           ("jax", "jax", ("bf16",)), ("ort", "onnxruntime", ("fp32", "int8", "q4")))
    out: Dict[str, Any] = {}
    for preset in presets:
        per_t: Dict[str, Any] = {}
        for t in threads:
            sec: Dict[str, Any] = {}
            for tag, key, precs in fws:
                got = {}
                for prec in precs:
                    d = _load_json(os.path.join(work, f"llm_{tag}_{preset}_{prec}_t{t}.json"))
                    if d is not None:
                        got[prec] = d
                if got:
                    sec[key] = got
            per_t[f"{t}t"] = sec
        out[f"llama3_2_{preset}"] = per_t
    return out


def _collect_parity(work: str) -> Dict[str, Any]:
    """Runs every PARITY_SPECS check whose two dumps exist; all_passed needs every check to pass."""
    checks: Dict[str, Any] = {}
    for name, fa, fb, thr in PARITY_SPECS:
        pa, pb = os.path.join(work, fa), os.path.join(work, fb)
        if not (os.path.exists(pa) and os.path.exists(pb)):
            checks[name] = {"ok": False, "passed": False, "threshold": thr, "error": "missing dump"}
            continue
        r = check_parity_files(pa, pb)
        r["threshold"] = thr
        r["passed"] = bool(r.get("ok")) and float(r.get("cosine", 0.0)) >= thr
        checks[name] = r
    return {"all_passed": bool(checks) and all(c["passed"] for c in checks.values()), "checks": checks}


def _frameworks_meta(core_ml: Dict[str, Any], llm: Dict[str, Any], env: Dict[str, Any]) -> Dict[str, Any]:
    """Summarizes framework versions and settings from raw results and the sweep env record."""
    jax_v = ort_v = ""
    handles = 0
    for sec in core_ml.values():
        jax_v = sec.get("jax", {}).get("version", jax_v)
        ort_v = sec.get("onnxruntime", {}).get("version", ort_v)
        handles = max(handles, int(sec.get("alien_ml", {}).get("active_handles", 0)))
    commit = env.get("llamacpp_commit", "")
    for per_t in llm.values():
        for sec in per_t.values():
            for d in sec.get("llamacpp", {}).values():
                commit = d.get("build_commit", commit) or commit
            for d in sec.get("alien_ml", {}).values():
                handles = max(handles, int(d.get("active_handles", 0)))
    return {
        "alien_ml": {"active_handles_after_teardown": handles, "runtime": "alien-ml-rt (-O3 -march=native)"},
        "jax": {"backend": "XLA CPU (jax.jit, pre-transposed weights, Eigen intra-op pool)", "version": jax_v},
        "llamacpp": {"build_flags": "Release GGML_NATIVE AVX512 AVX512_VNNI AVX512_BF16", "commit": commit,
                     "version": env.get("llamacpp_version", "")},
        "onnxruntime": {"io_binding": True, "opt_level": "ORT_ENABLE_ALL", "provider": "CPUExecutionProvider",
                        "version": ort_v},
    }


def _work_presets(work: str, threads: List[int]) -> List[str]:
    """Presets (sorted) that have at least one merged Alien-ML LLM result in the work dir."""
    pat = re.compile(r"^llm_aln_([a-z0-9]+)_(" + "|".join(ALN_LLM_PRECS) + r")_t(\d+)\.json$")
    found = set()
    for name in os.listdir(work):
        m = pat.match(name)
        if m and int(m.group(3)) in threads:
            found.add(m.group(1))
    return sorted(found)


def cmd_aggregate(args: argparse.Namespace) -> Dict[str, Any]:
    """Assembles results_cpu_oss_frameworks.json (scorecard, gap_audit, parity) from a sweep work dir.

    The work dir holds raw per-run JSON (core_{aln,ort,jax}_t{T}.json and
    llm_{aln,llamacpp,jax,ort}_{preset}_{prec}_t{T}.json), the core dumps (dumps/*.f32), the 1B
    prefill logits (logits/*.f32), env.json from the sweep, and optional notes.json whose keys are
    merged into gap_audit (for example resolved root causes)."""
    work = args.work_dir
    env = _load_json(os.path.join(work, "env.json")) or sweep_environment(args)
    threads = [int(t) for t in env.get("threads_tested", [8, 16])]
    presets = _work_presets(work, threads)
    core_ml = _collect_core(work, threads)
    llm = _collect_llm(work, threads, presets)
    cells = _core_cells(core_ml, threads) + _llm_cells({p[len("llama3_2_"):]: v for p, v in llm.items()}, threads)
    counts = {v: sum(1 for c in cells if c["verdict"] == v) for v in ("WIN", "TIE", "LOSS")}
    gap: Dict[str, Any] = {
        "threshold_pct": SCORE_THRESHOLD_PCT,
        "summary": {"total_comparisons": len(cells), "wins": counts["WIN"], "ties": counts["TIE"],
                    "losses": counts["LOSS"]},
        "scorecard": cells,
        "losing_cells": [c for c in cells if c["verdict"] == "LOSS"],
        "root_causes": [],
    }
    gap.update(_load_json(os.path.join(work, "notes.json")) or {})
    return {
        "generated_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "environment": {k: v for k, v in env.items() if not k.startswith("llamacpp_")},
        "frameworks": _frameworks_meta(core_ml, llm, env),
        "core_ml": core_ml,
        "llm_inference": llm,
        "parity": _collect_parity(work),
        "gap_audit": gap,
    }


def sweep_environment(args: argparse.Namespace) -> Dict[str, Any]:
    """Describes the benchmark host and sweep settings (CPU model, ISA features, thread counts)."""
    model, flags = "", set()
    try:
        with open("/proc/cpuinfo", "r", encoding="utf-8") as f:
            for line in f:
                if line.startswith("model name") and not model:
                    model = line.split(":", 1)[1].strip()
                elif line.startswith("flags") and not flags:
                    flags = set(line.split(":", 1)[1].split())
    except OSError:
        pass
    un = os.uname()
    return {
        "cpu_model": model,
        "isa_features": [f for f in ISA_FEATURES if f in flags],
        "logical_cpus": os.cpu_count() or 0,
        "os": f"{un.sysname} {un.machine}",
        "threads_tested": [int(t) for t in str(args.sweep_threads).split(",")],
        "cpu_pinning": "most idle CPUs, resampled per round" if args.cpu_pool == "auto" else (args.cpu_pool or "none"),
        "core_ml_warmup": args.warmup,
        "core_ml_iters": args.iters,
        "llm_reps": args.reps,
        "llm_rounds": args.rounds,
        "llm_prompt_len": args.prompt_len,
        "llm_gen_tokens": args.gen,
    }


def _idle_cpus(threads: int, sample_sec: float = 2.0) -> List[int]:
    """Returns the threads most idle allowed CPUs over a /proc/stat sample (shared-host pinning)."""
    def snap() -> Dict[int, Tuple[int, int]]:
        """Reads (idle + iowait, total) jiffies per CPU."""
        out: Dict[int, Tuple[int, int]] = {}
        with open("/proc/stat", "r", encoding="utf-8") as f:
            for line in f:
                if line.startswith("cpu") and line[3:4].isdigit():
                    parts = line.split()
                    vals = [int(v) for v in parts[1:]]
                    out[int(parts[0][3:])] = (vals[3] + vals[4], sum(vals))
        return out

    allowed = os.sched_getaffinity(0)
    a = snap()
    time.sleep(sample_sec)
    b = snap()
    idle = {c: safe_div(float(b[c][0] - a[c][0]), float(b[c][1] - a[c][1])) for c in a if c in b and c in allowed}
    best = sorted(idle, key=lambda c: (-idle[c], c))[:threads]
    if len(best) < threads:
        raise ValueError(f"only {len(best)} allowed CPUs, need {threads}")
    return sorted(best)


def _sweep_cpus(pool: str, threads: int) -> str:
    """CPUs for one run: "" leaves it unpinned, "auto" samples the threads most idle CPUs now,
    otherwise the first threads CPUs of the comma/range list pool."""
    if not pool:
        return ""
    if pool == "auto":
        return ",".join(str(c) for c in _idle_cpus(threads))
    cpus: List[int] = []
    for part in pool.split(","):
        lo, _, hi = part.partition("-")
        cpus.extend(range(int(lo), int(hi or lo) + 1))
    if len(cpus) < threads:
        raise ValueError(f"--cpu-pool has {len(cpus)} CPUs, need {threads}")
    return ",".join(str(c) for c in cpus[:threads])


def _sweep_exec(cmd: List[str], out_json: str, cpus: str, pin: bool) -> None:
    """Runs one benchmark subprocess (taskset-pinned when pin and cpus), failing loudly on error."""
    full = (["/usr/bin/taskset", "-c", cpus] if pin and cpus and os.path.exists("/usr/bin/taskset") else []) + cmd
    t0 = time.perf_counter()
    proc = subprocess.run(full, capture_output=True, text=True)
    if proc.returncode != 0 or not os.path.exists(out_json):
        raise RuntimeError(f"sweep step failed ({proc.returncode}): {' '.join(full)}\n{proc.stderr[-4000:]}")
    print(f"[sweep] {os.path.basename(out_json)} ({time.perf_counter() - t0:.1f}s)", file=sys.stderr, flush=True)


def median_tree(objs: List[Any]) -> Any:
    """Element-wise median of same-shaped JSON results: numeric leaves take the median across
    rounds, every other leaf (strings, flags, lists) comes from the first round."""
    first = objs[0]
    if isinstance(first, dict):
        return {k: median_tree([o[k] for o in objs if isinstance(o, dict) and k in o]) for k in first}
    if isinstance(first, (int, float)) and not isinstance(first, bool):
        vals = [float(o) for o in objs if isinstance(o, (int, float)) and not isinstance(o, bool)]
        med = float(statistics.median(vals))
        return int(med) if isinstance(first, int) else med
    return first


def _sweep_core(args: argparse.Namespace, t: int, dump: bool) -> None:
    """Runs the Core ML suite on Alien-ML, ONNX Runtime, and JAX at t threads for --rounds rounds.

    Each round pins all three frameworks to the same CPUs back to back; per-framework results are
    merged with median_tree, and the first round of the first thread count keeps parity dumps."""
    work, py, me = args.work_dir, sys.executable, os.path.abspath(__file__)
    knobs = ["--threads", str(t), "--warmup", str(args.warmup), "--iters", str(args.iters)]
    parts: Dict[str, List[str]] = {"aln": [], "ort": [], "jax": []}
    for r in range(max(1, args.rounds)):
        cpus = _sweep_cpus(args.cpu_pool, t)
        dump_dir = os.path.join(work, "dumps") if dump and r == 0 else ""
        if dump_dir:
            os.makedirs(dump_dir, exist_ok=True)
        dd = ["--dump-dir", dump_dir] if dump_dir else []
        out = os.path.join(work, f"core_aln_t{t}_r{r}.json")
        cmd = [args.alien_bench, "--call", "main", "--", "--mode", "core", "--rt-bin", args.rt_bin,
               "--cpus", cpus, "--json", out] + knobs + dd
        _sweep_exec(cmd, out, cpus, False)
        parts["aln"].append(out)
        for tag, mode in (("ort", "core-ort"), ("jax", "core-jax")):
            out = os.path.join(work, f"core_{tag}_t{t}_r{r}.json")
            _sweep_exec([py, me, "--mode", mode, "--json-out", out] + knobs + dd, out, cpus, True)
            parts[tag].append(out)
    for tag, paths in parts.items():
        write_compact_json(
            os.path.join(work, f"core_{tag}_t{t}.json"),
            median_tree([_load_json(p) or {} for p in paths]),
            sort_keys=True,
        )


def merge_rounds(paths: List[str], out: str) -> Dict[str, Any]:
    """Merges back-to-back rounds of one LLM run: the median of each throughput across rounds.

    Alien-ML and llama.cpp alternate on the same pinned CPUs every round and get the same
    treatment, so a noisy neighbor burst lands on both sides instead of one."""
    runs = [_load_json(p) or {} for p in paths]
    res = dict(runs[0])
    for wl, lat in (("prefill_tok_per_sec", "prefill_ttft_ms"), ("decode_tok_per_sec", "decode_tpot_ms")):
        vals = [float(r[wl]) for r in runs if wl in r]
        if vals:
            med = float(statistics.median(vals))
            res[wl] = med
            res[lat] = safe_div(float(res.get("prompt_len", 1)) * 1000.0, med) if wl.startswith("prefill") else safe_div(1000.0, med)
            res[f"{wl}_rounds"] = vals
    write_compact_json(out, res, sort_keys=True)
    return res


def _sweep_llm(args: argparse.Namespace, preset: str, t: int, dump: bool) -> None:
    """Runs Llama-3 prefill + decode for one preset at t threads on all four frameworks.

    Alien-ML and llama.cpp share each GGUF and alternate for --rounds rounds (merged by
    merge_rounds); JAX and ONNX Runtime run once on the same CPUs."""
    work, py, me = args.work_dir, sys.executable, os.path.abspath(__file__)
    knobs = ["--threads", str(t), "--reps", str(args.reps), "--prompt-len", str(args.prompt_len), "--gen", str(args.gen)]
    logits = os.path.join(work, "logits")
    os.makedirs(logits, exist_ok=True)
    for prec in ALN_LLM_PRECS:
        gguf = os.path.join(args.out_dir, f"llama3_{preset}_{prec}.gguf")
        parts: Dict[str, List[str]] = {"aln": [], "llamacpp": []}
        for r in range(max(1, args.rounds)):
            cpus = _sweep_cpus(args.cpu_pool, t)
            out = os.path.join(work, f"llm_aln_{preset}_{prec}_t{t}_r{r}.json")
            dl = ["--dump-logits", os.path.join(logits, f"aln_{preset}_{prec}.f32")] if dump and r == 0 else []
            cmd = [args.alien_bench, "--call", "main", "--", "--mode", "llm-gguf", "--rt-bin", args.rt_bin, "--gguf", gguf,
                   "--wpack", "bf16" if prec == "bf16" else "none", "--cpus", cpus, "--json", out] + knobs + dl
            _sweep_exec(cmd, out, cpus, False)
            parts["aln"].append(out)
            out = os.path.join(work, f"llm_llamacpp_{preset}_{prec}_t{t}_r{r}.json")
            cmd = [py, me, "--mode", "llm-llamacpp", "--llama-bench", args.llama_bench, "--gguf", gguf,
                   "--json-out", out] + knobs + (["--cpus", cpus] if cpus else [])
            _sweep_exec(cmd, out, cpus, False)
            parts["llamacpp"].append(out)
        for tag, paths in parts.items():
            merge_rounds(paths, os.path.join(work, f"llm_{tag}_{preset}_{prec}_t{t}.json"))
    runs = [("jax", "llm-jax", "bf16")] + [("ort", "llm-ort", d) for d in ("fp32", "int8", "q4") if d != "fp32" or preset == "1b"]
    for tag, mode, dt in runs:
        cpus = _sweep_cpus(args.cpu_pool, t)
        out = os.path.join(work, f"llm_{tag}_{preset}_{dt}_t{t}.json")
        dl = ["--dump-logits", os.path.join(logits, f"{tag}_{preset}_{dt}.f32")] if dump else []
        cmd = [py, me, "--mode", mode, "--preset", preset, "--dtype", dt, "--work-dir", os.path.join(work, "onnx"),
               "--json-out", out] + knobs + dl
        _sweep_exec(cmd, out, cpus, True)


def cmd_sweep(args: argparse.Namespace) -> Dict[str, Any]:
    """Runs the full CPU sweep end to end and returns the aggregated results document.

    Builds each preset's shared GGUF files (when missing), runs the Core ML suite and the 1B / 3B Llama-3
    suites on Alien-ML, ONNX Runtime, JAX and upstream llama.cpp at every --sweep-threads count
    (same CPU set per thread count for every framework, first --threads CPUs of --cpu-pool), keeps
    the first thread count's dumps and 1B logits for parity, deletes each preset's model files once
    it is done (unless --keep-models), then aggregates."""
    for need in ("alien_bench", "rt_bin", "llama_bench", "llama_quantize"):
        if not getattr(args, need):
            raise ValueError(f"--mode sweep requires --{need.replace('_', '-')}")
    os.makedirs(args.work_dir, exist_ok=True)
    presets = [p for p in args.sweep_presets.split(",") if p]
    threads = [int(t) for t in str(args.sweep_threads).split(",")]
    env = sweep_environment(args)
    proc = subprocess.run([args.llama_bench, "--version"], capture_output=True, text=True)
    ver = (proc.stdout + proc.stderr).strip().splitlines()
    env["llamacpp_version"] = ver[0].split(":", 1)[-1].strip() if ver else ""
    write_compact_json(os.path.join(args.work_dir, "env.json"), env, sort_keys=True)
    for i, t in enumerate(threads):
        _sweep_core(args, t, i == 0)
    for preset in presets:
        a = argparse.Namespace(**{**vars(args), "preset": preset})
        print(json.dumps(cmd_build_gguf(a)), file=sys.stderr, flush=True)
        for i, t in enumerate(threads):
            _sweep_llm(args, preset, t, i == 0 and preset == "1b")
        if not args.keep_models:
            _sweep_drop_models(args, preset)
    return cmd_aggregate(args)


def _sweep_drop_models(args: argparse.Namespace, preset: str) -> None:
    """Deletes one preset's GGUF files and ONNX graphs once every thread count has run on them."""
    onnx_dir = os.path.join(args.work_dir, "onnx")
    victims = [os.path.join(args.out_dir, f"llama3_{preset}_{q}.gguf") for q in ALN_LLM_PRECS]
    if os.path.isdir(onnx_dir):
        victims += [os.path.join(onnx_dir, f) for f in os.listdir(onnx_dir) if f.startswith(f"ort_{preset}_")]
    for path in victims:
        if os.path.exists(path):
            os.remove(path)


def parse_args() -> argparse.Namespace:
    """Parses CLI arguments for bench_cpu_oss_frameworks.py."""
    p = argparse.ArgumentParser(description="Open-source CPU ML framework benchmark worker.")
    p.add_argument("--mode", required=True, choices=["build-gguf", "core-ort", "core-jax", "llm-ort", "llm-jax", "llm-llamacpp",
                                                     "check-parity", "aggregate", "sweep"])
    p.add_argument("--preset", default="mini", choices=["mini", "blk1b", "1b", "3b"])
    p.add_argument("--dtype", default="fp32", choices=["fp32", "bf16", "int8", "q4"])
    p.add_argument("--threads", type=int, default=8)
    p.add_argument("--warmup", type=int, default=3)
    p.add_argument("--iters", type=int, default=7)
    p.add_argument("--reps", type=int, default=5)
    p.add_argument("--prompt-len", type=int, default=128)
    p.add_argument("--gen", type=int, default=32)
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out-dir", default="/tmp/oss_cpu_gguf")
    p.add_argument("--work-dir", default="/tmp/oss_cpu_work")
    p.add_argument("--dump-dir", default=None)
    p.add_argument("--dump-logits", default=None)
    p.add_argument("--llama-quantize", default=None)
    p.add_argument("--llama-bench", default=None)
    p.add_argument("--gguf", default=None)
    p.add_argument("--cpus", default=None)
    p.add_argument("--force", action="store_true")
    p.add_argument("--file-a", default=None)
    p.add_argument("--file-b", default=None)
    p.add_argument("--json-out", default=None)
    p.add_argument("--alien-bench", default=None, help="sweep: compiled bench_cpu_oss_frameworks.aln ELF")
    p.add_argument("--rt-bin", default=None, help="sweep: alien-ml-rt daemon (-O3 -march=native)")
    p.add_argument("--sweep-threads", default="8,16")
    p.add_argument("--sweep-presets", default="1b,3b")
    p.add_argument("--cpu-pool", default="", help="sweep: CPU list (each run uses its first --threads CPUs) or auto")
    p.add_argument("--keep-models", action="store_true", help="sweep: keep GGUF / ONNX files after each preset")
    p.add_argument("--rounds", type=int, default=3, help="sweep: alternating rounds per Core ML thread count and GGUF")
    return p.parse_args()


def main() -> int:
    """Dispatches the requested benchmark or utility mode."""
    args = parse_args()
    dispatch = {
        "build-gguf": cmd_build_gguf,
        "core-ort": cmd_core_ort,
        "core-jax": cmd_core_jax,
        "llm-ort": cmd_llm_ort,
        "llm-jax": cmd_llm_jax,
        "llm-llamacpp": cmd_llm_llamacpp,
        "check-parity": lambda a: check_parity_files(a.file_a, a.file_b),
        "aggregate": cmd_aggregate,
        "sweep": cmd_sweep,
    }
    res = dispatch[args.mode](args)
    if args.json_out:
        write_compact_json(args.json_out, res, sort_keys=True)
    print(format_compact_json(res, sort_keys=True), end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
