#!/usr/bin/env python3
"""bench/ml/msl/bench_msl_2xh100_sm90a_oss.py -- MSL-14 2x H100 NV18 (sm_90a) Benchmark & Parity Harness.

Runs apples-to-apples 3-trial median benchmarks on 2x NVIDIA H100 80GB HBM3 NV18 (sm_90a):
  Suite 1: Hopper sm_90a kernel roofline (FA3 BF16/FP8 D=128, cuBLASLt BF16/FP8,
           SM90a Persistent Grouped GEMM BF16/FP8, fused RMSNorm/SwiGLU/GEMV) on random inputs.
  Suite 2: 2x H100 NV18 TP=2 Full 80-Layer Llama-3.3-70B Serving (BF16 & FP8 + torch.compile
           + CUDAGraph + NCCL NV18) + exact matched-weight 2-layer parity vs Alien-ML.
  Suite 3: 2x H100 NV18 Full 32-Layer Llama-3.1-8B Training (FSDP2/ZeRO-3 + torch.compile
           + fused AdamW + NCCL NV18, S=2048 & S=4096, BF16 & FP8) + 2-layer fwd/grad parity.

Merges Alien-ML's .aln JSON output and writes a self-verifying results JSON with programmatic
script SHA-256 hashes, DIST_PG_INFO provenance, exact PyTorch/Triton/CUDA/NCCL versions,
3-trial medians, achieved TFLOP/s & HBM3 TB/s, and active_handles == 0 checks.
"""

from __future__ import annotations

import argparse
import ctypes
import gc
import hashlib
import json
import math
import os
import statistics
import subprocess
import tempfile
import time
from contextlib import ExitStack
from pathlib import Path
from typing import Any, Dict, List

import torch
import torch.distributed as dist
import torch.multiprocessing as mp
from torch.nn import functional as F
import triton

WORLD = 2


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def med3(xs: List[float]) -> float:
    return float(statistics.median(xs))


def configure_torch() -> None:
    torch.set_num_threads(1)
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.backends.cuda.matmul.allow_bf16_reduced_precision_reduction = False


def det_rand(numel: int, seed: int, scale: float, dtype: torch.dtype, dev: torch.device) -> torch.Tensor:
    """Bit-exact match for Alien FILL_RAND (two-stage seed-mixed fmix32 -> uniform [-scale, scale]), chunked for low peak VRAM."""
    out = torch.empty(numel, device=dev, dtype=dtype)
    chunk = 16_777_216
    s32 = seed & 0xFFFFFFFF
    s1 = (s32 * 0x9E3779B9) & 0xFFFFFFFF
    s2 = (s32 * 0xC2B2AE35) & 0xFFFFFFFF
    fac = 4.656612873077393e-10 * scale
    for off in range(0, numel, chunk):
        end = min(off + chunk, numel)
        i = torch.arange(off, end, device=dev, dtype=torch.int64)
        x = (((i + s1) & 0xFFFFFFFF) * 0x9E3779B1) & 0xFFFFFFFF
        x = ((x ^ (x >> 16)) * 0x85EBCA6B) & 0xFFFFFFFF
        x = (((x ^ (x >> 13)) ^ s2) * 0xC2B2AE35) & 0xFFFFFFFF
        x = (x ^ (x >> 16)) & 0xFFFFFFFF
        s = torch.where(x >= 0x80000000, x - 0x100000000, x).to(torch.float32) * fac
        if dtype == torch.float8_e4m3fn:
            out[off:end] = s.to(torch.bfloat16).to(torch.float8_e4m3fn)
        else:
            out[off:end] = s.to(dtype)
    return out


