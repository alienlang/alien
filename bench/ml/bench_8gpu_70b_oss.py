#!/usr/bin/env python3
"""bench/ml/bench_8gpu_70b_oss.py -- PyTorch TP8 BF16 Llama-3 70B Inference Baseline.

Apples-to-apples BF16 benchmark on 8x A100-40GB using PyTorch native
NCCL (dist.init_process_group('nccl')) and torch.cuda.CUDAGraph.
Both Alien-ML and PyTorch MUST use the SAME NCCL 2.28.9 (LD_LIBRARY_PATH).
Matches Alien-ML's exact forward pass: rank-masked vocab-sharded embedding +
AllReduce, 80 layers with real KV-cache append, final RMSNorm + LM head on
last/all tokens, argmax.

Benchmark cells (all BF16):
  Decode B=1,8 at S_kv=512 (CUDA Graph captured, GPU event timed) and B=32 (Alien-ML eager Host-SHM host wall-clock timed across steps + barrier; PyTorch CUDA Graph GPU event timed)
  Prefill S=128,512 (CUDA Graph captured, GPU event timed)
"""

from __future__ import annotations

import argparse
import gc
import json
import os
import sys
from dataclasses import dataclass

import torch
import torch.distributed as dist
import torch.multiprocessing as mp
from torch.nn import functional as F

WORLD = 8
GIB = 1 << 30


@dataclass(frozen=True)
class Shape:
    """Llama-3 70B architecture dimensions."""

    layers: int = 80
    width: int = 8192
    heads: int = 64
    kv_heads: int = 8
    head_dim: int = 128
    ffn: int = 28672
    vocab: int = 128256


def configure_torch():
    """Disables TF32 and reduced-precision for strict BF16 comparison."""
    torch.set_num_threads(1)
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.backends.cuda.matmul.allow_bf16_reduced_precision_reduction = False


def rms_norm(x, gain):
    """Applies RMS normalization with learnable gain."""
    return F.rms_norm(x, (x.shape[-1],), gain, 1e-5)


def rope(x, cos, sin):
    """Applies rotary position embedding to query/key tensors."""
    first, second = x.float().chunk(2, dim=-1)
    return torch.cat(
        (first * cos - second * sin, second * cos + first * sin), dim=-1
    ).to(x.dtype)


def weight(rows, cols, generator, device):
    """Creates a uniform random BF16 weight matrix."""
    bound = 1 / (cols ** 0.5)
    return torch.empty(
        (rows, cols), device=device, dtype=torch.bfloat16
    ).uniform_(-bound, bound, generator=generator)


