#!/usr/bin/env python3
"""PyTorch CUDA best-of-modes reference for bench/ml/bench_a100_recsys.aln.

Measures batched steady-state GPU latency (median over windows of K synchronized calls,
identical timing protocol to bench_a100_recsys.aln) on bit-identical seeded random data
across ALL applicable strong PyTorch modes per cell:
  - eager
  - cudagraph (explicit manual torch.cuda.CUDAGraph over pre-allocated static buffers)
  - torch.compile(default)
  - torch.compile(max-autotune-no-cudagraphs)
  - torch.compile(reduce-overhead) (Inductor internal CUDA Graphs with cudagraph_mark_step_begin)
  - torch.compile(max-autotune-no-cudagraphs)+cudagraph (compiled with max-autotune-no-cudagraphs
    and captured into an explicit manual static torch.cuda.CUDAGraph)

Records the fastest valid PyTorch mode per cell (pytorch_best_us, pytorch_best_mode) and
verifies live numeric output parity against Alien's dumped output binaries (--parity-dir).

Workloads (6 OSS RecSys & 16-bit sequence-op families, 33 cells):
  1. DLRM (B=4096, 26 tables x 64, bottom 13-512-256-64, top 415-512-256-1) infer & train
  2. DCN-V2 (B=4096, D=512, 4 cross layers; f32 includes D->1 head + BCE) infer & train
  3. MMoE (B=4096, D_in=1024, E_dim=512, TW=256, E=8, T=4, native dtype weights & grads) infer & train
  4. Jagged HSTU Stack (B=64, S_max=128, L=4, Dm=256, H=4, Dh=64) infer
  5. Sparse MoE (T=4096, D=512, H=1024, E=8, K=2, SwiGLU, fair sorted dispatch) infer
  6. 16-bit Sequence Ops ([65536, 384], bf16 & f16): ln_fwd, colsum, bar_silu, ams_silu, ln_dwdb

TF32 is disabled so strict-FP32 uses IEEE f32 GEMMs on both sides.
Usage:
  ${ALIEN_TORCH_PYTHON:-python3} bench/ml/bench_a100_recsys_pt.py \
    --windows 15 --warmup 5 --k-model 10 --k-seq 50 \
    [--only dlrm,dcnv2,mmoe,hstu,sparse_moe,seq_ops] \
    [--parity-dir /tmp/recsys_parity] --out /tmp/pt_recsys.json
"""

import argparse
import json
import math
import os
import statistics
import subprocess
import sys
import time

import numpy as np
import torch
import torch.nn.functional as F

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False
torch._dynamo.config.recompile_limit = 64
torch._dynamo.config.accumulated_recompile_limit = 512
DEV = "cuda"

DT_MAP = {
    "f32": torch.float32,
    "bf16": torch.bfloat16,
    "f16": torch.float16,
}


# ---------------------------------------------------------------------------
# Deterministic counter-based PRNG (bit-identical to bench_a100_recsys.aln)
# ---------------------------------------------------------------------------

def det_hash(seed: int, n: int) -> torch.Tensor:
    i = torch.arange(n, device=DEV, dtype=torch.int64)
    x = (i + seed * 2654435761) & 0x7FFFFFFF
    x = ((x ^ (x >> 16)) * 73244475) & 0x7FFFFFFF
    x = ((x ^ (x >> 16)) * 73244475) & 0x7FFFFFFF
    return x ^ (x >> 16)


def det_rand(shape, seed: int, scale: float, dtype, bias: float = 0.0) -> torch.Tensor:
    n = math.prod(shape)
    h = det_hash(seed, n)
    u = ((h % 2000001) - 1000000).to(torch.float32) * (scale / 1000000.0) + bias
    return u.view(shape).to(dtype)


def det_rand_i64(shape, seed: int, m: int) -> torch.Tensor:
    n = math.prod(shape)
    return (det_hash(seed, n) % m).view(shape)


def det_rand_bin(shape, seed: int) -> torch.Tensor:
    n = math.prod(shape)
    return ((det_hash(seed, n) % 1000) < 300).to(torch.float32).view(shape)


# ---------------------------------------------------------------------------
# Parity verification & batched steady-state best-of-modes timer
# ---------------------------------------------------------------------------

def check_parity(parity_dir: str, name: str, out_dt: str, ref_tensor: torch.Tensor,
                 compute_dt: str = "", tol_override: float = 0.0):
    """Compares Alien dumped binary <parity_dir>/<name>.<out_dt>.bin against ref_tensor."""
    if not parity_dir:
        return {"parity_status": "SKIP", "parity_rel_l2": None, "parity_max_abs": None}
    path = os.path.join(parity_dir, f"{name}.{out_dt}.bin")
    if not os.path.exists(path):
        print(f"  [PARITY-MISSING] {path}", file=sys.stderr)
        return {"parity_status": "MISSING", "parity_rel_l2": None, "parity_max_abs": None}
    raw = open(path, "rb").read()
    if out_dt == "f32":
        aln = torch.from_numpy(np.frombuffer(raw, dtype=np.float32).copy()).to(DEV)
    elif out_dt == "bf16":
        aln = torch.from_numpy(np.frombuffer(raw, dtype=np.uint16).copy()).view(torch.bfloat16).to(DEV).float()
    elif out_dt == "f16":
        aln = torch.from_numpy(np.frombuffer(raw, dtype=np.float16).copy()).to(DEV).float()
    else:
        raise ValueError(f"unsupported out_dt: {out_dt}")
    ref = ref_tensor.detach().float().reshape(-1)
    if aln.numel() != ref.numel():
        print(f"  [PARITY-SHAPE] {name}: aln={aln.numel()} vs pt={ref.numel()}", file=sys.stderr)
        return {"parity_status": "FAIL", "parity_rel_l2": float("inf"), "parity_max_abs": float("inf")}
    diff = (aln - ref).abs()
    max_abs = float(diff.max().item())
    denom = float(ref.norm().item())
    rel_l2 = float((aln - ref).norm().item() / max(denom, 1e-12))
    cdt = compute_dt or out_dt
    tol = tol_override if tol_override > 0.0 else (1e-3 if cdt == "f32" else 3e-2)
    status = "PASS" if (math.isfinite(rel_l2) and rel_l2 <= tol) else "FAIL"
    if status != "PASS":
        print(f"  [PARITY-FAIL] {name}: rel_l2={rel_l2:.3e} max_abs={max_abs:.3e} tol={tol}", file=sys.stderr)
    return {
        "parity_status": status,
        "parity_rel_l2": float(f"{rel_l2:.3e}"),
        "parity_max_abs": float(f"{max_abs:.3e}"),
    }