def strided_sample(t: torch.Tensor, k: int = 512) -> torch.Tensor:
    """Samples k evenly strided elements across the entire flattened tensor [0..n-1]."""
    flat = t.reshape(-1)
    n = flat.numel()
    m = min(n, k)
    idx = torch.tensor([(i * n) // m for i in range(m)], device=flat.device, dtype=torch.long)
    return flat.index_select(0, idx).float().cpu()


def parse_alien_nccl_version(pg_info: str) -> str:
    for tok in pg_info.split():
        if tok.startswith("nccl_version="):
            try:
                v = int(tok.split("=", 1)[1])
                if v >= 10000:
                    return f"{v // 10000}.{(v % 10000) // 100}.{v % 100}"
                return f"{v // 1000}.{(v % 1000) // 100}.{v % 100}"
            except ValueError:
                return tok.split("=", 1)[1]
    return "unknown"


def bench_cg_pt_3x(fn, warmup: int = 8, iters: int = 30) -> List[float]:
    s = torch.cuda.Stream()
    with torch.cuda.stream(s):
        for _ in range(warmup):
            fn()
    s.synchronize()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g, stream=s):
        fn()
    for _ in range(5):
        g.replay()
    torch.cuda.synchronize()
    reps = []
    for _ in range(3):
        t0, t1 = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
        t0.record()
        for _ in range(iters):
            g.replay()
        t1.record()
        torch.cuda.synchronize()
        reps.append(round(t0.elapsed_time(t1) / iters, 4))
    del g
    return reps


# ---------------------------------------------------------------------------
# Suite 1: 1x H100 sm_90a Kernel Roofline (realistic random inputs, 3 trials)
# ---------------------------------------------------------------------------


def _wgmma_images(repo_root: str) -> dict:
    """Compile once per suite, before CUDA graph capture. BF16 attention uses the runtime RPC."""
    root = Path(repo_root).resolve()
    images = {}
    with tempfile.TemporaryDirectory(dir=root / "build", prefix="msl-wgmma-") as tmp:
        cli = Path(tmp) / "wgmma-ptx"
        # Hosted Alien programs export xa-cli-main as their argv entry automatically.
        subprocess.run([
            "build/alien", "--lib-dir", "lib", "--file", "ext/ml/kernels/wgmma_cli.aln",
            "-O1", "--out-elf", cli,
        ], cwd=root, check=True)
        for dt, dim in [("e4m3", 128), ("bf16", 0), ("e4m3", 0)]:
            data = subprocess.check_output([cli, "sm_90a", dt, "bf16", str(dim)], cwd=root)
            name, smem, ptx = data.split(b"\n", 2)
            if not name or not smem.isdigit() or not 0 < int(smem) <= 227 * 1024 or not ptx.strip():
                raise ValueError(f"Invalid WGMMA CLI output for {dt}, dim={dim}")
            images[dt, dim] = name, int(smem), ptx
    return images


def _cuda_check(rc: int, operation: str) -> None:
    if rc:
        raise RuntimeError(f"{operation} failed: CUDA error {rc}")


def _load_wgmma(cu, cleanup: ExitStack, image):
    """Load once and keep the module alive through the last graph replay."""
    name, smem, ptx = image
    module, fn = ctypes.c_void_p(), ctypes.c_void_p()
    _cuda_check(cu.cuModuleLoadData(ctypes.byref(module), ptx), f"cuModuleLoadData({name!r})")
    cleanup.callback(cu.cuModuleUnload, module)
    _cuda_check(cu.cuModuleGetFunction(ctypes.byref(fn), module, name), f"cuModuleGetFunction({name!r})")
    if smem > 49152:
        # CU_FUNC_ATTRIBUTE_MAX_DYNAMIC_SHARED_SIZE_BYTES
        _cuda_check(cu.cuFuncSetAttribute(fn, 8, smem), f"cuFuncSetAttribute({name!r})")

    def launch(gx, gy, stream, args):
        ptrs = (ctypes.c_void_p * len(args))(*(ctypes.addressof(arg) for arg in args))
        _cuda_check(cu.cuLaunchKernel(fn, gx, gy, 1, 384, 1, 1, smem, ctypes.c_void_p(stream), ptrs, None),
                    f"cuLaunchKernel({name!r})")

    return launch


def _tensor_map(cu, ptr: int, fp8: bool, dims: tuple, box: tuple, swizzle: int):
    """Encode a contiguous, fastest-axis-first tensor as a 64-byte-aligned CUtensorMap."""
    storage = ctypes.create_string_buffer(128 + 63)
    desc = (ctypes.c_uint64 * 16).from_buffer(storage, -ctypes.addressof(storage) % 64)
    rank = len(dims)
    strides = [math.prod(dims[:i]) * (1 if fp8 else 2) for i in range(1, rank)]
    # UINT8 for E4M3 bytes, BFLOAT16 otherwise; no interleave, 128B L2 promotion, no OOB fill.
    _cuda_check(cu.cuTensorMapEncodeTiled(
        ctypes.byref(desc), 0 if fp8 else 9, rank, ctypes.c_void_p(ptr),
        (ctypes.c_uint64 * rank)(*dims), (ctypes.c_uint64 * (rank - 1))(*strides),
        (ctypes.c_uint32 * rank)(*box), (ctypes.c_uint32 * rank)(*[1] * rank),
        0, swizzle, 2, 0,
    ), "cuTensorMapEncodeTiled")
    return desc


DT_BF16, DT_U8 = 8, 9


def run_suite1_kernels(repo_root: str, lib_so: str) -> Dict[str, Any]:
    images = _wgmma_images(repo_root)
    configure_torch()
    dev = torch.device("cuda:0")
    torch.cuda.set_device(dev)
    torch.manual_seed(2026)
    num_sms = torch.cuda.get_device_properties(dev).multi_processor_count
    cu = ctypes.CDLL("libcuda.so.1")

    lib = ctypes.CDLL(lib_so)
    lib.alien_ml_ffi_gpu_create.argtypes = [ctypes.c_char_p, ctypes.c_int32, ctypes.c_int32]
    lib.alien_ml_ffi_gpu_create.restype = ctypes.c_void_p
    lib.alien_ml_ffi_destroy.argtypes = [ctypes.c_void_p]
    lib.alien_ml_ffi_free.argtypes = [ctypes.c_void_p, ctypes.c_uint64]
    lib.alien_ml_ffi_cuda_sync.argtypes = [ctypes.c_void_p]
    lib.alien_ml_ffi_cgraph_begin.argtypes = [ctypes.c_void_p]
    lib.alien_ml_ffi_cgraph_end.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_int32)]
    lib.alien_ml_ffi_cgraph_launch_ex.argtypes = [ctypes.c_void_p, ctypes.c_int32, ctypes.c_int32, ctypes.c_int32]
    lib.alien_ml_ffi_cgraph_free.argtypes = [ctypes.c_void_p, ctypes.c_int32]
    lib.alien_ml_ffi_rpc.argtypes = [
        ctypes.c_void_p, ctypes.c_char_p, ctypes.c_uint64,
        ctypes.c_char_p, ctypes.c_uint64, ctypes.POINTER(ctypes.c_uint64),
    ]
    lib.alien_ml_ffi_upload.argtypes = [
        ctypes.c_void_p, ctypes.c_int32, ctypes.c_void_p, ctypes.c_int64, ctypes.POINTER(ctypes.c_uint64),
    ]
    lib.alien_ml_ffi_download.argtypes = [
        ctypes.c_void_p, ctypes.c_uint64, ctypes.c_void_p, ctypes.c_uint64, ctypes.POINTER(ctypes.c_uint64),
    ]
    st = lib.alien_ml_ffi_gpu_create(b"cuda", 0, 1)
    assert st, "alien_ml_ffi_gpu_create failed"

    def upload_torch(t: torch.Tensor, dt_enum: int) -> int:
        c = t.detach().cpu().contiguous()
        h = ctypes.c_uint64(0)
        rc = lib.alien_ml_ffi_upload(st, dt_enum, ctypes.c_void_p(c.data_ptr()), c.numel(), ctypes.byref(h))
        assert rc == 0, f"alien_ml_ffi_upload failed rc={rc}"
        return int(h.value)

    def download_bf16(h: int, shape: tuple) -> torch.Tensor:
        out_cpu = torch.empty(shape, dtype=torch.bfloat16)
        nb = ctypes.c_uint64(0)
        rc = lib.alien_ml_ffi_download(st, h, ctypes.c_void_p(out_cpu.data_ptr()), out_cpu.nbytes, ctypes.byref(nb))
        assert rc == 0 and nb.value == out_cpu.nbytes, f"download failed rc={rc}"
        return out_cpu

    def rpc(cmd: str) -> str:
        b = cmd.encode()
        out = ctypes.create_string_buffer(4096)
        ol = ctypes.c_uint64(0)
        rc = lib.alien_ml_ffi_rpc(st, b, len(b), out, 4096, ctypes.byref(ol))
        s = out.value.decode()
        assert rc == 0 and s.startswith("OK "), f"rpc {cmd} failed: {s}"
        return s.split(" ", 2)[2] if len(s.split(" ", 2)) > 2 else ""

    def bench_cg_aln_3x(fn, warmup: int = 5, iters: int = 30) -> List[float]:
        for _ in range(warmup):
            fn()
        lib.alien_ml_ffi_cuda_sync(st)
        assert lib.alien_ml_ffi_cgraph_begin(st) == 0
        fn()
        gid = ctypes.c_int32(-1)
        assert lib.alien_ml_ffi_cgraph_end(st, ctypes.byref(gid)) == 0
        assert lib.alien_ml_ffi_cgraph_launch_ex(st, gid.value, 1, 5) == 0
        reps = []
        for _ in range(3):
            t0 = time.perf_counter()
            assert lib.alien_ml_ffi_cgraph_launch_ex(st, gid.value, 1, iters) == 0
            reps.append(round((time.perf_counter() - t0) * 1000.0 / iters, 4))
        lib.alien_ml_ffi_cgraph_free(st, gid.value)
        return reps

    def free(*handles):
        for h in handles:
            lib.alien_ml_ffi_free(st, h)

    try:
        rpc("V1 1 FLASH_ATTN_PREPARE")
        rpc("V1 1 FP8_LT_PREPARE 0")
        with ExitStack() as cleanup:
            kernels = {key: _load_wgmma(cu, cleanup, image) for key, image in images.items()}
            fa3_res = _bench_fa3(dev, cu, kernels["e4m3", 128], upload_torch, download_bf16, rpc, free, bench_cg_aln_3x)
            sa_h = int(rpc("V1 1 FILL f32 1 1.0"))
            sb_h = int(rpc("V1 1 FILL f32 1 1.0"))
            sa_pt = torch.tensor(1.0, device=dev, dtype=torch.float32)
            sb_pt = torch.tensor(1.0, device=dev, dtype=torch.float32)
            gemm_res = _bench_dense(dev, upload_torch, rpc, free, bench_cg_aln_3x, sa_h, sb_h, sa_pt, sb_pt)
            gg_res = _bench_grouped(dev, cu, kernels, num_sms, sa_pt, sb_pt)
            ew_res = _bench_elementwise(dev, upload_torch, rpc, free, bench_cg_aln_3x)
            free(sa_h, sb_h)
    finally:
        lib.alien_ml_ffi_destroy(st)
    torch.cuda.empty_cache()
    gc.collect()
    return {
        "flash_attention_3_d128": fa3_res,
        "dense_gemm_cublaslt": gemm_res,
        "persistent_grouped_gemm_sm90a": gg_res,
        "fused_elementwise_and_gemv": ew_res,
    }


def _bench_wgmma_3x(launch, gx, gy, args):
    # bench_cg_pt_3x selects the same side stream for warmup and capture.
    return bench_cg_pt_3x(lambda: launch(gx, gy, torch.cuda.current_stream().cuda_stream, args), warmup=5)