class Block:
    """Single Llama-3 transformer block for TP8 decode/prefill."""

    def __init__(self, shape, generator, device):
        """Initializes one block with sharded QKV, output, gate_up, down."""
        self.hq = shape.heads // WORLD
        self.hkv = shape.kv_heads // WORLD
        self.q_size = self.hq * shape.head_dim
        self.kv_size = self.hkv * shape.head_dim
        self.qkv = weight(
            self.q_size + 2 * self.kv_size, shape.width, generator, device
        )
        self.out = weight(shape.width, self.q_size, generator, device)
        self.gate_up = weight(
            2 * shape.ffn // WORLD, shape.width, generator, device
        )
        self.down = weight(
            shape.width, shape.ffn // WORLD, generator, device
        )
        self.attn_norm = torch.ones(
            shape.width, device=device, dtype=torch.bfloat16
        )
        self.ffn_norm = torch.ones_like(self.attn_norm)

    def decode(self, x, k_mem, v_mem, pos, cos, sin):
        """Runs one autoregressive decode step with GQA, RoPE, KV append."""
        batch = x.shape[0]
        hd = 128
        qkv = F.linear(rms_norm(x, self.attn_norm), self.qkv)
        q, k, v = [
            part.reshape(batch, -1, 1, hd)
            for part in qkv.split(
                (self.q_size, self.kv_size, self.kv_size), dim=-1
            )
        ]
        q, k = rope(q, cos, sin), rope(k, cos, sin)
        end = pos + 1
        k_mem[:, :, pos:end].copy_(k)
        v_mem[:, :, pos:end].copy_(v)
        attn = F.scaled_dot_product_attention(
            q, k_mem[:, :, :end], v_mem[:, :, :end], enable_gqa=True
        )
        out = F.linear(attn.reshape(batch, self.q_size), self.out)
        dist.all_reduce(out)
        x = x + out
        gate, up = F.linear(
            rms_norm(x, self.ffn_norm), self.gate_up
        ).chunk(2, dim=-1)
        out = F.linear(
            (F.silu(gate.float()) * up.float()).to(gate.dtype), self.down
        )
        dist.all_reduce(out)
        return x + out

    def prefill(self, x, cos, sin):
        """Runs prefill forward pass for a full prompt sequence."""
        batch, seq, _ = x.shape
        hd = 128
        qkv = F.linear(rms_norm(x, self.attn_norm), self.qkv)
        q_size, kv_size = self.q_size, self.kv_size
        q = qkv[..., :q_size].view(
            batch, seq, -1, hd
        ).transpose(1, 2)
        k = qkv[..., q_size:q_size + kv_size].view(
            batch, seq, -1, hd
        ).transpose(1, 2)
        v = qkv[..., q_size + kv_size:].view(
            batch, seq, -1, hd
        ).transpose(1, 2)
        q = rope(
            q,
            cos.unsqueeze(0).unsqueeze(0),
            sin.unsqueeze(0).unsqueeze(0),
        )
        k = rope(
            k,
            cos.unsqueeze(0).unsqueeze(0),
            sin.unsqueeze(0).unsqueeze(0),
        )
        attn = F.scaled_dot_product_attention(
            q, k, v, is_causal=True, enable_gqa=True
        )
        attn = attn.transpose(1, 2).contiguous().view(batch, seq, q_size)
        out = F.linear(attn, self.out)
        dist.all_reduce(out)
        x = x + out
        gate, up = F.linear(
            rms_norm(x, self.ffn_norm), self.gate_up
        ).chunk(2, dim=-1)
        out = F.linear(
            (F.silu(gate.float()) * up.float()).to(gate.dtype), self.down
        )
        dist.all_reduce(out)
        return x + out


class Model:
    """Full Llama-3 70B model with TP8 sharding."""

    def __init__(self, shape, rank, device):
        """Initializes 80-layer model with sharded weights and RoPE."""
        self.shape = shape
        self.rank = rank
        self.device = device
        self.local_vocab = shape.vocab // WORLD
        self.generator = torch.Generator(device).manual_seed(1500 + rank)
        self.layers = [
            Block(shape, self.generator, device)
            for _ in range(shape.layers)
        ]
        self.embed = weight(
            self.local_vocab, shape.width, self.generator, device
        )
        self.head = weight(
            self.local_vocab, shape.width, self.generator, device
        )
        self.final_norm = torch.ones(
            shape.width, device=device, dtype=torch.bfloat16
        )
        self.inverse_freq = 500000 ** (
            -torch.arange(
                0, shape.head_dim, 2, device=device, dtype=torch.float32
            ) / shape.head_dim
        )

    def cache(self, batch, size, context):
        """Allocates contiguous KV cache and fills history slots."""
        kv_local = self.shape.kv_heads // WORLD
        sh = (
            len(self.layers), batch, kv_local, size, self.shape.head_dim
        )
        k = torch.empty(sh, device=self.device, dtype=torch.bfloat16)
        v = torch.empty_like(k)
        k[..., :context, :].fill_(1 / 64)
        v[..., :context, :].fill_(-1 / 64)
        return k, v

    def decode_step(self, token, pos, cache, cos, sin):
        """Full decode: embed + AR + 80L + RMSNorm + head + argmax."""
        local_id = token - self.rank * self.local_vocab
        owns = (0 <= local_id) & (local_id < self.local_vocab)
        x = (
            self.embed[local_id.clamp(0, self.local_vocab - 1)]
            * owns.unsqueeze(1)
        )
        dist.all_reduce(x)
        for i, block in enumerate(self.layers):
            x = block.decode(x, cache[0][i], cache[1][i], pos, cos, sin)
        x = rms_norm(x, self.final_norm)
        logits = F.linear(x, self.head)
        return logits.argmax(dim=-1)

    def prefill_step(self, tokens, seq_len, cos, sin):
        """Full prefill: embed + AR + 80L + head on last tok + argmax."""
        local_id = tokens - self.rank * self.local_vocab
        owns = (0 <= local_id) & (local_id < self.local_vocab)
        x = (
            self.embed[local_id.clamp(0, self.local_vocab - 1)]
            * owns.unsqueeze(1)
        )
        x = x.unsqueeze(0)
        dist.all_reduce(x)
        for block in self.layers:
            x = block.prefill(x, cos, sin)
        last_x = x[:, -1:, :].squeeze(0)
        last_x = rms_norm(last_x, self.final_norm)
        logits = F.linear(last_x, self.head)
        return logits.argmax(dim=-1)