def check_parity_multi(parity_dir: str, specs, out_dt: str, compute_dt: str = "",
                       tol_override: float = 0.0):
    """Checks parity for every (name, ref_tensor) in specs and returns worst-case rel_l2/max_abs."""
    if not parity_dir:
        return {"parity_status": "SKIP", "parity_rel_l2": None, "parity_max_abs": None}
    worst_rel = 0.0
    worst_abs = 0.0
    all_pass = True
    for nm, ref_t in specs:
        r = check_parity(parity_dir, nm, out_dt, ref_t, compute_dt=compute_dt, tol_override=tol_override)
        if r["parity_status"] != "PASS":
            all_pass = False
        if r["parity_rel_l2"] is not None and r["parity_rel_l2"] > worst_rel:
            worst_rel = r["parity_rel_l2"]
        if r["parity_max_abs"] is not None and r["parity_max_abs"] > worst_abs:
            worst_abs = r["parity_max_abs"]
    return {
        "parity_status": "PASS" if all_pass else "FAIL",
        "parity_rel_l2": float(f"{worst_rel:.3e}"),
        "parity_max_abs": float(f"{worst_abs:.3e}"),
    }


def time_batched_us(fn, warmup: int, windows: int, k: int) -> float:
    """Measures median us/call over `windows` windows of `k` synchronized replays.

    Matches bench_a100_recsys.aln symmetrically: runs a 250 ms single-replay GPU
    boost-clock ramp followed by `warmup` batched `k`-replay warmups before window 0.
    """
    if warmup > 0:
        t_end = time.perf_counter_ns() + 250_000_000
        while time.perf_counter_ns() < t_end:
            fn()
            torch.cuda.synchronize()
        for _ in range(warmup):
            for _ in range(k):
                fn()
            torch.cuda.synchronize()
    times = []
    for _ in range(windows):
        torch.cuda.synchronize()
        t0 = time.perf_counter_ns()
        for _ in range(k):
            fn()
        torch.cuda.synchronize()
        t1 = time.perf_counter_ns()
        times.append((t1 - t0) / (1000.0 * k))
    return round(statistics.median(times), 2)


def capture_cudagraph(fn, no_grad: bool, stream=None, warmup_iters: int = 3):
    """Captures fn on pre-allocated static buffers into an explicit torch.cuda.CUDAGraph."""
    s = stream if stream is not None else torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(warmup_iters):
            if no_grad:
                with torch.no_grad():
                    fn()
            else:
                fn()
    torch.cuda.current_stream().wait_stream(s)
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g, stream=s):
        if no_grad:
            with torch.no_grad():
                _out = fn()
        else:
            _out = fn()
    torch.cuda.synchronize()
    return lambda: g.replay()


