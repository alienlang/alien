#!/usr/bin/env python3
"""A100-40GB W4A16 Llama-3 8B OSS Benchmark: PyTorch CUDA Graph (zero-sandbag).

Full 32-layer Llama-3 8B W4A16 (4-bit weights, BF16 activations, g128).
Both decode and prefill captured inside torch.cuda.CUDAGraph with
inference_mode, enable_gqa=True, F.rms_norm, and non-constant weights.

Usage:
  python3 bench/ml/bench_a100_w4a16_llama3_8b_oss.py --mode bench --out-json r0.json
  python3 bench/ml/bench_a100_w4a16_llama3_8b_oss.py --mode merge \
      --pt-runs 'r0;r1;r2' --aln-runs 'a0;a1;a2' --out-json results.json
"""
from __future__ import annotations
import argparse, datetime, gc, hashlib, json, math, os, statistics
import subprocess, sys
from typing import Any, Dict, List, Optional, Tuple

try:
    import torch
    import torch.nn as nn
    import torch.nn.functional as F
    HAS_TORCH = True
except ImportError:
    HAS_TORCH = False
    torch = nn = F = None  # type: ignore[assignment]

A100_HBM = 1555.0
A100_TC = 312.0

if not HAS_TORCH:
    class _S: pass
    _base: Any = _S
else:
    _base = nn.Module

def sanitize_gpu(raw: str) -> str:
    """Strips internal product codes; identifies A100 by VRAM."""
    name = raw.strip()
    if "A100" in name:
        if "80" in name:
            return "NVIDIA A100-SXM4-80GB"
        return "NVIDIA A100-SXM4-40GB"
    return name