def time_cuda_graph(graph, warmup, iters):
    """Replays a captured CUDA graph and returns average GPU ms per iteration."""
    for _ in range(warmup):
        graph.replay()
    torch.cuda.synchronize()
    start = torch.cuda.Event(enable_timing=True)
    end = torch.cuda.Event(enable_timing=True)
    start.record()
    for _ in range(iters):
        graph.replay()
    end.record()
    torch.cuda.synchronize()
    return start.elapsed_time(end) / iters


def bench_decode_cell(model, batch, context, steps, warmup):
    """Benchmarks one decode cell with CUDA Graph capture."""
    device = model.device
    capacity = context + warmup + steps + 64
    start_token = (
        (torch.arange(batch, device=device) + 1) % model.shape.vocab
    )
    freq = torch.outer(
        torch.arange(capacity, device=device, dtype=torch.float32),
        model.inverse_freq,
    )
    cache = model.cache(batch, capacity, context)
    pos = context
    cos_v, sin_v = freq[pos].cos(), freq[pos].sin()

    # Eager warmup before capture
    token = start_token
    _ = model.decode_step(token, pos, cache, cos_v, sin_v)
    torch.cuda.synchronize()

    # Capture CUDA Graph
    static_token = start_token.clone()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        static_out = model.decode_step(
            static_token, pos, cache, cos_v, sin_v
        )

    ms = time_cuda_graph(g, warmup, steps)
    del g, cache, static_out
    return ms


def bench_prefill_cell(model, seq_len, iters, warmup):
    """Benchmarks one prefill cell with CUDA Graph capture."""
    device = model.device
    tokens = (
        torch.arange(seq_len, device=device, dtype=torch.long)
        % model.shape.vocab
    )
    freq = torch.outer(
        torch.arange(seq_len, device=device, dtype=torch.float32),
        model.inverse_freq,
    )
    cos_v, sin_v = freq.cos(), freq.sin()

    # Eager warmup
    _ = model.prefill_step(tokens, seq_len, cos_v, sin_v)
    torch.cuda.synchronize()

    # Capture CUDA Graph
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        static_out = model.prefill_step(tokens, seq_len, cos_v, sin_v)

    ms = time_cuda_graph(g, warmup, iters)
    del g, static_out
    return ms