def bench_best_of(name: str, fn, warmup: int, windows: int, k: int,
                  no_grad: bool, allow_cudagraph: bool = True, allow_compile: bool = True,
                  allow_max_autotune: bool = True):
    """Evaluates eager, manual CUDAGraph, compile(max-autotune)+manual CUDAGraph, and torch.compile modes."""
    modes = {}

    def run_eager():
        if no_grad:
            with torch.no_grad():
                return fn()
        return fn()

    modes["eager"] = time_batched_us(run_eager, warmup, windows, k)
    eager_us = modes["eager"]

    if allow_cudagraph:
        try:
            cg_fn = capture_cudagraph(fn, no_grad)
            modes["cudagraph"] = time_batched_us(cg_fn, warmup, windows, k)
        except Exception as exc:
            print(f"  [fallback] {name} cudagraph failed: {type(exc).__name__}: {str(exc)[:140]}", file=sys.stderr)

    # Run compile(max-autotune-no-cudagraphs)+cudagraph before other torch.compile modes and
    # warm up on the capture stream so manual CUDAGraph capture has no stream-0 autograd bindings.
    if allow_compile and allow_max_autotune and allow_cudagraph:
        cgc_label = "torch.compile(max-autotune-no-cudagraphs)+cudagraph"
        try:
            cfn = torch.compile(fn, mode="max-autotune-no-cudagraphs")
            s = torch.cuda.Stream()
            s.wait_stream(torch.cuda.current_stream())
            with torch.cuda.stream(s):
                _call_compiled(cfn, no_grad, False)
            torch.cuda.synchronize()
            f_before = int(torch._dynamo.utils.counters["frames"]["total"])
            with torch.cuda.stream(s):
                _call_compiled(cfn, no_grad, False)
            torch.cuda.synchronize()
            f_after_w = int(torch._dynamo.utils.counters["frames"]["total"])
            if f_after_w > f_before:
                print(f"  [fallback] {name} {cgc_label} rejected: dynamo recompiled on warmup", file=sys.stderr)
            else:
                cg_cfn = capture_cudagraph(cfn, no_grad, stream=s, warmup_iters=2)
                f_after_cg = int(torch._dynamo.utils.counters["frames"]["total"])
                if f_after_cg > f_before:
                    print(f"  [fallback] {name} {cgc_label} rejected: dynamo recompiled on capture", file=sys.stderr)
                else:
                    us = time_batched_us(cg_cfn, warmup, windows, k)
                    if us > 5.0 * eager_us:
                        print(f"  [fallback] {name} {cgc_label} rejected: spike us={us:.2f}", file=sys.stderr)
                    else:
                        modes[cgc_label] = us
        except Exception as exc:
            print(f"  [fallback] {name} {cgc_label} failed: {type(exc).__name__}: {str(exc)[:140]}", file=sys.stderr)

    if allow_compile:
        compile_specs = [("torch.compile(default)", "default", False)]
        if allow_max_autotune:
            compile_specs.append(("torch.compile(max-autotune-no-cudagraphs)", "max-autotune-no-cudagraphs", False))
        if allow_cudagraph:
            compile_specs.append(("torch.compile(reduce-overhead)", "reduce-overhead", True))
        for mode_label, c_mode, mark_step in compile_specs:
            try:
                cfn = torch.compile(fn, mode=c_mode)
                runner = (lambda c=cfn, ng=no_grad, ms=mark_step: _call_compiled(c, ng, ms))
                runner()
                torch.cuda.synchronize()
                f_before = int(torch._dynamo.utils.counters["frames"]["total"])
                runner()
                torch.cuda.synchronize()
                f_after_w = int(torch._dynamo.utils.counters["frames"]["total"])
                if f_after_w > f_before:
                    print(f"  [fallback] {name} {mode_label} rejected: dynamo recompiled on warmup", file=sys.stderr)
                    continue
                us = time_batched_us(runner, warmup, windows, k)
                f_after = int(torch._dynamo.utils.counters["frames"]["total"])
                if f_after > f_before or us > 5.0 * eager_us:
                    print(
                        f"  [fallback] {name} {mode_label} rejected: frames_delta={f_after - f_before} us={us:.2f}",
                        file=sys.stderr,
                    )
                    continue
                modes[mode_label] = us
            except Exception as exc:
                print(f"  [fallback] {name} {mode_label} failed: {type(exc).__name__}: {str(exc)[:140]}", file=sys.stderr)

    best_mode = min(modes, key=modes.get)
    best_us = modes[best_mode]
    return best_us, best_mode, modes


def _call_compiled(fn, no_grad: bool, mark_step: bool):
    if mark_step:
        torch.compiler.cudagraph_mark_step_begin()
    if no_grad:
        with torch.no_grad():
            return fn()
    return fn()


# ---------------------------------------------------------------------------
# 1. DLRM (B=4096, 26 tables x 64)
# ---------------------------------------------------------------------------

