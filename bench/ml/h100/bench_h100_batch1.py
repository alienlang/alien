#!/usr/bin/env python3
"""
Alien-ML Hopper H100 (sm_90a) Batch 1 Hardened Benchmark & Verification Runner.
Suites:
  1. m41_flash_decode      (BF16/FP16 contiguous & randomized-page GQA=4/8)
  2. fp8_quant_fused       (tensor, rowwise, transpose, dual, dequant, native FP8 WGMMA GEMM)
  3. fused_qkv_rope        (fwd + bwd, D=128/256, non-unit QK-RMSNorm + Half-Split RoPE)
  4. fused_swiglu          (SwiGLU / GEGLU / ReGLU fwd + bwd + dbias, idiomatic BF16 baseline)
  5. kv_quant_decode       (BF16, INT8, HW FP8-E4M3FN paged decode, randomized block table)

Timing & verification protocol:
  - Pre-operation 256 MB buffer eviction (zero_()) issued before each timed replay / eager call
    (subsequent kernels inside multi-kernel graphs/callables may hit L2 warmed by earlier kernels)
  - True interleaved A-B-B-A pairing (10 passes = 20 paired samples/side) for CUDA Graph, Eager,
    and a separate counterbalanced A-B-B-A pairing for torch.compile (Inductor) baselines
  - Reports pooled median/p25/p75/iqr AND paired per-sample speedup median/iqr + 1% tie band
  - Strict non-assert parity gates on EVERY timed variant (Alien, PyTorch, torch.compile, standalone WGMMA)
  - Live numerical edge-case suite (large-logit split-K LSE, invalid pages, NaN/Inf, extreme scales, tails)
  - Cryptographic SHA-256 provenance of source tree, built .so, build flags, nvcc version, and runner script
"""
import argparse
import ctypes
import datetime
import hashlib
import json
import math
import os
import statistics
import sys
import warnings
import torch
import torch.nn.functional as F

warnings.filterwarnings("error", message=".*CUDA Graph is empty.*")
VALID_SUITES = {"1", "2", "3", "4", "5"}


def cur_stream():
    return int(torch.cuda.current_stream().cuda_stream)


def check(cond, msg):
    if not cond:
        raise RuntimeError(f"VERIFICATION_FAILED: {msg}")


def check_rc(rc, name):
    if int(rc) != 0:
        raise RuntimeError(f"CUDA_ABI_ERROR: {name} returned cudaError={int(rc)}")


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def public_torch_version():
    raw = torch.__version__
    base = raw.split("+")[0]
    cu = (torch.version.cuda or "").replace(".", "")[:3]
    is_vendor = ("+" in raw and not raw.split("+")[1].startswith("cu"))
    pub = f"{base}+cu{cu}" if cu else base
    return pub, ("vendor_patched_cuda_build" if is_vendor else "standard_cuda_build")


def load_lib(path):
    lib = ctypes.CDLL(path)
    vp = ctypes.c_void_p
    ci = ctypes.c_int
    ci64 = ctypes.c_int64
    cf = ctypes.c_float

    lib.alien_h100_flash_decode_lse_floats.argtypes = [ci, ci, ci]
    lib.alien_h100_flash_decode_lse_floats.restype = ci64
    lib.alien_h100_qkv_rope_bwd_workspace_floats.argtypes = [ci, ci, ci]
    lib.alien_h100_qkv_rope_bwd_workspace_floats.restype = ci64
    lib.alien_h100_swiglu_bwd_workspace_floats.argtypes = [ci, ci]
    lib.alien_h100_swiglu_bwd_workspace_floats.restype = ci64
    lib.alien_h100_kvq_decode_pick_splits.argtypes = [ci, ci, ci]
    lib.alien_h100_kvq_decode_pick_splits.restype = ci

    lib.alien_h100_flash_decode.argtypes = [
        vp, vp, vp, vp, vp, vp, vp,
        ci, ci, ci, ci, ci, ci, ci, ci, cf, ci, ci, vp
    ]
    lib.alien_h100_flash_decode.restype = ci

    lib.alien_h100_fp8_quant_tensor.argtypes = [vp, vp, vp, vp, vp, vp, ci64, vp]
    lib.alien_h100_fp8_quant_tensor.restype = ci
    lib.alien_h100_fp8_quant_rowwise.argtypes = [vp, vp, vp, ci, ci, vp]
    lib.alien_h100_fp8_quant_rowwise.restype = ci
    lib.alien_h100_fp8_quant_transpose.argtypes = [vp, vp, vp, vp, vp, vp, vp, ci, ci, ci, vp]
    lib.alien_h100_fp8_quant_transpose.restype = ci
    lib.alien_h100_fp8_dequant.argtypes = [vp, vp, vp, ci64, vp]
    lib.alien_h100_fp8_dequant.restype = ci
    lib.alien_h100_fp8_wgmma_gemm.argtypes = [vp, vp, vp, vp, vp, ci, ci, ci, vp]
    lib.alien_h100_fp8_wgmma_gemm.restype = ci

    lib.alien_h100_qkv_rope_fwd.argtypes = [
        vp, vp, vp, vp, vp, vp, vp, vp, vp, vp, ci, ci, ci, ci, ci, ci, vp
    ]
    lib.alien_h100_qkv_rope_fwd.restype = ci
    lib.alien_h100_qkv_rope_bwd.argtypes = [
        vp, vp, vp, vp, vp, vp, vp, vp, vp, vp, vp, vp, vp, vp, ci64, ci, ci, ci, ci, ci, vp
    ]
    lib.alien_h100_qkv_rope_bwd.restype = ci

    lib.alien_h100_swiglu_fwd.argtypes = [vp, vp, vp, ci, ci, ci, ci, vp]
    lib.alien_h100_swiglu_fwd.restype = ci
    lib.alien_h100_swiglu_bwd.argtypes = [vp, vp, vp, vp, vp, vp, ci64, ci, ci, ci, ci, vp]
    lib.alien_h100_swiglu_bwd.restype = ci

    lib.alien_h100_kvq_write.argtypes = [vp, vp, vp, vp, vp, vp, vp, ci, ci, ci, ci, ci, vp]
    lib.alien_h100_kvq_write.restype = ci
    lib.alien_h100_kvq_decode.argtypes = [
        vp, vp, vp, vp, vp, vp, vp, vp, vp, vp, ci, ci, ci, ci, ci, ci, cf, ci, vp
    ]
    lib.alien_h100_kvq_decode.restype = ci
    return lib


def check_parity(got, ref, label, min_cos=0.999, max_rel_l2=0.05, max_abs=None):
    gf = got.detach().float().reshape(-1)
    rf = ref.detach().float().reshape(-1)
    check(torch.isfinite(gf).all().item(), f"{label}: got contains NaN/Inf")
    check(torch.isfinite(rf).all().item(), f"{label}: ref contains NaN/Inf")
    diff = (gf - rf).abs()
    mad = float(diff.max().item())
    rn = float(rf.norm().item())
    rel_l2 = float((gf - rf).norm().item() / max(rn, 1e-12))
    gn = float(gf.norm().item())
    if rn < 1e-12 and gn < 1e-12:
        cs = 1.0
    else:
        cs = float(F.cosine_similarity(gf.unsqueeze(0), rf.unsqueeze(0)).item())
    check(math.isfinite(cs) and cs >= min_cos, f"{label}: cos={cs:.6f} < {min_cos} (rel_l2={rel_l2:.5f}, mad={mad:.5f})")
    check(rel_l2 <= max_rel_l2, f"{label}: rel_l2={rel_l2:.5f} > {max_rel_l2} (cos={cs:.6f}, mad={mad:.5f})")
    if max_abs is not None:
        check(mad <= max_abs, f"{label}: max_abs={mad:.5f} > {max_abs}")
    return cs, mad, rel_l2


# 256 MB pre-operation eviction buffer (5x H100's 50 MB L2 cache) allocated once on GPU.
L2_FLUSH_BUF = None


def flush_l2():
    global L2_FLUSH_BUF
    if L2_FLUSH_BUF is None:
        L2_FLUSH_BUF = torch.empty(64 * 1024 * 1024, dtype=torch.int32, device="cuda")
    L2_FLUSH_BUF.zero_()


def capture_graph_single(fn):
    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(5):
            fn()
    torch.cuda.current_stream().wait_stream(s)
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        fn()
    torch.cuda.synchronize()
    return g


def time_one_evicted(fn):
    flush_l2()
    s = torch.cuda.Event(enable_timing=True)
    e = torch.cuda.Event(enable_timing=True)
    s.record()
    fn()
    e.record()
    torch.cuda.synchronize()
    return s.elapsed_time(e) * 1e3  # microseconds