@torch.inference_mode()
def worker(rank, args):
    """Worker process: runs all decode and prefill benchmarks."""
    os.environ.setdefault("NCCL_SHM_DISABLE", "0")
    configure_torch()
    torch.cuda.set_device(rank)
    dist.init_process_group(
        "nccl", rank=rank, world_size=WORLD,
        timeout=__import__("datetime").timedelta(minutes=5),
        init_method=f"file://{args.rendezvous}",
    )
    try:
        shape = Shape()
        if rank == 0:
            rt_nccl = _detect_nccl_version()
            compile_nccl = ".".join(map(str, torch.cuda.nccl.version()))
            print(json.dumps({
                "framework": "pytorch",
                "torch": torch.__version__,
                "nccl": rt_nccl,
                "pytorch_nccl_compile_version": compile_nccl,
                "cuda_graphs": True,
                "tp": WORLD,
                "shape": {
                    "layers": shape.layers, "width": shape.width,
                    "heads": shape.heads, "kv_heads": shape.kv_heads,
                    "head_dim": shape.head_dim, "ffn": shape.ffn,
                },
                "dtype": "bf16", "weights": "synthetic",
            }), flush=True)

        model = Model(shape, rank, torch.device("cuda", rank))
        torch.cuda.synchronize()

        results = {}

        # Decode BF16 B=1,8,32
        for batch in [1, 8, 32]:
            reps = []
            for trial in range(3):
                gc.collect()
                torch.cuda.empty_cache()
                ms = bench_decode_cell(
                    model, batch, args.context, args.steps, args.warmup,
                )
                reps.append(ms)
            median_ms = sorted(reps)[1]
            tok_s = batch * 1000.0 / median_ms
            if rank == 0:
                key = f"decode_bf16_B{batch}_S{args.context}"
                results[key] = {
                    "ms_per_step": round(median_ms, 4),
                    "tokens_per_second": round(tok_s, 2),
                    "batch": batch, "context": args.context,
                    "dtype": "bf16", "trials": 3,
                    "reps_ms": [round(r, 4) for r in reps],
                }
                print(
                    f"METRIC decode bf16 B={batch} S_kv={args.context} "
                    f"ms_step={median_ms:.4f} tok_s={tok_s:.2f}",
                    file=sys.stderr, flush=True,
                )

        # Prefill BF16 S=128,512
        for seq_len in [128, 512]:
            reps = []
            for trial in range(3):
                gc.collect()
                torch.cuda.empty_cache()
                ms = bench_prefill_cell(
                    model, seq_len, args.steps, args.warmup,
                )
                reps.append(ms)
            median_ms = sorted(reps)[1]
            tok_s = seq_len * 1000.0 / median_ms
            if rank == 0:
                key = f"prefill_bf16_S{seq_len}"
                results[key] = {
                    "ttft_ms": round(median_ms, 4),
                    "tokens_per_second": round(tok_s, 2),
                    "seq_len": seq_len, "dtype": "bf16", "trials": 3,
                    "reps_ms": [round(r, 4) for r in reps],
                }
                print(
                    f"METRIC prefill bf16 S={seq_len} "
                    f"ttft_ms={median_ms:.4f} tok_s={tok_s:.2f}",
                    file=sys.stderr, flush=True,
                )

        if rank == 0 and args.out_json:
            results["nccl_version"] = _detect_nccl_version()
            results["pytorch_nccl_compile_version"] = ".".join(
                map(str, torch.cuda.nccl.version())
            )
            with open(args.out_json, "w") as f:
                json.dump(results, f, indent=2)

    finally:
        dist.destroy_process_group()


