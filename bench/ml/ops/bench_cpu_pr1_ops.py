#!/usr/bin/env python3
"""PyTorch CPU + SciPy + safetensors baseline for PR #1 CPU ops benchmark.

Uses deterministic synthetic inputs identical to bench/ml/ops/bench_cpu_pr1_ops.aln so
both timing and numerical parity (sum, l2, max_abs_diff via optional parity dumps)
can be compared apples-to-apples at matched thread counts and CPU affinity.
"""

import argparse
import math
import os
import platform
import statistics
import sys
import tempfile
import time
from pathlib import Path

import numpy as np
import safetensors
import scipy.signal
import torch
import torch.nn.functional as F
from safetensors.torch import load_file, save_file

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json


def make_f32(shape, seed=0):
    n = 1
    for d in shape:
        n *= d
    idx = np.arange(n, dtype=np.float64)
    vals = np.sin(idx * 0.017 + float(seed) * 0.37) * 0.5
    return torch.from_numpy(vals.astype(np.float32)).reshape(shape).contiguous()


def bench_fn(fn, warmup=3, reps=11, inner=1):
    out = None
    for _ in range(warmup):
        for _ in range(inner):
            out = fn()
    ts = []
    for _ in range(reps):
        t0 = time.perf_counter_ns()
        for _ in range(inner):
            out = fn()
        t1 = time.perf_counter_ns()
        ts.append(((t1 - t0) / 1e6) / float(inner))
    med = statistics.median(ts)
    return med, ts, out


def check_elementwise(verify_dir, name, ref_tensor, is_f64=False, tol=1e-4, suffix=""):
    """Computes TRUE elementwise ||a - b||_2 / ||b||_2 and max_abs(|a - b|) against Alien's dumped output."""
    if not verify_dir:
        return {}
    path = os.path.join(verify_dir, f"{name}{suffix}.bin")
    if not os.path.exists(path):
        raise FileNotFoundError(f"Missing Alien parity dump: {path}")
    dt = np.float64 if is_f64 else np.float32
    got = np.fromfile(path, dtype=dt).astype(np.float64)
    ref = ref_tensor.detach().to(torch.float64).reshape(-1).numpy() if isinstance(ref_tensor, torch.Tensor) else np.asarray(ref_tensor, dtype=np.float64).reshape(-1)
    if got.size != ref.size:
        raise RuntimeError(f"Size mismatch on {name}{suffix}: alien={got.size} ref={ref.size}")
    diff = got - ref
    l2_rel = float(np.linalg.norm(diff) / max(1e-12, np.linalg.norm(ref)))
    max_abs = float(np.max(np.abs(diff))) if diff.size > 0 else 0.0
    if not (l2_rel <= tol):
        raise RuntimeError(f"Elementwise parity failed on {name}{suffix}: l2_rel={l2_rel:.3e} > tol={tol:.3e} (max_abs={max_abs:.3e})")
    return {"elem_l2_rel": l2_rel, "elem_max_abs": max_abs, "parity_pass": True}


def summary_stats(t):
    a = t.detach().to(torch.float64).reshape(-1).numpy()
    return {
        "n": int(a.size),
        "sum": float(np.sum(a)),
        "l2": float(np.sqrt(np.sum(a * a))),
        "first4": [float(x) for x in a[:4]],
    }