def bench_dlrm(windows, warmup, k, parity_dir):
    rows = []
    B, NT, D, R = 4096, 26, 64, 20000
    inter_dim = D + NT * (NT + 1) // 2
    tri_i, tri_j = torch.triu_indices(NT + 1, NT + 1, offset=1, device=DEV)
    for dt_name in ("f32", "bf16", "f16"):
        dt = DT_MAP[dt_name]
        W_emb = det_rand((NT * R, D), 1001, 0.05, dt)
        idx = det_rand_i64((NT * B * 4,), 1002, R)
        t_off = torch.arange(NT, device=DEV, dtype=torch.int64).repeat_interleave(B * 4) * R
        gid = idx + t_off
        off = torch.arange(0, NT * B * 4, 4, device=DEV, dtype=torch.int64)
        x = det_rand((B, 13), 1003, 0.5, dt)
        y = det_rand_bin((B,), 1005)

        bot_w = [
            det_rand((512, 13), 1010, 0.1, dt),
            det_rand((256, 512), 1011, 0.05, dt),
            det_rand((64, 256), 1012, 0.06, dt),
        ]
        bot_b = [torch.zeros(n, device=DEV, dtype=dt) for n in (512, 256, 64)]
        top_w = [
            det_rand((512, inter_dim), 1020, 0.05, dt),
            det_rand((256, 512), 1021, 0.05, dt),
            det_rand((1, 256), 1022, 0.06, dt),
        ]
        top_b = [
            torch.zeros(512, device=DEV, dtype=dt),
            torch.zeros(256, device=DEV, dtype=dt),
            torch.zeros(1, device=DEV, dtype=torch.float32),
        ]

        # Note: Alien's 16-bit DLRM infer pads inter_dim (415 -> 416) with a zero column in top_w[0].
        # For exact parity on 16-bit infer, match the unpadded cols of top_w[0] (col 415 is multiplied by 0).
        if dt_name != "f32":
            top_w0_pad = det_rand((512, inter_dim + 1), 1020, 0.05, dt)[:, :inter_dim].contiguous()
            top_w[0] = top_w0_pad

        def fwd_infer():
            e = F.embedding_bag(gid, W_emb, off, mode="sum").view(NT, B, D).transpose(0, 1)
            h = x
            for w, b in zip(bot_w, bot_b):
                h = F.relu(F.linear(h, w, b))
            allv = torch.cat([h.unsqueeze(1), e], dim=1)
            z = torch.bmm(allv, allv.transpose(1, 2))[:, tri_i, tri_j]
            h = torch.cat([h, z], dim=1)
            h = F.relu(F.linear(h, top_w[0], top_b[0]))
            h = F.relu(F.linear(h, top_w[1], top_b[1]))
            return F.linear(h.float(), top_w[2].float(), top_b[2]).squeeze(-1)

        nm = f"dlrm_b4096_infer_{dt_name}"
        with torch.no_grad():
            ref = fwd_infer()
        par = check_parity(parity_dir, nm, "f32", ref, compute_dt=dt_name)
        us, mode, modes = bench_best_of(nm, fwd_infer, warmup, windows, k, no_grad=True)
        print(f"  {nm}: {us:.2f} us ({mode}) parity={par['parity_status']} ({par['parity_rel_l2']})", flush=True)
        rows.append({
            "name": nm, "family": "dlrm", "mode": "infer", "dtype": dt_name,
            "pytorch_us": us, "pytorch_mode": mode, "pytorch_modes": modes, "batch_k": k, **par,
        })

        # Train step (unpadded inter_dim=415 on all dtypes)
        top_w_tr = [
            det_rand((512, inter_dim), 1020, 0.05, dt),
            det_rand((256, 512), 1021, 0.05, dt),
            det_rand((1, 256), 1022, 0.06, dt),
        ]
        emb = det_rand((B, NT, D), 1004, 0.08, dt)
        p_bot_w = [w.detach().clone().requires_grad_(True) for w in bot_w]
        p_bot_b = [b.detach().clone().requires_grad_(True) for b in bot_b]
        p_top_w = [w.detach().clone().requires_grad_(True) for w in top_w_tr]
        p_top_b = [b.detach().clone().requires_grad_(True) for b in top_b]
        p_emb = emb.detach().clone().requires_grad_(True)
        params = p_bot_w + p_bot_b + p_top_w + p_top_b + [p_emb]

        def train_step():
            h = x
            for w, b in zip(p_bot_w, p_bot_b):
                h = F.relu(F.linear(h, w, b))
            allv = torch.cat([h.unsqueeze(1), p_emb], dim=1)
            z = torch.bmm(allv, allv.transpose(1, 2))[:, tri_i, tri_j]
            h = torch.cat([h, z], dim=1)
            h = F.relu(F.linear(h, p_top_w[0], p_top_b[0]))
            h = F.relu(F.linear(h, p_top_w[1], p_top_b[1]))
            logits = F.linear(h.float(), p_top_w[2].float(), p_top_b[2]).squeeze(-1)
            loss = F.binary_cross_entropy_with_logits(logits, y)
            return torch.autograd.grad(loss, params)

        nm_tr = f"dlrm_b4096_train_{dt_name}"
        ref_tr = train_step()[8]
        par_tr = check_parity(parity_dir, nm_tr, dt_name, ref_tr, compute_dt=dt_name)
        us_tr, mode_tr, modes_tr = bench_best_of(nm_tr, train_step, warmup, windows, k, no_grad=False)
        print(f"  {nm_tr}: {us_tr:.2f} us ({mode_tr}) parity={par_tr['parity_status']} ({par_tr['parity_rel_l2']})", flush=True)
        rows.append({
            "name": nm_tr, "family": "dlrm", "mode": "train", "dtype": dt_name,
            "pytorch_us": us_tr, "pytorch_mode": mode_tr, "pytorch_modes": modes_tr, "batch_k": k, **par_tr,
        })
    return rows


# ---------------------------------------------------------------------------
# 2. DCN-V2 (B=4096, D=512, L=4)
# ---------------------------------------------------------------------------