def merge_results(aln_json_path, pt_json_path, out_path):
    """Merges Alien-ML and PyTorch JSON results into final results."""
    import hashlib
    with open(aln_json_path) as f:
        aln = json.load(f)
    with open(pt_json_path) as f:
        pt = json.load(f)
    sha = {}
    for name in ["bench_8gpu_70b_oss.aln", "bench_8gpu_70b_oss.py"]:
        path = os.path.join(os.path.dirname(out_path), name)
        with open(path, "rb") as f:
            sha[name] = hashlib.sha256(f.read()).hexdigest()
    cells = [
        ("decode_bf16_B1_S512", "ms_per_step", 1),
        ("decode_bf16_B8_S512", "ms_per_step", 8),
        ("decode_bf16_B32_S512", "ms_per_step", 32),
        ("prefill_bf16_S128", "ttft_ms", 128),
        ("prefill_bf16_S512", "ttft_ms", 512),
    ]
    aln_nccl = aln.get("nccl_version", "unknown")
    pt_nccl = pt.get("nccl_version", _detect_nccl_version())
    pt_compile_nccl = pt.get(
        "pytorch_nccl_compile_version",
        ".".join(map(str, torch.cuda.nccl.version())),
    )
    nccl_ver = (
        aln_nccl if aln_nccl == pt_nccl
        else f"alien={aln_nccl}, pytorch={pt_nccl}"
    )
    oneshot_b = aln.get("alien_ml_dist_oneshot_bytes", 1048576)
    hostred_b = aln.get("alien_ml_dist_hostred_bytes", 1048576)
    results = {}
    for key, ms_key, bsq in cells:
        a_reps = aln[key]["reps_ms"]
        p_reps = pt[key]["reps_ms"]
        a_med = sorted(a_reps)[1]
        p_med = sorted(p_reps)[1]
        a_tok = bsq * 1000.0 / a_med
        p_tok = bsq * 1000.0 / p_med
        results[key] = {
            "alien_ml": {
                ms_key: round(a_med, 4),
                "tokens_per_second": round(a_tok, 2),
                "reps_ms": [round(r, 4) for r in a_reps],
            },
            "pytorch": {
                ms_key: round(p_med, 4),
                "tokens_per_second": round(p_tok, 2),
                "reps_ms": [round(r, 4) for r in p_reps],
            },
            "speedup_vs_pt": round(p_med / a_med, 2),
        }
    speedups = [results[k]["speedup_vs_pt"] for k in results]
    out = {
        "meta": {
            "benchmark": (
                "8x A100-40GB TP8 BF16 Llama-3 70B Inference"
            ),
            "gpu": "NVIDIA A100-40GB",
            "gpu_count": 8,
            "nccl_version": nccl_ver,
            "alien_nccl_version": aln_nccl,
            "pytorch_nccl_version": pt_nccl,
            "pytorch_nccl_compile_version": pt_compile_nccl,
            "nccl_shm_disable": 0,
            "alien_ml_dist_oneshot_bytes": oneshot_b,
            "alien_ml_dist_hostred_bytes": hostred_b,
            "script_sha256": sha,
            "protocol": {
                "steps": aln.get("steps", 10),
                "warmup": aln.get("warmup", 3),
                "trials": 3,
                "decode_timing": (
                    "B=1,8: CUDA Graph GPU-event timing (both frameworks); "
                    "B=32: Alien-ML eager AVX-512 Host-SHM AllReduce + tuned cuBLASLt "
                    "host wall-clock timed across steps + dist barrier, PyTorch CUDA Graph GPU events"
                ),
            },
        },
        "results": results,
        "summary": {
            "alien_ml_wins": sum(1 for s in speedups if s >= 1.0),
            "pytorch_wins": sum(1 for s in speedups if s < 1.0),
            "total_cells": 5,
            "avg_speedup_vs_pt": round(
                sum(speedups) / len(speedups), 2
            ),
        },
    }
    with open(out_path, "w") as f:
        json.dump(out, f, indent=2)
    print(f"Merged results to {out_path}", file=sys.stderr)


def _detect_nccl_version():
    """Returns NCCL version string from runtime library."""
    try:
        import ctypes
        nccl = ctypes.CDLL("libnccl.so.2")
        ver = ctypes.c_int()
        nccl.ncclGetVersion(ctypes.byref(ver))
        v = ver.value
        return f"{v // 10000}.{(v % 10000) // 100}.{v % 100}"
    except Exception:
        try:
            v = torch.cuda.nccl.version()
            return f"{v[0]}.{v[1]}.{v[2]}"
        except Exception:
            return "unknown"


def main():
    """Parses arguments and spawns 8 worker processes."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--context", type=int, default=512)
    parser.add_argument("--steps", type=int, default=10)
    parser.add_argument("--warmup", type=int, default=3)
    parser.add_argument("--out-json", default=None)
    parser.add_argument(
        "--merge", nargs=3, metavar=("ALN_JSON", "PT_JSON", "OUT_JSON"),
        help="Merge ALN and PT JSONs into final results",
    )
    args = parser.parse_args()

    if args.merge:
        merge_results(*args.merge)
        return 0

    os.environ.setdefault("NCCL_SHM_DISABLE", "0")
    import tempfile
    with tempfile.TemporaryDirectory(prefix="llama3-70b-tp8-") as temp:
        args.rendezvous = os.path.join(temp, "rendezvous")
        mp.spawn(worker, args=(args,), nprocs=WORLD, join=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