def file_sha256(path: str) -> str:
    """Returns hex SHA-256 digest of a file."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 16), b""):
            h.update(chunk)
    return h.hexdigest()


class W4Lin(_base):
    """W4A16 linear via torch._weight_int4pack_mm (group=128), non-constant weights."""
    def __init__(self, in_f: int, out_f: int, dev: "torch.device", seed: int = 42) -> None:
        super().__init__()
        self.group_size = 128
        g = torch.Generator(device="cpu").manual_seed(seed)
        w_fp = torch.randn(out_f, in_f, generator=g, dtype=torch.float32) * 0.01
        # RTN quant per group
        w_g = w_fp.reshape(out_f, in_f // 128, 128)
        sc = w_g.abs().amax(dim=-1, keepdim=True).clamp(min=1e-8) / 7.0
        q = (w_g / sc).round().clamp(-8, 7).to(torch.int8) + 8
        q_u8 = (q[:, :, 0::2] | (q[:, :, 1::2] << 4)).to(torch.uint8).reshape(out_f, in_f // 2).to(dev)
        self.register_buffer("w_packed", torch._convert_weight_to_int4pack(q_u8, 8))
        sz = torch.zeros(in_f // 128, out_f, 2, dtype=torch.bfloat16, device=dev)
        sz[..., 0] = sc.squeeze(-1).T.to(torch.bfloat16)
        self.register_buffer("scales_and_zeros", sz)

    def forward(self, x: "torch.Tensor") -> "torch.Tensor":
        """Projects x through W4A16 tinygemm."""
        x2 = x.reshape(-1, x.shape[-1]).to(torch.bfloat16).contiguous()
        return torch._weight_int4pack_mm(
            x2, self.w_packed, self.group_size, self.scales_and_zeros
        ).reshape(*x.shape[:-1], -1)


class LlamaW4(_base):
    """32-layer Llama-3 8B W4A16 with module-buffer KV, enable_gqa, F.rms_norm."""
    def __init__(self, dev: "torch.device") -> None:
        super().__init__()
        d, nl, h, hkv, dh, ff, v = 4096, 32, 32, 8, 128, 14336, 128256
        self.d, self.nl, self.h, self.hkv, self.dh, self.ff, self.v = d, nl, h, hkv, dh, ff, v
        dt = torch.bfloat16
        self.tok_emb = nn.Embedding(v, d, dtype=dt, device=dev)
        nn.init.normal_(self.tok_emb.weight, std=0.01)
        s = 100
        self.an = nn.ParameterList([nn.Parameter(torch.randn(d, dtype=dt, device=dev) * 0.01 + 1.0) for _ in range(nl)])
        self.wqkv = nn.ModuleList([W4Lin(d, (h + 2 * hkv) * dh, dev, s + i * 6) for i in range(nl)])
        self.wo = nn.ModuleList([W4Lin(d, d, dev, s + i * 6 + 1) for i in range(nl)])
        self.mn = nn.ParameterList([nn.Parameter(torch.randn(d, dtype=dt, device=dev) * 0.01 + 1.0) for _ in range(nl)])
        self.wgu = nn.ModuleList([W4Lin(d, 2 * ff, dev, s + i * 6 + 2) for i in range(nl)])
        self.wdn = nn.ModuleList([W4Lin(ff, d, dev, s + i * 6 + 3) for i in range(nl)])
        self.fn_w = nn.Parameter(torch.randn(d, dtype=dt, device=dev) * 0.01 + 1.0)
        self.lm = nn.Linear(d, v, bias=False, dtype=dt, device=dev)
        nn.init.normal_(self.lm.weight, std=0.005)
        half = dh // 2
        freqs = 1.0 / (500000.0 ** (torch.arange(0, half, device=dev).float() / half))
        pos = torch.arange(2048, device=dev).float()
        ang = torch.outer(pos, freqs)
        self.register_buffer("rcos", torch.cos(ang).to(dt))
        self.register_buffer("rsin", torch.sin(ang).to(dt))
        self.kc: List[torch.Tensor] = []
        self.vc: List[torch.Tensor] = []

    def _rope(self, x: "torch.Tensor", pos: int, s: int) -> "torch.Tensor":
        """Applies NeoX rotary embeddings at [pos, pos+s)."""
        c = self.rcos[pos:pos + s].unsqueeze(0).unsqueeze(0)
        si = self.rsin[pos:pos + s].unsqueeze(0).unsqueeze(0)
        half = x.shape[-1] // 2
        x1, x2 = x[..., :half], x[..., half:]
        return torch.cat([x1 * c - x2 * si, x2 * c + x1 * si], dim=-1)

    def init_kv(self, b: int, mx: int, dev: "torch.device") -> None:
        """Allocates module-buffer KV caches for b sequences, max mx positions."""
        dt = torch.bfloat16
        self.kc = [torch.zeros(b, self.hkv, mx, self.dh, dtype=dt, device=dev) for _ in range(self.nl)]
        self.vc = [torch.zeros(b, self.hkv, mx, self.dh, dtype=dt, device=dev) for _ in range(self.nl)]

    def decode_step(self, tids: "torch.Tensor", pos: int) -> "torch.Tensor":
        """Single decode step: tids[B] -> logits[B, V], captured in CUDA Graph."""
        b = tids.shape[0]
        x = self.tok_emb(tids).unsqueeze(1)
        qd, kvd = self.h * self.dh, self.hkv * self.dh
        for i in range(self.nl):
            h = F.rms_norm(x, (self.d,), self.an[i], 1e-5)
            qkv = self.wqkv[i](h).to(torch.bfloat16)
            q, k, v = qkv.split([qd, kvd, kvd], dim=-1)
            q = self._rope(q.view(b, 1, self.h, self.dh).transpose(1, 2), pos, 1)
            k = self._rope(k.view(b, 1, self.hkv, self.dh).transpose(1, 2), pos, 1)
            v = v.view(b, 1, self.hkv, self.dh).transpose(1, 2)
            self.kc[i][:, :, pos:pos + 1] = k
            self.vc[i][:, :, pos:pos + 1] = v
            ao = F.scaled_dot_product_attention(
                q, self.kc[i][:, :, :pos + 1], self.vc[i][:, :, :pos + 1],
                is_causal=False, enable_gqa=True,
            ).transpose(1, 2).reshape(b, 1, self.d)
            x = x + self.wo[i](ao).to(torch.bfloat16)
            h2 = F.rms_norm(x, (self.d,), self.mn[i], 1e-5)
            gu = self.wgu[i](h2).to(torch.bfloat16)
            gate, up = gu.chunk(2, dim=-1)
            x = x + self.wdn[i](F.silu(gate) * up).to(torch.bfloat16)
        logits = self.lm(F.rms_norm(x[:, -1:], (self.d,), self.fn_w, 1e-5)).squeeze(1)
        return logits.argmax(dim=-1)

    def prefill(self, tids: "torch.Tensor") -> "torch.Tensor":
        """Prefill: tids[1, S] -> logits[1, V], captured in CUDA Graph."""
        s = tids.shape[1]
        x = self.tok_emb(tids)
        qd, kvd = self.h * self.dh, self.hkv * self.dh
        for i in range(self.nl):
            h = F.rms_norm(x, (self.d,), self.an[i], 1e-5)
            qkv = self.wqkv[i](h).to(torch.bfloat16)
            q, k, v = qkv.split([qd, kvd, kvd], dim=-1)
            q = self._rope(q.view(1, s, self.h, self.dh).transpose(1, 2), 0, s)
            k = self._rope(k.view(1, s, self.hkv, self.dh).transpose(1, 2), 0, s)
            v = v.view(1, s, self.hkv, self.dh).transpose(1, 2)
            ao = F.scaled_dot_product_attention(
                q, k, v, is_causal=True, enable_gqa=True,
            ).transpose(1, 2).reshape(1, s, self.d)
            x = x + self.wo[i](ao).to(torch.bfloat16)
            h2 = F.rms_norm(x, (self.d,), self.mn[i], 1e-5)
            gu = self.wgu[i](h2).to(torch.bfloat16)
            gate, up = gu.chunk(2, dim=-1)
            x = x + self.wdn[i](F.silu(gate) * up).to(torch.bfloat16)
        logits = self.lm(F.rms_norm(x[:, -1:], (self.d,), self.fn_w, 1e-5)).squeeze(1)
        return logits.to(torch.bfloat16)


def time_cuda_dual(fn: Any, warmup: int, iters: int) -> Tuple[float, float, List[float]]:
    """Back-to-back event mean + individually synced median + all reps."""
    for _ in range(warmup):
        fn()
    torch.cuda.synchronize()
    s0 = torch.cuda.Event(enable_timing=True)
    s1 = torch.cuda.Event(enable_timing=True)
    s0.record()
    for _ in range(iters):
        fn()
    s1.record()
    torch.cuda.synchronize()
    b2b = s0.elapsed_time(s1) / iters
    times: List[float] = []
    for _ in range(iters):
        e0 = torch.cuda.Event(enable_timing=True)
        e1 = torch.cuda.Event(enable_timing=True)
        e0.record()
        fn()
        e1.record()
        torch.cuda.synchronize()
        times.append(round(e0.elapsed_time(e1), 4))
    return round(b2b, 4), round(statistics.median(times), 4), times


def capture_graph(fn: Any) -> "torch.cuda.CUDAGraph":
    """Captures fn into a CUDA Graph after side-stream warmup."""
    stream = torch.cuda.Stream()
    stream.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(stream):
        for _ in range(3):
            fn()
    torch.cuda.current_stream().wait_stream(stream)
    torch.cuda.synchronize()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        fn()
    torch.cuda.synchronize()
    return g


def run_bench(args: argparse.Namespace) -> None:
    """Runs the full W4A16 Llama-3 8B benchmark with CUDA Graphs."""
    if not HAS_TORCH or not torch.cuda.is_available():
        print("[SKIP] No CUDA"); sys.exit(0)
    dev = torch.device("cuda:0")
    gpu = sanitize_gpu(torch.cuda.get_device_name(0))
    print(f"[PT-W4A16] GPU: {gpu}, torch {torch.__version__}")
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    model = LlamaW4(dev)
    model.eval()
    model.requires_grad_(False)
    w, it = args.warmup, args.iters
    results: Dict[str, Any] = {
        "framework": "pytorch", "mode": "w4a16", "model": "llama3_8b",
        "group_size": 128, "gpu": gpu,
    }
    # Decode: B=1,4,8,16,32 at S_kv=512
    dec: Dict[str, Any] = {}
    for batch in [1, 4, 8, 16, 32]:
        label = f"b{batch}"
        print(f"[PT] Decode B={batch} S_kv=512 ...")
        try:
            with torch.inference_mode():
                model.init_kv(batch, 576, dev)
                tids = torch.randint(0, 128256, (batch,), device=dev)
                for p in range(512):
                    model.decode_step(tids, p)
                g = capture_graph(lambda: model.decode_step(tids, 512))
                b2b, med, reps = time_cuda_dual(lambda: g.replay(), w, it)
            tps = round(batch * 1000.0 / med, 2)
            print(f"  -> b2b={b2b:.3f} med={med:.3f} ms, {tps:.1f} tok/s")
            dec[label] = {"step_ms": med, "gpu_mean_ms": b2b,
                          "tokens_per_second": tps, "reps_ms": reps}
            del g
        except Exception as e:
            print(f"  [ERROR] {e}")
            dec[label] = {"error": str(e)}
        model.kc, model.vc = [], []
        gc.collect(); torch.cuda.empty_cache()
    results["decode"] = dec
    # Prefill: S=128, S=512 (also CUDA-Graphed)
    pre: Dict[str, Any] = {}
    for sl in [128, 512]:
        label = f"s{sl}"
        print(f"[PT] Prefill S={sl} ...")
        try:
            with torch.inference_mode():
                tids = torch.randint(0, 128256, (1, sl), device=dev)
                g = capture_graph(lambda: model.prefill(tids))
                b2b, med, reps = time_cuda_dual(lambda: g.replay(), w, it)
            tps = round(sl * 1000.0 / med, 2)
            print(f"  -> b2b={b2b:.3f} med={med:.3f} ms, {tps:.1f} tok/s")
            pre[label] = {"gpu_mean_ms": med, "tokens_per_second": tps, "reps_ms": reps}
            del g
        except Exception as e:
            print(f"  [ERROR] {e}")
            pre[label] = {"error": str(e)}
        gc.collect(); torch.cuda.empty_cache()
    results["prefill"] = pre
    with open(args.out_json, "w") as f:
        json.dump(results, f, indent=2)
    print(f"[PT] Written {args.out_json}")
    del model; gc.collect(); torch.cuda.empty_cache()


def _pick(runs: List[Dict], path: List[str], agg: str = "median") -> Optional[float]:
    """Extracts nested field from runs and returns median/min/max."""
    vals = []
    for r in runs:
        v: Any = r
        for k in path:
            v = v.get(k) if isinstance(v, dict) else None
            if v is None: break
        if isinstance(v, (int, float)): vals.append(float(v))
    if not vals: return None
    return {"min": min, "max": max}.get(agg, statistics.median)(vals)  # type: ignore[arg-type]

def _winner(pt: Optional[float], aln: Optional[float]) -> Tuple[Optional[float], str]:
    """Returns (speedup, winner) using 3% tie rule."""
    if not pt or not aln or pt <= 0 or aln <= 0: return None, "unknown"
    spd = round(pt / aln, 2)
    gap = abs(pt - aln) / min(pt, aln)
    if gap < 0.03: return spd, "tie"
    return spd, "alien_ml" if aln < pt else "pytorch"


def run_merge(args: argparse.Namespace) -> None:
    """Merges 3 fresh-process runs into the final results JSON."""
    def load(s: str) -> List[Dict]:
        out = []
        for p in (s.split(";") if s else []):
            p = p.strip()
            if p and os.path.isfile(p):
                with open(p) as f: out.append(json.load(f))
        return out
    pt, aln = load(args.pt_runs), load(args.aln_runs)
    commit = branch = ""
    try: commit = subprocess.check_output(["git", "rev-parse", "HEAD"], stderr=subprocess.DEVNULL).decode().strip()
    except Exception: pass
    try: branch = subprocess.check_output(["git", "rev-parse", "--abbrev-ref", "HEAD"], stderr=subprocess.DEVNULL).decode().strip()
    except Exception: pass
    shas: Dict[str, str] = {}
    here = os.path.abspath(__file__)
    bench_dir = os.path.dirname(here)
    repo_root = os.path.dirname(os.path.dirname(bench_dir))
    for label, p in [
        ("bench_a100_w4a16_llama3_8b_oss.py", here),
        ("bench_a100_w4a16_llama3_8b_oss.aln", os.path.join(bench_dir, "bench_a100_w4a16_llama3_8b_oss.aln")),
        ("m15_w4a16_llama3_8b_oss_parity_test.aln", os.path.join(repo_root, "tests", "ml", "m15_w4a16_llama3_8b_oss_parity_test.aln")),
    ]:
        if os.path.isfile(p): shas[label] = file_sha256(p)
    gpu = sanitize_gpu(pt[0].get("gpu", "A100")) if pt else (sanitize_gpu(aln[0].get("gpu", "A100")) if aln else "NVIDIA A100-SXM4-40GB")
    comp: Dict[str, Any] = {}
    for bk in ["b1", "b4", "b8", "b16", "b32"]:
        pm, am = _pick(pt, ["decode", bk, "step_ms"]), _pick(aln, ["decode", bk, "step_ms"])
        spd, w = _winner(pm, am)
        comp[f"decode_{bk}"] = {
            "pytorch": {"median_ms": pm, "tokens_per_second": _pick(pt, ["decode", bk, "tokens_per_second"]),
                        "reps_ms": [r.get("decode", {}).get(bk, {}).get("reps_ms") for r in pt if r.get("decode", {}).get(bk, {}).get("reps_ms")]},
            "alien_ml": {"median_ms": am, "tokens_per_second": _pick(aln, ["decode", bk, "tokens_per_second"]),
                         "reps_ms": [r.get("decode", {}).get(bk, {}).get("reps_ms") for r in aln if r.get("decode", {}).get(bk, {}).get("reps_ms")]},
            "speedup_vs_pt": spd, "winner": w}
    for sk in ["s128", "s512"]:
        pm, am = _pick(pt, ["prefill", sk, "gpu_mean_ms"]), _pick(aln, ["prefill", sk, "gpu_mean_ms"])
        spd, w = _winner(pm, am)
        comp[f"prefill_{sk}"] = {
            "pytorch": {"median_ms": pm, "tokens_per_second": _pick(pt, ["prefill", sk, "tokens_per_second"]),
                        "reps_ms": [r.get("prefill", {}).get(sk, {}).get("reps_ms") for r in pt if r.get("prefill", {}).get(sk, {}).get("reps_ms")]},
            "alien_ml": {"median_ms": am, "tokens_per_second": _pick(aln, ["prefill", sk, "tokens_per_second"]),
                         "reps_ms": [r.get("prefill", {}).get(sk, {}).get("reps_ms") for r in aln if r.get("prefill", {}).get(sk, {}).get("reps_ms")]},
            "speedup_vs_pt": spd, "winner": w}
    aw = sum(1 for v in comp.values() if v.get("winner") == "alien_ml")
    pw = sum(1 for v in comp.values() if v.get("winner") == "pytorch")
    ti = sum(1 for v in comp.values() if v.get("winner") == "tie")
    final = {
        "schema_version": 1, "suite": "a100_w4a16_llama3_8b_oss",
        "provenance": {
            "generated_by": "bench/ml/bench_a100_w4a16_llama3_8b_oss.py --mode merge",
            "date_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
            "git_commit": commit, "git_branch": branch, "script_sha256": shas,
            "independent_processes": {"pytorch": len(pt), "alien_ml": len(aln)},
            "timing_protocol": {"primary": "3-process median of CUDA-event ms (CUDA Graph replay)", "identical_on_both_sides": True},
            "pt_baseline": "gpt-fast: inference_mode + requires_grad_(False) + F.rms_norm + enable_gqa + is_causal + CUDA Graph (decode AND prefill)",
        },
        "hardware": {"gpu": gpu, "vram_gib": 40, "compute_cap": "8.0", "sm_arch": "sm_80",
                     "hbm2e_peak_gbs": A100_HBM, "bf16_tc_peak_tflops": A100_TC},
        "model": {"name": "llama3_8b", "layers": 32, "d_model": 4096, "n_heads": 32,
                  "n_kv_heads": 8, "head_dim": 128, "ffn_dim": 14336, "vocab": 128256},
        "quantization": {"format": "W4A16", "weight_bits": 4, "activation_dtype": "bf16", "group_size": 128},
        "comparisons": comp,
        "summary": {"alien_ml_wins": aw, "pytorch_wins": pw, "ties": ti, "total_cells": len(comp),
                    "verdict": f"Alien-ML wins {aw}/{len(comp)}, ties {ti}/{len(comp)}, PyTorch wins {pw}/{len(comp)}"},
    }
    with open(args.out_json, "w") as f: json.dump(final, f, indent=2)
    print(f"[MERGE] Written {args.out_json}: Alien-ML {aw}/{len(comp)}, ties {ti}, PT {pw}")


def main() -> None:
    """CLI entry point for bench and merge modes."""
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=["bench", "merge"], default="bench")
    ap.add_argument("--out-json", default="/tmp/pt_w4a16_8b.json")
    ap.add_argument("--pt-runs", default="")
    ap.add_argument("--aln-runs", default="")
    ap.add_argument("--warmup", type=int, default=3)
    ap.add_argument("--iters", type=int, default=8)
    args = ap.parse_args()
    {"bench": run_bench, "merge": run_merge}[args.mode](args)

if __name__ == "__main__":
    main()