def bench_dcnv2(windows, warmup, k, parity_dir):
    rows = []
    B, D, L = 4096, 512, 4
    for dt_name in ("f32", "bf16", "f16"):
        dt = DT_MAP[dt_name]
        x0 = det_rand((B, D), 2001, 0.5, dt)
        ws = [det_rand((D, D), 2010 + i, 0.044, dt) for i in range(L)]
        bs = [torch.zeros(D, device=DEV, dtype=dt) for _ in range(L)]

        if dt_name == "f32":
            # Exact math match with Alien dcn-fused-plan-compile!: 4 cross layers + D->1 head (+ BCE for train)
            head_w = det_rand((1, D), 2021, 0.044, dt)
            head_b = torch.zeros(1, device=DEV, dtype=dt)
            y = det_rand_bin((B, 1), 2022)

            def fwd_infer():
                h = x0
                for w, b in zip(ws, bs):
                    h = x0 * F.linear(h, w, b) + h
                return F.linear(h, head_w, head_b)

            nm = "dcnv2_b4096_d512_l4_infer_f32"
            with torch.no_grad():
                ref = fwd_infer()
            par = check_parity(parity_dir, nm, "f32", ref)
            us, mode, modes = bench_best_of(nm, fwd_infer, warmup, windows, k, no_grad=True)
            print(f"  {nm}: {us:.2f} us ({mode}) parity={par['parity_status']} ({par['parity_rel_l2']})", flush=True)
            rows.append({
                "name": nm, "family": "dcnv2", "mode": "infer", "dtype": "f32",
                "pytorch_us": us, "pytorch_mode": mode, "pytorch_modes": modes, "batch_k": k, **par,
            })

            p_x0 = x0.detach().clone().requires_grad_(True)
            p_ws = [w.detach().clone().requires_grad_(True) for w in ws]
            p_bs = [b.detach().clone().requires_grad_(True) for b in bs]
            p_hw = head_w.detach().clone().requires_grad_(True)
            p_hb = head_b.detach().clone().requires_grad_(True)
            params = [p_x0] + p_ws + p_bs + [p_hw, p_hb]

            def train_step():
                h = p_x0
                for w, b in zip(p_ws, p_bs):
                    h = p_x0 * F.linear(h, w, b) + h
                logits = F.linear(h, p_hw, p_hb)
                loss = F.binary_cross_entropy_with_logits(logits, y)
                return torch.autograd.grad(loss, params)

            nm_tr = "dcnv2_b4096_d512_l4_train_f32"
            ref_tr = train_step()[1]
            par_tr = check_parity(parity_dir, nm_tr, "f32", ref_tr, compute_dt="f32")
            us_tr, mode_tr, modes_tr = bench_best_of(nm_tr, train_step, warmup, windows, k, no_grad=False)
            print(f"  {nm_tr}: {us_tr:.2f} us ({mode_tr}) parity={par_tr['parity_status']} ({par_tr['parity_rel_l2']})", flush=True)
            rows.append({
                "name": nm_tr, "family": "dcnv2", "mode": "train", "dtype": "f32",
                "pytorch_us": us_tr, "pytorch_mode": mode_tr, "pytorch_modes": modes_tr, "batch_k": k, **par_tr,
            })
        else:
            dy = det_rand((B, D), 2020, 0.1, dt)

            def fwd_infer():
                h = x0
                for w, b in zip(ws, bs):
                    h = x0 * F.linear(h, w, b) + h
                return h

            nm = f"dcnv2_b4096_d512_l4_infer_{dt_name}"
            with torch.no_grad():
                ref = fwd_infer()
            par = check_parity(parity_dir, nm, dt_name, ref)
            us, mode, modes = bench_best_of(nm, fwd_infer, warmup, windows, k, no_grad=True)
            print(f"  {nm}: {us:.2f} us ({mode}) parity={par['parity_status']} ({par['parity_rel_l2']})", flush=True)
            rows.append({
                "name": nm, "family": "dcnv2", "mode": "infer", "dtype": dt_name,
                "pytorch_us": us, "pytorch_mode": mode, "pytorch_modes": modes, "batch_k": k, **par,
            })

            p_ws = [w.detach().clone().requires_grad_(True) for w in ws]
            p_bs = [b.detach().clone().requires_grad_(True) for b in bs]
            params = p_ws + p_bs

            def train_step():
                h = x0
                for w, b in zip(p_ws, p_bs):
                    h = x0 * F.linear(h, w, b) + h
                return torch.autograd.grad(h, params, grad_outputs=dy)

            nm_tr = f"dcnv2_b4096_d512_l4_train_{dt_name}"
            ref_tr = train_step()[0]
            par_tr = check_parity(parity_dir, nm_tr, dt_name, ref_tr)
            us_tr, mode_tr, modes_tr = bench_best_of(nm_tr, train_step, warmup, windows, k, no_grad=False)
            print(f"  {nm_tr}: {us_tr:.2f} us ({mode_tr}) parity={par_tr['parity_status']} ({par_tr['parity_rel_l2']})", flush=True)
            rows.append({
                "name": nm_tr, "family": "dcnv2", "mode": "train", "dtype": dt_name,
                "pytorch_us": us_tr, "pytorch_mode": mode_tr, "pytorch_modes": modes_tr, "batch_k": k, **par_tr,
            })
    return rows


# ---------------------------------------------------------------------------
# 3. MMoE (B=4096, D_in=1024, E_dim=512, TW=256, E=8, T=4)
# ---------------------------------------------------------------------------

def bench_mmoe(windows, warmup, k, parity_dir):
    rows = []
    B, D_in, E_dim, TW, E, T = 4096, 1024, 512, 256, 8, 4
    for dt_name in ("f32", "bf16", "f16"):
        dt = DT_MAP[dt_name]
        x = det_rand((B, D_in), 3001, 0.5, dt)
        w_exp = det_rand((E * E_dim, D_in), 3004, 0.031, dt)
        w_gate = det_rand((T * E, D_in), 3005, 0.031, dt)
        w_t0 = det_rand((T, TW, E_dim), 3006, 0.044, dt)
        w_t1 = det_rand((T, 1, TW), 3007, 0.062, dt)

        def fwd_infer():
            exp = F.relu(F.linear(x, w_exp)).view(B, E, E_dim)
            gate = torch.softmax(F.linear(x, w_gate).view(B, T, E).float(), dim=-1).to(dt)
            comb = torch.bmm(gate, exp).transpose(0, 1)  # [T, B, E_dim]
            th = F.relu(torch.bmm(comb, w_t0.transpose(1, 2)))
            logits = torch.bmm(th, w_t1.transpose(1, 2)).squeeze(-1)  # [T, B]
            return logits

        nm = f"mmoe_b4096_e8_t4_infer_{dt_name}"
        with torch.no_grad():
            ref = fwd_infer()
        par = check_parity(parity_dir, nm, dt_name, ref, compute_dt=dt_name)
        us, mode, modes = bench_best_of(nm, fwd_infer, warmup, windows, k, no_grad=True)
        print(f"  {nm}: {us:.2f} us ({mode}) parity={par['parity_status']} ({par['parity_rel_l2']})", flush=True)
        rows.append({
            "name": nm, "family": "mmoe", "mode": "infer", "dtype": dt_name,
            "pytorch_us": us, "pytorch_mode": mode, "pytorch_modes": modes, "batch_k": k, **par,
        })

        # Train step: exact match with Alien packed MMoE train (native dtype weights & grads, BCE loss)
        y = det_rand_bin((T, B), 3008)
        p_list = [
            x.detach().clone().requires_grad_(True),
            w_exp.detach().clone().requires_grad_(True),
            w_gate.detach().clone().requires_grad_(True),
            w_t0.detach().clone().requires_grad_(True),
            w_t1.detach().clone().requires_grad_(True),
        ]

        def train_step():
            px, pwe, pwg, pwt0, pwt1 = p_list
            exp = F.relu(F.linear(px, pwe)).view(B, E, E_dim)
            gate = torch.softmax(F.linear(px, pwg).view(B, T, E).float(), dim=-1).to(dt)
            comb = torch.bmm(gate, exp).transpose(0, 1)
            th = F.relu(torch.bmm(comb, pwt0.transpose(1, 2)))
            logits = torch.bmm(th, pwt1.transpose(1, 2)).squeeze(-1)
            loss = F.binary_cross_entropy_with_logits(logits.float(), y) * (T * 1024.0)
            return torch.autograd.grad(loss, p_list)

        nm_tr = f"mmoe_b4096_e8_t4_train_{dt_name}"
        ref_grads = train_step()
        grad_specs = [
            (f"{nm_tr}__d_x", ref_grads[0]),
            (f"{nm_tr}__d_w_exp", ref_grads[1]),
            (f"{nm_tr}__d_w_gate", ref_grads[2]),
            (f"{nm_tr}__d_w_t0", ref_grads[3]),
            (nm_tr, ref_grads[4]),
        ]
        # Full-chain backward passes through two discontinuous ReLU boundaries (expert + tower);
        # 1024x AMP loss scale keeps f16 d_x out of subnormals.
        tr_tol = 5e-3 if dt_name == "f32" else 5e-2
        par_tr = check_parity_multi(parity_dir, grad_specs, dt_name, compute_dt=dt_name, tol_override=tr_tol)
        us_tr, mode_tr, modes_tr = bench_best_of(nm_tr, train_step, warmup, windows, k, no_grad=False)
        print(f"  {nm_tr}: {us_tr:.2f} us ({mode_tr}) parity={par_tr['parity_status']} ({par_tr['parity_rel_l2']})", flush=True)
        rows.append({
            "name": nm_tr, "family": "mmoe", "mode": "train", "dtype": dt_name,
            "pytorch_us": us_tr, "pytorch_mode": mode_tr, "pytorch_modes": modes_tr, "batch_k": k, **par_tr,
        })
    return rows