def make_stft_inputs(n_fft, hop, sig_len):
    t = np.arange(sig_len, dtype=np.float64)
    sig = np.sin(t * 0.013) + 0.5 * np.cos(t * 0.037)
    win = np.hanning(n_fft + 1)[:-1].astype(np.float64)  # periodic Hann (lib/num/fft hann-window)
    # Match lib/num/fft center=True STFT (reflect pad n_fft//2 per side)
    sig_t = torch.from_numpy(sig)
    win_t = torch.from_numpy(win)
    spec_f64 = torch.stft(
        sig_t, n_fft=n_fft, hop_length=hop, win_length=n_fft,
        window=win_t, center=True, return_complex=True
    )
    spec_f32 = spec_f64.to(torch.complex64)
    win_f32 = win_t.to(torch.float32)
    return spec_f64, win_t, spec_f32, win_f32, sig


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--threads", type=int, default=8)
    ap.add_argument("--warmup", type=int, default=3)
    ap.add_argument("--reps", type=int, default=11)
    ap.add_argument("--out-json", type=str, required=True)
    ap.add_argument("--verify-dir", type=str, default="")
    args = ap.parse_args()

    torch.set_num_threads(args.threads)
    torch.set_num_interop_threads(1)

    rows = []

    # 1. iSTFT (f64 + f32 PyTorch + f64 SciPy)
    istft_cases = [
        ("istft_512_16k", 512, 128, 16000),
        ("istft_1024_48k", 1024, 256, 48000),
        ("istft_2048_160k", 2048, 512, 160000),
        ("istft_4096_480k", 4096, 1024, 480000),
    ]
    for name, n_fft, hop, sig_len in istft_cases:
        spec64, win64, spec32, win32, _ = make_stft_inputs(n_fft, hop, sig_len)
        m64, ts64, o64 = bench_fn(
            lambda: torch.istft(spec64, n_fft=n_fft, hop_length=hop, win_length=n_fft,
                                window=win64, center=True, length=sig_len),
            args.warmup, args.reps,
        )
        m32, ts32, o32 = bench_fn(
            lambda: torch.istft(spec32, n_fft=n_fft, hop_length=hop, win_length=n_fft,
                                window=win32, center=True, length=sig_len),
            args.warmup, args.reps,
        )
        # SciPy istft matched to torch.istft: scale spectrum by 1/sum(win), match thread count via
        # scipy.fft.set_workers(args.threads), and slice [n_fft//2 : n_fft//2 + sig_len].
        import warnings
        import scipy.fft
        spec_np = spec64.numpy()
        win_np = win64.numpy()
        spec_sp = spec_np / float(win_np.sum())
        pad_sp = n_fft // 2
        with warnings.catch_warnings(), scipy.fft.set_workers(args.threads):
            warnings.simplefilter("ignore", UserWarning)
            m_sp, ts_sp, o_sp = bench_fn(
                lambda: scipy.signal.istft(spec_sp, nperseg=n_fft, noverlap=n_fft - hop,
                                           window=win_np, input_onesided=True, boundary=False)[1][pad_sp : pad_sp + sig_len],
                args.warmup, args.reps,
            )
        o_pt_np = o64.numpy()
        sp_rel = float(np.linalg.norm(o_sp - o_pt_np) / max(1e-12, np.linalg.norm(o_pt_np)))
        if not (sp_rel < 1e-12):
            raise RuntimeError(f"SciPy istft parity mismatch on {name}: rel_l2={sp_rel}")
        row = {
            "name": name,
            "category": "istft",
            "torch_f64_ms": m64,
            "torch_f32_ms": m32,
            "scipy_f64_ms": m_sp,
            "scipy_rel_l2": sp_rel,
            "stats": summary_stats(o64),
        }
        row.update(check_elementwise(args.verify_dir, name, o64, is_f64=True, tol=1e-12))
        rows.append(row)

    # 2. Conv1d
    conv1d_cases = [
        ("conv1d_whisper_stem1_s1", 1, 80, 384, 3, 3000, 1, 1, 1, 1),
        ("conv1d_whisper_stem2_s2", 1, 384, 384, 3, 3000, 2, 1, 1, 1),
        ("conv1d_audio_wide_k7_s1", 1, 256, 512, 7, 1000, 1, 3, 1, 1),
        ("conv1d_depthwise_k7_s1", 1, 256, 256, 7, 1000, 1, 3, 256, 20),
    ]
    for name, b, cin, cout, k, l, s, p, g, inn in conv1d_cases:
        x = make_f32((b, cin, l), 1)
        w = make_f32((cout, cin // g, k), 2)
        bias = make_f32((cout,), 3)
        med, ts, out = bench_fn(
            lambda: F.conv1d(x, w, bias, stride=s, padding=p, groups=g),
            args.warmup, args.reps, inner=inn,
        )
        row = {"name": name, "category": "conv1d", "torch_f32_ms": med, "stats": summary_stats(out)}
        row.update(check_elementwise(args.verify_dir, name, out, is_f64=False, tol=1e-5))
        rows.append(row)

    # 3. Conv2d + ConvTranspose2d
    conv2d_cases = [
        ("conv2d_3x3_s1_56", 1, 64, 128, 56, 56, 3, 3, 1, 1, 1, 1),
        ("conv2d_1x1_s1_28", 1, 256, 256, 28, 28, 1, 1, 1, 1, 0, 0),
        ("conv2d_vit_patch16_224", 1, 3, 768, 224, 224, 16, 16, 16, 16, 0, 0),
    ]
    for name, b, cin, cout, h, w_in, kh, kw, sh, sw, ph, pw in conv2d_cases:
        x = make_f32((b, cin, h, w_in), 4)
        wt = make_f32((cout, cin, kh, kw), 5)
        bias = make_f32((cout,), 6)
        med, ts, out = bench_fn(
            lambda: F.conv2d(x, wt, bias, stride=(sh, sw), padding=(ph, pw)),
            args.warmup, args.reps,
        )
        row = {"name": name, "category": "conv2d", "torch_f32_ms": med, "stats": summary_stats(out)}
        row.update(check_elementwise(args.verify_dir, name, out, is_f64=False, tol=1e-5))
        rows.append(row)

    convt_cases = [
        ("conv_t2d_3x3_s1_32", 1, 64, 64, 32, 32, 3, 3, 1, 1),
        ("conv_t2d_3x5_s1_32", 1, 32, 64, 32, 32, 3, 5, 1, 2),
    ]
    for name, b, cin, cout, h, w_in, kh, kw, ph, pw in convt_cases:
        x = make_f32((b, cin, h, w_in), 7)
        wt = make_f32((cin, cout, kh, kw), 8)
        bias = make_f32((cout,), 9)
        med, ts, out = bench_fn(
            lambda: F.conv_transpose2d(x, wt, bias, stride=1, padding=(ph, pw)),
            args.warmup, args.reps,
        )
        row = {"name": name, "category": "conv_transpose2d", "torch_f32_ms": med, "stats": summary_stats(out)}
        row.update(check_elementwise(args.verify_dir, name, out, is_f64=False, tol=1e-5))
        rows.append(row)

    # 4. SDPA
    sdpa_cases = [
        ("sdpa_noncausal_s512_d64", 1, 8, 512, 512, 64, False, False),
        ("sdpa_causal_s512_d64", 1, 8, 512, 512, 64, True, False),
        ("sdpa_causal_s1024_d64", 1, 8, 1024, 1024, 64, True, False),
        ("sdpa_bias_s512_d64", 1, 8, 512, 512, 64, False, True),
    ]
    for name, b, h, sq, sk, d, causal, use_bias in sdpa_cases:
        q = make_f32((b, h, sq, d), 10)
        k = make_f32((b, h, sk, d), 11)
        v = make_f32((b, h, sk, d), 12)
        ab = make_f32((1, 1, sq, sk), 13) * 0.25 if use_bias else None
        med, ts, out = bench_fn(
            lambda: F.scaled_dot_product_attention(q, k, v, attn_mask=ab, is_causal=causal),
            args.warmup, args.reps,
        )
        row = {"name": name, "category": "sdpa", "torch_f32_ms": med, "stats": summary_stats(out)}
        row.update(check_elementwise(args.verify_dir, name, out, is_f64=False, tol=1e-5))
        rows.append(row)

    # 5. RoPE interleaved + Pad 1D/2D (matched inner=20 for jitter-free sub-25us medians)
    x_rope = make_f32((1, 16, 1024, 64), 14)
    c_rope = make_f32((1, 1, 1024, 32), 15)
    s_rope = make_f32((1, 1, 1024, 32), 16)
    def rope_interleaved_ref():
        xr = x_rope.view(1, 16, 1024, 32, 2)
        ev = xr[..., 0]
        od = xr[..., 1]
        oe = ev * c_rope - od * s_rope
        oo = ev * s_rope + od * c_rope
        return torch.stack((oe, oo), dim=-1).reshape(1, 16, 1024, 64)
    med, _, out = bench_fn(rope_interleaved_ref, args.warmup, args.reps, inner=20)
    row = {"name": "rope_interleaved_h16_s1024_d64", "category": "rope", "torch_f32_ms": med, "stats": summary_stats(out)}
    row.update(check_elementwise(args.verify_dir, "rope_interleaved_h16_s1024_d64", out, is_f64=False, tol=1e-6))
    rows.append(row)

    xp1 = make_f32((1, 256, 4096), 17)
    for pname, fn in [
        ("pad1d_const_c256_l4096", lambda: F.pad(xp1, (64, 64), mode="constant", value=0.0)),
        ("pad1d_reflect_c256_l4096", lambda: F.pad(xp1, (64, 64), mode="reflect")),
    ]:
        med, _, out = bench_fn(fn, args.warmup, args.reps, inner=20)
        row = {"name": pname, "category": "pad", "torch_f32_ms": med, "stats": summary_stats(out)}
        row.update(check_elementwise(args.verify_dir, pname, out, is_f64=False, tol=0.0))
        rows.append(row)

    xp2 = make_f32((1, 64, 128, 128), 18)
    for pname, fn in [
        ("pad2d_const_c64_128", lambda: F.pad(xp2, (4, 4, 4, 4), mode="constant", value=0.0)),
        ("pad2d_reflect_c64_128", lambda: F.pad(xp2, (4, 4, 4, 4), mode="reflect")),
    ]:
        med, _, out = bench_fn(fn, args.warmup, args.reps, inner=20)
        row = {"name": pname, "category": "pad", "torch_f32_ms": med, "stats": summary_stats(out)}
        row.update(check_elementwise(args.verify_dir, pname, out, is_f64=False, tol=0.0))
        rows.append(row)

    # 6. Safetensors load (64 MiB tensor, apples-to-apples full lifecycle: open + owned snapshot copy + close + free)
    with tempfile.TemporaryDirectory(prefix="st_bench_") as td:
        st_path = os.path.join(td, "weights64m.safetensors")
        w64 = torch.full((4096, 4096), 0.25, dtype=torch.float32)
        save_file({"w": w64}, st_path)
        def st_full_cycle():
            t = load_file(st_path, device="cpu")["w"].clone()
            del t
            return None
        med, _, _ = bench_fn(st_full_cycle, warmup=2, reps=9)
        out_d = load_file(st_path, device="cpu")["w"].clone()
        row = {"name": "safetensors_load_64mb", "category": "safetensors", "torch_f32_ms": med, "stats": summary_stats(out_d)}
        row.update(check_elementwise(args.verify_dir, "safetensors_load_64mb", out_d, is_f64=False, tol=0.0))
        rows.append(row)

    doc = {
        "python_version": platform.python_version().split("+", 1)[0],
        "numpy_version": np.__version__,
        "torch_version": torch.__version__,
        "scipy_version": scipy.__version__,
        "safetensors_version": safetensors.__version__,
        "threads": args.threads,
        "rows": rows,
    }
    write_compact_json(args.out_json, doc)
    for r in rows:
        if r["category"] == "istft":
            print(f"PT {r['name']:28s}  f64={r['torch_f64_ms']:8.3f} ms  f32={r['torch_f32_ms']:8.3f} ms  scipy={r['scipy_f64_ms']:8.3f} ms")
        else:
            print(f"PT {r['name']:28s}  f32={r['torch_f32_ms']:8.3f} ms")


if __name__ == "__main__":
    main()