def _bench_fa3(dev, cu, launch, upload_torch, download_bf16, rpc, free, bench_cg_aln_3x):
    fa3_res: Dict[str, Any] = {}
    for causal in [False, True]:
        for B, H, H_kv, S in [(4, 32, 8, 2048), (2, 32, 8, 8192), (1, 32, 8, 16384)]:
            D = 128
            tot = B * S
            cu_q = torch.arange(0, tot + 1, S, device=dev, dtype=torch.int32)
            q_j = torch.randn(tot, H, D, device=dev, dtype=torch.bfloat16) * 0.5
            k_j = torch.randn(tot, H_kv, D, device=dev, dtype=torch.bfloat16) * 0.5
            v_j = torch.randn(tot, H_kv, D, device=dev, dtype=torch.bfloat16) * 0.5
            out_j = torch.empty_like(q_j)
            lse_j = torch.empty(H, tot, device=dev, dtype=torch.float32)
            # Alien-BF16 via production C runtime FLASH_ATTN_FWD (bshd -> Persistent SM90a 3-WG FA3)
            # Upload bit-exact SAME randn tensors as PyTorch (zero constant FILL confound!)
            gx = (H // H_kv) * ((S + 127) // 128)
            gy = B * H_kv
            mode = 1 if causal else 0
            eff_sc = 1.0 / math.sqrt(D)
            qh = upload_torch(q_j, DT_BF16)
            kh = upload_torch(k_j, DT_BF16)
            vh = upload_torch(v_j, DT_BF16)
            oh = int(rpc(f"V1 1 ALLOC bf16 {B * S * H * D}"))
            lh = int(rpc(f"V1 1 ALLOC f32 {B * H * S}"))
            c_flag = 1 if causal else 0
            r_bf = bench_cg_aln_3x(
                lambda: rpc(f"V1 1 FLASH_ATTN_FWD {qh} {kh} {vh} {oh} {lh} 0 {B} {H} {H_kv} {S} {S} {D} {eff_sc} {c_flag} bshd")
            )
            o_aln_bf = download_bf16(oh, (B, S, H, D))
            free(qh, kh, vh, oh, lh)

            qf = q_j.to(torch.float8_e4m3fn)
            kf = k_j.to(torch.float8_e4m3fn)
            vf = v_j.to(torch.float8_e4m3fn)
            tmq8 = _tensor_map(cu, qf.data_ptr(), True, (D, H, tot), (64, 1, 64), 2)
            tmk8 = _tensor_map(cu, kf.data_ptr(), True, (D, H_kv, tot), (64, 1, 128), 2)
            tmv8 = _tensor_map(cu, vf.data_ptr(), True, (D, H_kv, tot), (64, 1, 128), 0)
            a_f8 = [
                tmq8, tmk8, tmv8, ctypes.c_uint64(0), ctypes.c_uint64(0),
                ctypes.c_uint64(out_j.data_ptr()), ctypes.c_uint64(lse_j.data_ptr()),
                ctypes.c_int64(B), ctypes.c_int64(tot), ctypes.c_int64(tot),
                ctypes.c_int64(H), ctypes.c_int64(H_kv), ctypes.c_float(eff_sc),
                ctypes.c_float(1.0), ctypes.c_int32(mode),
            ]
            r_f8 = _bench_wgmma_3x(launch, gx, gy, a_f8)

            q_pt = q_j.view(B, S, H, D).transpose(1, 2).contiguous()
            k_pt = k_j.view(B, S, H_kv, D).transpose(1, 2).contiguous()
            v_pt = v_j.view(B, S, H_kv, D).transpose(1, 2).contiguous()
            ref_pt = F.scaled_dot_product_attention(q_pt, k_pt, v_pt, is_causal=causal, enable_gqa=True).transpose(1, 2).cpu()
            bf_cos = F.cosine_similarity(o_aln_bf.float().flatten(), ref_pt.float().flatten(), dim=0).item()
            assert bf_cos >= 0.9999, f"Suite 1 FA3 BF16 parity failed on {S} causal={causal}: cos={bf_cos}"
            del o_aln_bf, ref_pt
            r_pt = bench_cg_pt_3x(lambda: F.scaled_dot_product_attention(q_pt, k_pt, v_pt, is_causal=causal, enable_gqa=True))

            flops = 4.0 * B * H * S * S * D * (0.5 if causal else 1.0)
            m_bf, m_f8, m_pt = med3(r_bf), med3(r_f8), med3(r_pt)
            assert flops / (m_f8 * 1e9) < 1979.0, f"impossible FP8 TFLOP/s: {flops / (m_f8 * 1e9)}"
            assert flops / (m_bf * 1e9) < 989.0, f"impossible BF16 TFLOP/s: {flops / (m_bf * 1e9)}"
            key = f"fa3_d128_{'causal' if causal else 'full'}_S{S}"
            fa3_res[key] = {
                "B": B, "H": H, "H_kv": H_kv, "S": S, "D": D, "causal": causal,
                "alien_bf16_ms": m_bf, "alien_bf16_reps_ms": r_bf,
                "alien_bf16_tflops": round(flops / (m_bf * 1e9), 1),
                "alien_bf16_pct_roof": round((flops / (m_bf * 1e9)) / 989.0 * 100.0, 1),
                "alien_fp8_ms": m_f8, "alien_fp8_reps_ms": r_f8,
                "alien_fp8_tflops": round(flops / (m_f8 * 1e9), 1),
                "pytorch_sdpa_bf16_ms": m_pt, "pytorch_sdpa_bf16_reps_ms": r_pt,
                "pytorch_sdpa_bf16_tflops": round(flops / (m_pt * 1e9), 1),
                "bf16_speedup_vs_pytorch": round(m_pt / m_bf, 3),
                "fp8_speedup_vs_pytorch_bf16": round(m_pt / m_f8, 3),
            }
            print(
                f"  [FA3 {key}] Alien-BF16={m_bf:.3f}ms ({fa3_res[key]['alien_bf16_tflops']:.1f} TF) | "
                f"Alien-FP8={m_f8:.3f}ms ({fa3_res[key]['alien_fp8_tflops']:.1f} TF) | "
                f"PT-SDPA={m_pt:.3f}ms ({fa3_res[key]['pytorch_sdpa_bf16_tflops']:.1f} TF)"
            )

    return fa3_res


def _bench_dense(dev, upload_torch, rpc, free, bench_cg_aln_3x, sa_h, sb_h, sa_pt, sb_pt):
    gemm_res: Dict[str, Any] = {}
    for M, K, N in [(4096, 4096, 4096), (8192, 8192, 8192), (8192, 8192, 28672)]:
        flops = 2.0 * M * K * N
        # Bit-exact SAME randn inputs uploaded to Alien & run on PyTorch (zero FILL confound!)
        xa = torch.randn(M, K, device=dev, dtype=torch.bfloat16) * 0.25
        xb_nk = torch.randn(N, K, device=dev, dtype=torch.bfloat16) * 0.25
        xb = xb_nk.t()
        ah = upload_torch(xa, DT_BF16)
        bh = upload_torch(xb_nk, DT_BF16)
        ch = int(rpc(f"V1 1 ALLOC bf16 {M * N}"))
        r_abf = bench_cg_aln_3x(lambda: rpc(f"V1 1 XFORM_GEMM {ah} {bh} {ch} 1 {M} {N} {K} 0 1 {K} {K} {N} 0 0 0 1.0 0.0"))
        free(ah, bh, ch)
        r_pbf = bench_cg_pt_3x(lambda: torch.matmul(xa, xb))

        # FP8 cuBLASLt on bit-exact SAME e4m3fn randn inputs
        xa8 = xa.to(torch.float8_e4m3fn)
        xb8_nk = xb_nk.to(torch.float8_e4m3fn)
        xb8 = xb8_nk.t()
        ah8 = upload_torch(xa8.view(torch.uint8), DT_U8)
        bh8 = upload_torch(xb8_nk.view(torch.uint8), DT_U8)
        dh8 = int(rpc(f"V1 1 ALLOC bf16 {M * N}"))
        r_af8 = bench_cg_aln_3x(lambda: rpc(f"V1 1 FP8_LT_GEMM {ah8} {bh8} {dh8} {sa_h} {sb_h} {M} {N} {K} 0"))
        free(ah8, bh8, dh8)
        r_pf8 = bench_cg_pt_3x(
            lambda: torch._scaled_mm(xa8, xb8, scale_a=sa_pt, scale_b=sb_pt, out_dtype=torch.bfloat16, use_fast_accum=False)
        )
        m_abf, m_pbf, m_af8, m_pf8 = med3(r_abf), med3(r_pbf), med3(r_af8), med3(r_pf8)
        key = f"gemm_{M}x{K}x{N}"
        gemm_res[key] = {
            "alien_bf16_ms": m_abf, "alien_bf16_reps_ms": r_abf,
            "alien_bf16_tflops": round(flops / (m_abf * 1e9), 1),
            "pytorch_bf16_ms": m_pbf, "pytorch_bf16_reps_ms": r_pbf,
            "pytorch_bf16_tflops": round(flops / (m_pbf * 1e9), 1),
            "bf16_speedup_vs_pytorch": round(m_pbf / m_abf, 3),
            "alien_fp8_ms": m_af8, "alien_fp8_reps_ms": r_af8,
            "alien_fp8_tflops": round(flops / (m_af8 * 1e9), 1),
            "pytorch_fp8_ms": m_pf8, "pytorch_fp8_reps_ms": r_pf8,
            "pytorch_fp8_tflops": round(flops / (m_pf8 * 1e9), 1),
            "fp8_speedup_vs_pytorch": round(m_pf8 / m_af8, 3),
        }
        print(
            f"  [GEMM {M}x{K}x{N}] BF16: Alien={gemm_res[key]['alien_bf16_tflops']} vs PT={gemm_res[key]['pytorch_bf16_tflops']} TF "
            f"({gemm_res[key]['bf16_speedup_vs_pytorch']:.2f}x) | "
            f"FP8: Alien={gemm_res[key]['alien_fp8_tflops']} vs PT={gemm_res[key]['pytorch_fp8_tflops']} TF "
            f"({gemm_res[key]['fp8_speedup_vs_pytorch']:.2f}x)"
        )

    return gemm_res


def _bench_grouped(dev, cu, kernels, num_sms, sa_pt, sb_pt):
    # SM90a 3-WG Warp-Specialized Persistent Grouped GEMM (MoE G=8 & dense 8192x8192x28672)
    gg_res: Dict[str, Any] = {}
    for dt in ["bf16", "e4m3"]:
        is_fp8 = dt == "e4m3"
        bk = 128 if is_fp8 else 64
        launch = kernels[dt, 0]
        for G, M, K, N in [(8, 8192, 4096, 4096), (1, 8192, 8192, 28672)]:
            gms = [M // G] * G
            offs = torch.tensor([0] + list(torch.cumsum(torch.tensor(gms), 0).tolist()), device=dev, dtype=torch.int32)
            if is_fp8:
                x = (torch.randn(M, K, device=dev) * 0.4).to(torch.float8_e4m3fn)
                w = (torch.randn(G, N, K, device=dev) * 0.4).to(torch.float8_e4m3fn)
            else:
                x = torch.randn(M, K, device=dev, dtype=torch.bfloat16) * 0.25
                w = torch.randn(G, N, K, device=dev, dtype=torch.bfloat16) * 0.25
            out = torch.empty(M, N, device=dev, dtype=torch.bfloat16)
            tmx = _tensor_map(cu, x.data_ptr(), is_fp8, (K, M), (bk, 128), 3)
            tmw = _tensor_map(cu, w.data_ptr(), is_fp8, (K, N, G), (bk, 128, 1), 3)
            a_g = [
                tmx, tmw, ctypes.c_uint64(offs.data_ptr()), ctypes.c_uint64(0), ctypes.c_uint64(0),
                ctypes.c_uint64(out.data_ptr()), ctypes.c_int64(G), ctypes.c_int64(M),
                ctypes.c_int64(K), ctypes.c_int64(N), ctypes.c_float(1.0), ctypes.c_float(1.0),
                ctypes.c_int32(0), ctypes.c_int32(0),
            ]
            r_ag = _bench_wgmma_3x(launch, num_sms, 1, a_g)
            if is_fp8:
                r_pg = bench_cg_pt_3x(
                    lambda: [torch._scaled_mm(x[g * (M // G):(g + 1) * (M // G)], w[g].t(), scale_a=sa_pt, scale_b=sb_pt, out_dtype=torch.bfloat16, use_fast_accum=False) for g in range(G)]
                )
            else:
                r_pg = bench_cg_pt_3x(
                    lambda: [torch.matmul(x[g * (M // G):(g + 1) * (M // G)], w[g].t()) for g in range(G)]
                )
            flops = 2.0 * M * K * N
            m_ag, m_pg = med3(r_ag), med3(r_pg)
            key = f"grouped_{dt}_G{G}_{M}x{K}x{N}"
            gg_res[key] = {
                "alien_ms": m_ag, "alien_reps_ms": r_ag,
                "alien_tflops": round(flops / (m_ag * 1e9), 1),
                "pytorch_ms": m_pg, "pytorch_reps_ms": r_pg,
                "pytorch_tflops": round(flops / (m_pg * 1e9), 1),
                "speedup_vs_pytorch": round(m_pg / m_ag, 3),
            }
            print(f"  [GroupedGEMM {key}] Alien={gg_res[key]['alien_tflops']} vs PT={gg_res[key]['pytorch_tflops']} TF ({gg_res[key]['speedup_vs_pytorch']:.2f}x)")

    return gg_res


def _bench_elementwise(dev, upload_torch, rpc, free, bench_cg_aln_3x):
    # Fused elementwise & Decode GEMV (bit-exact SAME randn inputs for Alien & PyTorch!)
    ew_res: Dict[str, Any] = {}
    M, D, FF = 8192, 8192, 28672
    xp = torch.randn(M, D, device=dev, dtype=torch.bfloat16)
    rp = torch.randn(M, D, device=dev, dtype=torch.bfloat16)
    wp = torch.randn(D, device=dev, dtype=torch.bfloat16) * 0.1 + 1.0
    xh = upload_torch(xp, DT_BF16)
    rh = upload_torch(rp, DT_BF16)
    wh = upload_torch(wp, DT_BF16)
    xsh = int(rpc(f"V1 1 ALLOC bf16 {M * D}"))
    yh = int(rpc(f"V1 1 ALLOC bf16 {M * D}"))
    r_rrn_a = bench_cg_aln_3x(lambda: rpc(f"V1 1 XFORM_RESIDUAL_RMSNORM_FWD {xh} {rh} 0 {wh} {xsh} {yh} 0 {M} {D} 1e-5"))
    free(xh, rh, wh, xsh, yh)
    fn_rrn = torch.compile(lambda x, r, w: (x + r, F.rms_norm(x + r, (D,), w, 1e-5)))
    r_rrn_p = bench_cg_pt_3x(lambda: fn_rrn(xp, rp, wp))
    m_ra, m_rp = med3(r_rrn_a), med3(r_rrn_p)
    ew_res["residual_rmsnorm_8192x8192"] = {
        "alien_ms": m_ra, "alien_reps_ms": r_rrn_a, "alien_hbm_tb_s": round((4.0 * M * D * 2) / (m_ra * 1e9), 2),
        "pytorch_ms": m_rp, "pytorch_reps_ms": r_rrn_p, "pytorch_hbm_tb_s": round((4.0 * M * D * 2) / (m_rp * 1e9), 2),
        "speedup_vs_pytorch": round(m_rp / m_ra, 3),
    }

    gp = torch.randn(M, 2 * FF, device=dev, dtype=torch.bfloat16)
    gh = upload_torch(gp, DT_BF16)
    oh = int(rpc(f"V1 1 ALLOC bf16 {M * FF}"))
    r_sg_a = bench_cg_aln_3x(lambda: rpc(f"V1 1 XFORM_SWIGLU_FWD {gh} {gh}+{FF} {oh} {M} {FF} {2 * FF}"))
    free(gh, oh)
    fn_sg = torch.compile(lambda g: F.silu(g[:, :FF]) * g[:, FF:])
    r_sg_p = bench_cg_pt_3x(lambda: fn_sg(gp))
    m_sa, m_sp = med3(r_sg_a), med3(r_sg_p)
    ew_res["swiglu_8192x28672"] = {
        "alien_ms": m_sa, "alien_reps_ms": r_sg_a, "alien_hbm_tb_s": round((3.0 * M * FF * 2) / (m_sa * 1e9), 2),
        "pytorch_ms": m_sp, "pytorch_reps_ms": r_sg_p, "pytorch_hbm_tb_s": round((3.0 * M * FF * 2) / (m_sp * 1e9), 2),
        "speedup_vs_pytorch": round(m_sp / m_sa, 3),
    }

    a1 = torch.randn(1, 8192, device=dev, dtype=torch.bfloat16)
    b1_nk = torch.randn(28672, 8192, device=dev, dtype=torch.bfloat16)
    b1 = b1_nk.t()
    ah = upload_torch(a1, DT_BF16)
    bh = upload_torch(b1_nk, DT_BF16)
    ch = int(rpc("V1 1 ALLOC bf16 28672"))
    r_gv_a = bench_cg_aln_3x(lambda: rpc(f"V1 1 XFORM_BF16_GEMV {ah} {bh} {ch} 1 28672 8192"))
    free(ah, bh, ch)
    r_gv_p = bench_cg_pt_3x(lambda: torch.matmul(a1, b1))
    m_ga, m_gp = med3(r_gv_a), med3(r_gv_p)
    ew_res["decode_gemv_1x8192x28672"] = {
        "alien_ms": m_ga, "alien_reps_ms": r_gv_a, "alien_hbm_tb_s": round((28672.0 * 8192 * 2) / (m_ga * 1e9), 2),
        "pytorch_ms": m_gp, "pytorch_reps_ms": r_gv_p, "pytorch_hbm_tb_s": round((28672.0 * 8192 * 2) / (m_gp * 1e9), 2),
        "speedup_vs_pytorch": round(m_gp / m_ga, 3),
    }
    return ew_res


# ---------------------------------------------------------------------------
# Suite 2 & Suite 3: PyTorch 2.11.0+cu128 2x H100 NV18 Baselines & Parity
# ---------------------------------------------------------------------------


def _rms_norm(x: torch.Tensor, w: torch.Tensor) -> torch.Tensor:
    return F.rms_norm(x, (x.shape[-1],), w, 1e-5)


def _rope(x: torch.Tensor, cos: torch.Tensor, sin: torch.Tensor) -> torch.Tensor:
    a, b = x.float().chunk(2, dim=-1)
    return torch.cat((a * cos - b * sin, b * cos + a * sin), dim=-1).to(x.dtype)


def _load_sample(path: str) -> torch.Tensor:
    with open(path) as f:
        vals = [float(ln.strip()) for ln in f if ln.strip()]
    return torch.tensor(vals, dtype=torch.float32)


def _pt_2gpu_worker(rank: int, port: int, out_file: str, pdir: str) -> None:
    os.environ["MASTER_ADDR"] = "127.0.0.1"
    os.environ["MASTER_PORT"] = str(port)
    configure_torch()
    torch.cuda.set_device(rank)
    dev = torch.device(f"cuda:{rank}")
    dist.init_process_group("nccl", rank=rank, world_size=WORLD)

    inv_freq = 500000.0 ** (-torch.arange(0, 128, 2, device=dev, dtype=torch.float32) / 128.0)
    pos_2k = torch.arange(2048, device=dev, dtype=torch.float32)
    ang_2k = torch.outer(pos_2k, inv_freq)
    cos_tab = torch.cos(ang_2k)
    sin_tab = torch.sin(ang_2k)

    # ---- Non-vacuous shared-random-weight parity (2L TP=2 70B BF16/FP8 + 2L 8B FSDP2 training, 512 strided samples!) ----
    parity: Dict[str, Any] = {}
    if pdir:
        D, Hq, Hkv, Dh, FF, V_loc = 8192, 32, 4, 128, 14336, 64128
        q_sz, kv_sz = Hq * Dh, Hkv * Dh
        emb = det_rand(V_loc * D, 2000 + rank, 0.02, torch.bfloat16, dev).view(V_loc, D)
        n1 = torch.ones(D, device=dev, dtype=torch.bfloat16)

        def make_2l_weights(use_fp8: bool):
            dt = torch.float8_e4m3fn if use_fp8 else torch.bfloat16
            ls = []
            for li in range(2):
                sb = 10000 + li * 100 + rank * 10000
                wqkv = det_rand((q_sz + 2 * kv_sz) * D, sb + 1, 0.02, dt, dev).view(q_sz + 2 * kv_sz, D)
                wo = det_rand(D * q_sz, sb + 2, 0.02, dt, dev).view(D, q_sz)
                wgu = det_rand(2 * FF * D, sb + 3, 0.02, dt, dev).view(2 * FF, D)
                wdn = det_rand(D * FF, sb + 4, 0.02, dt, dev).view(D, FF)
                if use_fp8:
                    wqkv, wo, wgu, wdn = wqkv.t(), wo.t(), wgu.t(), wdn.t()
                ls.append((wqkv, wo, wgu, wdn))
            return ls

        def run_2l_pf(use_fp8: bool) -> torch.Tensor:
            S = 128
            toks = torch.arange(1, S + 1, device=dev, dtype=torch.long)
            x = F.embedding(toks, emb).unsqueeze(0) if rank == 0 else torch.zeros((1, S, D), device=dev, dtype=torch.bfloat16)
            dist.all_reduce(x)
            h = _rms_norm(x, n1)
            sa = torch.tensor(1.0, device=dev, dtype=torch.float32)
            ls = make_2l_weights(use_fp8)
            for wqkv, wo, wgu, wdn in ls:
                if use_fp8:
                    qkv = torch._scaled_mm(h.view(S, D).to(torch.float8_e4m3fn), wqkv, scale_a=sa, scale_b=sa, out_dtype=torch.bfloat16).unsqueeze(0)
                else:
                    qkv = F.linear(h, wqkv)
                q = _rope(qkv[..., :q_sz].view(1, S, Hq, Dh).transpose(1, 2), cos_tab[:S][None, None], sin_tab[:S][None, None])
                k = _rope(qkv[..., q_sz:q_sz + kv_sz].view(1, S, Hkv, Dh).transpose(1, 2), cos_tab[:S][None, None], sin_tab[:S][None, None])
                v = qkv[..., q_sz + kv_sz:].view(1, S, Hkv, Dh).transpose(1, 2)
                att = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True).transpose(1, 2).contiguous().view(1, S, q_sz)
                if use_fp8:
                    o = torch._scaled_mm(att.view(S, q_sz).to(torch.float8_e4m3fn), wo, scale_a=sa, scale_b=sa, out_dtype=torch.bfloat16).unsqueeze(0)
                else:
                    o = F.linear(att, wo)
                dist.all_reduce(o)
                x = x + o
                h = _rms_norm(x, n1)
                if use_fp8:
                    ff = torch._scaled_mm(h.view(S, D).to(torch.float8_e4m3fn), wgu, scale_a=sa, scale_b=sa, out_dtype=torch.bfloat16)
                else:
                    ff = F.linear(h, wgu).view(S, 2 * FF)
                ffo = (F.silu(ff[:, :FF].float()) * ff[:, FF:].float()).to(torch.bfloat16)
                if use_fp8:
                    o2 = torch._scaled_mm(ffo.to(torch.float8_e4m3fn), wdn, scale_a=sa, scale_b=sa, out_dtype=torch.bfloat16).unsqueeze(0)
                else:
                    o2 = F.linear(ffo, wdn).unsqueeze(0)
                dist.all_reduce(o2)
                x = x + o2
                h = _rms_norm(x, n1)
            return strided_sample(h, 512)

        def run_2l_dc() -> torch.Tensor:
            ctx = 64
            tok = torch.tensor([1], device=dev, dtype=torch.long)
            x = F.embedding(tok, emb) if rank == 0 else torch.zeros((1, D), device=dev, dtype=torch.bfloat16)
            dist.all_reduce(x)
            h = _rms_norm(x, n1)
            ls = make_2l_weights(False)
            for li, (wqkv, wo, wgu, wdn) in enumerate(ls):
                sb = 50000 + li * 10 + rank * 1000
                kc = det_rand(1 * Hkv * (ctx + 1) * Dh, sb + 1, 0.02, torch.bfloat16, dev).view(1, Hkv, ctx + 1, Dh)
                vc = det_rand(1 * Hkv * (ctx + 1) * Dh, sb + 2, 0.02, torch.bfloat16, dev).view(1, Hkv, ctx + 1, Dh)
                qkv = F.linear(h, wqkv)
                q = _rope(qkv[:, :q_sz].view(1, Hq, 1, Dh), cos_tab[ctx:ctx + 1][None, None], sin_tab[ctx:ctx + 1][None, None])
                k = _rope(qkv[:, q_sz:q_sz + kv_sz].view(1, Hkv, 1, Dh), cos_tab[ctx:ctx + 1][None, None], sin_tab[ctx:ctx + 1][None, None])
                v = qkv[:, q_sz + kv_sz:].view(1, Hkv, 1, Dh)
                kc[:, :, ctx:ctx + 1].copy_(k)
                vc[:, :, ctx:ctx + 1].copy_(v)
                att = F.scaled_dot_product_attention(q, kc, vc, enable_gqa=True).reshape(1, q_sz)
                o = F.linear(att, wo)
                dist.all_reduce(o)
                x = x + o
                h = _rms_norm(x, n1)
                ff = F.linear(h, wgu)
                ffo = (F.silu(ff[:, :FF].float()) * ff[:, FF:].float()).to(torch.bfloat16)
                o2 = F.linear(ffo, wdn)
                dist.all_reduce(o2)
                x = x + o2
                h = _rms_norm(x, n1)
            return strided_sample(h, 512)

        pt_bf_pf = run_2l_pf(False)
        pt_bf_dc = run_2l_dc()
        pt_f8_pf = run_2l_pf(True)
        del emb, n1

        # 2-layer 8B FSDP2 BF16 training forward & grad parity (S=256, EXACT shared random sharded weights & input!)
        D8, Hq8, Hkv8, FF8, S8 = 4096, 32, 8, 14336, 256
        q8, kv8 = Hq8 * 128, Hkv8 * 128
        pln8 = D8 * (q8 + 2 * kv8) + q8 * D8 + D8 * (2 * FF8) + FF8 * D8
        sn8 = pln8 // 2
        x8 = det_rand(S8 * D8, 7777 + rank, 0.05, torch.bfloat16, dev).view(1, S8, D8).detach().requires_grad_(True)
        rn8 = torch.ones(D8, device=dev, dtype=torch.bfloat16)
        l_params = []
        for li in range(2):
            # Reconstruct exact AllGathered flat parameter tensor [rank0_shard, rank1_shard]
            w_full = torch.cat([
                det_rand(sn8, 70000 + li * 10 + 0, 0.02, torch.bfloat16, dev),
                det_rand(sn8, 70000 + li * 10 + 1, 0.02, torch.bfloat16, dev),
            ])
            p0 = 0
            p1 = p0 + q8 * D8
            p2 = p1 + kv8 * D8
            p3 = p2 + kv8 * D8
            p4 = p3 + D8 * q8
            p5 = p4 + 2 * FF8 * D8
            wq = w_full[p0:p1].view(q8, D8).clone().detach().requires_grad_(True)
            wk = w_full[p1:p2].view(kv8, D8).clone().detach().requires_grad_(True)
            wv = w_full[p2:p3].view(kv8, D8).clone().detach().requires_grad_(True)
            wo8 = w_full[p3:p4].view(D8, q8).clone().detach().requires_grad_(True)
            wgu8 = w_full[p4:p5].view(2 * FF8, D8).clone().detach().requires_grad_(True)
            wdn8 = w_full[p5:pln8].view(D8, FF8).clone().detach().requires_grad_(True)
            l_params.append((wq, wk, wv, wo8, wgu8, wdn8))
        h = x8
        for wq, wk, wv, wo8, wgu8, wdn8 in l_params:
            h1 = _rms_norm(h, rn8)
            q = F.linear(h1, wq).view(1, S8, Hq8, 128).transpose(1, 2)
            k = F.linear(h1, wk).view(1, S8, Hkv8, 128).transpose(1, 2)
            v = F.linear(h1, wv).view(1, S8, Hkv8, 128).transpose(1, 2)
            att = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True).transpose(1, 2).contiguous().view(1, S8, q8)
            x2 = h + F.linear(att, wo8)
            h2 = _rms_norm(x2, rn8)
            ff = F.linear(h2, wgu8)
            ffo = (F.silu(ff[..., :FF8].float()) * ff[..., FF8:].float()).to(torch.bfloat16)
            h = x2 + F.linear(ffo, wdn8)
        (h * 0.01).sum().backward()
        pt_tr_y = strided_sample(h.detach(), 512)
        pt_tr_g0 = strided_sample(x8.grad.detach(), 512)
        del x8, rn8, l_params, h

        if rank == 0:
            c_bf_pf = F.cosine_similarity(_load_sample(f"{pdir}/aln_70b_bf16_pf.txt"), pt_bf_pf, dim=0).item()
            c_bf_dc = F.cosine_similarity(_load_sample(f"{pdir}/aln_70b_bf16_dc.txt"), pt_bf_dc, dim=0).item()
            c_f8_pf = F.cosine_similarity(_load_sample(f"{pdir}/aln_70b_fp8_pf.txt"), pt_f8_pf, dim=0).item()
            c_tr_y = F.cosine_similarity(_load_sample(f"{pdir}/aln_8b_train_y.txt"), pt_tr_y, dim=0).item()
            c_tr_g0 = F.cosine_similarity(_load_sample(f"{pdir}/aln_8b_train_g0.txt"), pt_tr_g0, dim=0).item()
            parity = {
                "samples_per_check": 512,
                "sampling_mode": "strided_multi_token_shared_random_weights",
                "serving_70b_bf16_prefill_cos": round(c_bf_pf, 6),
                "serving_70b_bf16_decode_cos": round(c_bf_dc, 6),
                "serving_70b_fp8_prefill_cos": round(c_f8_pf, 6),
                "training_8b_bf16_fwd_cos": round(c_tr_y, 6),
                "training_8b_bf16_grad_cos": round(c_tr_g0, 6),
            }
            print("PARITY (shared random weights, 512 strided multi-token samples):", parity)
            for k, v in parity.items():
                if k.endswith("_cos"):
                    min_c = 0.99 if "fp8" in k else 0.999
                    assert v >= min_c, f"PARITY FAIL {k}={v} < {min_c}"
        torch.cuda.empty_cache()
        gc.collect()

    # ---- Suite 2: Full 80-Layer Llama-3.3-70B TP=2 Serving (BF16 & FP8, matched random weights + compiled blocks!) ----
    D, NL, Hq, Hkv, Dh, FF, V_loc = 8192, 80, 32, 4, 128, 14336, 64128
    q_sz, kv_sz = Hq * Dh, Hkv * Dh
    serving_pt: Dict[str, Any] = {}

    def run_pt_70b_mode(use_fp8: bool) -> None:
        tag = "fp8" if use_fp8 else "bf16"
        dt = torch.float8_e4m3fn if use_fp8 else torch.bfloat16
        sa = torch.tensor(1.0, device=dev, dtype=torch.float32)
        layers = []
        for li in range(NL):
            sb = 10000 + li * 100 + rank * 10000
            wqkv = det_rand((q_sz + 2 * kv_sz) * D, sb + 1, 0.02, dt, dev).view(q_sz + 2 * kv_sz, D)
            wo = det_rand(D * q_sz, sb + 2, 0.02, dt, dev).view(D, q_sz)
            wgu = det_rand(2 * FF * D, sb + 3, 0.02, dt, dev).view(2 * FF, D)
            wdn = det_rand(D * FF, sb + 4, 0.02, dt, dev).view(D, FF)
            if use_fp8:
                wqkv, wo, wgu, wdn = wqkv.t(), wo.t(), wgu.t(), wdn.t()
            n1 = torch.ones(D, device=dev, dtype=torch.bfloat16)
            n2 = torch.ones(D, device=dev, dtype=torch.bfloat16)
            layers.append((n1, wqkv, wo, n2, wgu, wdn))
        emb = det_rand(V_loc * D, 2000 + rank, 0.02, torch.bfloat16, dev).view(V_loc, D)
        head = det_rand(V_loc * D, 3000 + rank, 0.02, torch.bfloat16, dev).view(V_loc, D)
        fnorm = torch.ones(D, device=dev, dtype=torch.bfloat16)

        @torch.compile
        def fused_pre_attn_dc(x: torch.Tensor, n1: torch.Tensor, wqkv: torch.Tensor, c0: torch.Tensor, s0: torch.Tensor):
            h = F.rms_norm(x, (D,), n1, 1e-5)
            if use_fp8:
                qkv = torch._scaled_mm(h.to(torch.float8_e4m3fn), wqkv, scale_a=sa, scale_b=sa, out_dtype=torch.bfloat16)
            else:
                qkv = F.linear(h, wqkv)
            B_loc = x.shape[0]
            q, k, v = [p.reshape(B_loc, -1, 1, Dh) for p in qkv.split((q_sz, kv_sz, kv_sz), dim=-1)]
            return _rope(q, c0, s0), _rope(k, c0, s0), v

        @torch.compile
        def fused_pre_attn_pf(x: torch.Tensor, n1: torch.Tensor, wqkv: torch.Tensor, c0: torch.Tensor, s0: torch.Tensor):
            h = F.rms_norm(x, (D,), n1, 1e-5)
            S_loc = x.shape[1]
            if use_fp8:
                qkv = torch._scaled_mm(h.view(S_loc, D).to(torch.float8_e4m3fn), wqkv, scale_a=sa, scale_b=sa, out_dtype=torch.bfloat16).unsqueeze(0)
            else:
                qkv = F.linear(h, wqkv)
            q = qkv[..., :q_sz].view(1, S_loc, Hq, Dh).transpose(1, 2)
            k = qkv[..., q_sz:q_sz + kv_sz].view(1, S_loc, Hkv, Dh).transpose(1, 2)
            v = qkv[..., q_sz + kv_sz:].view(1, S_loc, Hkv, Dh).transpose(1, 2)
            return _rope(q, c0, s0), _rope(k, c0, s0), v

        @torch.compile
        def fused_wo(att: torch.Tensor, wo: torch.Tensor):
            if use_fp8:
                return torch._scaled_mm(att.reshape(-1, q_sz).to(torch.float8_e4m3fn), wo, scale_a=sa, scale_b=sa, out_dtype=torch.bfloat16).view(*att.shape[:-1], D)
            return F.linear(att, wo)

        @torch.compile
        def fused_ffn(x: torch.Tensor, o: torch.Tensor, n2: torch.Tensor, wgu: torch.Tensor, wdn: torch.Tensor):
            x2 = x + o
            h2 = F.rms_norm(x2, (D,), n2, 1e-5)
            if use_fp8:
                ff = torch._scaled_mm(h2.reshape(-1, D).to(torch.float8_e4m3fn), wgu, scale_a=sa, scale_b=sa, out_dtype=torch.bfloat16)
                ffo = (F.silu(ff[..., :FF].float()) * ff[..., FF:].float()).to(torch.bfloat16)
                o2 = torch._scaled_mm(ffo.to(torch.float8_e4m3fn), wdn, scale_a=sa, scale_b=sa, out_dtype=torch.bfloat16).view(*x2.shape[:-1], D)
            else:
                ff = F.linear(h2, wgu)
                ffo = (F.silu(ff[..., :FF].float()) * ff[..., FF:].float()).to(torch.bfloat16)
                o2 = F.linear(ffo, wdn)
            return x2, o2

        def decode_step(tok: torch.Tensor, k_mem: torch.Tensor, v_mem: torch.Tensor, pos: int) -> torch.Tensor:
            B = tok.shape[0]
            x = F.embedding(tok, emb) if rank == 0 else torch.zeros((B, D), device=dev, dtype=torch.bfloat16)
            dist.all_reduce(x)
            c0 = cos_tab[pos:pos + 1][None, None]
            s0 = sin_tab[pos:pos + 1][None, None]
            end = pos + 1
            for li, (n1, wqkv, wo, n2, wgu, wdn) in enumerate(layers):
                q, k, v = fused_pre_attn_dc(x, n1, wqkv, c0, s0)
                k_mem[li, :, :, pos:end].copy_(k)
                v_mem[li, :, :, pos:end].copy_(v)
                att = F.scaled_dot_product_attention(q, k_mem[li, :, :, :end], v_mem[li, :, :, :end], enable_gqa=True).reshape(B, q_sz)
                o = fused_wo(att, wo)
                dist.all_reduce(o)
                x, o2 = fused_ffn(x, o, n2, wgu, wdn)
                dist.all_reduce(o2)
                x = x + o2
            return F.linear(_rms_norm(x, fnorm), head).argmax(dim=-1)

        def prefill_step(toks: torch.Tensor) -> torch.Tensor:
            S = toks.shape[0]
            x = F.embedding(toks, emb).unsqueeze(0) if rank == 0 else torch.zeros((1, S, D), device=dev, dtype=torch.bfloat16)
            dist.all_reduce(x)
            c0 = cos_tab[:S][None, None]
            s0 = sin_tab[:S][None, None]
            for n1, wqkv, wo, n2, wgu, wdn in layers:
                q, k, v = fused_pre_attn_pf(x, n1, wqkv, c0, s0)
                att = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True).transpose(1, 2).contiguous().view(1, S, q_sz)
                o = fused_wo(att, wo)
                dist.all_reduce(o)
                x, o2 = fused_ffn(x, o, n2, wgu, wdn)
                dist.all_reduce(o2)
                x = x + o2
            return F.linear(_rms_norm(x[:, -1, :], fnorm), head).argmax(dim=-1)

        with torch.inference_mode():
            for B in [1, 8, 32]:
                # Pre-allocated high-entropy matched random KV cache (zero temporary peak spike!)
                k_mem = torch.empty((NL, B, Hkv, 513, Dh), device=dev, dtype=torch.bfloat16)
                v_mem = torch.empty((NL, B, Hkv, 513, Dh), device=dev, dtype=torch.bfloat16)
                for li in range(NL):
                    k_mem[li].copy_(det_rand(B * Hkv * 513 * Dh, 50000 + li * 10 + 1 + rank * 1000, 0.02, torch.bfloat16, dev).view(B, Hkv, 513, Dh))
                    v_mem[li].copy_(det_rand(B * Hkv * 513 * Dh, 50000 + li * 10 + 2 + rank * 1000, 0.02, torch.bfloat16, dev).view(B, Hkv, 513, Dh))
                tok = torch.arange(1, B + 1, device=dev, dtype=torch.long)
                dist.barrier()
                reps = bench_cg_pt_3x(lambda: decode_step(tok, k_mem, v_mem, 512), warmup=3, iters=10)
                med = med3(reps)
                if rank == 0:
                    serving_pt[f"{tag}_decode_B{B}_S512"] = {
                        "ms_per_step": med, "tokens_per_second": round(B * 1000.0 / med, 2), "reps_ms": reps,
                    }
                    print(f"  [PT 70B {tag} decode B={B:2d}] {med:.3f} ms ({B * 1000.0 / med:.1f} tok/s)")
                del k_mem, v_mem
                torch.cuda.empty_cache()

            for S, iters in [(512, 10), (2048, 6)]:
                toks = torch.arange(1, S + 1, device=dev, dtype=torch.long)
                dist.barrier()
                reps = bench_cg_pt_3x(lambda: prefill_step(toks), warmup=2, iters=iters)
                med = med3(reps)
                if rank == 0:
                    serving_pt[f"{tag}_prefill_S{S}"] = {
                        "ttft_ms": med, "tokens_per_second": round(S * 1000.0 / med, 2), "reps_ms": reps,
                    }
                    print(f"  [PT 70B {tag} prefill S={S:4d}] {med:.3f} ms ({S * 1000.0 / med:.1f} tok/s)")
                del toks
                torch.cuda.empty_cache()

        del layers, emb, head, fnorm
        torch.cuda.empty_cache()
        gc.collect()

    run_pt_70b_mode(False)
    run_pt_70b_mode(True)

    if rank == 0:
        with open(out_file, "w") as f:
            json.dump({"serving_70b": serving_pt, "parity": parity}, f, indent=2)
    dist.destroy_process_group()


def _suite1_child(repo_root: str, lib_so: str, out_file: str) -> None:
    res = run_suite1_kernels(repo_root, lib_so)
    with open(out_file, "w") as f:
        json.dump(res, f)


def _pt_train_worker(rank: int, port: int, out_file: str, S: int, use_fp8: bool, steps: int) -> None:
    os.environ["MASTER_ADDR"] = "127.0.0.1"
    os.environ["MASTER_PORT"] = str(port)
    configure_torch()
    torch.cuda.set_device(rank)
    dev = torch.device(f"cuda:{rank}")
    dist.init_process_group("nccl", rank=rank, world_size=WORLD)
    from torch.distributed.fsdp import MixedPrecisionPolicy, fully_shard

    D8, NL8, Hq8, Hkv8, Dh8, FF8 = 4096, 32, 32, 8, 128, 14336
    q_sz8, kv_sz8 = Hq8 * Dh8, Hkv8 * Dh8
    tag = f"{'fp8' if use_fp8 else 'bf16'}_fsdp2_32L_S{S}"
    sa = torch.tensor(1.0, device=dev, dtype=torch.float32)

    class _Fp8LinearFn(torch.autograd.Function):
        @staticmethod
        def forward(ctx, a, w):
            ctx.save_for_backward(a, w)
            return torch._scaled_mm(
                a.reshape(-1, a.shape[-1]).to(torch.float8_e4m3fn),
                w.to(torch.float8_e4m3fn).t(),
                scale_a=sa, scale_b=sa, out_dtype=torch.bfloat16,
            ).view(*a.shape[:-1], w.shape[0])

        @staticmethod
        def backward(ctx, grad_out):
            a, w = ctx.saved_tensors
            ga = torch.matmul(grad_out, w)
            gw = torch.matmul(grad_out.reshape(-1, grad_out.shape[-1]).t(), a.reshape(-1, a.shape[-1]))
            return ga, gw

    class _Block8B(torch.nn.Module):
        def __init__(self):
            super().__init__()
            self.wq = torch.nn.Parameter(torch.empty((q_sz8, D8), dtype=torch.float32))
            self.wk = torch.nn.Parameter(torch.empty((kv_sz8, D8), dtype=torch.float32))
            self.wv = torch.nn.Parameter(torch.empty((kv_sz8, D8), dtype=torch.float32))
            self.wo = torch.nn.Parameter(torch.empty((D8, q_sz8), dtype=torch.float32))
            self.wgu = torch.nn.Parameter(torch.empty((2 * FF8, D8), dtype=torch.float32))
            self.wdn = torch.nn.Parameter(torch.empty((D8, FF8), dtype=torch.float32))
            self.rn1 = torch.nn.Parameter(torch.ones(D8, dtype=torch.float32))
            self.rn2 = torch.nn.Parameter(torch.ones(D8, dtype=torch.float32))

        def _lin(self, a: torch.Tensor, w: torch.Tensor) -> torch.Tensor:
            return _Fp8LinearFn.apply(a, w) if use_fp8 else F.linear(a, w)

        def forward(self, h: torch.Tensor) -> torch.Tensor:
            h1 = F.rms_norm(h, (D8,), self.rn1, 1e-5)
            q = self._lin(h1, self.wq).view(1, S, Hq8, Dh8).transpose(1, 2)
            k = self._lin(h1, self.wk).view(1, S, Hkv8, Dh8).transpose(1, 2)
            v = self._lin(h1, self.wv).view(1, S, Hkv8, Dh8).transpose(1, 2)
            att = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True).transpose(1, 2).contiguous().view(1, S, q_sz8)
            x2 = h + self._lin(att, self.wo)
            h2 = F.rms_norm(x2, (D8,), self.rn2, 1e-5)
            ff = self._lin(h2, self.wgu)
            ffo = (F.silu(ff[..., :FF8].float()) * ff[..., FF8:].float()).to(torch.bfloat16)
            return x2 + self._lin(ffo, self.wdn)

    class _Model8B(torch.nn.Module):
        def __init__(self):
            super().__init__()
            self.layers = torch.nn.ModuleList([_Block8B() for _ in range(NL8)])

        def forward(self, x: torch.Tensor) -> torch.Tensor:
            for blk in self.layers:
                x = blk(x)
            return x

    mp_pol = MixedPrecisionPolicy(param_dtype=torch.bfloat16, reduce_dtype=torch.bfloat16)
    with torch.device("meta"):
        model = _Model8B()
    for blk in model.layers:
        blk.compile()
        fully_shard(blk, mp_policy=mp_pol)
    fully_shard(model, mp_policy=mp_pol)
    model.to_empty(device=dev)
    with torch.no_grad():
        for idx, (name, p) in enumerate(model.named_parameters()):
            if "rn" in name:
                p.fill_(1.0)
            else:
                local_t = p.to_local() if hasattr(p, "to_local") else p
                local_t.copy_(det_rand(local_t.numel(), 70000 + idx * 10 + rank, 0.02, local_t.dtype, dev).view_as(local_t))

    opt = torch.optim.AdamW(model.parameters(), lr=1e-4, betas=(0.9, 0.95), eps=1e-8, weight_decay=0.01, fused=True)
    x_in = det_rand(S * D8, 7777 + rank, 0.05, torch.bfloat16, dev).view(1, S, D8)

    def one_step() -> None:
        opt.zero_grad(set_to_none=True)
        out = model(x_in)
        loss = (out * 0.01).sum()
        del out
        loss.backward()
        del loss
        opt.step()

    for _ in range(2):
        one_step()
    dist.barrier()
    torch.cuda.synchronize()
    reps = []
    for _ in range(3):
        dist.barrier()
        torch.cuda.synchronize()
        t0 = time.perf_counter()
        for _ in range(steps):
            one_step()
        torch.cuda.synchronize()
        dist.barrier()
        reps.append(round((time.perf_counter() - t0) * 1000.0 / steps, 4))
    med = med3(reps)
    gtoks = WORLD * S
    if rank == 0:
        entry = {tag: {"ms_per_step": med, "tokens_per_second": round(gtoks * 1000.0 / med, 2), "reps_ms": reps}}
        print(f"  [PT 8B {tag}] {med:.3f} ms/step ({gtoks * 1000.0 / med:.1f} tok/s)")
        with open(out_file, "w") as f:
            json.dump(entry, f)
    dist.destroy_process_group()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo-root", default=".")
    ap.add_argument("--lib-so", required=True)
    ap.add_argument("--aln-json", required=True)
    ap.add_argument("--parity-dir", default="")
    ap.add_argument("--out-json", required=True)
    ap.add_argument("--port", type=int, default=29820)
    args = ap.parse_args()

    print("=== Suite 1: Hopper sm_90a Kernel Roofline (1x H100, random inputs, 3-trial medians) ===")
    s1_tmp = args.out_json + ".s1_tmp.json"
    ctx = mp.get_context("spawn")
    p1 = ctx.Process(target=_suite1_child, args=(args.repo_root, args.lib_so, s1_tmp))
    p1.start()
    p1.join()
    assert p1.exitcode == 0, f"Suite 1 child failed with exit code {p1.exitcode}"
    with open(s1_tmp) as f:
        suite1 = json.load(f)
    os.unlink(s1_tmp)

    print("\n=== Suite 2: PyTorch 2.11 2x H100 NV18 70B Serving + Parity ===")
    pt_tmp = args.out_json + ".pt_tmp.json"
    mp.spawn(_pt_2gpu_worker, args=(args.port, pt_tmp, args.parity_dir), nprocs=WORLD, join=True)
    with open(pt_tmp) as f:
        pt = json.load(f)
    os.unlink(pt_tmp)

    print("\n=== Suite 3: PyTorch 2.11 2x H100 NV18 8B FSDP2 Training (clean GPU per config) ===")
    training_pt: Dict[str, Any] = {}
    for idx, (S, use_fp8, steps) in enumerate([(2048, False, 5), (4096, False, 4), (2048, True, 5), (4096, True, 4)]):
        t_tmp = f"{args.out_json}.t{idx}_tmp.json"
        mp.spawn(_pt_train_worker, args=(args.port + 10 + idx, t_tmp, S, use_fp8, steps), nprocs=WORLD, join=True)
        with open(t_tmp) as f:
            training_pt.update(json.load(f))
        os.unlink(t_tmp)
    pt["training_8b"] = training_pt

    with open(args.aln_json) as f:
        aln = json.load(f)

    assert aln.get("active_handles") == 0, f"handle leak in Alien run: {aln.get('active_handles')}"

    # Merge Serving 70B with speedup ratios & achieved HBM3 TB/s / TFLOP/s
    s70_out: Dict[str, Any] = {}
    for k, av in aln["serving_70b"].items():
        pv = pt["serving_70b"].get(k)
        ms_key = "ttft_ms" if "prefill" in k else "ms_per_step"
        a_ms = av[ms_key]
        entry: Dict[str, Any] = {
            f"alien_{ms_key}": a_ms,
            "alien_tokens_per_second": av["tokens_per_second"],
            "alien_reps_ms": av["reps_ms"],
        }
        # Weight bytes per GPU (35.28B params/GPU): BF16=70.56GB, FP8=35.28GB, W4A16=17.64GB
        if "decode" in k:
            w_gb = 70.56 if k.startswith("bf16_") else (35.28 if k.startswith("fp8_") else 17.64)
            entry["alien_eff_hbm_tb_s_per_gpu"] = round(w_gb / a_ms, 2)
        else:
            seq = 2048 if "S2048" in k else 512
            # 2 * 70.6B * S FLOPs across 2 GPUs -> 70.6B * S FLOPs/GPU
            entry["alien_tflops_per_gpu"] = round((70.6 * seq) / a_ms, 1)
        if pv is not None:
            p_ms = pv[ms_key]
            entry[f"pytorch_{ms_key}"] = p_ms
            entry["pytorch_tokens_per_second"] = pv["tokens_per_second"]
            entry["pytorch_reps_ms"] = pv["reps_ms"]
            entry["speedup_vs_pytorch"] = round(p_ms / a_ms, 3)
        s70_out[k] = entry

    # Merge Training 8B with speedup ratios & achieved TFLOP/s per GPU (6 * 6.98B * global_toks / 2 GPUs)
    t8_out: Dict[str, Any] = {}
    for k, av in aln["training_8b"].items():
        pv = pt["training_8b"][k]
        a_ms, p_ms = av["ms_per_step"], pv["ms_per_step"]
        gtoks = 8192 if "S4096" in k else 4096
        # 6 * N_params * tokens_per_gpu (6.98B * (gtoks/2))
        flops_per_gpu = 6.0 * 6.98e9 * (gtoks / 2.0)
        t8_out[k] = {
            "global_tokens_per_step": gtoks,
            "alien_ms_per_step": a_ms,
            "alien_tokens_per_second": av["tokens_per_second"],
            "alien_reps_ms": av["reps_ms"],
            "alien_tflops_per_gpu": round(flops_per_gpu / (a_ms * 1e9), 1),
            "pytorch_ms_per_step": p_ms,
            "pytorch_tokens_per_second": pv["tokens_per_second"],
            "pytorch_reps_ms": pv["reps_ms"],
            "pytorch_tflops_per_gpu": round(flops_per_gpu / (p_ms * 1e9), 1),
            "speedup_vs_pytorch": round(p_ms / a_ms, 3),
        }

    prop = torch.cuda.get_device_properties(0)
    pt_nccl_ver = ".".join(str(x) for x in torch.cuda.nccl.version())
    aln_nccl_ver = parse_alien_nccl_version(aln["dist_pg_info"])
    aln_src = os.path.join(args.repo_root, "bench", "ml", "msl", "bench_msl_2xh100_sm90a_oss.aln")
    py_src = os.path.join(args.repo_root, "bench", "ml", "msl", "bench_msl_2xh100_sm90a_oss.py")

    result = {
        "benchmark": "msl14_2xh100_nv18_sm90a_oss",
        "hardware": {
            "gpu_name": prop.name,
            "gpu_count": torch.cuda.device_count(),
            "compute_capability": f"{prop.major}.{prop.minor}",
            "sm_count_per_gpu": prop.multi_processor_count,
            "hbm_gb_per_gpu": round(prop.total_memory / (1024 ** 3), 1),
            "total_hbm_gb": round(prop.total_memory * torch.cuda.device_count() / (1024 ** 3), 1),
            "interconnect": "NV18 (NVLink-4, 900 GB/s bidirectional)",
            "bf16_peak_tflops_per_gpu": 989.0,
            "fp8_peak_tflops_per_gpu": 1979.0,
            "hbm3_peak_tb_s_per_gpu": 3.35,
        },
        "software": {
            "pytorch_version": torch.__version__,
            "triton_version": triton.__version__,
            "cuda_version": torch.version.cuda,
            "pytorch_nccl_version": pt_nccl_ver,
            "alien_nccl_version": aln_nccl_ver,
            "alien_dist_pg_info": aln["dist_pg_info"],
        },
        "provenance": {
            "trials": 3,
            "aggregation": "median",
            "active_handles": aln["active_handles"],
            "aln_script_sha256": sha256_file(aln_src),
            "py_script_sha256": sha256_file(py_src),
        },
        "parity": pt["parity"],
        "suite1_sm90a_kernels": suite1,
        "suite2_serving_70b_tp2_nv18": s70_out,
        "suite3_training_8b_fsdp2_nv18": t8_out,
    }
    with open(args.out_json, "w") as f:
        json.dump(result, f, indent=2)
    print(f"\nWrote {args.out_json} successfully!")


if __name__ == "__main__":
    main()