# ---------------------------------------------------------------------------
# 4. Jagged HSTU Stack Infer (B=64, S=128, L=4, H=4, Dh=64)
# ---------------------------------------------------------------------------

def bench_hstu_stack(windows, warmup, k, parity_dir):
    rows = []
    B, S, L, H, Dh = 64, 128, 4, 4, 64
    Dm = H * Dh
    scale = 1.0 / math.sqrt(Dh)
    inv_n = 1.0 / S
    mask = torch.tril(torch.ones((S, S), device=DEV, dtype=torch.bool))
    for dt_name in ("f32", "bf16"):
        dt = DT_MAP[dt_name]
        x = det_rand((B, S, Dm), 4001, 0.5, dt)
        w_qkvu = [det_rand((4 * Dm, Dm), 4010 + i * 2, 0.062, dt) for i in range(L)]
        b_qkvu = [torch.zeros(4 * Dm, device=DEV, dtype=dt) for _ in range(L)]
        gam = [torch.ones(Dm, device=DEV, dtype=torch.float32) for _ in range(L)]
        bet = [torch.zeros(Dm, device=DEV, dtype=torch.float32) for _ in range(L)]
        w_o = [det_rand((Dm, Dm), 4011 + i * 2, 0.062, dt) for i in range(L)]
        b_o = [torch.zeros(Dm, device=DEV, dtype=dt) for _ in range(L)]

        def fwd_infer():
            h = x
            for i in range(L):
                qkvu = F.linear(h, w_qkvu[i], b_qkvu[i])
                q, k_t, v, u = qkvu.chunk(4, dim=-1)
                q = q.view(B, S, H, Dh).transpose(1, 2)
                k_t = k_t.view(B, S, H, Dh).transpose(1, 2)
                v = v.view(B, S, H, Dh).transpose(1, 2)
                scores = torch.matmul(q, k_t.transpose(-2, -1)) * scale
                attn = F.silu(scores) * inv_n
                attn = attn.masked_fill(~mask, 0.0)
                ctx = torch.matmul(attn, v).transpose(1, 2).reshape(B, S, Dm)
                ln = F.layer_norm(ctx.float(), (Dm,), gam[i], bet[i], 1e-5).to(dt)
                gated = ln * F.silu(u)
                h = h + F.linear(gated, w_o[i], b_o[i])
            return h

        nm = f"hstu_jagged_b64_s128_l4_infer_{dt_name}"
        with torch.no_grad():
            ref = fwd_infer()
        par = check_parity(parity_dir, nm, dt_name, ref)
        us, mode, modes = bench_best_of(nm, fwd_infer, warmup, windows, k, no_grad=True)
        print(f"  {nm}: {us:.2f} us ({mode}) parity={par['parity_status']} ({par['parity_rel_l2']})", flush=True)
        rows.append({
            "name": nm, "family": "hstu", "mode": "infer", "dtype": dt_name,
            "pytorch_us": us, "pytorch_mode": mode, "pytorch_modes": modes, "batch_k": k, **par,
        })
    return rows


# ---------------------------------------------------------------------------
# 5. Sparse MoE Infer (T=4096, D=512, H=1024, E=8, K=2, SwiGLU)
# ---------------------------------------------------------------------------