def summarize_samples(vals):
    sv = sorted(vals)
    med = statistics.median(sv)
    q1 = sv[len(sv) // 4]
    q3 = sv[(3 * len(sv)) // 4]
    return {"median_us": round(med, 3), "p25_us": round(q1, 3), "p75_us": round(q3, 3), "iqr_us": round(q3 - q1, 3)}


def summarize_paired_ratios(a_vals, b_vals):
    ratios = sorted([b / a for a, b in zip(a_vals, b_vals)])
    med = statistics.median(ratios)
    q1 = ratios[len(ratios) // 4]
    q3 = ratios[(3 * len(ratios)) // 4]
    return {"median": round(med, 3), "p25": round(q1, 3), "p75": round(q3, 3), "iqr": round(q3 - q1, 3)}


def bench_abba_pair(fn_a, fn_b, passes=10, include_eager=True):
    """Counterbalanced A-B-B-A interleaved timing (20 paired samples/side) preserving pair identity."""
    ga = capture_graph_single(fn_a)
    gb = capture_graph_single(fn_b)
    for _ in range(4):
        ga.replay()
        gb.replay()
    torch.cuda.synchronize()

    a_cg, b_cg = [], []
    a_eg, b_eg = [], []
    for _ in range(passes):
        # First half: A then B
        a_cg.append(time_one_evicted(ga.replay))
        b_cg.append(time_one_evicted(gb.replay))
        # Second half: B then A (paired counterbalanced order)
        b_val = time_one_evicted(gb.replay)
        a_val = time_one_evicted(ga.replay)
        a_cg.append(a_val)
        b_cg.append(b_val)

        if include_eager:
            a_eg.append(time_one_evicted(fn_a))
            b_eg.append(time_one_evicted(fn_b))
            be = time_one_evicted(fn_b)
            ae = time_one_evicted(fn_a)
            a_eg.append(ae)
            b_eg.append(be)

    res = {
        "a_cg": summarize_samples(a_cg),
        "b_cg": summarize_samples(b_cg),
        "cg_paired_ratio": summarize_paired_ratios(a_cg, b_cg),
    }
    if include_eager:
        res["a_eg"] = summarize_samples(a_eg)
        res["b_eg"] = summarize_samples(b_eg)
        res["eg_paired_ratio"] = summarize_paired_ratios(a_eg, b_eg)
    return res


def classify_outcome(sp, tie_band=0.01):
    if sp >= 1.0 + tie_band:
        return "win"
    if sp <= 1.0 - tie_band:
        return "loss"
    return "tie"


def try_compile_verified(fn, verify_fn, label):
    """Compile fn with torch.compile(Inductor) and strictly parity-gate its output (fail-closed on parity errors!)."""
    cfn = None
    used_fullgraph = False
    for fullgraph in (True, False):
        try:
            torch._dynamo.reset()
            cand = torch.compile(fn, mode="default", fullgraph=fullgraph)
            cfn = cand
            used_fullgraph = fullgraph
            break
        except Exception as ex:
            if fullgraph:
                continue
            print(f"  [info] torch.compile unavailable for {label} ({type(ex).__name__}: {str(ex)[:90]})", flush=True)
            return None, False, None
    if cfn is None:
        return None, False, None
    # Run parity gate OUTSIDE compile-availability fallback so VERIFICATION_FAILED always aborts!
    try:
        out = verify_fn(cfn)
    except RuntimeError as ex:
        if str(ex).startswith("VERIFICATION_FAILED"):
            raise
        if used_fullgraph:
            torch._dynamo.reset()
            cfn = torch.compile(fn, mode="default", fullgraph=False)
            used_fullgraph = False
            out = verify_fn(cfn)
        else:
            print(f"  [info] torch.compile execution unavailable for {label} ({type(ex).__name__}: {str(ex)[:90]})", flush=True)
            return None, False, None
    torch.cuda.synchronize()
    return cfn, used_fullgraph, out


def pick_flash_splits(B, Hkv, Tkv, page_size=0):
    base = B * Hkv
    max_s = max(1, Tkv // (page_size if page_size > 0 else 64))
    max_s = min(max_s, 128)
    target = 132 * 8
    s = 1
    while s * 2 <= max_s and base * s * 2 <= target:
        s *= 2
    return s


def probe_sdpa_backends():
    return {
        "flash_sdp_enabled": bool(torch.backends.cuda.flash_sdp_enabled()),
        "mem_efficient_sdp_enabled": bool(torch.backends.cuda.mem_efficient_sdp_enabled()),
        "math_sdp_enabled": bool(torch.backends.cuda.math_sdp_enabled()),
        "cudnn_sdp_enabled": bool(getattr(torch.backends.cuda, "cudnn_sdp_enabled", lambda: False)()),
    }


def make_provenance(args, lib_path, props, compile_available):
    pt_ver, pt_build_type = public_torch_version()
    return {
        "date_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "code_commit": args.git_sha,
        "dirty_tree": bool(args.dirty_tree),
        "source_tree_sha256": args.source_sha256,
        "source_tree_sha256_recipe": "sha256 over sorted ext/ml/hopper/* files of (relpath_utf8 + '\\0' + raw_bytes + '\\0')",
        "build_flags": args.build_flags,
        "math_notes": "Built without --use_fast_math (IEEE-754 exact division/multiply, no FTZ); GEGLU uses sm_90 tanh.approx.f32 for GELU-tanh.",
        "nvcc_version": args.nvcc_version,
        "lib_sha256": sha256_file(lib_path),
        "script_sha256": sha256_file(os.path.abspath(__file__)),
        "gpu": props.name,
        "compute_capability": f"{props.major}.{props.minor}",
        "sm_arch": "sm_90a",
        "sm_count": props.multi_processor_count,
        "vram_gib": int(props.total_memory // (1024 ** 3)),
        "pytorch_version": pt_ver,
        "pytorch_build_type": pt_build_type,
        "cuda_version": torch.version.cuda,
        "sdpa_backends": probe_sdpa_backends(),
        "torch_compile_baseline_enabled": bool(compile_available),
        "cache_eviction_protocol": "pre_op_256mb_buffer_eviction (256 MB zero_() before each timed replay or eager call; multi-kernel ops may hit L2 warmed by earlier kernels in the same op)",
        "timing_protocol": "Counterbalanced interleaved A-B-B-A 10-pass (20 paired samples/side) CUDA-event timing for CUDA-graph-replayed ops, Eager, and separate counterbalanced torch.compile CUDA-graph pairing",
        "classification_statistic": "pooled_median_ratio (pt_median_us / alien_median_us) with 1% tie band; paired_speedup median/p25/p75/iqr also reported per row",
        "tie_band_pct": 1.0,
    }


def run_suite_1_flash_decode(lib, out_dir, prov):
    print("\n=== SUITE 1: m41_flash_decode (H100 sm_90a, pre-op eviction A-B-B-A) ===", flush=True)
    # 1) Comprehensive numerical edge-case assertions (H1, H2, H6, H7, M11)
    # 1a) Tkv=0 empty context -> exact zeros
    Q0 = torch.randn((1, 8, 128), device="cuda", dtype=torch.bfloat16)
    K0 = torch.ones((1, 2, 16, 128), device="cuda", dtype=torch.bfloat16)
    V0 = torch.ones((1, 2, 16, 128), device="cuda", dtype=torch.bfloat16)
    O0 = torch.full((1, 8, 128), 7.0, device="cuda", dtype=torch.bfloat16)
    po0 = torch.empty((1, 8, 2, 128), device="cuda", dtype=torch.float32)
    pl0 = torch.empty((1, 8, 2, 2), device="cuda", dtype=torch.float32)
    check_rc(lib.alien_h100_flash_decode(Q0.data_ptr(), K0.data_ptr(), V0.data_ptr(), 0, O0.data_ptr(), po0.data_ptr(), pl0.data_ptr(), 1, 8, 2, 0, 2, 0, 0, 0, 1.0 / math.sqrt(128.0), 0, 0, 0), "flash_tkv0")
    torch.cuda.synchronize()
    check(float(O0.float().abs().max().item()) == 0.0, "flash_decode Tkv=0 must output zeros")

    # 1b) Split-K large-logit LSE cancellation test (H1): Tkv=17, S=2, logits=2^27, V=[0..0, 1] -> exact 1/17 (~0.0588), NOT 0.5!
    Q_h1 = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16)
    Q_h1[0, 0, 0] = 1024.0
    K_h1 = torch.zeros((1, 1, 17, 128), device="cuda", dtype=torch.bfloat16)
    K_h1[0, 0, :, 0] = 1024.0
    V_h1 = torch.zeros((1, 1, 17, 128), device="cuda", dtype=torch.bfloat16)
    V_h1[0, 0, 16, :] = 1.0
    O_h1 = torch.full((1, 1, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    po_h1 = torch.empty((1, 1, 2, 128), device="cuda", dtype=torch.float32)
    pl_h1 = torch.empty((1, 1, 2, 2), device="cuda", dtype=torch.float32)
    check_rc(lib.alien_h100_flash_decode(Q_h1.data_ptr(), K_h1.data_ptr(), V_h1.data_ptr(), 0, O_h1.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 17, 2, 0, 0, 0, 128.0, 0, 0, 0), "flash_h1_lse")
    torch.cuda.synchronize()
    got_h1 = float(O_h1[0, 0, 0].float().item())
    check(abs(got_h1 - 1.0 / 17.0) < 0.005, f"H1 split-K LSE cancellation failed: got {got_h1}, expected ~{1.0/17.0:.4f}")

    # 1c) Mixed valid+invalid physical page table test (H2): page 0 valid (V=1), page 1 invalid (-1), Q=0 -> exact 1.0, NOT 0.5!
    Q_h2 = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16)
    K_h2 = torch.zeros((1, 1, 16, 128), device="cuda", dtype=torch.bfloat16)
    V_h2 = torch.ones((1, 1, 16, 128), device="cuda", dtype=torch.bfloat16)
    bt_h2 = torch.tensor([[0, -1]], device="cuda", dtype=torch.int32)
    O_h2 = torch.full((1, 1, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    check_rc(lib.alien_h100_flash_decode(Q_h2.data_ptr(), K_h2.data_ptr(), V_h2.data_ptr(), bt_h2.data_ptr(), O_h2.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 32, 2, 16, 2, 1, 1.0, 0, 1, 0), "flash_h2_invpage")
    torch.cuda.synchronize()
    got_h2 = float(O_h2[0, 0, 0].float().item())
    check(abs(got_h2 - 1.0) < 0.01, f"H2 invalid page must be masked to -inf: got {got_h2}, expected 1.0")

    # 1d) FP16 score_gap=20, V=65504 non-underflow test (H6)
    Q_h6 = torch.zeros((1, 1, 128), device="cuda", dtype=torch.float16)
    Q_h6[0, 0, 0] = 1.0
    K_h6 = torch.zeros((1, 1, 16, 128), device="cuda", dtype=torch.float16)
    K_h6[0, 0, 0, 0] = 20.0
    V_h6 = torch.zeros((1, 1, 16, 128), device="cuda", dtype=torch.float16)
    V_h6[0, 0, 1, :] = 65504.0
    O_h6 = torch.full((1, 1, 128), float("nan"), device="cuda", dtype=torch.float16)
    check_rc(lib.alien_h100_flash_decode(Q_h6.data_ptr(), K_h6.data_ptr(), V_h6.data_ptr(), 0, O_h6.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 16, 1, 0, 0, 0, 1.0, 1, 0, 0), "flash_h6_fp16")
    torch.cuda.synchronize()
    got_h6 = float(O_h6[0, 0, 0].float().item())
    exp_h6 = math.exp(-20.0) * 65504.0
    check(abs(got_h6 - exp_h6) / exp_h6 < 0.05, f"H6 FP16 P underflow failed: got {got_h6}, expected ~{exp_h6:.6e}")

    # 1e) BF16 15-token uniform BF16_MAX mean (H7 + Round-3 H2): must stay finite BF16_MAX (NOT Inf!)
    bf16_max = float(torch.finfo(torch.bfloat16).max)
    V_h7 = torch.full((1, 1, 15, 128), bf16_max, device="cuda", dtype=torch.bfloat16)
    K_15 = torch.zeros((1, 1, 15, 128), device="cuda", dtype=torch.bfloat16)
    O_h7 = torch.full((1, 1, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    check_rc(lib.alien_h100_flash_decode(Q_h2.data_ptr(), K_15.data_ptr(), V_h7.data_ptr(), 0, O_h7.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 15, 1, 0, 0, 0, 1.0, 0, 0, 0), "flash_h7_bf16max")
    torch.cuda.synchronize()
    got_h7 = float(O_h7[0, 0, 0].float().item())
    check(math.isfinite(got_h7) and abs(got_h7 - bf16_max) / bf16_max < 0.02, f"H7 15x BF16_MAX overflow failed: got {got_h7}")

    # 1f) FP16 dynamic-range Q=(65504, 2^-14, 0..) (Round-3 H2): tiny component must NOT be zeroed!
    Q_dr = torch.zeros((1, 1, 128), device="cuda", dtype=torch.float16)
    Q_dr[0, 0, 0] = 65504.0
    Q_dr[0, 0, 1] = float(2.0 ** -14)
    K_dr = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.float16)
    K_dr[0, 0, 0, 1] = 65504.0
    V_dr = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.float16)
    V_dr[0, 0, 0, :] = 1.0
    O_dr = torch.full((1, 1, 128), float("nan"), device="cuda", dtype=torch.float16)
    check_rc(lib.alien_h100_flash_decode(Q_dr.data_ptr(), K_dr.data_ptr(), V_dr.data_ptr(), 0, O_dr.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, 1.0, 1, 0, 0), "flash_fp16_dr")
    torch.cuda.synchronize()
    got_dr = float(O_dr[0, 0, 0].float().item())
    exp_dr = 1.0 / (1.0 + math.exp(-65504.0 * (2.0 ** -14)))
    check(abs(got_dr - exp_dr) < 0.01, f"Round-3 H2 FP16 Q dynamic range failed: got {got_dr}, expected ~{exp_dr:.4f}")

    # 1f2) BF16 exact-FP64 fallback & unscaled-Q checks:
    #      (a) Q=2^32, K=2^100, scale=2^-126 -> logit=64; (b) Q[0]=Q[64]=2, K[0]=K[64]=2^127, scale=2^-127 -> logit=4;
    #      (c) Q=[2^16, 2^-120], K=[0, 2^120], scale=1 -> logit=1; (d) Q=[1.5], K=[1.5*2^127], scale=2^-127 -> logit=2.25;
    #      (e) Q=[2^100], K=[2^-126], scale=2^30 -> logit=16; (f) Q=[2^-70], K=[2^-56], scale=2^126 -> logit=1!
    Q_q32 = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16)
    Q_q32[0, 0, 0] = float(2.0 ** 32)
    K_k100 = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16)
    K_k100[0, 0, 0, 0] = float(2.0 ** 100)
    V_k100 = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16)
    V_k100[0, 0, 0, :] = 1.0
    O_k100 = torch.full((1, 1, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    check_rc(lib.alien_h100_flash_decode(Q_q32.data_ptr(), K_k100.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, float(2.0 ** -126), 0, 0, 0), "flash_bf16_q32k100")
    torch.cuda.synchronize()
    check(abs(float(O_k100[0, 0, 0].float().item()) - 1.0) < 0.01, f"Round-4 H2 BF16 Q=2^32/K=2^100 failed: {O_k100[0,0,0].float().item()}")

    Q_wp = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16); Q_wp[0, 0, 0] = 2.0; Q_wp[0, 0, 64] = 2.0
    K_wp = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16); K_wp[0, 0, 0, 0] = float(2.0 ** 127); K_wp[0, 0, 0, 64] = float(2.0 ** 127)
    O_k100.fill_(float("nan"))
    check_rc(lib.alien_h100_flash_decode(Q_wp.data_ptr(), K_wp.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, float(2.0 ** -127), 0, 0, 0), "flash_bf16_wp_f64")
    torch.cuda.synchronize()
    exp_wp = 1.0 / (1.0 + math.exp(-4.0))
    check(abs(float(O_k100[0, 0, 0].float().item()) - exp_wp) < 0.01, f"Round-5 H2 warp-partial FP64 sum failed: {O_k100[0,0,0].float().item()} vs {exp_wp:.4f}")

    Q_mn = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16); Q_mn[0, 0, 0] = float(2.0 ** 16); Q_mn[0, 0, 1] = float(2.0 ** -120)
    K_mn = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16); K_mn[0, 0, 0, 1] = float(2.0 ** 120)
    O_k100.fill_(float("nan"))
    check_rc(lib.alien_h100_flash_decode(Q_mn.data_ptr(), K_mn.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, 1.0, 0, 0, 0), "flash_bf16_min_nz")
    torch.cuda.synchronize()
    exp_mn = 1.0 / (1.0 + math.exp(-1.0))
    check(abs(float(O_k100[0, 0, 0].float().item()) - exp_mn) < 0.01, f"Round-5 H2 unscaled Q dynamic range failed: {O_k100[0,0,0].float().item()} vs {exp_mn:.4f}")

    Q_15 = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16); Q_15[0, 0, 0] = 1.5
    K_15 = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16); K_15[0, 0, 0, 0] = 1.5 * float(2.0 ** 127)
    O_k100.fill_(float("nan"))
    check_rc(lib.alien_h100_flash_decode(Q_15.data_ptr(), K_15.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, float(2.0 ** -127), 0, 0, 0), "flash_bf16_15_mma_ovf")
    torch.cuda.synchronize()
    exp_15 = 1.0 / (1.0 + math.exp(-2.25))
    check(abs(float(O_k100[0, 0, 0].float().item()) - exp_15) < 0.01, f"Round-6 H2 Q=1.5/K=1.5*2^127 failed: {O_k100[0,0,0].float().item()} vs {exp_15:.4f}")

    Q_e = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16); Q_e[0, 0, 0] = float(2.0 ** 100)
    K_e = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16); K_e[0, 0, 0, 0] = float(2.0 ** -126)
    O_k100.fill_(float("nan")); pl_h1.fill_(float("nan"))
    check_rc(lib.alien_h100_flash_decode(Q_e.data_ptr(), K_e.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, float(2.0 ** 30), 0, 0, 0), "flash_bf16_q100_k126")
    torch.cuda.synchronize()
    m_e = float(pl_h1[0, 0, 0, 0].item())
    check(m_e == 16.0 and abs(float(O_k100[0, 0, 0].float().item()) - 1.0) < 0.01, f"Round-6/7 H2 Q=2^100/K=2^-126/scale=2^30 failed: m={m_e}, o={O_k100[0,0,0].float().item()}")

    # Round-7 H2 cancellation-safe banded FP64 dot: Q=[2^64, 2^-70, 2^64], K0=[2^64, 2^-56, -2^64], scale=2^126 -> exact m=1.0!
    Q_can = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16)
    Q_can[0, 0, 0] = float(2.0 ** 64); Q_can[0, 0, 1] = float(2.0 ** -70); Q_can[0, 0, 2] = float(2.0 ** 64)
    K_can = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16)
    K_can[0, 0, 0, 0] = float(2.0 ** 64); K_can[0, 0, 0, 1] = float(2.0 ** -56); K_can[0, 0, 0, 2] = -float(2.0 ** 64)
    O_k100.fill_(float("nan")); pl_h1.fill_(float("nan"))
    check_rc(lib.alien_h100_flash_decode(Q_can.data_ptr(), K_can.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, float(2.0 ** 126), 0, 0, 0), "flash_bf16_cancel_f64")
    torch.cuda.synchronize()
    m_can = float(pl_h1[0, 0, 0, 0].item())
    check(m_can == 1.0 and abs(float(O_k100[0, 0, 0].float().item()) - exp_mn) < 0.01, f"Round-7 H2 dense cancellation failed: m={m_can}, o={O_k100[0,0,0].float().item()} vs {exp_mn:.4f}")

    # Round-8 double-rounding-free Round-To-Odd witness: Q=[2^-66, 2^-90, 2^-120], K0=[1,1,1], K1=[1,0,0], scale=2^90 -> 16777218 vs 16777216 (O~0.8808)!
    Q_dr = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16)
    Q_dr[0, 0, 0] = float(2.0 ** -66); Q_dr[0, 0, 1] = float(2.0 ** -90); Q_dr[0, 0, 2] = float(2.0 ** -120)
    K_dr = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16)
    K_dr[0, 0, 0, 0] = 1.0; K_dr[0, 0, 0, 1] = 1.0; K_dr[0, 0, 0, 2] = 1.0; K_dr[0, 0, 1, 0] = 1.0
    O_k100.fill_(float("nan")); pl_h1.fill_(float("nan"))
    check_rc(lib.alien_h100_flash_decode(Q_dr.data_ptr(), K_dr.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, float(2.0 ** 90), 0, 0, 0), "flash_bf16_rto_dr")
    torch.cuda.synchronize()
    m_dr = float(pl_h1[0, 0, 0, 0].item())
    exp_dr = 1.0 / (1.0 + math.exp(-2.0))
    check(m_dr == 16777218.0 and abs(float(O_k100[0, 0, 0].float().item()) - exp_dr) < 0.01, f"Round-8 dense RTO double-rounding failed: m={m_dr}, o={O_k100[0,0,0].float().item()} vs {exp_dr:.4f}")

    # Round-9 non-power-of-two exact midpoint witness: scale=0x1.c5p+67, exact logit0=30628239 - 3*2^-90 -> rounds to 30628238 (O~0.5)!
    ce_r9 = [(132, 17), (224, 5), (217, -7), (217, -22), (217, -37), (217, -52), (217, -67), (217, -82)]
    Q_r9 = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16)
    K_r9 = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16)
    for ii, (cc, ee) in enumerate(ce_r9):
        Q_r9[0, 0, ii] = math.ldexp(float(cc), ee - 35)
        K_r9[0, 0, 0, ii] = float(2.0 ** -32)
        if ii != 3:
            K_r9[0, 0, 1, ii] = float(2.0 ** -32)
    O_k100.fill_(float("nan")); pl_h1.fill_(float("nan"))
    check_rc(lib.alien_h100_flash_decode(Q_r9.data_ptr(), K_r9.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, float.fromhex("0x1.c5p+67"), 0, 0, 0), "flash_bf16_r9_nonpow2")
    torch.cuda.synchronize()
    m_r9 = float(pl_h1[0, 0, 0, 0].item())
    check(m_r9 == 30628238.0 and abs(float(O_k100[0, 0, 0].float().item()) - 0.5) < 0.01, f"Round-9 dense non-pow2 midpoint failed: m={m_r9}, o={O_k100[0,0,0].float().item()}")

    # Round-10 wide-span midpoint witness: scale=2^70, exact logit = 1 + 2^-24 - 2^-180 -> 1.0 (tests bounded 5-band window!)
    Q_r10 = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16)
    K_r10 = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16)
    Q_r10[0, 0, 0] = float(2.0 ** -35); Q_r10[0, 0, 1] = float(2.0 ** -59); Q_r10[0, 0, 2] = float(2.0 ** -125)
    K_r10[0, 0, 0, 0] = float(2.0 ** -35); K_r10[0, 0, 0, 1] = float(2.0 ** -35); K_r10[0, 0, 0, 2] = -float(2.0 ** -125)
    O_k100.fill_(float("nan")); pl_h1.fill_(float("nan"))
    check_rc(lib.alien_h100_flash_decode(Q_r10.data_ptr(), K_r10.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, float(2.0 ** 70), 0, 0, 0), "flash_bf16_r10_wide_mid")
    torch.cuda.synchronize()
    m_r10 = float(pl_h1[0, 0, 0, 0].item())
    check(m_r10 == 1.0 and abs(float(O_k100[0, 0, 0].float().item()) - exp_mn) < 0.01, f"Round-10 wide midpoint 1+2^-24-2^-180 failed: m={m_r10}, o={O_k100[0,0,0].float().item()}")
    K_r10[0, 0, 0, 2] = float(2.0 ** -125)  # +2^-180 -> strictly above midpoint 1+2^-24 -> rounds UP to 1 + 2^-23!
    O_k100.fill_(float("nan")); pl_h1.fill_(float("nan"))
    check_rc(lib.alien_h100_flash_decode(Q_r10.data_ptr(), K_r10.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, float(2.0 ** 70), 0, 0, 0), "flash_bf16_r10_wide_mid_up")
    torch.cuda.synchronize()
    check(float(pl_h1[0, 0, 0, 0].item()) == float(1.0 + 2.0 ** -23), f"Round-10 wide midpoint 1+2^-24+2^-180 failed: m={pl_h1[0,0,0,0].item()}")

    Q_u = torch.zeros((1, 1, 128), device="cuda", dtype=torch.bfloat16); Q_u[0, 0, 0] = float(2.0 ** -70)
    K_u = torch.zeros((1, 1, 2, 128), device="cuda", dtype=torch.bfloat16); K_u[0, 0, 0, 0] = float(2.0 ** -56)
    O_k100.fill_(float("nan"))
    check_rc(lib.alien_h100_flash_decode(Q_u.data_ptr(), K_u.data_ptr(), V_k100.data_ptr(), 0, O_k100.data_ptr(), po_h1.data_ptr(), pl_h1.data_ptr(), 1, 1, 1, 2, 1, 0, 0, 0, float(2.0 ** 126), 0, 0, 0), "flash_bf16_underflow_f64")
    torch.cuda.synchronize()
    check(abs(float(O_k100[0, 0, 0].float().item()) - exp_mn) < 0.01, f"Round-6 H2 extreme scale>1e20 FP64 dot failed: {O_k100[0,0,0].float().item()} vs {exp_mn:.4f}")

    # 1g) NaN propagation (reset O_nan to non-NaN sentinel first!)
    Q_nan = torch.full((1, 8, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    O_nan = torch.ones((1, 8, 128), device="cuda", dtype=torch.bfloat16)
    check_rc(lib.alien_h100_flash_decode(Q_nan.data_ptr(), K0.data_ptr(), V0.data_ptr(), 0, O_nan.data_ptr(), po0.data_ptr(), pl0.data_ptr(), 1, 8, 2, 16, 2, 0, 0, 0, 1.0 / math.sqrt(128.0), 0, 0, 0), "flash_nan")
    torch.cuda.synchronize()
    check(torch.isnan(O_nan).all().item(), "flash_decode NaN input must propagate NaN to output")
    print("  [PASS] Suite 1 edge-case checks: Tkv=0, H1 logit=2^27 LSE (1/17), H2 invalid page mask, H6 FP16 gap=20, H7 15x BF16_MAX, FP16 Q-range, NaN", flush=True)

    shapes = [
        ("Llama3_8B_B1_T2048_bf16",  1, 32, 8,  2048, 128, torch.bfloat16, False, 0),
        ("Llama3_8B_B1_T8192_bf16",  1, 32, 8,  8192, 128, torch.bfloat16, False, 0),
        ("Llama3_8B_B1_T16384_bf16", 1, 32, 8, 16384, 128, torch.bfloat16, False, 0),
        ("Llama3_8B_B4_T4096_bf16",  4, 32, 8,  4096, 128, torch.bfloat16, False, 0),
        ("Llama3_8B_B8_T4096_bf16",  8, 32, 8,  4096, 128, torch.bfloat16, False, 0),
        ("Llama3_8B_B8_T8192_bf16",  8, 32, 8,  8192, 128, torch.bfloat16, False, 0),
        ("Llama3_8B_B16_T4096_bf16", 16, 32, 8, 4096, 128, torch.bfloat16, False, 0),
        ("Llama3_70B_B1_T8192_bf16", 1, 64, 8,  8192, 128, torch.bfloat16, False, 0),
        ("Llama3_70B_B8_T4096_bf16", 8, 64, 8,  4096, 128, torch.bfloat16, False, 0),
        ("Llama3_8B_B8_T4096_fp16",  8, 32, 8,  4096, 128, torch.float16,  False, 0),
        ("Paged_B8_T4096_P16_bf16",  8, 32, 8,  4096, 128, torch.bfloat16, True,  16),
    ]
    rows = []
    counts = {"win": 0, "tie": 0, "loss": 0}
    for name, B, Hq, Hkv, Tkv, D, dt, is_paged, page_size in shapes:
        torch.manual_seed(42)
        scale = 1.0 / math.sqrt(D)
        Q = torch.randn((B, Hq, D), device="cuda", dtype=dt) * 0.5
        K = torch.randn((B, Hkv, Tkv, D), device="cuda", dtype=dt) * 0.5
        V = torch.randn((B, Hkv, Tkv, D), device="cuda", dtype=dt) * 0.5
        O = torch.empty((B, Hq, D), device="cuda", dtype=dt)
        S = pick_flash_splits(B, Hkv, Tkv, page_size)
        part_o = torch.empty((B, Hq, S, D), device="cuda", dtype=torch.float32)
        part_lse = torch.empty((B, Hq, S, 2), device="cuda", dtype=torch.float32)
        is_fp16 = 1 if dt == torch.float16 else 0

        if is_paged:
            max_pages = Tkv // page_size
            num_pages = B * max_pages
            perm = torch.randperm(num_pages, device="cuda", dtype=torch.int32)
            bt = perm.view(B, max_pages).contiguous()
            K_p = torch.empty((num_pages, Hkv, page_size, D), device="cuda", dtype=dt)
            V_p = torch.empty((num_pages, Hkv, page_size, D), device="cuda", dtype=dt)
            K_p[perm.long()] = K.view(B, Hkv, max_pages, page_size, D).permute(0, 2, 1, 3, 4).reshape(num_pages, Hkv, page_size, D)
            V_p[perm.long()] = V.view(B, Hkv, max_pages, page_size, D).permute(0, 2, 1, 3, 4).reshape(num_pages, Hkv, page_size, D)
            k_ptr, v_ptr, bt_ptr = K_p.data_ptr(), V_p.data_ptr(), bt.data_ptr()
        else:
            max_pages, num_pages = 0, 0
            k_ptr, v_ptr, bt_ptr = K.data_ptr(), V.data_ptr(), 0

        def fn_aln():
            rc = lib.alien_h100_flash_decode(
                Q.data_ptr(), k_ptr, v_ptr, bt_ptr, O.data_ptr(), part_o.data_ptr(), part_lse.data_ptr(),
                B, Hq, Hkv, Tkv, S, page_size, max_pages, num_pages, scale, is_fp16, 1 if is_paged else 0, cur_stream())
            check_rc(rc, f"flash_decode/{name}")

        Q_pt = Q.unsqueeze(2)
        def fn_pt():
            return F.scaled_dot_product_attention(Q_pt, K, V, enable_gqa=(Hq != Hkv), scale=scale)

        fn_aln()
        ref = fn_pt().squeeze(2)
        torch.cuda.synchronize()
        cs, mad, rel_l2 = check_parity(O, ref, f"flash_decode/{name}", min_cos=0.9995, max_rel_l2=0.02, max_abs=0.05)

        t = bench_abba_pair(fn_aln, fn_pt, passes=10, include_eager=True)
        a_cg, p_cg = t["a_cg"]["median_us"], t["b_cg"]["median_us"]
        a_eg, p_eg = t["a_eg"]["median_us"], t["b_eg"]["median_us"]
        sp_cg = p_cg / a_cg
        sp_eg = p_eg / a_eg
        out_cls = classify_outcome(sp_cg)
        counts[out_cls] += 1
        eff_gbs = (2 * B * Hkv * Tkv * D * 2 + 2 * B * Hq * D * 2) / (a_cg * 1e-6) / 1e9
        print(f"  {name:26s} S={S:3d} cos={cs:.6f} mad={mad:.4f} | CG: Aln={a_cg:6.2f}us(iqr={t['a_cg']['iqr_us']:.2f}) PT={p_cg:6.2f}us ({sp_cg:.2f}x [paired={t['cg_paired_ratio']['median']:.2f}x, {out_cls}]) | Eager: {sp_eg:.2f}x | {eff_gbs:.0f} GB/s", flush=True)
        rows.append({
            "name": name, "B": B, "Hq": Hq, "Hkv": Hkv, "Tkv": Tkv, "D": D,
            "dtype": "fp16" if is_fp16 else "bf16", "is_paged": is_paged, "page_size": page_size, "splits": S,
            "baseline_note": "PyTorch dense SDPA (enable_gqa=True, CUDA-graph-replayed)" + (" [dense ref vs paged randomized-table Alien]" if is_paged else ""),
            "alien_cg_us": a_cg, "alien_cg_p25_us": t["a_cg"]["p25_us"], "alien_cg_p75_us": t["a_cg"]["p75_us"], "alien_cg_iqr_us": t["a_cg"]["iqr_us"],
            "pt_sdpa_cg_us": p_cg, "pt_sdpa_cg_p25_us": t["b_cg"]["p25_us"], "pt_sdpa_cg_p75_us": t["b_cg"]["p75_us"], "pt_sdpa_cg_iqr_us": t["b_cg"]["iqr_us"],
            "speedup_vs_pt_cg": round(sp_cg, 3), "paired_speedup_vs_pt_cg": t["cg_paired_ratio"], "outcome_vs_pt_cg": out_cls,
            "alien_eager_us": a_eg, "pt_sdpa_eager_us": p_eg, "speedup_vs_pt_eager": round(sp_eg, 3),
            "eff_hbm_gbs": round(eff_gbs, 1),
            "cos_sim_vs_pt": round(cs, 6), "max_abs_diff": round(mad, 5), "rel_l2_err": round(rel_l2, 6),
        })

    doc = {
        "benchmark": "m41_cuda_fused_flash_decode_h100",
        "provenance": prov,
        "alien_mode": "Hopper sm_90a 2-warp cooperative D-split direct-LDG.128 + permuted mma.m16n8k16 + online-normalized mean + separate (m,l) reducer",
        "summary_vs_pt_cg": counts,
        "shapes": rows,
    }
    p = os.path.join(out_dir, "results_h100_m41_flash_decode.json")
    with open(p, "w") as f:
        json.dump(doc, f, indent=2)
    print(f"Wrote {p} ({counts})", flush=True)


def run_suite_2_fp8_quant_wgmma(lib, out_dir, prov):
    print("\n=== SUITE 2: fp8_quant_fused + native FP8 WGMMA (H100 sm_90a, pre-op eviction A-B-B-A) ===", flush=True)
    torch.manual_seed(7)
    x_odd = torch.randn((1031,), device="cuda", dtype=torch.bfloat16) * 2.5
    q_odd = torch.full((1031,), 0.0, device="cuda", dtype=torch.float8_e4m3fn)
    dq_odd = torch.full((1031,), float("nan"), device="cuda", dtype=torch.bfloat16)
    dab = torch.empty((1,), device="cuda", dtype=torch.int32)
    oa = torch.full((1,), float("nan"), device="cuda", dtype=torch.float32)
    os_ = torch.full((1,), float("nan"), device="cuda", dtype=torch.float32)
    ois = torch.full((1,), float("nan"), device="cuda", dtype=torch.float32)
    check_rc(lib.alien_h100_fp8_quant_tensor(x_odd.data_ptr(), q_odd.data_ptr(), dab.data_ptr(), oa.data_ptr(), os_.data_ptr(), ois.data_ptr(), 1031, 0), "fp8_odd_tensor")
    check_rc(lib.alien_h100_fp8_dequant(q_odd.data_ptr(), ois.data_ptr(), dq_odd.data_ptr(), 1031, 0), "fp8_odd_dequant")
    torch.cuda.synchronize()
    ref_amax = x_odd.float().abs().max().clamp(min=1e-12)
    check(abs(float(oa.item()) - float(ref_amax.item())) <= 1e-4, f"odd amax mismatch: {oa.item()} vs {ref_amax.item()}")
    check(abs(float(os_.item()) - 448.0 / float(ref_amax.item())) <= 1e-3, "odd scale mismatch")
    check(abs(float(ois.item()) - float(ref_amax.item()) / 448.0) <= 1e-5, "odd inv_scale mismatch")
    check_parity(dq_odd, x_odd, "fp8_odd_roundtrip", min_cos=0.998, max_rel_l2=0.05)

    # H5 IEEE-754 non-FTZ edge checks: exact FP32 equality on amax=2^127 & subnormal inv_scale=2^-130 dequant!
    x_big = torch.full((64,), float(2.0 ** 127), device="cuda", dtype=torch.bfloat16)
    q_big = torch.zeros((64,), device="cuda", dtype=torch.float8_e4m3fn)
    oa.fill_(float("nan")); os_.fill_(float("nan")); ois.fill_(float("nan"))
    check_rc(lib.alien_h100_fp8_quant_tensor(x_big.data_ptr(), q_big.data_ptr(), dab.data_ptr(), oa.data_ptr(), os_.data_ptr(), ois.data_ptr(), 64, 0), "fp8_h5_big")
    torch.cuda.synchronize()
    exp_s_big = 448.0 / float(2.0 ** 127)
    check(float(os_.item()) == exp_s_big and float(q_big.float()[0].item()) == 448.0, f"H5 amax=2^127 failed: scale={os_.item()!r} vs {exp_s_big!r} q={q_big.float()[0].item()}")
    is_tiny = torch.tensor([float(2.0 ** -130)], device="cuda", dtype=torch.float32)
    dq_tiny = torch.full((64,), float("nan"), device="cuda", dtype=torch.bfloat16)
    check_rc(lib.alien_h100_fp8_dequant(q_big.data_ptr(), is_tiny.data_ptr(), dq_tiny.data_ptr(), 64, 0), "fp8_h5_tiny")
    torch.cuda.synchronize()
    exp_tiny = 448.0 * float(2.0 ** -130)
    got_tiny = float(dq_tiny[0].float().item())
    check(got_tiny > 0.0 and abs(got_tiny - exp_tiny) / exp_tiny < 0.02, f"H5 subnormal scale dequant failed: got {got_tiny}, expected ~{exp_tiny:.3e}")

    # M3 WGMMA pair-scale edge checks: (a) sa*sb overflow & (b) sa*sb nonzero subnormal (Round-3 M3)!
    A_m3 = torch.full((128, 128), 0.015625, device="cuda", dtype=torch.float8_e4m3fn)
    B_m3 = torch.full((256, 128), 0.0078125, device="cuda", dtype=torch.float8_e4m3fn)
    C_m3 = torch.full((128, 256), float("nan"), device="cuda", dtype=torch.bfloat16)
    sa_m3 = torch.tensor([float(2.0 ** 100)], device="cuda", dtype=torch.float32)
    sb_m3 = torch.tensor([float(2.0 ** 30)], device="cuda", dtype=torch.float32)
    check_rc(lib.alien_h100_fp8_wgmma_gemm(A_m3.data_ptr(), B_m3.data_ptr(), C_m3.data_ptr(), sa_m3.data_ptr(), sb_m3.data_ptr(), 128, 256, 128, 0), "wgmma_m3_ovf")
    torch.cuda.synchronize()
    got_m3 = float(C_m3[0, 0].float().item())
    exp_m3 = 128.0 * 0.015625 * 0.0078125 * float(2.0 ** 100) * float(2.0 ** 30)
    check(math.isfinite(got_m3) and abs(got_m3 - exp_m3) / exp_m3 < 0.02, f"M3 WGMMA overflow pair-scale failed: got {got_m3}, expected ~{exp_m3:.3e}")

    A_sub = torch.full((128, 128), 256.0, device="cuda", dtype=torch.float8_e4m3fn)
    B_sub = torch.full((256, 128), 256.0, device="cuda", dtype=torch.float8_e4m3fn)
    C_sub = torch.full((128, 256), float("nan"), device="cuda", dtype=torch.bfloat16)
    sa_sub = torch.tensor([1.5 * float(2.0 ** -23)], device="cuda", dtype=torch.float32)
    sb_sub = torch.tensor([float(2.0 ** -126)], device="cuda", dtype=torch.float32)
    check_rc(lib.alien_h100_fp8_wgmma_gemm(A_sub.data_ptr(), B_sub.data_ptr(), C_sub.data_ptr(), sa_sub.data_ptr(), sb_sub.data_ptr(), 128, 256, 128, 0), "wgmma_m3_sub")
    torch.cuda.synchronize()
    got_sub = float(C_sub[0, 0].float().item())
    exp_sub = (128.0 * 256.0 * 256.0) * 1.5 * float(2.0 ** -23) * float(2.0 ** -126)
    check(math.isfinite(got_sub) and abs(got_sub - exp_sub) / exp_sub < 0.02, f"Round-3 M3 WGMMA subnormal pair-scale failed: got {got_sub:.4e}, expected {exp_sub:.4e}")

    # Round-4 M3 WGMMA exact subnormal product: sa=2^-149, sb=2^22 (sc=2^-127 exact), acc=3.25 -> 3.25*2^-127!
    A_s2 = torch.zeros((128, 128), device="cuda", dtype=torch.float8_e4m3fn)
    B_s2 = torch.zeros((256, 128), device="cuda", dtype=torch.float8_e4m3fn)
    A_s2[:, 0] = 3.25; B_s2[:, 0] = 1.0
    C_s2 = torch.full((128, 256), float("nan"), device="cuda", dtype=torch.bfloat16)
    sa_s2 = torch.tensor([float(2.0 ** -149)], device="cuda", dtype=torch.float32)
    sb_s2 = torch.tensor([float(2.0 ** 22)], device="cuda", dtype=torch.float32)
    check_rc(lib.alien_h100_fp8_wgmma_gemm(A_s2.data_ptr(), B_s2.data_ptr(), C_s2.data_ptr(), sa_s2.data_ptr(), sb_s2.data_ptr(), 128, 256, 128, 0), "wgmma_r4_m3")
    torch.cuda.synchronize()
    got_s2 = float(C_s2[0, 0].float().item())
    exp_s2 = 3.25 * float(2.0 ** -127)
    check(math.isfinite(got_s2) and abs(got_s2 - exp_s2) / exp_s2 < 0.02, f"Round-4 M3 WGMMA exact subnormal sc failed: got {got_s2:.6e}, expected {exp_s2:.6e}")

    for rm, rk in [(16, 11008), (17, 1031)]:
        xr = torch.randn((rm, rk), device="cuda", dtype=torch.bfloat16) * 1.5
        qr = torch.full((rm, rk), float("nan"), device="cuda", dtype=torch.float8_e4m3fn)
        isr = torch.full((rm,), float("nan"), device="cuda", dtype=torch.float32)
        check_rc(lib.alien_h100_fp8_quant_rowwise(xr.data_ptr(), qr.data_ptr(), isr.data_ptr(), rm, rk, 0), f"rowwise_{rm}x{rk}")
        torch.cuda.synchronize()
        check(torch.isfinite(qr.float()).all().item(), f"rowwise_{rm}x{rk} left NaN sentinel unwritten")
        ref_is = xr.float().abs().amax(dim=1).clamp(min=1e-12) / 448.0
        check_parity(isr, ref_is, f"rowwise_inv_scale_{rm}x{rk}", min_cos=0.99999, max_rel_l2=1e-4)
        check_parity(qr.float() * isr.unsqueeze(1), xr, f"rowwise_val_{rm}x{rk}", min_cos=0.998, max_rel_l2=0.05)

    xt = torch.randn((17, 65), device="cuda", dtype=torch.bfloat16)
    qt = torch.full((65, 17), float("nan"), device="cuda", dtype=torch.float8_e4m3fn)
    oa.fill_(float("nan")); os_.fill_(float("nan")); ois.fill_(float("nan"))
    check_rc(lib.alien_h100_fp8_quant_transpose(xt.data_ptr(), 0, qt.data_ptr(), dab.data_ptr(), oa.data_ptr(), os_.data_ptr(), ois.data_ptr(), 17, 65, 0, 0), "transpose_odd")
    torch.cuda.synchronize()
    check(torch.isfinite(qt.float()).all().item(), "transpose_odd left NaN sentinel unwritten")
    check_parity(qt.float() * ois, xt.t().contiguous(), "transpose_odd_val", min_cos=0.998, max_rel_l2=0.05)

    x_nan = torch.ones((64,), device="cuda", dtype=torch.bfloat16)
    x_nan[37] = float("nan")
    q_nan = torch.zeros((64,), device="cuda", dtype=torch.float8_e4m3fn)
    oa.fill_(1.0); os_.fill_(1.0); ois.fill_(1.0)  # finite non-NaN sentinel before NaN check!
    check_rc(lib.alien_h100_fp8_quant_tensor(x_nan.data_ptr(), q_nan.data_ptr(), dab.data_ptr(), oa.data_ptr(), os_.data_ptr(), ois.data_ptr(), 64, 0), "fp8_nan")
    torch.cuda.synchronize()
    check(math.isnan(float(oa.item())), f"FP8 tensor amax must propagate NaN (got {oa.item()})")
    print("  [PASS] Suite 2 edge-case checks: odd n/K/M, H5 amax=2^127 & scale=2^-130, M3 WGMMA sa*sb overflow, NaN amax", flush=True)

    cases = [
        ("quant_tensor_4096x4096",    "tensor",    4096, 4096, 3),
        ("quant_tensor_8192x4096",    "tensor",    8192, 4096, 3),
        ("quant_rowwise_4096x4096",   "rowwise",   4096, 4096, 3),
        ("quant_rowwise_16384x1024",  "rowwise",  16384, 1024, 3),
        ("quant_transpose_4096x4096", "transpose", 4096, 4096, 3),
        ("quant_dual_4096x4096",      "dual",      4096, 4096, 4),
        ("quant_dual_4096x11008",     "dual",      4096, 11008, 4),
        ("dequant_tensor_4096x4096",  "dequant",   4096, 4096, 3),
    ]
    rows = []
    counts_cg = {"win": 0, "tie": 0, "loss": 0}
    counts_tc = {"win": 0, "tie": 0, "loss": 0}

    def pt_tensor_q(x):
        am = x.float().abs().max().clamp(min=1e-12)
        return (x.float() * (448.0 / am)).clamp(-448.0, 448.0).to(torch.float8_e4m3fn), am / 448.0

    def pt_rowwise_q(x):
        am = x.float().abs().amax(dim=1, keepdim=True).clamp(min=1e-12)
        return (x.float() * (448.0 / am)).clamp(-448.0, 448.0).to(torch.float8_e4m3fn), (am / 448.0).squeeze(1)

    def pt_trans_q(x):
        am = x.float().abs().max().clamp(min=1e-12)
        return (x.float() * (448.0 / am)).clamp(-448.0, 448.0).to(torch.float8_e4m3fn).t().contiguous(), am / 448.0

    def pt_dual_q(x):
        am = x.float().abs().max().clamp(min=1e-12)
        qf = (x.float() * (448.0 / am)).clamp(-448.0, 448.0).to(torch.float8_e4m3fn)
        return qf, qf.t().contiguous(), am / 448.0

    def pt_dequant(q, isc):
        return (q.float() * isc).to(torch.bfloat16)

    for name, op, M, K, bpe in cases:
        torch.manual_seed(123)
        x = torch.randn((M, K), device="cuda", dtype=torch.bfloat16) * 2.0
        q = torch.empty((M, K), device="cuda", dtype=torch.float8_e4m3fn)
        qt = torch.empty((K, M), device="cuda", dtype=torch.float8_e4m3fn)
        out_dq = torch.empty((M, K), device="cuda", dtype=torch.bfloat16)
        r_inv = torch.empty((M,), device="cuda", dtype=torch.float32)

        if op == "tensor":
            def fn_a():
                check_rc(lib.alien_h100_fp8_quant_tensor(x.data_ptr(), q.data_ptr(), dab.data_ptr(), oa.data_ptr(), os_.data_ptr(), ois.data_ptr(), M * K, cur_stream()), name)
            fn_b = lambda: pt_tensor_q(x)
            fn_a(); ref_q, ref_is = fn_b(); torch.cuda.synchronize()
            ref_am = x.float().abs().max().clamp(min=1e-12).reshape(1)
            cs, mad, rel_l2 = check_parity(q.float() * ois, ref_q.float() * ref_is, name, min_cos=0.9995, max_rel_l2=0.01)
            check_parity(oa, ref_am, f"{name}/amax", min_cos=0.99999, max_rel_l2=1e-4)
            check_parity(os_, 448.0 / ref_am, f"{name}/scale", min_cos=0.99999, max_rel_l2=1e-4)
            check_parity(ois, ref_is.reshape(1), f"{name}/inv_scale", min_cos=0.99999, max_rel_l2=1e-4)
            cfn, fg, _ = try_compile_verified(pt_tensor_q, lambda f: (lambda o: (check_parity(o[0].float() * o[1], ref_q.float() * ref_is, f"{name}/compile", min_cos=0.9995, max_rel_l2=0.01), check_parity(o[1].reshape(1), ref_is.reshape(1), f"{name}/compile_is", min_cos=0.99999, max_rel_l2=1e-4), o)[2])(f(x)), name)
            fn_c = (lambda: cfn(x)) if cfn else None
        elif op == "rowwise":
            def fn_a():
                check_rc(lib.alien_h100_fp8_quant_rowwise(x.data_ptr(), q.data_ptr(), r_inv.data_ptr(), M, K, cur_stream()), name)
            fn_b = lambda: pt_rowwise_q(x)
            fn_a(); ref_q, ref_is = fn_b(); torch.cuda.synchronize()
            cs, mad, rel_l2 = check_parity(q.float() * r_inv.unsqueeze(1), ref_q.float() * ref_is.unsqueeze(1), name, min_cos=0.9995, max_rel_l2=0.01)
            check_parity(r_inv, ref_is, f"{name}/inv_scale", min_cos=0.99999, max_rel_l2=1e-4)
            cfn, fg, _ = try_compile_verified(pt_rowwise_q, lambda f: (lambda o: (check_parity(o[0].float() * o[1].unsqueeze(1), ref_q.float() * ref_is.unsqueeze(1), f"{name}/compile", min_cos=0.9995, max_rel_l2=0.01), check_parity(o[1], ref_is, f"{name}/compile_is", min_cos=0.99999, max_rel_l2=1e-4), o)[2])(f(x)), name)
            fn_c = (lambda: cfn(x)) if cfn else None
        elif op == "transpose":
            def fn_a():
                check_rc(lib.alien_h100_fp8_quant_transpose(x.data_ptr(), 0, qt.data_ptr(), dab.data_ptr(), oa.data_ptr(), os_.data_ptr(), ois.data_ptr(), M, K, 0, cur_stream()), name)
            fn_b = lambda: pt_trans_q(x)
            fn_a(); ref_qt, ref_is = fn_b(); torch.cuda.synchronize()
            ref_am = x.float().abs().max().clamp(min=1e-12).reshape(1)
            cs, mad, rel_l2 = check_parity(qt.float() * ois, ref_qt.float() * ref_is, name, min_cos=0.9995, max_rel_l2=0.01)
            check_parity(oa, ref_am, f"{name}/amax", min_cos=0.99999, max_rel_l2=1e-4)
            check_parity(os_, 448.0 / ref_am, f"{name}/scale", min_cos=0.99999, max_rel_l2=1e-4)
            check_parity(ois, ref_is.reshape(1), f"{name}/inv_scale", min_cos=0.99999, max_rel_l2=1e-4)
            cfn, fg, _ = try_compile_verified(pt_trans_q, lambda f: (lambda o: (check_parity(o[0].float() * o[1], ref_qt.float() * ref_is, f"{name}/compile", min_cos=0.9995, max_rel_l2=0.01), check_parity(o[1].reshape(1), ref_is.reshape(1), f"{name}/compile_is", min_cos=0.99999, max_rel_l2=1e-4), o)[2])(f(x)), name)
            fn_c = (lambda: cfn(x)) if cfn else None
        elif op == "dual":
            def fn_a():
                check_rc(lib.alien_h100_fp8_quant_transpose(x.data_ptr(), q.data_ptr(), qt.data_ptr(), dab.data_ptr(), oa.data_ptr(), os_.data_ptr(), ois.data_ptr(), M, K, 1, cur_stream()), name)
            fn_b = lambda: pt_dual_q(x)
            fn_a(); rq, rqt, ref_is = fn_b(); torch.cuda.synchronize()
            ref_am = x.float().abs().max().clamp(min=1e-12).reshape(1)
            cs1, mad1, rl1 = check_parity(q.float() * ois, rq.float() * ref_is, f"{name}/q", min_cos=0.9995, max_rel_l2=0.01)
            cs2, mad2, rl2 = check_parity(qt.float() * ois, rqt.float() * ref_is, f"{name}/qt", min_cos=0.9995, max_rel_l2=0.01)
            check_parity(oa, ref_am, f"{name}/amax", min_cos=0.99999, max_rel_l2=1e-4)
            check_parity(os_, 448.0 / ref_am, f"{name}/scale", min_cos=0.99999, max_rel_l2=1e-4)
            check_parity(ois, ref_is.reshape(1), f"{name}/inv_scale", min_cos=0.99999, max_rel_l2=1e-4)
            cs, mad, rel_l2 = min(cs1, cs2), max(mad1, mad2), max(rl1, rl2)
            cfn, fg, _ = try_compile_verified(pt_dual_q, lambda f: (lambda o: (check_parity(o[0].float() * o[2], rq.float() * ref_is, f"{name}/compile_q", min_cos=0.9995, max_rel_l2=0.01), check_parity(o[1].float() * o[2], rqt.float() * ref_is, f"{name}/compile_qt", min_cos=0.9995, max_rel_l2=0.01), check_parity(o[2].reshape(1), ref_is.reshape(1), f"{name}/compile_is", min_cos=0.99999, max_rel_l2=1e-4), o)[3])(f(x)), name)
            fn_c = (lambda: cfn(x)) if cfn else None
        else:
            check_rc(lib.alien_h100_fp8_quant_tensor(x.data_ptr(), q.data_ptr(), dab.data_ptr(), oa.data_ptr(), os_.data_ptr(), ois.data_ptr(), M * K, cur_stream()), "prep_dq")
            torch.cuda.synchronize()
            def fn_a():
                check_rc(lib.alien_h100_fp8_dequant(q.data_ptr(), ois.data_ptr(), out_dq.data_ptr(), M * K, cur_stream()), name)
            fn_b = lambda: pt_dequant(q, ois)
            fn_a(); ref_dq = fn_b(); torch.cuda.synchronize()
            cs, mad, rel_l2 = check_parity(out_dq, ref_dq, name, min_cos=0.9999, max_rel_l2=0.005, max_abs=0.05)
            cfn, fg, _ = try_compile_verified(pt_dequant, lambda f: (lambda o: (check_parity(o, ref_dq, f"{name}/compile", min_cos=0.9999, max_rel_l2=0.005, max_abs=0.05), o)[1])(f(q, ois)), name)
            fn_c = (lambda: cfn(q, ois)) if cfn else None

        t = bench_abba_pair(fn_a, fn_b, passes=10, include_eager=True)
        a_cg, p_cg = t["a_cg"]["median_us"], t["b_cg"]["median_us"]
        a_eg, p_eg = t["a_eg"]["median_us"], t["b_eg"]["median_us"]
        sp_cg = p_cg / a_cg
        sp_eg = p_eg / a_eg
        cls_cg = classify_outcome(sp_cg)
        counts_cg[cls_cg] += 1
        gbps = (M * K * bpe) / (a_cg * 1e-6) / 1e9
        row = {
            "name": name, "op": op, "M": M, "K": K,
            "src_dtype": "fp8_e4m3fn" if op == "dequant" else "bf16",
            "dst_dtype": "bf16" if op == "dequant" else "fp8_e4m3fn",
            "alien_cg_us": a_cg, "alien_cg_p25_us": t["a_cg"]["p25_us"], "alien_cg_p75_us": t["a_cg"]["p75_us"], "alien_cg_iqr_us": t["a_cg"]["iqr_us"],
            "pt_cg_us": p_cg, "pt_cg_iqr_us": t["b_cg"]["iqr_us"],
            "speedup_vs_pt_cg": round(sp_cg, 3), "paired_speedup_vs_pt_cg": t["cg_paired_ratio"], "outcome_vs_pt_cg": cls_cg,
            "alien_eager_us": a_eg, "pt_eager_us": p_eg, "speedup_vs_pt_eager": round(sp_eg, 3),
            "eff_hbm_gbs": round(gbps, 1),
            "cos_sim": round(cs, 6), "max_abs_diff": round(mad, 5), "rel_l2_err": round(rel_l2, 6),
        }
        tc_str = ""
        if fn_c is not None:
            tc = bench_abba_pair(fn_a, fn_c, passes=10, include_eager=False)
            ac_cg, c_cg = tc["a_cg"]["median_us"], tc["b_cg"]["median_us"]
            sp_tc = c_cg / ac_cg
            cls_tc = classify_outcome(sp_tc)
            counts_tc[cls_tc] += 1
            row["alien_paired_compile_cg_us"] = ac_cg
            row["pt_compile_cg_us"] = c_cg
            row["pt_compile_fullgraph"] = bool(fg)
            row["speedup_vs_pt_compile_cg"] = round(sp_tc, 3)
            row["paired_speedup_vs_pt_compile_cg"] = tc["cg_paired_ratio"]
            row["outcome_vs_pt_compile_cg"] = cls_tc
            tc_str = f" | CompileCG={c_cg:6.2f}us ({sp_tc:.2f}x [{cls_tc}])"
        print(f"  {name:28s} cos={cs:.6f} | AlnCG={a_cg:6.2f}us PT_CG={p_cg:6.2f}us ({sp_cg:.2f}x [{cls_cg}]){tc_str} | {gbps:.0f} GB/s", flush=True)
        rows.append(row)

    # 3) Native Hopper sm_90a FP8 WGMMA GEMM (E2E vs eager & compiled PT + standalone WGMMA vs cuBLASLt _scaled_mm)
    wgmma_rows = []
    for M, N, K in [(4096, 4096, 4096), (4096, 4096, 11008), (8192, 4096, 4096)]:
        torch.manual_seed(99)
        A_bf = torch.randn((M, K), device="cuda", dtype=torch.bfloat16) * 0.5
        B_bf = torch.randn((N, K), device="cuda", dtype=torch.bfloat16) * 0.5
        A_fp8 = torch.empty((M, K), device="cuda", dtype=torch.float8_e4m3fn)
        B_fp8 = torch.empty((N, K), device="cuda", dtype=torch.float8_e4m3fn)
        C_aln = torch.empty((M, N), device="cuda", dtype=torch.bfloat16)
        dab_b = torch.empty((1,), device="cuda", dtype=torch.int32)
        oa_b = torch.empty((1,), device="cuda", dtype=torch.float32)
        os_b = torch.empty((1,), device="cuda", dtype=torch.float32)
        ois_b = torch.empty((1,), device="cuda", dtype=torch.float32)
        check_rc(lib.alien_h100_fp8_quant_tensor(B_bf.data_ptr(), B_fp8.data_ptr(), dab_b.data_ptr(), oa_b.data_ptr(), os_b.data_ptr(), ois_b.data_ptr(), N * K, 0), "prep_B")
        check_rc(lib.alien_h100_fp8_quant_tensor(A_bf.data_ptr(), A_fp8.data_ptr(), dab.data_ptr(), oa.data_ptr(), os_.data_ptr(), ois.data_ptr(), M * K, 0), "prep_A")
        torch.cuda.synchronize()
        B_fp8_t = B_fp8.t()

        def fn_aln_e2e():
            st = cur_stream()
            check_rc(lib.alien_h100_fp8_quant_tensor(A_bf.data_ptr(), A_fp8.data_ptr(), dab.data_ptr(), oa.data_ptr(), os_.data_ptr(), ois.data_ptr(), M * K, st), "e2e_q")
            check_rc(lib.alien_h100_fp8_wgmma_gemm(A_fp8.data_ptr(), B_fp8.data_ptr(), C_aln.data_ptr(), ois.data_ptr(), ois_b.data_ptr(), M, N, K, st), "e2e_mm")

        def pt_e2e_op(a_in):
            am = a_in.float().abs().max().clamp(min=1e-12)
            aq = (a_in.float() * (448.0 / am)).clamp(-448.0, 448.0).to(torch.float8_e4m3fn)
            return torch._scaled_mm(aq, B_fp8_t, scale_a=(am / 448.0).reshape(1), scale_b=ois_b.reshape(1), out_dtype=torch.bfloat16)

        fn_pt_e2e = lambda: pt_e2e_op(A_bf)

        def fn_aln_mm():
            check_rc(lib.alien_h100_fp8_wgmma_gemm(A_fp8.data_ptr(), B_fp8.data_ptr(), C_aln.data_ptr(), ois.data_ptr(), ois_b.data_ptr(), M, N, K, cur_stream()), "mm_only")

        def fn_pt_mm():
            return torch._scaled_mm(A_fp8, B_fp8_t, scale_a=ois.reshape(1), scale_b=ois_b.reshape(1), out_dtype=torch.bfloat16)

        # Independent parity checks for BOTH E2E AND standalone MM-only on shared FP8 operands!
        fn_aln_e2e(); ref_e2e = fn_pt_e2e(); torch.cuda.synchronize()
        cs_e2e, mad_e2e, rl_e2e = check_parity(C_aln, ref_e2e, f"wgmma_e2e_{M}x{N}x{K}", min_cos=0.999, max_rel_l2=0.03)
        C_aln.zero_()
        fn_aln_mm(); ref_mm = fn_pt_mm(); torch.cuda.synchronize()
        cs_mm, mad_mm, rl_mm = check_parity(C_aln, ref_mm, f"wgmma_mm_only_{M}x{N}x{K}", min_cos=0.9995, max_rel_l2=0.015)

        cfn_e2e, fg_e2e, _ = try_compile_verified(pt_e2e_op, lambda f: (lambda o: (check_parity(o, ref_e2e, f"wgmma_e2e_compile_{M}x{N}x{K}", min_cos=0.999, max_rel_l2=0.03), o)[1])(f(A_bf)), f"wgmma_e2e_{M}x{N}x{K}")
        fn_pt_e2e_c = (lambda: cfn_e2e(A_bf)) if cfn_e2e else None

        t_e2e = bench_abba_pair(fn_aln_e2e, fn_pt_e2e, passes=10, include_eager=True)
        t_mm = bench_abba_pair(fn_aln_mm, fn_pt_mm, passes=10, include_eager=True)
        flops = 2.0 * M * N * K
        aln_e2e, pt_e2e = t_e2e["a_cg"]["median_us"], t_e2e["b_cg"]["median_us"]
        aln_mm, pt_mm = t_mm["a_cg"]["median_us"], t_mm["b_cg"]["median_us"]
        tflops_aln = flops / (aln_mm * 1e-6) / 1e12
        tflops_pt = flops / (pt_mm * 1e-6) / 1e12
        sp_e2e = pt_e2e / aln_e2e
        sp_mm = pt_mm / aln_mm

        wrow = {
            "name": f"fp8_quant_plus_wgmma_{M}x{N}x{K}", "M": M, "N": N, "K": K,
            "note": "E2E enqueues 4 GPU ops (1 memset + 2 quant kernels + 1 WGMMA kernel) vs CUDA-graph-replayed PyTorch quant + cuBLASLt _scaled_mm (and torch.compile E2E); MM-only compares standalone Alien WGMMA vs standalone cuBLASLt _scaled_mm on identical FP8 operands.",
            "alien_quant_plus_wgmma_cg_us": aln_e2e, "pt_quant_plus_scaled_mm_cg_us": pt_e2e,
            "speedup_e2e_vs_pt_cg": round(sp_e2e, 3), "paired_speedup_e2e_vs_pt_cg": t_e2e["cg_paired_ratio"], "outcome_e2e_vs_pt_cg": classify_outcome(sp_e2e),
            "alien_wgmma_only_cg_us": aln_mm, "alien_wgmma_only_tflops": round(tflops_aln, 1),
            "pt_cublaslt_scaled_mm_only_cg_us": pt_mm, "pt_cublaslt_scaled_mm_only_tflops": round(tflops_pt, 1),
            "speedup_mm_only_vs_cublaslt": round(sp_mm, 3), "paired_speedup_mm_only_vs_cublaslt": t_mm["cg_paired_ratio"], "outcome_mm_only_vs_cublaslt": classify_outcome(sp_mm),
            "cos_sim_e2e": round(cs_e2e, 6), "rel_l2_e2e": round(rl_e2e, 6),
            "cos_sim_mm_only": round(cs_mm, 6), "max_abs_diff_mm_only": round(mad_mm, 4), "rel_l2_mm_only": round(rl_mm, 6),
        }
        e2e_c_str = ""
        if fn_pt_e2e_c is not None:
            t_e2e_c = bench_abba_pair(fn_aln_e2e, fn_pt_e2e_c, passes=10, include_eager=False)
            ac_e2e, cc_e2e = t_e2e_c["a_cg"]["median_us"], t_e2e_c["b_cg"]["median_us"]
            sp_e2e_c = cc_e2e / ac_e2e
            wrow["alien_paired_compile_e2e_cg_us"] = ac_e2e
            wrow["pt_compile_e2e_cg_us"] = cc_e2e
            wrow["pt_compile_e2e_fullgraph"] = bool(fg_e2e)
            wrow["speedup_e2e_vs_pt_compile_cg"] = round(sp_e2e_c, 3)
            wrow["paired_speedup_e2e_vs_pt_compile_cg"] = t_e2e_c["cg_paired_ratio"]
            wrow["outcome_e2e_vs_pt_compile_cg"] = classify_outcome(sp_e2e_c)
            e2e_c_str = f" | CompileE2E={cc_e2e:6.1f}us({sp_e2e_c:.2f}x)"
        print(f"  WGMMA_{M}x{N}x{K:5d} cos_mm={cs_mm:.6f} | E2E: Aln={aln_e2e:6.1f}us PT={pt_e2e:6.1f}us({sp_e2e:.2f}x){e2e_c_str} | MM: Aln={aln_mm:6.1f}us({tflops_aln:.0f}T) cuBLASLt={pt_mm:6.1f}us({tflops_pt:.0f}T) ({sp_mm:.2f}x)", flush=True)
        wgmma_rows.append(wrow)

    doc = {
        "benchmark": "fp8_quant_fused_h100_wgmma",
        "provenance": prov,
        "summary_quant_vs_pt_cg": counts_cg,
        "summary_quant_vs_pt_compile_cg": counts_tc,
        "rows": rows,
        "wgmma_rows": wgmma_rows,
    }
    p = os.path.join(out_dir, "results_h100_fp8_quant_fused.json")
    with open(p, "w") as f:
        json.dump(doc, f, indent=2)
    print(f"Wrote {p} (CG={counts_cg}, CompileCG={counts_tc})", flush=True)


def pt_qkv_rope_fwd_fp32_ref(qkv, cos_t, sin_t, wq, wk, hq, hkv, D, has_qkn):
    T = qkv.shape[0]
    x = qkv.view(T, hq + 2 * hkv, D)
    q = x[:, :hq, :].transpose(0, 1).contiguous().float()
    k = x[:, hq:hq + hkv, :].transpose(0, 1).contiguous().float()
    v = x[:, hq + hkv:, :].transpose(0, 1).contiguous()
    if has_qkn:
        q = q * torch.rsqrt((q * q).mean(dim=-1, keepdim=True) + 1e-6) * wq.float()
        k = k * torch.rsqrt((k * k).mean(dim=-1, keepdim=True) + 1e-6) * wk.float()
    D2 = D // 2
    c = cos_t.unsqueeze(0)
    s = sin_t.unsqueeze(0)
    qr = torch.cat([q[..., :D2] * c - q[..., D2:] * s, q[..., :D2] * s + q[..., D2:] * c], dim=-1).to(torch.bfloat16)
    kr = torch.cat([k[..., :D2] * c - k[..., D2:] * s, k[..., :D2] * s + k[..., D2:] * c], dim=-1).to(torch.bfloat16)
    return qr, kr, v


def run_suite_3_fused_qkv_rope(lib, out_dir, prov):
    print("\n=== SUITE 3: fused_qkv_rope (H100 sm_90a, pre-op eviction A-B-B-A) ===", flush=True)
    # M2 + Round-3 M1 edge-case assertions: BF16 2^64 forward (~1.0) AND backward with dq=2^125 (finite ~0, NO dot overflow!)
    qkv_big = torch.full((4, 3 * 128), float(2.0 ** 64), device="cuda", dtype=torch.bfloat16)
    cs_id = torch.ones((4, 64), device="cuda", dtype=torch.float32)
    sn_id = torch.zeros((4, 64), device="cuda", dtype=torch.float32)
    w_one = torch.ones((128,), device="cuda", dtype=torch.bfloat16)
    qo_b = torch.full((1, 4, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    ko_b = torch.full((1, 4, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    vo_b = torch.full((1, 4, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    qr_b = torch.full((1, 4), float("nan"), device="cuda", dtype=torch.float32)
    kr_b = torch.full((1, 4), float("nan"), device="cuda", dtype=torch.float32)
    check_rc(lib.alien_h100_qkv_rope_fwd(qkv_big.data_ptr(), cs_id.data_ptr(), sn_id.data_ptr(), w_one.data_ptr(), w_one.data_ptr(), qo_b.data_ptr(), ko_b.data_ptr(), vo_b.data_ptr(), qr_b.data_ptr(), kr_b.data_ptr(), 4, 1, 1, 128, 1, 1, 0), "qkv_m2_2e64")
    torch.cuda.synchronize()
    got_m2 = float(qo_b[0, 0, 0].float().item())
    check(abs(got_m2 - 1.0) < 0.02, f"M2 RMSNorm BF16 2^64 overflowed to {got_m2}, expected ~1.0")
    dq_big = torch.full((1, 4, 128), float(2.0 ** 125), device="cuda", dtype=torch.bfloat16)
    dqkv_big = torch.full_like(qkv_big, float("nan"))
    dwq_big = torch.full_like(w_one, float("nan"))
    dwk_big = torch.full_like(w_one, float("nan"))
    ws_b = int(lib.alien_h100_qkv_rope_bwd_workspace_floats(1, 1, 128))
    dwp_b = torch.empty((ws_b,), device="cuda", dtype=torch.float32)
    check_rc(lib.alien_h100_qkv_rope_bwd(qkv_big.data_ptr(), cs_id.data_ptr(), sn_id.data_ptr(), w_one.data_ptr(), w_one.data_ptr(), qr_b.data_ptr(), kr_b.data_ptr(), dq_big.data_ptr(), dq_big.data_ptr(), dq_big.data_ptr(), dqkv_big.data_ptr(), dwq_big.data_ptr(), dwk_big.data_ptr(), dwp_b.data_ptr(), ws_b, 4, 1, 1, 128, 1, 0), "qkv_bwd_m1_2e125")
    torch.cuda.synchronize()
    check(torch.isfinite(dqkv_big[:, :256]).all().item() and float(dqkv_big[:, :256].float().abs().max().item()) < 1.0, f"Round-3 M1 QKV bwd dot-sum overflowed: max={dqkv_big[:, :256].float().abs().max().item()}")
    # Round-4/5 M1: n_tok=5 (mixed partial warp!) with x=2^64, w=16, token 4 single nonzero dy[0]=2^125 (dy*w=2^129 overflows FP32!)
    qkv_r5 = torch.full((5, 3 * 128), float(2.0 ** 64), device="cuda", dtype=torch.bfloat16)
    cs_5 = torch.ones((5, 64), device="cuda", dtype=torch.float32)
    sn_5 = torch.zeros((5, 64), device="cuda", dtype=torch.float32)
    w_16 = torch.full((128,), 16.0, device="cuda", dtype=torch.bfloat16)
    qo_5 = torch.full((1, 5, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    ko_5 = torch.full((1, 5, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    vo_5 = torch.full((1, 5, 128), float("nan"), device="cuda", dtype=torch.bfloat16)
    qr_5 = torch.full((1, 5), float("nan"), device="cuda", dtype=torch.float32)
    kr_5 = torch.full((1, 5), float("nan"), device="cuda", dtype=torch.float32)
    dq_5 = torch.zeros((1, 5, 128), device="cuda", dtype=torch.bfloat16)
    dq_5[0, 4, 0] = float(2.0 ** 125)  # token 4 shares warp 1 with inactive lanes 5..7!
    dq_5[0, 0, 0] = 1.0                # token 0 is normal magnitude!
    dqkv_5 = torch.full_like(qkv_r5, float("nan"))
    dwq_5 = torch.full_like(w_16, float("nan"))
    dwk_5 = torch.full_like(w_16, float("nan"))
    check_rc(lib.alien_h100_qkv_rope_fwd(qkv_r5.data_ptr(), cs_5.data_ptr(), sn_5.data_ptr(), w_16.data_ptr(), w_16.data_ptr(), qo_5.data_ptr(), ko_5.data_ptr(), vo_5.data_ptr(), qr_5.data_ptr(), kr_5.data_ptr(), 5, 1, 1, 128, 1, 1, 0), "qkv_r5_fwd")
    check_rc(lib.alien_h100_qkv_rope_bwd(qkv_r5.data_ptr(), cs_5.data_ptr(), sn_5.data_ptr(), w_16.data_ptr(), w_16.data_ptr(), qr_5.data_ptr(), kr_5.data_ptr(), dq_5.data_ptr(), dq_5.data_ptr(), dq_5.data_ptr(), dqkv_5.data_ptr(), dwq_5.data_ptr(), dwk_5.data_ptr(), dwp_b.data_ptr(), ws_b, 5, 1, 1, 128, 1, 0), "qkv_r5_bwd")
    torch.cuda.synchronize()
    for nm_o, t_o in [("qo_5", qo_5), ("ko_5", ko_5), ("vo_5", vo_5), ("qr_5", qr_5), ("kr_5", kr_5), ("dqkv_5", dqkv_5), ("dwq_5", dwq_5), ("dwk_5", dwk_5)]:
        check(torch.isfinite(t_o.float()).all().item(), f"Round-5 M1 {nm_o} left non-finite/unwritten sentinel")
    exp_dx0 = (float(2.0 ** 129) * (127.0 / 128.0)) * float(2.0 ** -64)  # ~7.32e19
    exp_dx1 = (-float(2.0 ** 129) / 128.0) * float(2.0 ** -64)           # -2^58
    got_dx0 = float(dqkv_5[4, 0].float().item())
    got_dx1 = float(dqkv_5[4, 1].float().item())
    got_dw0 = float(dwq_5[0].float().item())
    got_dwk0 = float(dwk_5[0].float().item())
    check(abs(got_dx0 - exp_dx0) / abs(exp_dx0) < 0.03, f"Round-5 M1 dx0 failed: {got_dx0:.4e} vs {exp_dx0:.4e}")
    check(abs(got_dx1 - exp_dx1) / abs(exp_dx1) < 0.03, f"Round-5 M1 dx1 failed: {got_dx1:.4e} vs {exp_dx1:.4e}")
    check(abs(got_dw0 - float(2.0 ** 125)) / float(2.0 ** 125) < 0.03, f"Round-5 M1 dwq0 failed: {got_dw0:.4e}")
    check(abs(got_dwk0 - float(2.0 ** 125)) / float(2.0 ** 125) < 0.03, f"Round-5 M1 dwk0 failed: {got_dwk0:.4e}")
    print("  [PASS] Suite 3 edge-case checks: M2 2^64, Round-3 M1 2^64/2^125, Round-5 mixed-warp n_tok=5 dy*w=2^129, non-unit wq/wk", flush=True)

    cases = [
        ("Llama3_8B_T1024_fwd",   1024, 32, 8, 128, 0, False),
        ("Llama3_8B_T4096_fwd",   4096, 32, 8, 128, 0, False),
        ("Llama3_8B_T8192_fwd",   8192, 32, 8, 128, 0, False),
        ("Qwen3_8B_T4096_fwd",    4096, 32, 8, 128, 1, False),
        ("Qwen3_8B_T8192_fwd",    8192, 32, 8, 128, 1, False),
        ("Qwen3_8B_T4096_train",  4096, 32, 8, 128, 1, True),
        ("Qwen3_8B_T8192_train",  8192, 32, 8, 128, 1, True),
        ("Gemma3_D256_T4096_fwd", 4096, 16, 4, 256, 1, False),
        ("Gemma3_D256_T4096_trn", 4096, 16, 4, 256, 1, True),
        ("Llama3_70B_T4096_fwd",  4096, 64, 8, 128, 0, False),
    ]
    rows = []
    counts_cg = {"win": 0, "tie": 0, "loss": 0}
    counts_tc = {"win": 0, "tie": 0, "loss": 0}
    for name, T, hq, hkv, D, has_qkn, is_train in cases:
        torch.manual_seed(7)
        htot = hq + 2 * hkv
        qkv = torch.randn((T, htot * D), device="cuda", dtype=torch.bfloat16) * 0.5
        cos_t = torch.cos(torch.randn((T, D // 2), device="cuda", dtype=torch.float32))
        sin_t = torch.sin(torch.randn((T, D // 2), device="cuda", dtype=torch.float32))
        # Non-unit random weights (exercises true RMSNorm weight scaling & dw gradient contract!)
        wq = (1.0 + 0.3 * torch.randn((D,), device="cuda", dtype=torch.float32)).to(torch.bfloat16)
        wk = (1.0 + 0.3 * torch.randn((D,), device="cuda", dtype=torch.float32)).to(torch.bfloat16)
        qo = torch.empty((hq, T, D), device="cuda", dtype=torch.bfloat16)
        ko = torch.empty((hkv, T, D), device="cuda", dtype=torch.bfloat16)
        vo = torch.empty((hkv, T, D), device="cuda", dtype=torch.bfloat16)
        qr = torch.empty((hq, T), device="cuda", dtype=torch.float32)
        kr = torch.empty((hkv, T), device="cuda", dtype=torch.float32)
        dq = torch.randn_like(qo) * 0.25
        dk = torch.randn_like(ko) * 0.25
        dv = torch.randn_like(vo) * 0.25
        dqkv = torch.empty_like(qkv)
        dwq = torch.empty_like(wq)
        dwk = torch.empty_like(wk)
        ws_elems = int(lib.alien_h100_qkv_rope_bwd_workspace_floats(hq, hkv, D))
        dwp = torch.empty((ws_elems,), device="cuda", dtype=torch.float32)

        def fn_a():
            st = cur_stream()
            check_rc(lib.alien_h100_qkv_rope_fwd(
                qkv.data_ptr(), cos_t.data_ptr(), sin_t.data_ptr(), wq.data_ptr(), wk.data_ptr(),
                qo.data_ptr(), ko.data_ptr(), vo.data_ptr(), qr.data_ptr(), kr.data_ptr(),
                T, hq, hkv, D, has_qkn, 1 if is_train else 0, st), f"{name}/fwd")
            if is_train:
                check_rc(lib.alien_h100_qkv_rope_bwd(
                    qkv.data_ptr(), cos_t.data_ptr(), sin_t.data_ptr(), wq.data_ptr(), wk.data_ptr(),
                    qr.data_ptr(), kr.data_ptr(), dq.data_ptr(), dk.data_ptr(), dv.data_ptr(),
                    dqkv.data_ptr(), dwq.data_ptr(), dwk.data_ptr(), dwp.data_ptr(), ws_elems,
                    T, hq, hkv, D, has_qkn, st), f"{name}/bwd")

        def pt_fwd_op(qkv_in, wq_in, wk_in):
            return pt_qkv_rope_fwd_fp32_ref(qkv_in, cos_t, sin_t, wq_in, wk_in, hq, hkv, D, has_qkn)

        def pt_train_op(qkv_in, wq_in, wk_in):
            x = qkv_in.detach().requires_grad_(True)
            w_q = wq_in.detach().requires_grad_(bool(has_qkn))
            w_k = wk_in.detach().requires_grad_(bool(has_qkn))
            ro, rk, rv = pt_qkv_rope_fwd_fp32_ref(x, cos_t, sin_t, w_q, w_k, hq, hkv, D, has_qkn)
            grads = torch.autograd.grad((ro, rk, rv), (x, w_q, w_k) if has_qkn else (x,), (dq, dk, dv))
            return (ro, rk, rv) + grads

        fn_b = (lambda: pt_train_op(qkv, wq, wk)) if is_train else (lambda: pt_fwd_op(qkv, wq, wk))

        fn_a()
        torch.cuda.synchronize()
        if not is_train:
            ro, rk, rv = pt_fwd_op(qkv, wq, wk)
            c1, m1, r1 = check_parity(qo, ro, f"{name}/q", min_cos=0.9999, max_rel_l2=0.01, max_abs=0.065)
            c2, m2, r2 = check_parity(ko, rk, f"{name}/k", min_cos=0.9999, max_rel_l2=0.01, max_abs=0.065)
            c3, m3, r3 = check_parity(vo, rv, f"{name}/v", min_cos=1.0 - 1e-6, max_rel_l2=1e-6, max_abs=0.0)
            cs, mad, rel_l2 = min(c1, c2, c3), max(m1, m2, m3), max(r1, r2, r3)
            cfn, fg, _ = try_compile_verified(
                pt_fwd_op,
                lambda f: (lambda o: (check_parity(o[0], ro, f"{name}/compile_q", min_cos=0.9999, max_rel_l2=0.01), check_parity(o[1], rk, f"{name}/compile_k", min_cos=0.9999, max_rel_l2=0.01), check_parity(o[2], rv, f"{name}/compile_v", min_cos=1.0 - 1e-6, max_rel_l2=1e-6), o)[3])(f(qkv, wq, wk)),
                name,
            )
            fn_c = (lambda: cfn(qkv, wq, wk)) if cfn else None
        else:
            out_pt = pt_train_op(qkv, wq, wk)
            ro, rk, rv = out_pt[0], out_pt[1], out_pt[2]
            c_q, m_q, r_q = check_parity(qo, ro, f"{name}/fwd_q", min_cos=0.9999, max_rel_l2=0.01, max_abs=0.065)
            c_k, m_k, r_k = check_parity(ko, rk, f"{name}/fwd_k", min_cos=0.9999, max_rel_l2=0.01, max_abs=0.065)
            c_v, m_v, r_v = check_parity(vo, rv, f"{name}/fwd_v", min_cos=1.0 - 1e-6, max_rel_l2=1e-6, max_abs=0.0)
            c_dx, m_dx, r_dx = check_parity(dqkv, out_pt[3], f"{name}/dqkv", min_cos=0.9995, max_rel_l2=0.02, max_abs=0.08)
            c_dwq, m_dwq, r_dwq = check_parity(dwq, out_pt[4], f"{name}/dwq", min_cos=0.9995, max_rel_l2=0.02)
            c_dwk, m_dwk, r_dwk = check_parity(dwk, out_pt[5], f"{name}/dwk", min_cos=0.9995, max_rel_l2=0.02)
            cs = min(c_q, c_k, c_v, c_dx, c_dwq, c_dwk)
            mad = max(m_q, m_k, m_v, m_dx, m_dwq, m_dwk)
            rel_l2 = max(r_q, r_k, r_v, r_dx, r_dwq, r_dwk)
            # Compiled fwd+bwd training baseline via compiled forward + autograd backward!
            cfn_fwd, fg, _ = try_compile_verified(
                pt_fwd_op,
                lambda f: (lambda o: (check_parity(o[0], ro, f"{name}/compile_fwd_q", min_cos=0.9999, max_rel_l2=0.01), o)[1])(f(qkv, wq, wk)),
                f"{name}_train",
            )
            if cfn_fwd is not None:
                def fn_c_train():
                    x_c = qkv.detach().requires_grad_(True)
                    wq_c = wq.detach().requires_grad_(bool(has_qkn))
                    wk_c = wk.detach().requires_grad_(bool(has_qkn))
                    co, ck, cv = cfn_fwd(x_c, wq_c, wk_c)
                    grads = torch.autograd.grad((co, ck, cv), (x_c, wq_c, wk_c) if has_qkn else (x_c,), (dq, dk, dv))
                    return (co, ck, cv) + grads
                oc = fn_c_train()
                torch.cuda.synchronize()
                check_parity(oc[0], ro, f"{name}/compile_train_q", min_cos=0.9999, max_rel_l2=0.01)
                check_parity(oc[1], rk, f"{name}/compile_train_k", min_cos=0.9999, max_rel_l2=0.01)
                check_parity(oc[2], rv, f"{name}/compile_train_v", min_cos=1.0 - 1e-6, max_rel_l2=1e-6)
                check_parity(oc[3], out_pt[3], f"{name}/compile_train_dqkv", min_cos=0.9995, max_rel_l2=0.02)
                if has_qkn:
                    check_parity(oc[4], out_pt[4], f"{name}/compile_train_dwq", min_cos=0.9995, max_rel_l2=0.02)
                    check_parity(oc[5], out_pt[5], f"{name}/compile_train_dwk", min_cos=0.9995, max_rel_l2=0.02)
                fn_c = fn_c_train
            else:
                fn_c = None

        t = bench_abba_pair(fn_a, fn_b, passes=10, include_eager=True)
        a_cg, p_cg = t["a_cg"]["median_us"], t["b_cg"]["median_us"]
        a_eg, p_eg = t["a_eg"]["median_us"], t["b_eg"]["median_us"]
        sp_cg = p_cg / a_cg
        sp_eg = p_eg / a_eg
        cls_cg = classify_outcome(sp_cg)
        counts_cg[cls_cg] += 1
        nbytes = T * htot * D * 2 * (5 if is_train else 2)
        gbps = nbytes / (a_cg * 1e-6) / 1e9
        row = {
            "name": name, "T": T, "hq": hq, "hkv": hkv, "D": D, "has_qkn": bool(has_qkn), "is_train": is_train,
            "alien_cg_us": a_cg, "alien_cg_p25_us": t["a_cg"]["p25_us"], "alien_cg_p75_us": t["a_cg"]["p75_us"], "alien_cg_iqr_us": t["a_cg"]["iqr_us"],
            "pt_cg_us": p_cg, "pt_cg_iqr_us": t["b_cg"]["iqr_us"],
            "speedup_vs_pt_cg": round(sp_cg, 3), "paired_speedup_vs_pt_cg": t["cg_paired_ratio"], "outcome_vs_pt_cg": cls_cg,
            "alien_eager_us": a_eg, "pt_eager_us": p_eg, "speedup_vs_pt_eager": round(sp_eg, 3),
            "eff_hbm_gbs": round(gbps, 1),
            "cos_sim": round(cs, 6), "max_abs_diff": round(mad, 5), "rel_l2_err": round(rel_l2, 6),
        }
        tc_str = ""
        if fn_c is not None:
            tc = bench_abba_pair(fn_a, fn_c, passes=10, include_eager=False)
            ac_cg, c_cg = tc["a_cg"]["median_us"], tc["b_cg"]["median_us"]
            sp_tc = c_cg / ac_cg
            cls_tc = classify_outcome(sp_tc)
            counts_tc[cls_tc] += 1
            row["alien_paired_compile_cg_us"] = ac_cg
            row["pt_compile_cg_us"] = c_cg
            row["pt_compile_fullgraph"] = bool(fg)
            row["speedup_vs_pt_compile_cg"] = round(sp_tc, 3)
            row["paired_speedup_vs_pt_compile_cg"] = tc["cg_paired_ratio"]
            row["outcome_vs_pt_compile_cg"] = cls_tc
            tc_str = f" | CompileCG={c_cg:6.2f}us ({sp_tc:.2f}x [{cls_tc}])"
        print(f"  {name:24s} cos={cs:.6f} rl2={rel_l2:.5f} | AlnCG={a_cg:6.2f}us PT_CG={p_cg:6.2f}us ({sp_cg:.2f}x [{cls_cg}]){tc_str} | {gbps:.0f} GB/s", flush=True)
        rows.append(row)

    doc = {
        "benchmark": "fused_qkv_rope_h100",
        "provenance": prov,
        "numerical_contract": "Fused FP32 RMSNorm (overflow-safe rescaling) + half-split RoPE forward/backward with zero intermediate BF16 cast and non-unit random wq/wk weights.",
        "summary_vs_pt_cg": counts_cg,
        "summary_vs_pt_compile_cg": counts_tc,
        "rows": rows,
    }
    p = os.path.join(out_dir, "results_h100_fused_qkv_rope.json")
    with open(p, "w") as f:
        json.dump(doc, f, indent=2)
    print(f"Wrote {p} (CG={counts_cg}, CompileCG={counts_tc})", flush=True)


def pt_glu_fp32_ref(gu, bias, act, has_bias):
    """High-precision FP32 reference strictly for numerical parity checking."""
    x = gu.float() + bias.float() if has_bias else gu.float()
    g, u = x.chunk(2, dim=-1)
    if act == 0:
        out = F.silu(g) * u
    elif act == 1:
        out = F.gelu(g, approximate="tanh") * u
    else:
        out = F.relu(g) * u
    return out.to(torch.bfloat16)


def pt_glu_bf16_baseline(gu, bias, act, has_bias):
    """Idiomatic native BF16 PyTorch baseline used for timing (no extra FP32 tensor copies!)."""
    x = gu + bias if has_bias else gu
    g, u = x.chunk(2, dim=-1)
    if act == 0:
        return F.silu(g) * u
    elif act == 1:
        return F.gelu(g, approximate="tanh") * u
    else:
        return F.relu(g) * u


def run_suite_4_fused_swiglu(lib, out_dir, prov):
    print("\n=== SUITE 4: fused_swiglu (H100 sm_90a, idiomatic native BF16 baseline, pre-op eviction A-B-B-A) ===", flush=True)
    # M4 + Round-3 H3/H5 edge-case assertions (fresh sentinel resets before EVERY check!):
    gu_nan = torch.ones((4, 16), device="cuda", dtype=torch.bfloat16)
    gu_nan[:, :8] = float("nan")
    y_nan = torch.ones((4, 8), device="cuda", dtype=torch.bfloat16)
    check_rc(lib.alien_h100_swiglu_fwd(gu_nan.data_ptr(), 0, y_nan.data_ptr(), 4, 8, 2, 0, 0), "reglu_nan_fwd")
    torch.cuda.synchronize()
    check(torch.isnan(y_nan).all().item(), "M4 ReGLU forward must propagate NaN gate")

    # Round-3 H3: SwiGLU g=-100, u=1e20, dy=1e20 has representable NON-ZERO y (~-3.72e-22) and dg (~-0.0368)!
    gu_tail = torch.empty((4, 16), device="cuda", dtype=torch.bfloat16)
    gu_tail[:, :8] = -100.0
    gu_tail[:, 8:] = 1.0e20
    dy_tail = torch.full((4, 8), 1.0e20, device="cuda", dtype=torch.bfloat16)
    dgu_tail = torch.empty_like(gu_tail)
    y_nan.fill_(float("nan")); dgu_tail.fill_(float("nan"))
    check_rc(lib.alien_h100_swiglu_fwd(gu_tail.data_ptr(), 0, y_nan.data_ptr(), 4, 8, 0, 0, 0), "swiglu_h3_fwd")
    check_rc(lib.alien_h100_swiglu_bwd(gu_tail.data_ptr(), 0, dy_tail.data_ptr(), dgu_tail.data_ptr(), 0, 0, 0, 4, 8, 0, 0, 0), "swiglu_h3_bwd")
    torch.cuda.synchronize()
    exp_y_sw = (-100.0 * math.exp(-100.0)) * 1.0e20
    exp_dg_sw = (-99.0 * math.exp(-100.0)) * 1.0e40
    got_y_sw = float(y_nan[0, 0].float().item())
    got_dg_sw = float(dgu_tail[0, 0].float().item())
    got_du_sw = float(dgu_tail[0, 8].float().item())
    check(abs(got_y_sw - exp_y_sw) / abs(exp_y_sw) < 0.05, f"Round-3 H3 SwiGLU g=-100 y failed: {got_y_sw} vs {exp_y_sw}")
    check(abs(got_dg_sw - exp_dg_sw) / abs(exp_dg_sw) < 0.05, f"Round-3 H3 SwiGLU g=-100 dg failed: {got_dg_sw} vs {exp_dg_sw}")
    check(abs(got_du_sw - exp_y_sw) / abs(exp_y_sw) < 0.05, f"Round-3 H3 SwiGLU g=-100 du failed: {got_du_sw} vs {exp_y_sw}")

    # Round-4 H3: (a) g=-208, u=dy=2^126 -> dg ~ -6.95e-13; (b) g=2.5, dy=BF16_MAX, u=0.25 -> finite ~9.32e37!
    gu_r4a = torch.empty((4, 16), device="cuda", dtype=torch.bfloat16)
    gu_r4a[:, :8] = -208.0; gu_r4a[:, 8:] = float(2.0 ** 126)
    dy_r4a = torch.full((4, 8), float(2.0 ** 126), device="cuda", dtype=torch.bfloat16)
    dgu_tail.fill_(float("nan"))
    check_rc(lib.alien_h100_swiglu_bwd(gu_r4a.data_ptr(), 0, dy_r4a.data_ptr(), dgu_tail.data_ptr(), 0, 0, 0, 4, 8, 0, 0, 0), "swiglu_r4_g208")
    torch.cuda.synchronize()
    exp_r4a = (-207.0 * math.exp(-208.0)) * (float(2.0 ** 126) ** 2)
    got_r4a = float(dgu_tail[0, 0].float().item())
    check(math.isfinite(got_r4a) and abs(got_r4a - exp_r4a) / abs(exp_r4a) < 0.05, f"Round-4 H3 SwiGLU g=-208 failed: {got_r4a} vs {exp_r4a}")

    bf16_max_s = float(torch.finfo(torch.bfloat16).max)
    gu_r4b = torch.empty((4, 16), device="cuda", dtype=torch.bfloat16)
    gu_r4b[:, :8] = 2.5; gu_r4b[:, 8:] = 0.25
    dy_r4b = torch.full((4, 8), bf16_max_s, device="cuda", dtype=torch.bfloat16)
    dgu_tail.fill_(float("nan"))
    check_rc(lib.alien_h100_swiglu_bwd(gu_r4b.data_ptr(), 0, dy_r4b.data_ptr(), dgu_tail.data_ptr(), 0, 0, 0, 4, 8, 0, 0, 0), "swiglu_r4_bf16max")
    torch.cuda.synchronize()
    s25 = 1.0 / (1.0 + math.exp(-2.5))
    exp_r4b = bf16_max_s * 0.25 * (s25 * (1.0 + 2.5 * (1.0 - s25)))
    got_r4b = float(dgu_tail[0, 0].float().item())
    check(math.isfinite(got_r4b) and abs(got_r4b - exp_r4b) / abs(exp_r4b) < 0.05, f"Round-4 H3 SwiGLU g=2.5 BF16_MAX failed: {got_r4b} vs {exp_r4b}")

    # Round-5/6 H3 isolated witnesses: (a) SwiGLU g=-14 (outside g<=-20!) dy=2^-133 u=2^50; (b) GEGLU g=-4.75 dy=2^-133 u=2^50!
    gu_r5 = torch.empty((4, 16), device="cuda", dtype=torch.bfloat16)
    gu_r5[:, :8] = -14.0; gu_r5[:, 8:] = float(2.0 ** 50)
    dy_r5 = torch.full((4, 8), float(2.0 ** -133), device="cuda", dtype=torch.bfloat16)
    dgu_tail.fill_(float("nan"))
    check_rc(lib.alien_h100_swiglu_bwd(gu_r5.data_ptr(), 0, dy_r5.data_ptr(), dgu_tail.data_ptr(), 0, 0, 0, 4, 8, 0, 0, 0), "swiglu_r6_tiny_dy")
    torch.cuda.synchronize()
    sm14 = math.exp(-14.0) / (1.0 + math.exp(-14.0))
    exp_sw14 = float(2.0 ** -133) * float(2.0 ** 50) * (sm14 * (1.0 - 14.0 * (1.0 - sm14)))
    got_sw14 = float(dgu_tail[0, 0].float().item())
    check(math.isfinite(got_sw14) and abs(got_sw14 - exp_sw14) / abs(exp_sw14) < 0.05, f"Round-6 H3 SwiGLU g=-14 dy=2^-133 failed: {got_sw14:.4e} vs {exp_sw14:.4e}")

    gu_ge = torch.empty((4, 16), device="cuda", dtype=torch.bfloat16)
    gu_ge[:, :8] = -4.75; gu_ge[:, 8:] = float(2.0 ** 50)
    dgu_tail.fill_(float("nan"))
    check_rc(lib.alien_h100_swiglu_bwd(gu_ge.data_ptr(), 0, dy_r5.data_ptr(), dgu_tail.data_ptr(), 0, 0, 0, 4, 8, 1, 0, 0), "geglu_r6_tiny_dy")
    torch.cuda.synchronize()
    ka, kb, gv = 0.7978845608028654, 0.044715, -4.75
    th_v = math.tanh(ka * gv * (1.0 + kb * gv * gv))
    dgelu_v = 0.5 * (1.0 + th_v) + 0.5 * gv * (1.0 - th_v * th_v) * (ka * (1.0 + 3.0 * kb * gv * gv))
    exp_ge = float(2.0 ** -133) * float(2.0 ** 50) * dgelu_v
    got_ge = float(dgu_tail[0, 0].float().item())
    check(math.isfinite(got_ge) and got_ge != 0.0 and abs(got_ge - exp_ge) / abs(exp_ge) < 0.15, f"Round-6 H3 GEGLU g=-4.75 dy=2^-133 failed: {got_ge:.4e} vs {exp_ge:.4e}")  # 1+tanh(-7.61) has ~10% FP32 cancellation; unguarded underflows to 0.0

    for act_id, aname in [(1, "geglu"), (2, "reglu")]:
        y_nan.fill_(float("nan")); dgu_tail.fill_(float("nan"))
        check_rc(lib.alien_h100_swiglu_fwd(gu_tail.data_ptr(), 0, y_nan.data_ptr(), 4, 8, act_id, 0, 0), f"{aname}_tail_fwd")
        check_rc(lib.alien_h100_swiglu_bwd(gu_tail.data_ptr(), 0, dy_tail.data_ptr(), dgu_tail.data_ptr(), 0, 0, 0, 4, 8, act_id, 0, 0), f"{aname}_tail_bwd")
        torch.cuda.synchronize()
        check(torch.isfinite(y_nan).all().item() and torch.isfinite(dgu_tail).all().item(), f"M4 {aname} negative-tail Inf*0 produced NaN/Inf")
        check(float(y_nan.float().abs().max().item()) == 0.0 and float(dgu_tail.float().abs().max().item()) == 0.0, f"M4 {aname} inactive tail must be 0.0")
    print("  [PASS] Suite 4 edge-case checks: M4 ReGLU NaN, Round-3 H3 SwiGLU g=-100 exact non-zero (~-0.0368), GEGLU/ReGLU tail", flush=True)

    cases = [
        ("swiglu_4096x2048_fwd",   4096,  2048, 0, 0, False),
        ("swiglu_4096x14336_fwd",  4096, 14336, 0, 0, False),
        ("swiglu_4096x14336_trn",  4096, 14336, 0, 0, True),
        ("swiglu_8192x14336_fwd",  8192, 14336, 0, 0, False),
        ("swiglu_8192x14336_trn",  8192, 14336, 0, 0, True),
        ("geglu_4096x14336_fwd",   4096, 14336, 1, 1, False),
        ("geglu_4096x14336_trn",   4096, 14336, 1, 1, True),
        ("reglu_4096x14336_trn",   4096, 14336, 2, 1, True),
    ]
    rows = []
    counts_cg = {"win": 0, "tie": 0, "loss": 0}
    counts_tc = {"win": 0, "tie": 0, "loss": 0}
    for name, M, H, act, hb, is_train in cases:
        torch.manual_seed(11)
        gu = torch.randn((M, 2 * H), device="cuda", dtype=torch.bfloat16) * 0.5
        bias = torch.randn((2 * H,), device="cuda", dtype=torch.bfloat16) * 0.1
        y = torch.empty((M, H), device="cuda", dtype=torch.bfloat16)
        dy = torch.randn((M, H), device="cuda", dtype=torch.bfloat16) * 0.5
        dgu = torch.empty_like(gu)
        dbias = torch.empty_like(bias)
        ws_elems = int(lib.alien_h100_swiglu_bwd_workspace_floats(M, H))
        dbp = torch.empty((ws_elems,), device="cuda", dtype=torch.float32)

        def fn_a():
            st = cur_stream()
            check_rc(lib.alien_h100_swiglu_fwd(gu.data_ptr(), bias.data_ptr() if hb else 0, y.data_ptr(), M, H, act, hb, st), f"{name}/fwd")
            if is_train:
                check_rc(lib.alien_h100_swiglu_bwd(
                    gu.data_ptr(), bias.data_ptr() if hb else 0, dy.data_ptr(), dgu.data_ptr(),
                    dbias.data_ptr() if hb else 0, dbp.data_ptr() if hb else 0, ws_elems if hb else 0,
                    M, H, act, hb, st), f"{name}/bwd")

        # Timing uses idiomatic native BF16 PyTorch (NO FP32 upcast copy overhead!)
        def pt_fwd_bf16(gu_in, b_in):
            return pt_glu_bf16_baseline(gu_in, b_in, act, hb)

        def pt_train_bf16(gu_in, b_in):
            x = gu_in.detach().requires_grad_(True)
            b = b_in.detach().requires_grad_(bool(hb))
            out = pt_glu_bf16_baseline(x, b, act, hb)
            grads = torch.autograd.grad(out, (x, b) if hb else (x,), dy)
            return (out,) + grads

        # Parity reference uses exact FP32 reference!
        def pt_train_ref(gu_in, b_in):
            x = gu_in.detach().requires_grad_(True)
            b = b_in.detach().requires_grad_(bool(hb))
            out = pt_glu_fp32_ref(x, b, act, hb)
            grads = torch.autograd.grad(out, (x, b) if hb else (x,), dy)
            return (out,) + grads

        fn_b = (lambda: pt_train_bf16(gu, bias)) if is_train else (lambda: pt_fwd_bf16(gu, bias))

        fn_a()
        torch.cuda.synchronize()
        if not is_train:
            ref_y = pt_glu_fp32_ref(gu, bias, act, hb)
            cs, mad, rel_l2 = check_parity(y, ref_y, name, min_cos=0.9999, max_rel_l2=0.01, max_abs=0.03)
            # Also parity-gate the timed native BF16 eager baseline against the FP32 reference!
            check_parity(pt_fwd_bf16(gu, bias), ref_y, f"{name}/pt_bf16_eager", min_cos=0.9995, max_rel_l2=0.015)
            cfn, fg, _ = try_compile_verified(
                pt_fwd_bf16,
                lambda f: (lambda o: (check_parity(o, ref_y, f"{name}/compile", min_cos=0.9995, max_rel_l2=0.015), o)[1])(f(gu, bias)),
                name,
            )
            fn_c = (lambda: cfn(gu, bias)) if cfn else None
        else:
            out_ref = pt_train_ref(gu, bias)
            c0, m0, r0 = check_parity(y, out_ref[0], f"{name}/fwd_y", min_cos=0.9999, max_rel_l2=0.01, max_abs=0.03)
            c1, m1, r1 = check_parity(dgu, out_ref[1], f"{name}/dgu", min_cos=0.9998, max_rel_l2=0.015, max_abs=0.04)
            cs, mad, rel_l2 = min(c0, c1), max(m0, m1), max(r0, r1)
            if hb:
                c2, m2, r2 = check_parity(dbias, out_ref[2], f"{name}/dbias", min_cos=0.9995, max_rel_l2=0.02)
                cs, mad, rel_l2 = min(cs, c2), max(mad, m2), max(rel_l2, r2)
            # Parity-gate EVERY output of timed native BF16 eager training callable!
            out_bf16 = pt_train_bf16(gu, bias)
            check_parity(out_bf16[0], out_ref[0], f"{name}/pt_bf16_y", min_cos=0.9995, max_rel_l2=0.015)
            check_parity(out_bf16[1], out_ref[1], f"{name}/pt_bf16_dgu", min_cos=0.999, max_rel_l2=0.02)
            if hb:
                check_parity(out_bf16[2], out_ref[2], f"{name}/pt_bf16_dbias", min_cos=0.999, max_rel_l2=0.025)
            cfn_fwd, fg, _ = try_compile_verified(
                pt_fwd_bf16,
                lambda f: (lambda o: (check_parity(o, out_ref[0], f"{name}/compile_fwd", min_cos=0.9995, max_rel_l2=0.015), o)[1])(f(gu, bias)),
                f"{name}_train",
            )
            if cfn_fwd is not None:
                def fn_c_train():
                    x_c = gu.detach().requires_grad_(True)
                    b_c = bias.detach().requires_grad_(bool(hb))
                    co = cfn_fwd(x_c, b_c)
                    grads = torch.autograd.grad(co, (x_c, b_c) if hb else (x_c,), dy)
                    return (co,) + grads
                oc = fn_c_train()
                torch.cuda.synchronize()
                check_parity(oc[0], out_ref[0], f"{name}/compile_train_y", min_cos=0.9995, max_rel_l2=0.015)
                check_parity(oc[1], out_ref[1], f"{name}/compile_train_dgu", min_cos=0.999, max_rel_l2=0.02)
                if hb:
                    check_parity(oc[2], out_ref[2], f"{name}/compile_train_dbias", min_cos=0.999, max_rel_l2=0.025)
                fn_c = fn_c_train
            else:
                fn_c = None

        t = bench_abba_pair(fn_a, fn_b, passes=10, include_eager=True)
        a_cg, p_cg = t["a_cg"]["median_us"], t["b_cg"]["median_us"]
        a_eg, p_eg = t["a_eg"]["median_us"], t["b_eg"]["median_us"]
        sp_cg = p_cg / a_cg
        sp_eg = p_eg / a_eg
        cls_cg = classify_outcome(sp_cg)
        counts_cg[cls_cg] += 1
        nbytes = M * H * 2 * (8 if is_train else 3)
        gbps = nbytes / (a_cg * 1e-6) / 1e9
        row = {
            "name": name, "M": M, "H": H, "act": ["swiglu", "geglu", "reglu"][act],
            "has_bias": bool(hb), "is_train": is_train,
            "baseline_dtype": "native_bf16",
            "alien_cg_us": a_cg, "alien_cg_p25_us": t["a_cg"]["p25_us"], "alien_cg_p75_us": t["a_cg"]["p75_us"], "alien_cg_iqr_us": t["a_cg"]["iqr_us"],
            "pt_cg_us": p_cg, "pt_cg_iqr_us": t["b_cg"]["iqr_us"],
            "speedup_vs_pt_cg": round(sp_cg, 3), "paired_speedup_vs_pt_cg": t["cg_paired_ratio"], "outcome_vs_pt_cg": cls_cg,
            "alien_eager_us": a_eg, "pt_eager_us": p_eg, "speedup_vs_pt_eager": round(sp_eg, 3),
            "eff_hbm_gbs": round(gbps, 1),
            "cos_sim": round(cs, 6), "max_abs_diff": round(mad, 5), "rel_l2_err": round(rel_l2, 6),
        }
        tc_str = ""
        if fn_c is not None:
            tc = bench_abba_pair(fn_a, fn_c, passes=10, include_eager=False)
            ac_cg, c_cg = tc["a_cg"]["median_us"], tc["b_cg"]["median_us"]
            sp_tc = c_cg / ac_cg
            cls_tc = classify_outcome(sp_tc)
            counts_tc[cls_tc] += 1
            row["alien_paired_compile_cg_us"] = ac_cg
            row["pt_compile_cg_us"] = c_cg
            row["pt_compile_fullgraph"] = bool(fg)
            row["speedup_vs_pt_compile_cg"] = round(sp_tc, 3)
            row["paired_speedup_vs_pt_compile_cg"] = tc["cg_paired_ratio"]
            row["outcome_vs_pt_compile_cg"] = cls_tc
            tc_str = f" | CompileCG={c_cg:6.2f}us ({sp_tc:.2f}x [{cls_tc}])"
        print(f"  {name:24s} cos={cs:.6f} rl2={rel_l2:.5f} | AlnCG={a_cg:6.2f}us PT_CG={p_cg:6.2f}us ({sp_cg:.2f}x [{cls_cg}]){tc_str} | {gbps:.0f} GB/s", flush=True)
        rows.append(row)

    doc = {
        "benchmark": "fused_swiglu_h100",
        "provenance": prov,
        "numerical_contract": "Timed against idiomatic native BF16 PyTorch (CUDA-graph-replayed eager + torch.compile Inductor fwd & fwd+bwd); parity gated against FP32 reference; overflow-safe sigmoid + asymptotic GEGLU/ReGLU tail guards.",
        "summary_vs_pt_cg": counts_cg,
        "summary_vs_pt_compile_cg": counts_tc,
        "rows": rows,
    }
    p = os.path.join(out_dir, "results_h100_fused_swiglu.json")
    with open(p, "w") as f:
        json.dump(doc, f, indent=2)
    print(f"Wrote {p} (CG={counts_cg}, CompileCG={counts_tc})", flush=True)


def run_suite_5_kv_quant_decode(lib, out_dir, prov):
    print("\n=== SUITE 5: kv_quant_decode (BF16 / INT8 / HW FP8-E4M3FN, randomized pages, pre-op eviction A-B-B-A) ===", flush=True)
    torch.manual_seed(77)
    D, page = 128, 16
    Q_ext = torch.randn((1, 8, D), device="cuda", dtype=torch.bfloat16) * 1.0e5
    K_ext = torch.randn((1, 2, 32, D), device="cuda", dtype=torch.bfloat16) * 1.0e-5
    V_ext = torch.randn((1, 2, 32, D), device="cuda", dtype=torch.bfloat16) * 1.0e-5
    kc_e = torch.empty((2, 2, page, D), device="cuda", dtype=torch.uint8)
    vc_e = torch.empty((2, 2, page, D), device="cuda", dtype=torch.uint8)
    ks_e = torch.empty((2, 2, page), device="cuda", dtype=torch.float32)
    vs_e = torch.empty((2, 2, page), device="cuda", dtype=torch.float32)
    sm_e = torch.arange(32, device="cuda", dtype=torch.int32)
    bt_id = torch.tensor([[0, 1]], device="cuda", dtype=torch.int32)
    cl_e = torch.tensor([32], device="cuda", dtype=torch.int32)
    O_e = torch.empty((1, 8, D), device="cuda", dtype=torch.bfloat16)
    po_e = torch.empty((1, 8, 2, D), device="cuda", dtype=torch.float32)
    pl_e = torch.empty((1, 8, 2, 2), device="cuda", dtype=torch.float32)
    kn_e = K_ext.permute(0, 2, 1, 3).reshape(32, 2, D).contiguous()
    vn_e = V_ext.permute(0, 2, 1, 3).reshape(32, 2, D).contiguous()
    for is_fp8, nm in [(0, "int8"), (1, "fp8")]:
        O_e.fill_(float("nan"))  # fresh sentinel per format so FP8 can never pass on INT8 output!
        check_rc(lib.alien_h100_kvq_write(kn_e.data_ptr(), vn_e.data_ptr(), kc_e.data_ptr(), vc_e.data_ptr(), ks_e.data_ptr(), vs_e.data_ptr(), sm_e.data_ptr(), 32, 2, page, 2, is_fp8, 0), f"ext_w_{nm}")
        check_rc(lib.alien_h100_kvq_decode(Q_ext.data_ptr(), kc_e.data_ptr(), vc_e.data_ptr(), ks_e.data_ptr(), vs_e.data_ptr(), bt_id.data_ptr(), cl_e.data_ptr(), O_e.data_ptr(), po_e.data_ptr(), pl_e.data_ptr(), 1, 8, 2, 2, 2, 2, 1.0 / math.sqrt(D), is_fp8, 0), f"ext_d_{nm}")
        torch.cuda.synchronize()
        ref_e = F.scaled_dot_product_attention(Q_ext.unsqueeze(2).float(), K_ext.float(), V_ext.float(), enable_gqa=True, scale=1.0 / math.sqrt(D)).squeeze(2)
        check_parity(O_e, ref_e, f"kvq_extreme_{nm}", min_cos=0.99, max_rel_l2=0.12)

    # H2 invalid physical page masking + corrupt context_lens NaN fail-loud + Q NaN propagation
    kn_one = torch.zeros((16, 2, D), device="cuda", dtype=torch.bfloat16)
    vn_one = torch.ones((16, 2, D), device="cuda", dtype=torch.bfloat16)
    check_rc(lib.alien_h100_kvq_write(kn_one.data_ptr(), vn_one.data_ptr(), kc_e.data_ptr(), vc_e.data_ptr(), ks_e.data_ptr(), vs_e.data_ptr(), sm_e[:16].data_ptr(), 16, 2, page, 2, 0, 0), "kvq_h2_w")
    Q_zero = torch.zeros((1, 8, D), device="cuda", dtype=torch.bfloat16)
    bt_bad = torch.tensor([[0, -1]], device="cuda", dtype=torch.int32)
    O_e.fill_(float("nan"))
    check_rc(lib.alien_h100_kvq_decode(Q_zero.data_ptr(), kc_e.data_ptr(), vc_e.data_ptr(), ks_e.data_ptr(), vs_e.data_ptr(), bt_bad.data_ptr(), cl_e.data_ptr(), O_e.data_ptr(), po_e.data_ptr(), pl_e.data_ptr(), 1, 8, 2, 2, 2, 2, 1.0, 0, 0), "kvq_h2_invpage")
    torch.cuda.synchronize()
    check(abs(float(O_e[0, 0, 0].float().item()) - 1.0) < 0.02, f"kvq H2 invalid page mask failed: got {O_e[0, 0, 0].float().item()}")

    for cl_bad_val in (-1, 64):
        O_e.fill_(1.2345)  # non-NaN sentinel so stale NaNs can never pass!
        cl_bad = torch.tensor([cl_bad_val], device="cuda", dtype=torch.int32)
        check_rc(lib.alien_h100_kvq_decode(Q_zero.data_ptr(), kc_e.data_ptr(), vc_e.data_ptr(), ks_e.data_ptr(), vs_e.data_ptr(), bt_id.data_ptr(), cl_bad.data_ptr(), O_e.data_ptr(), po_e.data_ptr(), pl_e.data_ptr(), 1, 8, 2, 2, 2, 2, 1.0, 0, 0), f"kvq_cl_{cl_bad_val}")
        torch.cuda.synchronize()
        check(torch.isnan(O_e).all().item(), f"kvq corrupt context_lens={cl_bad_val} must fail loud with NaN")

    O_e.fill_(1.2345)  # non-NaN sentinel!
    Q_nan = torch.full((1, 8, D), float("nan"), device="cuda", dtype=torch.bfloat16)
    check_rc(lib.alien_h100_kvq_decode(Q_nan.data_ptr(), kc_e.data_ptr(), vc_e.data_ptr(), ks_e.data_ptr(), vs_e.data_ptr(), bt_id.data_ptr(), cl_e.data_ptr(), O_e.data_ptr(), po_e.data_ptr(), pl_e.data_ptr(), 1, 8, 2, 2, 2, 2, 1.0, 1, 0), "kvq_q_nan")
    torch.cuda.synchronize()
    check(torch.isnan(O_e).all().item(), "kvq NaN Q input must propagate NaN")

    # Round-6/7 H2 quantized decode overflow & cancellation guards:
    # (a) Q=[2^126, 2^-126], K_q=[4, 0], ks=1, scale=2^-126 -> logit=4.0 (MMA overflow -> banded FP64 recompute)
    # (b) Q=[2^66, 2^-126],  K_q=[1, 0], ks=2^62, scale=2^-126 -> logit=4.0 (ab*ks overflow -> widened FP64 combine)
    # (c) Q=[2^126, 2^-126, 2^126], K_q=[4, 1, -4], ks=2^70, scale=2^56 -> exact logit=1.0 (banded FP64 cancellation!)
    kc_r6 = torch.zeros((1, 2, page, D), device="cuda", dtype=torch.int8)
    vc_r6 = torch.zeros((1, 2, page, D), device="cuda", dtype=torch.int8)
    ks_r6 = torch.ones((1, 2, page), device="cuda", dtype=torch.float32)
    vs_r6 = torch.ones((1, 2, page), device="cuda", dtype=torch.float32)
    vc_r6[0, :, 0, :] = 1  # token 0 has V=1, token 1 has V=0
    cl_2 = torch.tensor([2], device="cuda", dtype=torch.int32)
    bt_0 = torch.tensor([[0]], device="cuda", dtype=torch.int32)
    exp_l4 = 1.0 / (1.0 + math.exp(-4.0))
    exp_l1 = 1.0 / (1.0 + math.exp(-1.0))

    Q_r6a = torch.zeros((1, 8, D), device="cuda", dtype=torch.bfloat16)
    Q_r6a[0, :, 0] = float(2.0 ** 126); Q_r6a[0, :, 1] = float(2.0 ** -126)
    kc_r6[0, :, 0, 0] = 4; ks_r6[0, :, 0] = 1.0
    O_e.fill_(float("nan")); pl_e.fill_(float("nan"))
    check_rc(lib.alien_h100_kvq_decode(Q_r6a.data_ptr(), kc_r6.data_ptr(), vc_r6.data_ptr(), ks_r6.data_ptr(), vs_r6.data_ptr(), bt_0.data_ptr(), cl_2.data_ptr(), O_e.data_ptr(), po_e.data_ptr(), pl_e.data_ptr(), 1, 8, 2, 1, 1, 1, float(2.0 ** -126), 0, 0), "kvq_r6_mma_ovf")
    torch.cuda.synchronize()
    check(float(pl_e[0, 0, 0, 0].item()) == 4.0 and abs(float(O_e[0, 0, 0].float().item()) - exp_l4) < 0.01, f"Round-6 H2 kvq Q=2^126*4 failed: m={pl_e[0,0,0,0].item()}, o={O_e[0,0,0].float().item()}")

    Q_r6b = torch.zeros((1, 8, D), device="cuda", dtype=torch.bfloat16)
    Q_r6b[0, :, 0] = float(2.0 ** 66); Q_r6b[0, :, 1] = float(2.0 ** -126)
    kc_r6[0, :, 0, 0] = 1; ks_r6[0, :, 0] = float(2.0 ** 62)
    O_e.fill_(float("nan")); pl_e.fill_(float("nan"))
    check_rc(lib.alien_h100_kvq_decode(Q_r6b.data_ptr(), kc_r6.data_ptr(), vc_r6.data_ptr(), ks_r6.data_ptr(), vs_r6.data_ptr(), bt_0.data_ptr(), cl_2.data_ptr(), O_e.data_ptr(), po_e.data_ptr(), pl_e.data_ptr(), 1, 8, 2, 1, 1, 1, float(2.0 ** -126), 0, 0), "kvq_r6_ks_ovf")
    torch.cuda.synchronize()
    check(float(pl_e[0, 0, 0, 0].item()) == 4.0 and abs(float(O_e[0, 0, 0].float().item()) - exp_l4) < 0.01, f"Round-6 H2 kvq ab*ks overflow failed: m={pl_e[0,0,0,0].item()}, o={O_e[0,0,0].float().item()}")

    Q_r7c = torch.zeros((1, 8, D), device="cuda", dtype=torch.bfloat16)
    Q_r7c[0, :, 0] = float(2.0 ** 126); Q_r7c[0, :, 1] = float(2.0 ** -126); Q_r7c[0, :, 2] = float(2.0 ** 126)
    kc_r6[0, :, 0, 0] = 4; kc_r6[0, :, 0, 1] = 1; kc_r6[0, :, 0, 2] = -4
    ks_r6[0, :, 0] = float(2.0 ** 70)
    O_e.fill_(float("nan")); pl_e.fill_(float("nan"))
    check_rc(lib.alien_h100_kvq_decode(Q_r7c.data_ptr(), kc_r6.data_ptr(), vc_r6.data_ptr(), ks_r6.data_ptr(), vs_r6.data_ptr(), bt_0.data_ptr(), cl_2.data_ptr(), O_e.data_ptr(), po_e.data_ptr(), pl_e.data_ptr(), 1, 8, 2, 1, 1, 1, float(2.0 ** 56), 0, 0), "kvq_r7_cancel")
    torch.cuda.synchronize()
    check(float(pl_e[0, 0, 0, 0].item()) == 1.0 and abs(float(O_e[0, 0, 0].float().item()) - exp_l1) < 0.01, f"Round-7 H2 kvq cancellation failed: m={pl_e[0,0,0,0].item()}, o={O_e[0,0,0].float().item()}")

    # Round-8 double-rounding-free Round-To-Odd witness for INT8: Q=[2^-66, 2^-90, 2^-120], K0=[1,1,1], K1=[1,0,0], ks=1, scale=2^90 -> 16777218 vs 16777216!
    Q_r8dr = torch.zeros((1, 8, D), device="cuda", dtype=torch.bfloat16)
    Q_r8dr[0, :, 0] = float(2.0 ** -66); Q_r8dr[0, :, 1] = float(2.0 ** -90); Q_r8dr[0, :, 2] = float(2.0 ** -120)
    kc_r6.zero_(); ks_r6.fill_(1.0)
    kc_r6[0, :, 0, 0] = 1; kc_r6[0, :, 0, 1] = 1; kc_r6[0, :, 0, 2] = 1; kc_r6[0, :, 1, 0] = 1
    O_e.fill_(float("nan")); pl_e.fill_(float("nan"))
    check_rc(lib.alien_h100_kvq_decode(Q_r8dr.data_ptr(), kc_r6.data_ptr(), vc_r6.data_ptr(), ks_r6.data_ptr(), vs_r6.data_ptr(), bt_0.data_ptr(), cl_2.data_ptr(), O_e.data_ptr(), po_e.data_ptr(), pl_e.data_ptr(), 1, 8, 2, 1, 1, 1, float(2.0 ** 90), 0, 0), "kvq_r8_rto_dr")
    torch.cuda.synchronize()
    exp_l2 = 1.0 / (1.0 + math.exp(-2.0))
    check(float(pl_e[0, 0, 0, 0].item()) == 16777218.0 and abs(float(O_e[0, 0, 0].float().item()) - exp_l2) < 0.01, f"Round-8 kvq RTO double-rounding failed: m={pl_e[0,0,0,0].item()}, o={O_e[0,0,0].float().item()} vs {exp_l2:.4f}")

    # Round-9 non-power-of-two exact midpoint witness for INT8: scale=0x1.c5p+67, ks=2^-32, exact logit0=30628239 - 3*2^-90 -> 30628238 (O~0.5)!
    ce_r9 = [(132, 17), (224, 5), (217, -7), (217, -22), (217, -37), (217, -52), (217, -67), (217, -82)]
    Q_r9q = torch.zeros((1, 8, D), device="cuda", dtype=torch.bfloat16)
    kc_r6.zero_(); ks_r6.fill_(float(2.0 ** -32))
    for ii, (cc, ee) in enumerate(ce_r9):
        Q_r9q[0, :, ii] = math.ldexp(float(cc), ee - 35)
        kc_r6[0, :, 0, ii] = 1
        if ii != 3:
            kc_r6[0, :, 1, ii] = 1
    O_e.fill_(float("nan")); pl_e.fill_(float("nan"))
    check_rc(lib.alien_h100_kvq_decode(Q_r9q.data_ptr(), kc_r6.data_ptr(), vc_r6.data_ptr(), ks_r6.data_ptr(), vs_r6.data_ptr(), bt_0.data_ptr(), cl_2.data_ptr(), O_e.data_ptr(), po_e.data_ptr(), pl_e.data_ptr(), 1, 8, 2, 1, 1, 1, float.fromhex("0x1.c5p+67"), 0, 0), "kvq_r9_nonpow2")
    torch.cuda.synchronize()
    check(float(pl_e[0, 0, 0, 0].item()) == 30628238.0 and abs(float(O_e[0, 0, 0].float().item()) - 0.5) < 0.01, f"Round-9 kvq non-pow2 midpoint failed: m={pl_e[0,0,0,0].item()}, o={O_e[0,0,0].float().item()}")
    print("  [PASS] Suite 5 edge-case checks: |Q|=1e5/V=1e-5, H2 invalid page mask, corrupt context_lens NaN, NaN Q, Round-9 exact midpoint", flush=True)

    shapes = [
        ("B1_T2048",  1, 32, 8,  2048),
        ("B1_T4096",  1, 32, 8,  4096),
        ("B1_T8192",  1, 32, 8,  8192),
        ("B1_T16384", 1, 32, 8, 16384),
        ("B1_T32768", 1, 32, 8, 32768),
        ("B4_T4096",  4, 32, 8,  4096),
        ("B4_T8192",  4, 32, 8,  8192),
        ("B8_T4096",  8, 32, 8,  4096),
        ("B8_T8192",  8, 32, 8,  8192),
    ]
    rows = []
    counts = {k: {"win": 0, "tie": 0, "loss": 0} for k in ("bf16", "int8", "fp8")}
    for cell, B, Hq, Hkv, Tkv in shapes:
        torch.manual_seed(2026)
        scale = 1.0 / math.sqrt(D)
        max_blocks = Tkv // page
        num_pages = B * max_blocks
        Q = torch.randn((B, Hq, D), device="cuda", dtype=torch.bfloat16) * 0.5
        K = torch.randn((B, Hkv, Tkv, D), device="cuda", dtype=torch.bfloat16) * 0.5
        V = torch.randn((B, Hkv, Tkv, D), device="cuda", dtype=torch.bfloat16) * 0.5
        O = torch.empty((B, Hq, D), device="cuda", dtype=torch.bfloat16)
        S = pick_flash_splits(B, Hkv, Tkv, page)
        part_o = torch.empty((B, Hq, S, D), device="cuda", dtype=torch.float32)
        part_lse = torch.empty((B, Hq, S, 2), device="cuda", dtype=torch.float32)

        perm = torch.randperm(num_pages, device="cuda", dtype=torch.int32)
        bt = perm.view(B, max_blocks).contiguous()
        cl = torch.full((B,), Tkv, device="cuda", dtype=torch.int32)
        slots = (bt.unsqueeze(-1) * page + torch.arange(page, device="cuda", dtype=torch.int32).view(1, 1, page)).reshape(-1).contiguous()

        K_p = torch.empty((num_pages, Hkv, page, D), device="cuda", dtype=torch.bfloat16)
        V_p = torch.empty((num_pages, Hkv, page, D), device="cuda", dtype=torch.bfloat16)
        K_p[perm.long()] = K.view(B, Hkv, max_blocks, page, D).permute(0, 2, 1, 3, 4).reshape(num_pages, Hkv, page, D)
        V_p[perm.long()] = V.view(B, Hkv, max_blocks, page, D).permute(0, 2, 1, 3, 4).reshape(num_pages, Hkv, page, D)

        k_new = K.permute(0, 2, 1, 3).reshape(B * Tkv, Hkv, D).contiguous()
        v_new = V.permute(0, 2, 1, 3).reshape(B * Tkv, Hkv, D).contiguous()
        kc_i8 = torch.empty((num_pages, Hkv, page, D), device="cuda", dtype=torch.uint8)
        vc_i8 = torch.empty((num_pages, Hkv, page, D), device="cuda", dtype=torch.uint8)
        ks_i8 = torch.empty((num_pages, Hkv, page), device="cuda", dtype=torch.float32)
        vs_i8 = torch.empty((num_pages, Hkv, page), device="cuda", dtype=torch.float32)
        check_rc(lib.alien_h100_kvq_write(k_new.data_ptr(), v_new.data_ptr(), kc_i8.data_ptr(), vc_i8.data_ptr(), ks_i8.data_ptr(), vs_i8.data_ptr(), slots.data_ptr(), B * Tkv, Hkv, page, num_pages, 0, 0), f"{cell}/w_i8")

        kc_fp8 = torch.empty_like(kc_i8)
        vc_fp8 = torch.empty_like(vc_i8)
        ks_fp8 = torch.empty_like(ks_i8)
        vs_fp8 = torch.empty_like(vs_i8)
        check_rc(lib.alien_h100_kvq_write(k_new.data_ptr(), v_new.data_ptr(), kc_fp8.data_ptr(), vc_fp8.data_ptr(), ks_fp8.data_ptr(), vs_fp8.data_ptr(), slots.data_ptr(), B * Tkv, Hkv, page, num_pages, 1, 0), f"{cell}/w_fp8")
        torch.cuda.synchronize()

        Q_pt = Q.unsqueeze(2)
        def fn_pt():
            return F.scaled_dot_product_attention(Q_pt, K, V, enable_gqa=True, scale=scale)
        ref = fn_pt().squeeze(2)
        torch.cuda.synchronize()

        def fn_bf16():
            check_rc(lib.alien_h100_flash_decode(Q.data_ptr(), K_p.data_ptr(), V_p.data_ptr(), bt.data_ptr(), O.data_ptr(), part_o.data_ptr(), part_lse.data_ptr(), B, Hq, Hkv, Tkv, S, page, max_blocks, num_pages, scale, 0, 1, cur_stream()), f"{cell}/bf16")

        def fn_i8():
            check_rc(lib.alien_h100_kvq_decode(Q.data_ptr(), kc_i8.data_ptr(), vc_i8.data_ptr(), ks_i8.data_ptr(), vs_i8.data_ptr(), bt.data_ptr(), cl.data_ptr(), O.data_ptr(), part_o.data_ptr(), part_lse.data_ptr(), B, Hq, Hkv, max_blocks, num_pages, S, scale, 0, cur_stream()), f"{cell}/i8")

        def fn_fp8():
            check_rc(lib.alien_h100_kvq_decode(Q.data_ptr(), kc_fp8.data_ptr(), vc_fp8.data_ptr(), ks_fp8.data_ptr(), vs_fp8.data_ptr(), bt.data_ptr(), cl.data_ptr(), O.data_ptr(), part_o.data_ptr(), part_lse.data_ptr(), B, Hq, Hkv, max_blocks, num_pages, S, scale, 1, cur_stream()), f"{cell}/fp8")

        O.fill_(float("nan")); fn_bf16(); torch.cuda.synchronize()
        cs_bf, mad_bf, rl_bf = check_parity(O, ref, f"{cell}/bf16", min_cos=0.9995, max_rel_l2=0.02, max_abs=0.05)
        O.fill_(float("nan")); fn_i8(); torch.cuda.synchronize()
        cs_i8, mad_i8, rl_i8 = check_parity(O, ref, f"{cell}/int8", min_cos=0.999, max_rel_l2=0.05)
        O.fill_(float("nan")); fn_fp8(); torch.cuda.synchronize()
        cs_fp8, mad_fp8, rl_fp8 = check_parity(O, ref, f"{cell}/fp8", min_cos=0.998, max_rel_l2=0.07)

        t_bf = bench_abba_pair(fn_bf16, fn_pt, passes=10, include_eager=True)
        t_i8 = bench_abba_pair(fn_i8, fn_pt, passes=10, include_eager=True)
        t_f8 = bench_abba_pair(fn_fp8, fn_pt, passes=10, include_eager=True)

        sp_bf = t_bf["b_cg"]["median_us"] / t_bf["a_cg"]["median_us"]
        sp_i8 = t_i8["b_cg"]["median_us"] / t_i8["a_cg"]["median_us"]
        sp_f8 = t_f8["b_cg"]["median_us"] / t_f8["a_cg"]["median_us"]
        o_bf, o_i8, o_f8 = classify_outcome(sp_bf), classify_outcome(sp_i8), classify_outcome(sp_f8)
        counts["bf16"][o_bf] += 1
        counts["int8"][o_i8] += 1
        counts["fp8"][o_f8] += 1

        kv_bytes_bf = 2 * B * Hkv * Tkv * D * 2
        kv_bytes_q8 = 2 * B * Hkv * Tkv * (D + 4)
        print(
            f"  {cell:10s} S={S:3d} | BF16={t_bf['a_cg']['median_us']:6.2f}us vs PT={t_bf['b_cg']['median_us']:6.2f}us ({sp_bf:.2f}x [{o_bf}])"
            f" | INT8={t_i8['a_cg']['median_us']:6.2f}us vs PT_BF16={t_i8['b_cg']['median_us']:6.2f}us ({sp_i8:.2f}x [{o_i8}], cos={cs_i8:.5f})"
            f" | FP8={t_f8['a_cg']['median_us']:6.2f}us vs PT_BF16={t_f8['b_cg']['median_us']:6.2f}us ({sp_f8:.2f}x [{o_f8}], cos={cs_fp8:.5f})",
            flush=True,
        )
        rows.append({
            "cell": cell, "B": B, "Hq": Hq, "Hkv": Hkv, "Tkv": Tkv, "D": D, "splits": S,
            "block_table": "randomized_permutation_page16",
            "baseline_note": "Paired PyTorch dense BF16 SDPA (cross-format reference; INT8/FP8 read ~0.515x KV bytes vs BF16 dense SDPA).",
            "bf16_paged_cg_us": t_bf["a_cg"]["median_us"], "bf16_paged_cg_iqr_us": t_bf["a_cg"]["iqr_us"],
            "bf16_paired_pt_sdpa_cg_us": t_bf["b_cg"]["median_us"], "speedup_bf16_vs_pt_cg": round(sp_bf, 3),
            "paired_speedup_bf16_vs_pt_cg": t_bf["cg_paired_ratio"], "outcome_bf16_vs_pt_cg": o_bf,
            "bf16_eff_hbm_gbs": round(kv_bytes_bf / (t_bf["a_cg"]["median_us"] * 1e-6) / 1e9, 1),
            "bf16_cos": round(cs_bf, 6), "bf16_max_abs_diff": round(mad_bf, 5),
            "int8_paged_cg_us": t_i8["a_cg"]["median_us"], "int8_paged_cg_iqr_us": t_i8["a_cg"]["iqr_us"],
            "int8_paired_pt_bf16_sdpa_cg_us": t_i8["b_cg"]["median_us"], "speedup_int8_vs_pt_bf16_cg": round(sp_i8, 3),
            "paired_speedup_int8_vs_pt_bf16_cg": t_i8["cg_paired_ratio"], "outcome_int8_vs_pt_bf16_cg": o_i8,
            "int8_eff_hbm_gbs": round(kv_bytes_q8 / (t_i8["a_cg"]["median_us"] * 1e-6) / 1e9, 1),
            "int8_cos": round(cs_i8, 6), "int8_rel_l2": round(rl_i8, 6),
            "fp8_paged_cg_us": t_f8["a_cg"]["median_us"], "fp8_paged_cg_iqr_us": t_f8["a_cg"]["iqr_us"],
            "fp8_paired_pt_bf16_sdpa_cg_us": t_f8["b_cg"]["median_us"], "speedup_fp8_vs_pt_bf16_cg": round(sp_f8, 3),
            "paired_speedup_fp8_vs_pt_bf16_cg": t_f8["cg_paired_ratio"], "outcome_fp8_vs_pt_bf16_cg": o_f8,
            "fp8_eff_hbm_gbs": round(kv_bytes_q8 / (t_f8["a_cg"]["median_us"] * 1e-6) / 1e9, 1),
            "fp8_cos": round(cs_fp8, 6), "fp8_rel_l2": round(rl_fp8, 6),
            "kv_cache_compression_ratio": round(kv_bytes_bf / kv_bytes_q8, 3),
        })

    doc = {
        "benchmark": "kv_quant_decode_h100",
        "provenance": prov,
        "summary_vs_paired_pt_bf16_cg": counts,
        "rows": rows,
    }
    p = os.path.join(out_dir, "results_h100_kv_quant_decode.json")
    with open(p, "w") as f:
        json.dump(doc, f, indent=2)
    print(f"Wrote {p} ({counts})", flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--lib", required=True)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--git-sha", required=True)
    ap.add_argument("--dirty-tree", type=int, default=0)
    ap.add_argument("--source-sha256", default="unknown")
    ap.add_argument("--build-flags", default="-O3 -std=c++17 -arch=sm_90a -lineinfo")
    ap.add_argument("--nvcc-version", default="unknown")
    ap.add_argument("--suites", default="1,2,3,4,5")
    args = ap.parse_args()

    raw_parts = args.suites.split(",")
    req = [s.strip() for s in raw_parts]
    check(len(req) > 0 and all(s in VALID_SUITES for s in req) and len(req) == len(set(req)),
          f"Invalid --suites selection: {args.suites!r} (expected unique comma-separated subset of 1,2,3,4,5 with no empty entries)")
    suites = set(req)

    os.makedirs(args.out_dir, exist_ok=True)
    props = torch.cuda.get_device_properties(0)
    check(props.major == 9 and props.minor == 0,
          f"H100 sm_90a benchmark requires compute capability 9.0, got {props.major}.{props.minor} ({props.name})")
    print(f"GPU: {props.name} (sm_{props.major}{props.minor}, {props.multi_processor_count} SMs, {props.total_memory // (1024**3)} GiB)", flush=True)

    compile_ok = False
    x_p = torch.randn((32,), device="cuda", dtype=torch.bfloat16)
    probe_y = None
    try:
        f_p = torch.compile(lambda a: a * 2.0, fullgraph=True)
        y_tmp = f_p(x_p)
        torch.cuda.synchronize()
        probe_y = y_tmp  # assigned ONLY after synchronize() succeeds!
    except Exception as ex:
        print(f"[info] torch.compile probe unavailable ({type(ex).__name__}: {str(ex)[:90]})", flush=True)
    if probe_y is not None:
        # Parity check runs OUTSIDE try/except so any VERIFICATION_FAILED always aborts fail-closed!
        check_parity(probe_y, x_p * 2.0, "compile_probe", min_cos=0.9999, max_rel_l2=1e-4)
        compile_ok = True

    prov = make_provenance(args, args.lib, props, compile_ok)
    lib = load_lib(args.lib)
    ran = []
    if "1" in suites:
        run_suite_1_flash_decode(lib, args.out_dir, prov); ran.append("1")
    if "2" in suites:
        run_suite_2_fp8_quant_wgmma(lib, args.out_dir, prov); ran.append("2")
    if "3" in suites:
        run_suite_3_fused_qkv_rope(lib, args.out_dir, prov); ran.append("3")
    if "4" in suites:
        run_suite_4_fused_swiglu(lib, args.out_dir, prov); ran.append("4")
    if "5" in suites:
        run_suite_5_kv_quant_decode(lib, args.out_dir, prov); ran.append("5")
    check(set(ran) == suites, f"Suite execution mismatch: requested={suites}, ran={ran}")
    print(f"\nALL REQUESTED H100 BATCH-1 SUITES ({','.join(ran)}) COMPLETED CLEANLY!", flush=True)


if __name__ == "__main__":
    main()