def bench_sparse_moe(windows, warmup, k, parity_dir):
    rows = []
    T_tok, D, H, E, K = 4096, 512, 1024, 8, 2
    cap = 1280  # Fixed 1.25x capacity factor (T*K/E = 1024), independent of input data
    tk_arange = torch.arange(T_tok * K, device=DEV, dtype=torch.int64)
    tok_idx = torch.arange(T_tok, device=DEV, dtype=torch.int64).repeat_interleave(K)
    for dt_name in ("f32", "bf16", "f16"):
        dt = DT_MAP[dt_name]
        x = det_rand((T_tok, D), 5001, 0.5, dt)
        logits = det_rand((T_tok, E), 5002, 1.0, torch.float32)
        w_up = det_rand((E, D, 2 * H), 5003, 0.044, dt)
        w_down = det_rand((E, H, D), 5004, 0.031, dt)

        def fwd_sorted():
            top_v, top_i = torch.topk(logits, K, dim=-1)
            w = torch.softmax(top_v, dim=-1).to(dt).reshape(-1)
            fe = top_i.reshape(-1)
            order = torch.argsort(fe)
            cnt = torch.bincount(fe, minlength=E).tolist()
            tok = order // K
            xs = x[tok]
            ws = w[order]
            outs = []
            s = 0
            for e in range(E):
                c = cnt[e]
                xe = xs[s:s + c]
                ug = torch.matmul(xe, w_up[e])
                g_act, u = ug.chunk(2, dim=-1)
                outs.append(torch.matmul(F.silu(g_act) * u, w_down[e]))
                s += c
            ys = torch.cat(outs, dim=0) * ws[:, None]
            return torch.zeros_like(x).index_add_(0, tok, ys)

        def fwd_cap_padded():
            top_v, top_i = torch.topk(logits, K, dim=-1)
            w = torch.softmax(top_v, dim=-1).to(dt)
            fe = top_i.reshape(-1)
            mask = F.one_hot(fe, num_classes=E)
            pos = torch.cumsum(mask, dim=0) - 1
            slot_pos = pos[tk_arange, fe]
            dst = fe * cap + slot_pos
            x_pad = torch.zeros((E * cap, D), device=DEV, dtype=dt)
            x_pad.index_copy_(0, dst, x[tok_idx])
            x_e = x_pad.view(E, cap, D)
            ug = torch.bmm(x_e, w_up)
            g_act, u = ug.chunk(2, dim=-1)
            y_e = torch.bmm(F.silu(g_act) * u, w_down).view(E * cap, D)
            y_tok = y_e.index_select(0, dst).view(T_tok, K, D)
            return (y_tok * w.unsqueeze(-1)).sum(dim=1)

        def fwd_dense_masked():
            top_v, top_i = torch.topk(logits, K, dim=-1)
            w = torch.softmax(top_v, dim=-1).to(dt)
            gates = torch.zeros((T_tok, E), device=DEV, dtype=dt)
            gates.scatter_(1, top_i, w)
            x_e = x.unsqueeze(0).expand(E, T_tok, D)
            ug = torch.bmm(x_e, w_up)
            g_act, u = ug.chunk(2, dim=-1)
            y_e = torch.bmm(F.silu(g_act) * u, w_down)
            return (y_e * gates.t().unsqueeze(-1)).sum(dim=0)

        nm = f"sparse_moe_t4096_e8_k2_infer_{dt_name}"
        with torch.no_grad():
            top_i_chk = torch.topk(logits, K, dim=-1).indices.reshape(-1)
            max_cnt = int(torch.bincount(top_i_chk, minlength=E).max().item())
            if max_cnt > cap:
                raise RuntimeError(f"sparse_moe cap={cap} overflow for {dt_name}: max_cnt={max_cnt}")
            ref = fwd_sorted()
            ref_cap = fwd_cap_padded()
            ref_dense = fwd_dense_masked()
        ref_norm = max(float(ref.float().norm().item()), 1e-12)
        cap_rel = float((ref_cap.float() - ref.float()).norm().item() / ref_norm)
        dense_rel = float((ref_dense.float() - ref.float()).norm().item() / ref_norm)
        tol_d = 1e-3 if dt_name == "f32" else 3e-2
        if not (math.isfinite(cap_rel) and cap_rel <= tol_d):
            raise RuntimeError(f"sparse_moe cap-padded mismatch for {dt_name}: rel_l2={cap_rel:.3e}")
        if not (math.isfinite(dense_rel) and dense_rel <= tol_d):
            raise RuntimeError(f"sparse_moe dense-masked mismatch for {dt_name}: rel_l2={dense_rel:.3e}")
        par = check_parity(parity_dir, nm, dt_name, ref)
        # Evaluate all 3 PyTorch Sparse MoE arms:
        # 1) routed sorted dispatch (3 non-graph modes, since .tolist() is dynamic)
        # 2) fixed-capacity [E, cap=1280, D] batched-matmul dispatch (all 6 modes incl. compile+cudagraph)
        # 3) dense-masked static-shape dispatch (all 6 modes incl. compile+cudagraph)
        # and take the genuine minimum across all valid PyTorch arms.
        _, _, modes_sorted = bench_best_of(
            nm, fwd_sorted, warmup, windows, k, no_grad=True,
            allow_cudagraph=False, allow_compile=True, allow_max_autotune=True
        )
        _, _, modes_cap = bench_best_of(
            f"{nm}_cap", fwd_cap_padded, warmup, windows, k, no_grad=True,
            allow_cudagraph=True, allow_compile=True, allow_max_autotune=True
        )
        _, _, modes_dense = bench_best_of(
            f"{nm}_dense", fwd_dense_masked, warmup, windows, k, no_grad=True,
            allow_cudagraph=True, allow_compile=True, allow_max_autotune=True
        )
        all_modes = {}
        for mk, mv in modes_sorted.items():
            all_modes[f"{mk}(sorted-moe)"] = mv
        for mk, mv in modes_cap.items():
            all_modes[f"{mk}(cap-padded)"] = mv
        for mk, mv in modes_dense.items():
            all_modes[f"{mk}(dense-masked)"] = mv
        mode_tag = min(all_modes, key=all_modes.get)
        us = all_modes[mode_tag]
        print(
            f"  {nm}: {us:.2f} us ({mode_tag}) cap_rel={cap_rel:.3e} parity={par['parity_status']} ({par['parity_rel_l2']})",
            flush=True,
        )
        rows.append({
            "name": nm, "family": "sparse_moe", "mode": "infer", "dtype": dt_name,
            "pytorch_us": us, "pytorch_mode": mode_tag, "pytorch_modes": all_modes, "batch_k": k, **par,
        })
    return rows


# ---------------------------------------------------------------------------
# 6. 16-bit Sequence Ops ([65536, 384], bf16 & f16)
# ---------------------------------------------------------------------------

def bench_seq_ops(windows, warmup, k, parity_dir):
    rows = []
    R, C = 65536, 384
    for dt_name in ("bf16", "f16"):
        dt = DT_MAP[dt_name]
        a = det_rand((R, C), 6001, 1.0, dt)
        b = det_rand((R, C), 6002, 1.0, dt)
        c = det_rand((R, C), 6003, 1.0, dt)
        w = det_rand((C,), 6004, 1.0, dt)
        bi = det_rand((C,), 6005, 0.5, dt)
        mu = det_rand((R, 1), 6006, 0.2, torch.float32)
        rs = det_rand((R, 1), 6007, 0.5, torch.float32, bias=1.0)

        ops = [
            ("ln_fwd", dt_name, lambda: F.layer_norm(a, (C,), w, bi, 1e-5)),
            ("colsum", "f32", lambda: a.float().sum(dim=0)),
            ("bar_silu", dt_name, lambda: F.silu(a + bi) + c),
            ("ams_silu", dt_name, lambda: F.silu(a + b) * c),
            ("ln_dwdb", "f32", lambda: (
                (a.float() * ((b.float() - mu) * rs)).sum(dim=0),
                a.float().sum(dim=0),
            )),
        ]
        for op_name, out_dt, fn in ops:
            nm = f"seq_{op_name}_{dt_name}"
            with torch.no_grad():
                ref = fn()
                ref_t = ref[0] if isinstance(ref, tuple) else ref
            par = check_parity(parity_dir, nm, out_dt, ref_t)
            us, mode, modes = bench_best_of(nm, fn, warmup, windows, k, no_grad=True)
            print(f"  {nm}: {us:.2f} us ({mode}) parity={par['parity_status']} ({par['parity_rel_l2']})", flush=True)
            rows.append({
                "name": nm, "family": "seq_ops", "mode": "kernel", "dtype": dt_name,
                "pytorch_us": us, "pytorch_mode": mode, "pytorch_modes": modes, "batch_k": k, **par,
            })
    return rows


def detect_driver_version() -> str:
    try:
        out = subprocess.check_output(
            ["nvidia-smi", "--query-gpu=driver_version", "--format=csv,noheader"],
            text=True, timeout=5
        )
        return out.strip().splitlines()[0].strip()
    except Exception:
        return "unknown"


VALID_FAMILIES = ("dlrm", "dcnv2", "mmoe", "hstu", "sparse_moe", "seq_ops")


def parse_only_families(only_arg: str):
    """Parses comma-separated --only families; fails closed on unknown/empty tokens."""
    if only_arg == "":
        return None
    fams = []
    for raw in only_arg.split(","):
        tok = raw.strip()
        if tok not in VALID_FAMILIES:
            print(
                f"bench_a100_recsys_pt: unknown --only family '{tok}' "
                f"(valid: {', '.join(VALID_FAMILIES)})",
                file=sys.stderr,
            )
            sys.exit(1)
        if tok not in fams:
            fams.append(tok)
    return set(fams)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--windows", type=int, default=15)
    ap.add_argument("--warmup", type=int, default=5)
    ap.add_argument("--k-model", type=int, default=10)
    ap.add_argument("--k-seq", type=int, default=50)
    ap.add_argument("--only", default="")
    ap.add_argument("--parity-dir", default="")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    only_fams = parse_only_families(args.only)

    all_rows = []
    if only_fams is None or "dlrm" in only_fams:
        all_rows.extend(bench_dlrm(args.windows, args.warmup, args.k_model, args.parity_dir))
    if only_fams is None or "dcnv2" in only_fams:
        all_rows.extend(bench_dcnv2(args.windows, args.warmup, args.k_model, args.parity_dir))
    if only_fams is None or "mmoe" in only_fams:
        all_rows.extend(bench_mmoe(args.windows, args.warmup, args.k_model, args.parity_dir))
    if only_fams is None or "hstu" in only_fams:
        all_rows.extend(bench_hstu_stack(args.windows, args.warmup, args.k_model, args.parity_dir))
    if only_fams is None or "sparse_moe" in only_fams:
        all_rows.extend(bench_sparse_moe(args.windows, args.warmup, args.k_model, args.parity_dir))
    if only_fams is None or "seq_ops" in only_fams:
        all_rows.extend(bench_seq_ops(args.windows, args.warmup, args.k_seq, args.parity_dir))

    props = torch.cuda.get_device_properties(0)
    payload = {
        "torch_version": torch.__version__.split("+")[0],
        "cuda_driver_version": detect_driver_version(),
        "gpu": torch.cuda.get_device_name(0),
        "vram_gib": int(round(props.total_memory / (1024 ** 3))),
        "compute_cap": f"{props.major}.{props.minor}",
        "sm_arch": f"sm_{props.major}{props.minor}",
        "tf32_enabled": False,
        "windows": args.windows,
        "k_model": args.k_model,
        "k_seq": args.k_seq,
        "rows": all_rows,
    }
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(payload, f, indent=2)
    print(f"Wrote {len(all_rows)} PyTorch rows to {args.out}")


if __name__ == "__main__":
    main()
