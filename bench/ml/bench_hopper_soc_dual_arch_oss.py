#!/usr/bin/env python3
"""Hopper (sm_90a) Microkernel + Ampere (sm_80) Regression & A-B-B-A Benchmark Driver.

Exercises Alien-ML's modular Hopper sm_90a kernels (ext/ml/hopper/) and existing Ampere sm_80
regression paths through libalien_ml_rt.so:
  - Regression tests covering cold-capture safety, typed f32 LSE vs Q/K/V overlap checks,
    RMSNorm unrounded FP32 numerator, 4-thread RMSNorm cache stress, FP8 BSHD v_scale separation,
    peaked-logit 256x E4M3 P scaling, extreme-logit Q=K=448 qk_scale=2 normalization, BF16
    nonpositive scale handling, and Grouped GEMM hostile + overlapping decreasing offsets
    ([0, 128, 0, 128] and [0, 128, 64, 128]) across both BF16 and F32 outputs.
  - Strict 3-round (6-sample) interleaved A-B-B-A CUDA-Graph benchmarks with identical per-replay
    Python loop + end-of-burst sync boundary and enforced matched BF16 reduction policy
    (ALIEN_ML_GEMM_FP32_REDUCTION=0 and allow_bf16_reduced_precision_reduction=True), verifying
    zero steady-state cuda_allocs and active_handles == 0.
  - Self-contained same-worker A-B-B-A comparison at FA3 S=2048 vs prior Alien sm_90a PTX via
    ALIEN_ML_DISABLE_HSOC_FA3=1, plus fail-closed --merge-dual-arch CLI mode.
"""
import argparse
import ctypes
import hashlib
import json
import math
import os
import statistics
import threading
import time
from typing import Any, Dict, List, Tuple


class RtFfiWgmmaGroupedGemmDesc(ctypes.Structure):
    _fields_ = [
        ("x_h", ctypes.c_uint64),
        ("w_h", ctypes.c_uint64),
        ("offsets_h", ctypes.c_uint64),
        ("bias_h", ctypes.c_uint64),
        ("alpha_h", ctypes.c_uint64),
        ("out_h", ctypes.c_uint64),
        ("G", ctypes.c_int64),
        ("total_M", ctypes.c_int64),
        ("K", ctypes.c_int64),
        ("N", ctypes.c_int64),
        ("ab_scale", ctypes.c_float),
        ("out_inv_scale", ctypes.c_float),
        ("epilogue", ctypes.c_uint32),
        ("reserved", ctypes.c_uint32),
    ]


class RtFfiTensorView(ctypes.Structure):
    _fields_ = [
        ("data", ctypes.c_void_p),
        ("dev_ptr", ctypes.c_uint64),
        ("handle", ctypes.c_uint64),
        ("numel", ctypes.c_int64),
        ("nbytes", ctypes.c_uint64),
        ("dtype", ctypes.c_int32),
        ("elem_bytes", ctypes.c_int32),
        ("device_type", ctypes.c_int32),
        ("device_id", ctypes.c_int32),
        ("read_only", ctypes.c_int32),
        ("reserved", ctypes.c_int32),
    ]


def configure_torch(torch: Any) -> None:
    torch.set_num_threads(1)
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    # Match Alien's default BF16 split-K reduction policy (ALIEN_ML_GEMM_FP32_REDUCTION=0).
    torch.backends.cuda.matmul.allow_bf16_reduced_precision_reduction = True


def capture_pt(torch: Any, fn, warmup: int = 8) -> Any:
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
    return g


def bind_lib(lib_so: str) -> ctypes.CDLL:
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
    lib.alien_ml_ffi_tensor_view.argtypes = [ctypes.c_void_p, ctypes.c_uint64, ctypes.POINTER(RtFfiTensorView)]
    lib.alien_ml_ffi_tensor_view.restype = ctypes.c_int32
    lib.alien_ml_dlpack_wrap_cuda.argtypes = [
        ctypes.c_void_p, ctypes.c_int32, ctypes.c_uint64, ctypes.c_int64, ctypes.POINTER(ctypes.c_uint64),
    ]
    lib.alien_ml_dlpack_wrap_cuda.restype = ctypes.c_int32
    lib.alien_ml_ffi_wgmma_prepare.argtypes = [ctypes.c_void_p]
    lib.alien_ml_ffi_wgmma_prepare.restype = ctypes.c_int32
    lib.alien_ml_ffi_wgmma_grouped_gemm.argtypes = [ctypes.c_void_p, ctypes.POINTER(RtFfiWgmmaGroupedGemmDesc)]
    lib.alien_ml_ffi_wgmma_grouped_gemm.restype = ctypes.c_int32
    return lib


def query_hardware(torch: Any, dev: Any) -> Dict[str, Any]:
    p = torch.cuda.get_device_properties(dev)
    mem_clk_khz, bus_bits, sm_clk_khz = 0, 0, 0
    try:
        cu_drv = ctypes.CDLL("libcuda.so.1")
        v = ctypes.c_int(0)
        if cu_drv.cuDeviceGetAttribute(ctypes.byref(v), 36, 0) == 0:
            mem_clk_khz = v.value
        if cu_drv.cuDeviceGetAttribute(ctypes.byref(v), 37, 0) == 0:
            bus_bits = v.value
        if cu_drv.cuDeviceGetAttribute(ctypes.byref(v), 13, 0) == 0:
            sm_clk_khz = v.value
    except Exception:
        pass
    hbm_peak_tb_s = round((mem_clk_khz * 1e3 * 2.0 * (bus_bits / 8.0)) / 1e12, 3) if (mem_clk_khz and bus_bits) else 0.0
    mb_src = torch.empty(128 * 1024 * 1024, device=dev, dtype=torch.uint8)
    mb_dst = torch.empty_like(mb_src)
    for _ in range(10):
        mb_dst.copy_(mb_src)
    torch.cuda.synchronize()
    t0 = time.perf_counter()
    for _ in range(100):
        mb_dst.copy_(mb_src)
    torch.cuda.synchronize()
    copy_ms = (time.perf_counter() - t0) * 1000.0 / 100.0
    copy_tb_s = round((2.0 * mb_src.nbytes) / (copy_ms * 1e9), 3)
    del mb_src, mb_dst
    sdpa_backends = {
        "cudnn_sdp_enabled": bool(torch.backends.cuda.cudnn_sdp_enabled()) if hasattr(torch.backends.cuda, "cudnn_sdp_enabled") else False,
        "flash_sdp_enabled": bool(torch.backends.cuda.flash_sdp_enabled()) if hasattr(torch.backends.cuda, "flash_sdp_enabled") else False,
        "mem_efficient_sdp_enabled": bool(torch.backends.cuda.mem_efficient_sdp_enabled()) if hasattr(torch.backends.cuda, "mem_efficient_sdp_enabled") else False,
        "math_sdp_enabled": bool(torch.backends.cuda.math_sdp_enabled()) if hasattr(torch.backends.cuda, "math_sdp_enabled") else False,
    }
    sdpa_observed = "unknown"
    try:
        from torch.nn.attention import SDPBackend, sdpa_kernel
        q_p = torch.randn(1, 32, 2048, 128, device=dev, dtype=torch.bfloat16)
        k_p = torch.randn(1, 8, 2048, 128, device=dev, dtype=torch.bfloat16)
        v_p = torch.randn(1, 8, 2048, 128, device=dev, dtype=torch.bfloat16)
        for name, be in [
            ("cudnn_attention", SDPBackend.CUDNN_ATTENTION),
            ("flash_attention", SDPBackend.FLASH_ATTENTION),
            ("efficient_attention", SDPBackend.EFFICIENT_ATTENTION),
            ("math", SDPBackend.MATH),
        ]:
            try:
                with sdpa_kernel([be]):
                    _ = torch.nn.functional.scaled_dot_product_attention(q_p, k_p, v_p, is_causal=False, enable_gqa=True)
                torch.cuda.synchronize()
                sdpa_observed = name
                break
            except Exception:
                pass
        del q_p, k_p, v_p
    except Exception:
        pass
    return {
        "gpu_name": p.name,
        "compute_capability": f"{p.major}.{p.minor}",
        "sm_count": p.multi_processor_count,
        "l2_cache_mb": p.L2_cache_size // (1024 * 1024),
        "mem_clock_khz": mem_clk_khz,
        "mem_bus_width_bits": bus_bits,
        "sm_clock_khz": sm_clk_khz,
        "hbm_peak_tb_s": hbm_peak_tb_s,
        "hbm_tensor_copy_roofline_tb_s": copy_tb_s,
        "sdpa_backends": sdpa_backends,
        "sdpa_observed_backend": sdpa_observed,
        "torch_version": torch.__version__.split("+")[0],
        "cuda_version": str(torch.version.cuda),
    }


def require(cond: Any, msg: str = "check failed") -> None:
    """Fail-closed check that cannot be stripped by python -O."""
    if not cond:
        raise RuntimeError(msg)


def self_check_eq(a: int, b: int) -> None:
    require(a == b, f"expected {b}, got {a}")


def check_parity(got: Any, ref: Any, min_cos: float, max_rel_l2: float, label: str) -> Tuple[float, float]:
    """Verify both directional cosine similarity and relative L2 magnitude error."""
    import torch
    from torch.nn import functional as F

    g = got.float().reshape(-1)
    r = ref.float().reshape(-1)
    require(bool(torch.isfinite(g).all()), f"{label}: non-finite values in output")
    cos = float(F.cosine_similarity(g, r, dim=0).item())
    rel_l2 = float((torch.linalg.norm(g - r) / (torch.linalg.norm(r) + 1e-8)).item())
    require(cos >= min_cos and rel_l2 <= max_rel_l2, f"{label}: cos={cos:.6f} (min {min_cos}), rel_l2={rel_l2:.6f} (max {max_rel_l2})")
    return round(cos, 6), round(rel_l2, 6)


def check_parity_regions(
    pairs: List[Tuple[str, Any, Any]], min_cos: float, max_rel_l2: float, label: str
) -> Tuple[float, float]:
    """Gate every slice independently so one accurate region cannot hide a localized failure."""
    require(len(pairs) > 0, f"{label}: empty parity region list")
    worst_cos, worst_rel = 1.0, 0.0
    for rname, got, ref in pairs:
        c, rl = check_parity(got, ref, min_cos, max_rel_l2, f"{label}[{rname}]")
        if c < worst_cos:
            worst_cos = c
        if rl > worst_rel:
            worst_rel = rl
    return worst_cos, worst_rel


def select_sdpa_backend(torch: Any, q: Any, k: Any, v: Any, is_causal: bool) -> Tuple[str, Any]:
    """Pick the highest-priority SDPA backend accepted for this exact shape and force it in capture."""
    from torch.nn import functional as F
    from torch.nn.attention import SDPBackend, sdpa_kernel

    for name, be in [
        ("cudnn_attention", SDPBackend.CUDNN_ATTENTION),
        ("flash_attention", SDPBackend.FLASH_ATTENTION),
        ("efficient_attention", SDPBackend.EFFICIENT_ATTENTION),
        ("math", SDPBackend.MATH),
    ]:
        try:
            with sdpa_kernel([be]):
                _ = F.scaled_dot_product_attention(q, k, v, is_causal=is_causal, enable_gqa=True)
            torch.cuda.synchronize()
            return name, be
        except Exception:
            pass
    raise RuntimeError(f"no PyTorch SDPA backend succeeded for shape {tuple(q.shape)} causal={is_causal}")


def spread_pct(samples: List[float], med: float) -> float:
    return round(100.0 * (max(samples) - min(samples)) / med, 1) if med > 0.0 else 0.0


def run_benchmark(lib_so: str) -> Dict[str, Any]:
    import torch
    from torch.nn import functional as F

    # Explicitly enforce matched BF16 split-K reduction policy on both Alien and PyTorch.
    os.environ["ALIEN_ML_GEMM_FP32_REDUCTION"] = "0"
    configure_torch(torch)
    script_sha = hashlib.sha256(open(os.path.abspath(__file__), "rb").read()).hexdigest()
    lib_sha = hashlib.sha256(open(os.path.abspath(lib_so), "rb").read()).hexdigest()
    dev = torch.device("cuda:0")
    torch.cuda.set_device(dev)
    torch.manual_seed(2026)
    p = torch.cuda.get_device_properties(dev)
    is_hopper = (p.major == 9 and p.minor == 0)
    hw = query_hardware(torch, dev)

    lib = bind_lib(lib_so)
    DT_F32, DT_I32, DT_BF16, DT_U8 = 0, 2, 8, 9
    st = lib.alien_ml_ffi_gpu_create(b"cuda", 0, 1)
    require(bool(st), "alien_ml_ffi_gpu_create failed")

    def upload_torch(t: Any, dt_enum: int, sess: Any = None) -> int:
        s_use = st if sess is None else sess
        c = t.detach().cpu().contiguous()
        h = ctypes.c_uint64(0)
        rc = lib.alien_ml_ffi_upload(s_use, dt_enum, ctypes.c_void_p(c.data_ptr()), c.numel(), ctypes.byref(h))
        require(rc == 0, f"upload failed rc={rc}")
        return int(h.value)

    def download_tensor(h: int, shape: Tuple[int, ...], dtype: Any, sess: Any = None) -> Any:
        s_use = st if sess is None else sess
        out = torch.empty(shape, dtype=dtype)
        nb = ctypes.c_uint64(0)
        rc = lib.alien_ml_ffi_download(s_use, h, ctypes.c_void_p(out.data_ptr()), out.nbytes, ctypes.byref(nb))
        require(rc == 0 and nb.value == out.nbytes, f"download failed rc={rc}")
        return out

    def rpc_raw(cmd: str, sess: Any = None) -> Tuple[int, str]:
        s_use = st if sess is None else sess
        b = cmd.encode()
        out = ctypes.create_string_buffer(4096)
        ol = ctypes.c_uint64(0)
        rc = lib.alien_ml_ffi_rpc(s_use, b, len(b), out, 4096, ctypes.byref(ol))
        return rc, out.value.decode()

    def rpc(cmd: str, sess: Any = None) -> str:
        rc, s = rpc_raw(cmd, sess=sess)
        require(rc == 0 and s.startswith("OK "), f"rpc {cmd} failed: {s}")
        return s.split(" ", 2)[2] if len(s.split(" ", 2)) > 2 else ""

    def parse_info(key: str) -> int:
        txt = rpc("V1 1 INFO")
        for tok in txt.split():
            if tok.startswith(key + "="):
                return int(tok.split("=", 1)[1])
        raise RuntimeError(f"missing INFO counter {key!r} in {txt!r}")

    def capture_aln_counted(fn, keys: Tuple[str, ...] = (), warmup: int = 5) -> Tuple[int, Dict[str, int]]:
        """Capture graph and take BOTH counter snapshots strictly inside cgraph_begin..cgraph_end."""
        for _ in range(warmup):
            fn()
        lib.alien_ml_ffi_cuda_sync(st)
        require(lib.alien_ml_ffi_cgraph_begin(st) == 0, "cgraph_begin failed")
        before = {k: parse_info(k) for k in keys}
        fn()
        deltas = {k: parse_info(k) - before[k] for k in keys}
        gid = ctypes.c_int32(-1)
        require(lib.alien_ml_ffi_cgraph_end(st, ctypes.byref(gid)) == 0, "cgraph_end failed")
        require(lib.alien_ml_ffi_cgraph_launch_ex(st, gid.value, 1, 5) == 0, "cgraph_launch warmup failed")
        return gid.value, deltas

    def capture_aln(fn, warmup: int = 5) -> int:
        gid, _ = capture_aln_counted(fn, (), warmup=warmup)
        return gid

    def abba_pair(gid: int, g_pt: Any, iters: int = 30) -> Tuple[float, float, List[float], List[float]]:
        """Matched per-replay Python loop + end-of-burst device sync on both Alien and PyTorch."""
        allocs_before = parse_info("cuda_allocs")

        def run_aln() -> float:
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            for _ in range(iters):
                require(lib.alien_ml_ffi_cgraph_launch_ex(st, gid, 0, 1) == 0, "cgraph_launch failed")
            torch.cuda.synchronize()
            return round((time.perf_counter() - t0) * 1000.0 / iters, 4)

        def run_pt() -> float:
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            for _ in range(iters):
                g_pt.replay()
            torch.cuda.synchronize()
            return round((time.perf_counter() - t0) * 1000.0 / iters, 4)

        ra: List[float] = []
        rb: List[float] = []
        for _ in range(3):
            ra.append(run_aln())
            rb.append(run_pt())
            rb.append(run_pt())
            ra.append(run_aln())
        allocs_after = parse_info("cuda_allocs")
        require(allocs_after == allocs_before, f"steady-state alloc: {allocs_before} -> {allocs_after}")
        return round(statistics.median(ra), 4), round(statistics.median(rb), 4), ra, rb

    def abba_aln_pair(gid_a: int, gid_b: int, iters: int = 30) -> Tuple[float, float, List[float], List[float]]:
        allocs_before = parse_info("cuda_allocs")

        def run_gid(gid: int) -> float:
            torch.cuda.synchronize()
            t0 = time.perf_counter()
            for _ in range(iters):
                require(lib.alien_ml_ffi_cgraph_launch_ex(st, gid, 0, 1) == 0, "cgraph_launch failed")
            torch.cuda.synchronize()
            return round((time.perf_counter() - t0) * 1000.0 / iters, 4)

        ra: List[float] = []
        rb: List[float] = []
        for _ in range(3):
            ra.append(run_gid(gid_a))
            rb.append(run_gid(gid_b))
            rb.append(run_gid(gid_b))
            ra.append(run_gid(gid_a))
        allocs_after = parse_info("cuda_allocs")
        require(allocs_after == allocs_before, f"steady-state alloc: {allocs_before} -> {allocs_after}")
        return round(statistics.median(ra), 4), round(statistics.median(rb), 4), ra, rb

    # ---- Regression gates ----
    reg_passed: List[str] = []
    if is_hopper:
        st_cold = lib.alien_ml_ffi_gpu_create(b"cuda", 0, 1)
        require(bool(st_cold), "cold session create failed")
        q_c = upload_torch(torch.zeros((1, 128, 4, 128), dtype=torch.uint8), DT_U8, sess=st_cold)
        k_c = upload_torch(torch.zeros((1, 128, 2, 128), dtype=torch.uint8), DT_U8, sess=st_cold)
        v_c = upload_torch(torch.zeros((1, 128, 2, 128), dtype=torch.uint8), DT_U8, sess=st_cold)
        o_c = int(rpc(f"V1 1 ALLOC bf16 {1 * 128 * 4 * 128}", sess=st_cold))
        l_c = int(rpc(f"V1 1 ALLOC f32 {1 * 4 * 128}", sess=st_cold))
        # Test typed f32 overlapping views against Q, K, and V independently (exercises rt_flash_b128_overlap).
        for src_h in [q_c, k_c, v_c]:
            tv = RtFfiTensorView()
            require(lib.alien_ml_ffi_tensor_view(st_cold, src_h, ctypes.byref(tv)) == 0, "tensor_view failed")
            l_alias = ctypes.c_uint64(0)
            require(lib.alien_ml_dlpack_wrap_cuda(st_cold, DT_F32, tv.dev_ptr, 1 * 4 * 128, ctypes.byref(l_alias)) == 0, "dlpack_wrap_cuda failed")
            _, msg_al = rpc_raw(
                f"V1 1 FLASH_ATTN_FP8_FWD {q_c} {k_c} {v_c} {o_c} {l_alias.value} 1 4 2 128 128 128 0.088388 1.0 0 bshd",
                sess=st_cold,
            )
            require("ERR_INVALID_ARG" in msg_al, f"expected overlap ERR_INVALID_ARG, got {msg_al}")
            lib.alien_ml_ffi_free(st_cold, l_alias.value)
        require(lib.alien_ml_ffi_cgraph_begin(st_cold) == 0, "cold cgraph_begin failed")
        _, msg_cap = rpc_raw(f"V1 1 FLASH_ATTN_FP8_FWD {q_c} {k_c} {v_c} {o_c} {l_c} 1 4 2 128 128 128 0.088388 1.0 0 bshd", sess=st_cold)
        require("ERR_CAPTURE" in msg_cap, f"expected ERR_CAPTURE, got {msg_cap}")
        gid_bad = ctypes.c_int32(-1)
        lib.alien_ml_ffi_cgraph_end(st_cold, ctypes.byref(gid_bad))
        rpc(f"V1 1 FLASH_ATTN_FP8_FWD {q_c} {k_c} {v_c} {o_c} {l_c} 1 4 2 128 128 128 0.088388 1.0 0 bshd", sess=st_cold)
        for h in [q_c, k_c, v_c, o_c, l_c]:
            lib.alien_ml_ffi_free(st_cold, h)
        lib.alien_ml_ffi_destroy(st_cold)
        reg_passed.append("cold_capture_recovery_and_typed_lse_qkv_overlap")

    rpc("V1 1 FLASH_ATTN_PREPARE")
    rpc("V1 1 FP8_LT_PREPARE 0")
    require(lib.alien_ml_ffi_wgmma_prepare(st) == 0, "wgmma_prepare failed")

    for D_t, with_xs in [(8192, True), (8192, False), (4096, True)]:
        xh = upload_torch(torch.full((4, D_t), 1.0, dtype=torch.bfloat16), DT_BF16)
        rh = upload_torch(torch.full((4, D_t), 1.0 / 256.0, dtype=torch.bfloat16), DT_BF16)
        wh = upload_torch(torch.full((D_t,), 1.0, dtype=torch.bfloat16), DT_BF16)
        xsh = int(rpc(f"V1 1 ALLOC bf16 {4 * D_t}")) if with_xs else 0
        yh = int(rpc(f"V1 1 ALLOC bf16 {4 * D_t}"))
        rms_b = parse_info("hsoc_rms_launches")
        rpc(f"V1 1 XFORM_RESIDUAL_RMSNORM_FWD {xh} {rh} 0 {wh} {xsh} {yh} 0 4 {D_t} 1e-5")
        if is_hopper:
            require(parse_info("hsoc_rms_launches") == rms_b + 1, "expected observed Hopper RMSNorm launch")
        got_y = download_tensor(yh, (4, D_t), torch.bfloat16)
        require(bool(torch.allclose(got_y.float(), torch.ones_like(got_y.float()), atol=1e-5)), "rmsnorm unrounded mismatch")
        for h in [xh, rh, wh, yh] + ([xsh] if xsh else []):
            lib.alien_ml_ffi_free(st, h)
    reg_passed.append("rmsnorm_unrounded_fp32_numerator")

    mt_errs: List[str] = []

    def _mt_worker() -> None:
        try:
            for _ in range(3):
                s_t = lib.alien_ml_ffi_gpu_create(b"cuda", 0, 1)
                require(bool(s_t), "MT session create failed")
                x_m = upload_torch(torch.ones((2, 8192), dtype=torch.bfloat16), DT_BF16, sess=s_t)
                r_m = upload_torch(torch.full((2, 8192), 1.0 / 256.0, dtype=torch.bfloat16), DT_BF16, sess=s_t)
                w_m = upload_torch(torch.ones((8192,), dtype=torch.bfloat16), DT_BF16, sess=s_t)
                xs_m = int(rpc("V1 1 ALLOC bf16 16384", sess=s_t))
                y_m = int(rpc("V1 1 ALLOC bf16 16384", sess=s_t))
                rpc(f"V1 1 XFORM_RESIDUAL_RMSNORM_FWD {x_m} {r_m} 0 {w_m} {xs_m} {y_m} 0 2 8192 1e-5", sess=s_t)
                got = download_tensor(y_m, (2, 8192), torch.bfloat16, sess=s_t)
                require(abs(got[0, 0].item() - 1.0) < 1e-5, f"MT RMSNorm drift: {got[0, 0].item()}")
                for h in [x_m, r_m, w_m, xs_m, y_m]:
                    lib.alien_ml_ffi_free(s_t, h)
                lib.alien_ml_ffi_destroy(s_t)
        except Exception as ex:
            mt_errs.append(repr(ex))

    threads = [threading.Thread(target=_mt_worker) for _ in range(4)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    require(not mt_errs, f"MT RMSNorm failed: {mt_errs}")
    reg_passed.append("rmsnorm_4thread_cache_stress")

    if is_hopper:
        for Sk_t in [256, 4224]:
            B_t, H_t, Hkv_t, Sq_t, D_t = 1, 4, 2, 256, 128
            q_t = (torch.randn(B_t, Sq_t, H_t, D_t, device=dev) * 0.4).to(torch.float8_e4m3fn)
            k_t = (torch.randn(B_t, Sk_t, Hkv_t, D_t, device=dev) * 0.4).to(torch.float8_e4m3fn)
            v_t = (torch.randn(B_t, Sk_t, Hkv_t, D_t, device=dev) * 0.4).to(torch.float8_e4m3fn)
            qf32 = q_t.float().transpose(1, 2)
            kf32 = k_t.float().transpose(1, 2).repeat_interleave(H_t // Hkv_t, dim=1)
            vf32 = v_t.float().transpose(1, 2).repeat_interleave(H_t // Hkv_t, dim=1)
            qks_t = 1.0 / math.sqrt(D_t)
            logits = torch.matmul(qf32, kf32.transpose(-1, -2)) * qks_t
            ref_lse = torch.logsumexp(logits, dim=-1).cpu()
            ref_o1 = torch.matmul(torch.softmax(logits, dim=-1), vf32).transpose(1, 2).cpu()
            qh, kh, vh = upload_torch(q_t.view(torch.uint8), DT_U8), upload_torch(k_t.view(torch.uint8), DT_U8), upload_torch(v_t.view(torch.uint8), DT_U8)
            oh = int(rpc(f"V1 1 ALLOC bf16 {B_t * Sq_t * H_t * D_t}"))
            lh = int(rpc(f"V1 1 ALLOC f32 {B_t * H_t * Sq_t}"))
            for vs_t in [0.05, 0.0, 2.5]:
                rpc(f"V1 1 FLASH_ATTN_FP8_FWD {qh} {kh} {vh} {oh} {lh} {B_t} {H_t} {Hkv_t} {Sq_t} {Sk_t} {D_t} {qks_t} {vs_t} 0 bshd")
                got_o = download_tensor(oh, (B_t, Sq_t, H_t, D_t), torch.bfloat16).float()
                got_l = download_tensor(lh, (B_t, H_t, Sq_t), torch.float32)
                require((got_l - ref_lse).abs().max().item() < 0.05, "fp8 v_scale LSE drift")
                if vs_t == 0.0:
                    require(got_o.abs().max().item() == 0.0, "fp8 v_scale=0 nonzero output")
                else:
                    check_parity(got_o, ref_o1 * vs_t, 0.995, 0.10, f"fp8_vscale_{Sk_t}_{vs_t}")
            for h in [qh, kh, vh, oh, lh]:
                lib.alien_ml_ffi_free(st, h)
        reg_passed.append("fp8_bshd_v_scale_separation_sk256_sk4224")

        q_p = torch.zeros((1, 128, 2, 128), dtype=torch.float32)
        k_p = torch.zeros((1, 128, 2, 128), dtype=torch.float32)
        v_p = torch.zeros((1, 128, 2, 128), dtype=torch.float32)
        q_p[:, :, :, 0] = 4.0
        k_p[:, 64:, :, 0] = -2.0
        v_p[:, 64:, :, 0] = 1.0
        qh = upload_torch(q_p.to(torch.float8_e4m3fn).view(torch.uint8), DT_U8)
        kh = upload_torch(k_p.to(torch.float8_e4m3fn).view(torch.uint8), DT_U8)
        vh = upload_torch(v_p.to(torch.float8_e4m3fn).view(torch.uint8), DT_U8)
        oh = int(rpc(f"V1 1 ALLOC bf16 {128 * 2 * 128}"))
        lh = int(rpc(f"V1 1 ALLOC f32 {2 * 128}"))
        f8_b = parse_info("hsoc_fa3_fp8_launches")
        rpc(f"V1 1 FLASH_ATTN_FP8_FWD {qh} {kh} {vh} {oh} {lh} 1 2 2 128 128 128 1.0 1.0 0 bshd")
        require(parse_info("hsoc_fa3_fp8_launches") == f8_b + 1, "peaked-logit test did not hit alien_hopper_fa3_fp8_bc128")
        got_p = download_tensor(oh, (1, 128, 2, 128), torch.bfloat16).float()
        exp_val = math.exp(-8.0) / (1.0 + math.exp(-8.0))
        require(exp_val * 0.7 < got_p[:, :, :, 0].mean().item() < exp_val * 1.3, "peaked-logit FP8 drift")
        for h in [qh, kh, vh, oh, lh]:
            lib.alien_ml_ffi_free(st, h)
        # Extreme-logit & large-finite normalization checks (FP8 & BF16, multi-tile S=256):
        # covers qk_scale=2.0, 1e4, 1e30 (large finite FMA cancellation regime), and 1e31 (overflow)!
        for seq_ex, qks_ex in [(128, 2.0), (256, 1e4), (256, 1e30), (256, 1e31)]:
            q_ex = torch.full((1, seq_ex, 2, 128), 448.0, dtype=torch.float32).to(torch.float8_e4m3fn)
            k_ex = torch.full((1, seq_ex, 2, 128), 448.0, dtype=torch.float32).to(torch.float8_e4m3fn)
            v_ex = torch.full((1, seq_ex, 2, 128), 1.0, dtype=torch.float32).to(torch.float8_e4m3fn)
            qh = upload_torch(q_ex.view(torch.uint8), DT_U8)
            kh = upload_torch(k_ex.view(torch.uint8), DT_U8)
            vh = upload_torch(v_ex.view(torch.uint8), DT_U8)
            oh = int(rpc(f"V1 1 ALLOC bf16 {seq_ex * 2 * 128}"))
            lh = int(rpc(f"V1 1 ALLOC f32 {2 * seq_ex}"))
            f8_b = parse_info("hsoc_fa3_fp8_launches")
            rpc(f"V1 1 FLASH_ATTN_FP8_FWD {qh} {kh} {vh} {oh} {lh} 1 2 2 {seq_ex} {seq_ex} 128 {qks_ex} 1.0 0 bshd")
            require(parse_info("hsoc_fa3_fp8_launches") == f8_b + 1, f"extreme-logit FP8 test S={seq_ex} qks={qks_ex} did not hit alien_hopper_fa3_fp8_bc128")
            got_ex = download_tensor(oh, (1, seq_ex, 2, 128), torch.bfloat16).float()
            require(bool(torch.isfinite(got_ex).all()), f"extreme-logit FP8 S={seq_ex} qks={qks_ex} non-finite")
            require(abs(got_ex.mean().item() - 1.0) < 0.02 and (got_ex - 1.0).abs().max().item() < 0.02,
                    f"extreme-logit FP8 FA3 drift (S={seq_ex}, qks={qks_ex}): mean={got_ex.mean().item()}")
            for h in [qh, kh, vh, oh, lh]:
                lib.alien_ml_ffi_free(st, h)
        for qval_bf, kval_bf, qks_bf in [
            (50000.0, 50000.0, 1.0 / math.sqrt(128.0)),
            (448.0, 448.0, 1e30),
            (50000.0, 50000.0, 1e30),
            (1e15, -1e15, 1.0 / math.sqrt(128.0)),
        ]:
            q_ex = torch.full((1, 256, 2, 128), qval_bf, dtype=torch.bfloat16)
            k_ex = torch.full((1, 256, 2, 128), kval_bf, dtype=torch.bfloat16)
            v_ex = torch.full((1, 256, 2, 128), 1.0, dtype=torch.bfloat16)
            qh, kh, vh = upload_torch(q_ex, DT_BF16), upload_torch(k_ex, DT_BF16), upload_torch(v_ex, DT_BF16)
            oh = int(rpc(f"V1 1 ALLOC bf16 {256 * 2 * 128}"))
            lh = int(rpc(f"V1 1 ALLOC f32 {2 * 256}"))
            bf_b = parse_info("hsoc_fa3_bf16_launches")
            rpc(f"V1 1 FLASH_ATTN_FWD {qh} {kh} {vh} {oh} {lh} 0 1 2 2 256 256 128 {qks_bf} 0 bshd")
            require(parse_info("hsoc_fa3_bf16_launches") == bf_b + 1, f"large-finite BF16 test q={qval_bf} k={kval_bf} qks={qks_bf} did not hit alien_hopper_fa3_bf16_s2q2")
            got_ex = download_tensor(oh, (1, 256, 2, 128), torch.bfloat16).float()
            require(bool(torch.isfinite(got_ex).all()), f"large-finite BF16 q={qval_bf} k={kval_bf} qks={qks_bf} non-finite")
            require(abs(got_ex.mean().item() - 1.0) < 0.02 and (got_ex - 1.0).abs().max().item() < 0.02,
                    f"large-finite BF16 FA3 drift (q={qval_bf}, k={kval_bf}, qks={qks_bf}): mean={got_ex.mean().item()}")
            for h in [qh, kh, vh, oh, lh]:
                lib.alien_ml_ffi_free(st, h)
        reg_passed.append("fa3_fp8_and_bf16_peaked_large_finite_pos_neg_1e30_and_overflow_1e31")

        q_n = torch.randn(1, 128, 4, 128, device=dev, dtype=torch.bfloat16) * 0.5
        k_n = torch.randn(1, 128, 2, 128, device=dev, dtype=torch.bfloat16) * 0.5
        v_n = torch.randn(1, 128, 2, 128, device=dev, dtype=torch.bfloat16) * 0.5
        qh, kh, vh = upload_torch(q_n, DT_BF16), upload_torch(k_n, DT_BF16), upload_torch(v_n, DT_BF16)
        oh = int(rpc(f"V1 1 ALLOC bf16 {128 * 4 * 128}"))
        lh = int(rpc(f"V1 1 ALLOC f32 {4 * 128}"))
        for sc_n in [0.0, -0.088388]:
            for c_n in [0, 1]:
                rpc(f"V1 1 FLASH_ATTN_FWD {qh} {kh} {vh} {oh} {lh} 0 1 4 2 128 128 128 {sc_n} {c_n} bshd")
                got_n = download_tensor(oh, (1, 128, 4, 128), torch.bfloat16).float()
                require(bool(torch.isfinite(got_n).all()), "nonpositive scale non-finite")
                qf = q_n.float().transpose(1, 2)
                kf = k_n.float().transpose(1, 2).repeat_interleave(2, dim=1)
                vf = v_n.float().transpose(1, 2).repeat_interleave(2, dim=1)
                lg = torch.matmul(qf, kf.transpose(-1, -2)) * sc_n
                if c_n:
                    lg = lg.masked_fill(torch.triu(torch.ones(128, 128, device=dev, dtype=torch.bool), diagonal=1), float("-inf"))
                ref_n = torch.matmul(torch.softmax(lg, dim=-1), vf).transpose(1, 2).cpu()
                require((got_n - ref_n).abs().max().item() < 0.02, "nonpositive scale max-abs drift")
        for h in [qh, kh, vh, oh, lh]:
            lib.alien_ml_ffi_free(st, h)
        reg_passed.append("bf16_bshd_nonpositive_scale")

    # Hostile + overlapping decreasing offsets must deterministically match CPU overwrite order
    # across ALL paths with directly observed counters: modular Hopper TMA (hsoc_gg_launches),
    # legacy Hopper TMA (legacy_gg_tma_launches), and non-TMA fallback (legacy_gg_fb_launches on
    # H100 sm_89 and A100 sm_80), covering BOTH BF16 (BF16/F32 out) AND FP8 E4M3 (BF16/F32/E4M3 out)!
    ovl_cases = (
        [
            (256, 256, "0", "hsoc_gg_launches", "hsoc_tma"),
            (256, 256, "1", "legacy_gg_tma_launches", "legacy_tma"),
            (7, 128, "0", "legacy_gg_fb_launches", "fb_sm89"),
        ]
        if is_hopper else
        [(7, 128, "0", "legacy_gg_fb_launches", "fb_sm80")]
    )
    ovl_in_dts = ["bf16", "e4m3"]
    for in_dt in ovl_in_dts:
        is_in_fp8 = (in_dt == "e4m3")
        for k_ovl, n_ovl, dis_gg, exp_ctr, tag_ovl in ovl_cases:
            os.environ["ALIEN_ML_DISABLE_HSOC_GG"] = dis_gg
            if is_in_fp8:
                x_g = (torch.randn(256, k_ovl, device=dev) * 0.4).to(torch.float8_e4m3fn)
                w_g = (torch.randn(3, n_ovl, k_ovl, device=dev) * 0.4).to(torch.float8_e4m3fn)
                xh, wh = upload_torch(x_g.view(torch.uint8), DT_U8), upload_torch(w_g.view(torch.uint8), DT_U8)
                oh_bf = int(rpc(f"V1 1 ALLOC bf16 {256 * n_ovl}"))
                oh_f32 = int(rpc(f"V1 1 ALLOC f32 {256 * n_ovl}"))
                oh_u8 = int(rpc(f"V1 1 ALLOC u8 {256 * n_ovl}"))
                out_specs = [(oh_bf, torch.bfloat16, "bf16"), (oh_f32, torch.float32, "f32"), (oh_u8, torch.uint8, "e4m3")]
            else:
                x_g = torch.randn(256, k_ovl, device=dev, dtype=torch.bfloat16) * 0.25
                w_g = torch.randn(3, n_ovl, k_ovl, device=dev, dtype=torch.bfloat16) * 0.25
                xh, wh = upload_torch(x_g, DT_BF16), upload_torch(w_g, DT_BF16)
                oh_bf = int(rpc(f"V1 1 ALLOC bf16 {256 * n_ovl}"))
                oh_f32 = int(rpc(f"V1 1 ALLOC f32 {256 * n_ovl}"))
                oh_u8 = 0
                out_specs = [(oh_bf, torch.bfloat16, "bf16"), (oh_f32, torch.float32, "f32")]
            for oh_cur, out_dt_pt, out_tag in out_specs:
                for offs_list, ref_slices in [
                    ([-5, 128, 64, 999999], [(0, 64, 0), (64, 256, 2)]),
                    ([0, 128, 0, 128], [(0, 128, 2)]),
                    ([0, 128, 64, 128], [(0, 64, 0), (64, 128, 2)]),
                ]:
                    offs_bad = torch.tensor(offs_list, dtype=torch.int32)
                    offh = upload_torch(offs_bad, DT_I32)
                    desc_b = RtFfiWgmmaGroupedGemmDesc(
                        x_h=xh, w_h=wh, offsets_h=offh, bias_h=0, alpha_h=0, out_h=oh_cur,
                        G=3, total_M=256, K=k_ovl, N=n_ovl, ab_scale=1.0, out_inv_scale=1.0, epilogue=0, reserved=0,
                    )
                    c_before = {c: parse_info(c) for c in ("hsoc_gg_launches", "legacy_gg_tma_launches", "legacy_gg_fb_launches")}
                    require(lib.alien_ml_ffi_wgmma_grouped_gemm(st, ctypes.byref(desc_b)) == 0, f"grouped_gemm overlap launch failed ({in_dt}_{out_tag}_{tag_ovl})")
                    c_delta = {c: parse_info(c) - c_before[c] for c in c_before}
                    for c, dv in c_delta.items():
                        want = 1 if c == exp_ctr else 0
                        require(dv == want, f"overlap path {tag_ovl} ({in_dt}->{out_tag}) counter {c} delta={dv}, expected {want}")
                    raw_g = download_tensor(oh_cur, (256, n_ovl), out_dt_pt)
                    got_g = raw_g.view(torch.float8_e4m3fn).float() if out_tag == "e4m3" else raw_g.float()
                    for r0, r1, g_win in ref_slices:
                        ref_s = torch.matmul(x_g[r0:r1].float(), w_g[g_win].t().float()).cpu()
                        check_parity(
                            got_g[r0:r1], ref_s,
                            0.995 if (is_in_fp8 or out_tag == "e4m3") else 0.9995,
                            0.08 if out_tag == "e4m3" else (0.04 if is_in_fp8 else 0.02),
                            f"gg_ovl_{tag_ovl}_{in_dt}_{out_tag}_{offs_list}_{r0}:{r1}",
                        )
                    lib.alien_ml_ffi_free(st, offh)
            for h in [xh, wh, oh_bf, oh_f32] + ([oh_u8] if oh_u8 else []):
                lib.alien_ml_ffi_free(st, h)
    os.environ["ALIEN_ML_DISABLE_HSOC_GG"] = "0"
    reg_passed.append("grouped_gemm_hostile_and_overlapping_offsets_all_paths_bf16_and_fp8_all_out_dtypes")

    # ---- A-B-B-A Benchmarks ----
    results: Dict[str, Any] = {
        "py_script_sha256": script_sha,
        "libalien_ml_rt_sha256": lib_sha,
        "hardware": hw,
        "regression_tests_passed": reg_passed,
        "residual_rmsnorm_bf16": {},
        "dense_gemm": {},
        "persistent_grouped_gemm": {},
        "persistent_fa3_d128": {},
    }

    # 1. residual_rmsnorm BF16
    for M, D in [(8192, 8192), (8192, 4096), (8192, 5120)]:
        xp = torch.randn(M, D, device=dev, dtype=torch.bfloat16)
        rp = torch.randn(M, D, device=dev, dtype=torch.bfloat16)
        wp = torch.randn(D, device=dev, dtype=torch.bfloat16) * 0.1 + 1.0
        xh, rh, wh = upload_torch(xp, DT_BF16), upload_torch(rp, DT_BF16), upload_torch(wp, DT_BF16)
        xsh = int(rpc(f"V1 1 ALLOC bf16 {M * D}"))
        yh = int(rpc(f"V1 1 ALLOC bf16 {M * D}"))
        gid, rms_d = capture_aln_counted(
            lambda: rpc(f"V1 1 XFORM_RESIDUAL_RMSNORM_FWD {xh} {rh} 0 {wh} {xsh} {yh} 0 {M} {D} 1e-5"),
            ("hsoc_rms_launches",),
        )
        if is_hopper:
            require(rms_d["hsoc_rms_launches"] == 1, f"H100 RMSNorm {M}x{D} graph capture did not launch alien_hopper_res_rmsnorm_bf16")
        obs_rms = "alien_hopper_res_rmsnorm_bf16" if rms_d["hsoc_rms_launches"] == 1 else "rt_xf_fast"
        ref_y = F.rms_norm(xp + rp, (D,), wp, 1e-5).cpu()
        aln_y = download_tensor(yh, (M, D), torch.bfloat16)
        mid_r = M // 2
        cos_r, rel_r = check_parity_regions(
            [("first", aln_y[:16], ref_y[:16]), ("mid", aln_y[mid_r:mid_r + 16], ref_y[mid_r:mid_r + 16]), ("last", aln_y[-16:], ref_y[-16:])],
            0.99999, 0.01, f"rmsnorm_{M}x{D}",
        )
        fn_rrn = torch.compile(lambda x, r, w: (x + r, F.rms_norm(x + r, (D,), w, 1e-5)))
        g_pt = capture_pt(torch, lambda: fn_rrn(xp, rp, wp))
        ma, mp, ra, rb = abba_pair(gid, g_pt, iters=200)
        lib.alien_ml_ffi_cgraph_free(st, gid)
        for h in [xh, rh, wh, xsh, yh]:
            lib.alien_ml_ffi_free(st, h)
        del g_pt, xp, rp, wp, ref_y, aln_y
        bw_a = round((4 * M * D * 2) / (ma * 1e9), 3)
        bw_p = round((4 * M * D * 2) / (mp * 1e9), 3)
        results["residual_rmsnorm_bf16"][f"{M}x{D}"] = {
            "observed_kernel": obs_rms,
            "alien_ms": ma,
            "alien_spread_pct": spread_pct(ra, ma),
            "alien_hbm_tb_s": bw_a,
            "pytorch_ms": mp,
            "pytorch_hbm_tb_s": bw_p,
            "speedup_vs_pytorch": round(mp / ma, 3),
            "ratio_vs_tensor_copy": round(bw_a / hw["hbm_tensor_copy_roofline_tb_s"], 3) if hw["hbm_tensor_copy_roofline_tb_s"] else 0.0,
            "pct_hbm_peak": round(100.0 * bw_a / hw["hbm_peak_tb_s"], 1) if hw["hbm_peak_tb_s"] else 0.0,
            "cosine_parity": cos_r,
            "rel_l2_err": rel_r,
            "raw_alien_ms": ra,
            "raw_pytorch_ms": rb,
        }

    # 2. Dense GEMM BF16 & FP8 (matched BF16 reduction policy + matched fast_accum=0 and fast_accum=1)
    sa_h = int(rpc("V1 1 FILL f32 1 1.0"))
    sb_h = int(rpc("V1 1 FILL f32 1 1.0"))
    sa_pt = torch.tensor(1.0, device=dev, dtype=torch.float32)
    sb_pt = torch.tensor(1.0, device=dev, dtype=torch.float32)
    for M, K, N in [(4096, 4096, 4096), (8192, 8192, 8192), (8192, 8192, 28672)]:
        flops = 2.0 * M * K * N
        xa = torch.randn(M, K, device=dev, dtype=torch.bfloat16) * 0.25
        xb_nk = torch.randn(N, K, device=dev, dtype=torch.bfloat16) * 0.25
        xb = xb_nk.t()
        ah, bh = upload_torch(xa, DT_BF16), upload_torch(xb_nk, DT_BF16)
        ch = int(rpc(f"V1 1 ALLOC bf16 {M * N}"))
        gid = capture_aln(lambda: rpc(f"V1 1 XFORM_GEMM {ah} {bh} {ch} 1 {M} {N} {K} 0 1 {K} {K} {N} 0 0 0 1.0 0.0"))
        ref_bf = torch.matmul(xa, xb).cpu()
        aln_bf = download_tensor(ch, (M, N), torch.bfloat16)
        mid = M // 2
        cos_bf, rel_bf = check_parity_regions(
            [("first", aln_bf[:16], ref_bf[:16]), ("mid", aln_bf[mid:mid + 16], ref_bf[mid:mid + 16]), ("last", aln_bf[-16:], ref_bf[-16:])],
            0.9999, 0.02, f"dense_bf16_{M}x{K}x{N}",
        )
        del ref_bf, aln_bf
        g_pt = capture_pt(torch, lambda: torch.matmul(xa, xb))
        ma, mp, ra, rb = abba_pair(gid, g_pt, iters=25 if flops < 2e12 else 15)
        lib.alien_ml_ffi_cgraph_free(st, gid)
        for h in [ah, bh, ch]:
            lib.alien_ml_ffi_free(st, h)
        del g_pt
        results["dense_gemm"][f"bf16_{M}x{K}x{N}"] = {
            "observed_kernel": "cublas_cublaslt_bf16",
            "alien_ms": ma, "alien_spread_pct": spread_pct(ra, ma),
            "alien_tflops": round(flops / (ma * 1e9), 1),
            "pytorch_ms": mp, "pytorch_tflops": round(flops / (mp * 1e9), 1),
            "speedup_vs_pytorch": round(mp / ma, 3),
            "cosine_parity": cos_bf, "rel_l2_err": rel_bf,
            "raw_alien_ms": ra, "raw_pytorch_ms": rb,
        }
        if is_hopper:
            xa8 = xa.to(torch.float8_e4m3fn)
            xb8_nk = xb_nk.to(torch.float8_e4m3fn)
            xb8 = xb8_nk.t()
            ah8, bh8 = upload_torch(xa8.view(torch.uint8), DT_U8), upload_torch(xb8_nk.view(torch.uint8), DT_U8)
            dh8 = int(rpc(f"V1 1 ALLOC bf16 {M * N}"))
            for fa_flag in [0, 1]:
                gid, f8_d = capture_aln_counted(
                    lambda: rpc(f"V1 1 FP8_LT_GEMM {ah8} {bh8} {dh8} {sa_h} {sb_h} {M} {N} {K} {fa_flag}"),
                    ("hsoc_gg_launches",),
                )
                obs_f8 = "alien_hopper_ggemm_fp8_c1" if f8_d["hsoc_gg_launches"] == 1 else "cublaslt_fp8"
                ref_f8 = torch._scaled_mm(xa8, xb8, scale_a=sa_pt, scale_b=sb_pt, out_dtype=torch.bfloat16, use_fast_accum=bool(fa_flag)).cpu()
                aln_f8 = download_tensor(dh8, (M, N), torch.bfloat16)
                cos_f8, rel_f8 = check_parity_regions(
                    [("first", aln_f8[:16], ref_f8[:16]), ("mid", aln_f8[mid:mid + 16], ref_f8[mid:mid + 16]), ("last", aln_f8[-16:], ref_f8[-16:])],
                    0.999, 0.05, f"dense_fp8_fa{fa_flag}_{M}x{K}x{N}",
                )
                del ref_f8, aln_f8
                g_pt = capture_pt(torch, lambda: torch._scaled_mm(xa8, xb8, scale_a=sa_pt, scale_b=sb_pt, out_dtype=torch.bfloat16, use_fast_accum=bool(fa_flag)))
                ma, mp, ra, rb = abba_pair(gid, g_pt, iters=25 if flops < 2e12 else 15)
                lib.alien_ml_ffi_cgraph_free(st, gid)
                del g_pt
                results["dense_gemm"][f"fp8_fa{fa_flag}_{M}x{K}x{N}"] = {
                    "observed_kernel": obs_f8,
                    "fast_accum": bool(fa_flag),
                    "alien_ms": ma, "alien_spread_pct": spread_pct(ra, ma),
                    "alien_tflops": round(flops / (ma * 1e9), 1),
                    "pytorch_ms": mp, "pytorch_tflops": round(flops / (mp * 1e9), 1),
                    "speedup_vs_pytorch": round(mp / ma, 3),
                    "cosine_parity": cos_f8, "rel_l2_err": rel_f8,
                    "raw_alien_ms": ra, "raw_pytorch_ms": rb,
                }
            for h in [ah8, bh8, dh8]:
                lib.alien_ml_ffi_free(st, h)
            del xa8, xb8_nk, xb8
        del xa, xb_nk, xb

    # 3. Persistent Grouped GEMM (vs native torch._grouped_mm on BF16 + PyTorch matmul/_scaled_mm loop)
    if is_hopper:
        for dt in ["bf16", "e4m3"]:
            is_fp8 = dt == "e4m3"
            for G, M, K, N in [(8, 8192, 4096, 4096), (4, 8192, 4096, 4096), (1, 8192, 8192, 28672)]:
                gms = [M // G] * G
                offs = torch.tensor([0] + list(torch.cumsum(torch.tensor(gms), 0).tolist()), device=dev, dtype=torch.int32)
                if is_fp8:
                    x = (torch.randn(M, K, device=dev) * 0.4).to(torch.float8_e4m3fn)
                    w = (torch.randn(G, N, K, device=dev) * 0.4).to(torch.float8_e4m3fn)
                    xh, wh = upload_torch(x.view(torch.uint8), DT_U8), upload_torch(w.view(torch.uint8), DT_U8)
                else:
                    x = torch.randn(M, K, device=dev, dtype=torch.bfloat16) * 0.25
                    w = torch.randn(G, N, K, device=dev, dtype=torch.bfloat16) * 0.25
                    xh, wh = upload_torch(x, DT_BF16), upload_torch(w, DT_BF16)
                oh = int(rpc(f"V1 1 ALLOC bf16 {M * N}"))
                offh = upload_torch(offs, DT_I32)
                desc = RtFfiWgmmaGroupedGemmDesc(
                    x_h=xh, w_h=wh, offsets_h=offh, bias_h=0, alpha_h=0, out_h=oh,
                    G=G, total_M=M, K=K, N=N, ab_scale=1.0, out_inv_scale=1.0, epilogue=0, reserved=0,
                )
                gid, gg_d = capture_aln_counted(
                    lambda: self_check_eq(lib.alien_ml_ffi_wgmma_grouped_gemm(st, ctypes.byref(desc)), 0),
                    ("hsoc_gg_launches",),
                )
                require(gg_d["hsoc_gg_launches"] == 1, f"grouped_gemm {dt} G={G} capture did not launch alien_hopper_ggemm_*")
                aln_o = download_tensor(oh, (M, N), torch.bfloat16)
                # Verify parity independently for EVERY group g = 0..G-1 (both cosine and relative L2)!
                grp_pairs = []
                gm = M // G
                for g_idx in range(G):
                    r0 = g_idx * gm
                    xs = x[r0:r0 + 16]
                    if is_fp8:
                        rs = torch._scaled_mm(xs, w[g_idx].t(), scale_a=sa_pt, scale_b=sb_pt, out_dtype=torch.bfloat16, use_fast_accum=True).cpu()
                    else:
                        rs = torch.matmul(xs, w[g_idx].t()).cpu()
                    grp_pairs.append((f"g{g_idx}", aln_o[r0:r0 + 16], rs))
                cos_g, rel_g = check_parity_regions(
                    grp_pairs, 0.998 if is_fp8 else 0.9999, 0.06 if is_fp8 else 0.02, f"ggemm_{dt}_G{G}",
                )
                if is_fp8:
                    g_pt = capture_pt(torch, lambda: [torch._scaled_mm(x[g * gm:(g + 1) * gm], w[g].t(), scale_a=sa_pt, scale_b=sb_pt, out_dtype=torch.bfloat16, use_fast_accum=True) for g in range(G)])
                else:
                    g_pt = capture_pt(torch, lambda: [torch.matmul(x[g * gm:(g + 1) * gm], w[g].t()) for g in range(G)])
                flops = 2.0 * M * K * N
                ma, mp, ra, rb = abba_pair(gid, g_pt, iters=25 if flops < 2e12 else 15)
                del g_pt
                entry: Dict[str, Any] = {
                    "observed_kernel": "alien_hopper_ggemm_fp8_c1" if is_fp8 else "alien_hopper_ggemm_bf16_c1",
                    "pytorch_loop_op": "torch._scaled_mm_loop" if is_fp8 else "torch.matmul_loop",
                    "alien_ms": ma, "alien_spread_pct": spread_pct(ra, ma),
                    "alien_tflops": round(flops / (ma * 1e9), 1),
                    "pytorch_loop_ms": mp, "pytorch_loop_tflops": round(flops / (mp * 1e9), 1),
                    "speedup_vs_pytorch_loop": round(mp / ma, 3),
                    "cosine_parity": cos_g, "rel_l2_err": rel_g,
                    "raw_alien_ms": ra, "raw_pytorch_loop_ms": rb,
                }
                if not is_fp8 and hasattr(torch, "_grouped_mm"):
                    offs_gmm = torch.cumsum(torch.tensor(gms, device=dev, dtype=torch.int32), 0, dtype=torch.int32)
                    w_t = w.transpose(1, 2)
                    g_gmm = capture_pt(torch, lambda: torch._grouped_mm(x, w_t, offs=offs_gmm))
                    ma2, mgmm, ra2, rgmm = abba_pair(gid, g_gmm, iters=25 if flops < 2e12 else 15)
                    del g_gmm
                    entry["alien_vs_gmm_ms"] = ma2
                    entry["pytorch_grouped_mm_ms"] = mgmm
                    entry["pytorch_grouped_mm_tflops"] = round(flops / (mgmm * 1e9), 1)
                    entry["speedup_vs_pytorch_grouped_mm"] = round(mgmm / ma2, 3)
                    entry["raw_alien_vs_gmm_ms"] = ra2
                    entry["raw_pytorch_grouped_mm_ms"] = rgmm
                lib.alien_ml_ffi_cgraph_free(st, gid)
                for h in [xh, wh, oh, offh]:
                    lib.alien_ml_ffi_free(st, h)
                del x, w, aln_o, grp_pairs
                results["persistent_grouped_gemm"][f"{dt}_G{G}_{M}x{K}x{N}"] = entry

    # 4. Persistent FA3 (vs forced-backend PyTorch SDPA + self-contained S=2048 vs prior Alien PTX)
    from torch.nn.attention import sdpa_kernel
    fa_shapes = [(4, 32, 8, 2048), (2, 32, 8, 8192), (1, 32, 8, 16384)] if is_hopper else [(4, 32, 8, 2048)]
    for causal in [False, True]:
        for B, H, H_kv, S in fa_shapes:
            D = 128
            tot = B * S
            q_j = torch.randn(tot, H, D, device=dev, dtype=torch.bfloat16) * 0.5
            k_j = torch.randn(tot, H_kv, D, device=dev, dtype=torch.bfloat16) * 0.5
            v_j = torch.randn(tot, H_kv, D, device=dev, dtype=torch.bfloat16) * 0.5
            eff_sc = 1.0 / math.sqrt(D)
            c_flag = 1 if causal else 0
            qh, kh, vh = upload_torch(q_j, DT_BF16), upload_torch(k_j, DT_BF16), upload_torch(v_j, DT_BF16)
            oh = int(rpc(f"V1 1 ALLOC bf16 {B * S * H * D}"))
            lh = int(rpc(f"V1 1 ALLOC f32 {B * H * S}"))
            os.environ["ALIEN_ML_DISABLE_HSOC_FA3"] = "0"
            gid_bf, bf_d = capture_aln_counted(
                lambda: rpc(f"V1 1 FLASH_ATTN_FWD {qh} {kh} {vh} {oh} {lh} 0 {B} {H} {H_kv} {S} {S} {D} {eff_sc} {c_flag} bshd"),
                ("hsoc_fa3_bf16_launches", "legacy_fa3_bf16_launches"),
            )
            if bf_d["hsoc_fa3_bf16_launches"] == 1:
                bf_obs = "alien_hopper_fa3_bf16_s2q2"
            elif bf_d["legacy_fa3_bf16_launches"] == 1:
                bf_obs = "alien_sm90a_jag_attn_fwd_bf16_bf16_d128"
            else:
                require(not is_hopper, f"H100 BF16 FA3 S={S} capture launched neither modular nor legacy Hopper FA3: {bf_d}")
                bf_obs = "alien_fa2_sm80"
            if is_hopper and S == 2048:
                require(bf_obs == "alien_hopper_fa3_bf16_s2q2", f"H100 S=2048 BF16 capture did not launch alien_hopper_fa3_bf16_s2q2 (got {bf_obs})")
            o_bf = download_tensor(oh, (B, S, H, D), torch.bfloat16)
            q_pt = q_j.view(B, S, H, D).transpose(1, 2).contiguous()
            k_pt = k_j.view(B, S, H_kv, D).transpose(1, 2).contiguous()
            v_pt = v_j.view(B, S, H_kv, D).transpose(1, 2).contiguous()
            sdpa_be_name, sdpa_be = select_sdpa_backend(torch, q_pt, k_pt, v_pt, causal)
            with sdpa_kernel([sdpa_be]):
                ref = F.scaled_dot_product_attention(q_pt, k_pt, v_pt, is_causal=causal, enable_gqa=True).transpose(1, 2).cpu()
            # Gate early queries ([:8]) AND late queries ([-8:]) independently!
            cos_bf, rel_bf = check_parity_regions(
                [("early", o_bf[:, :8], ref[:, :8]), ("late", o_bf[:, -8:], ref[:, -8:])],
                0.9999, 0.02, f"fa3_bf16_{'c' if causal else 'f'}_S{S}",
            )
            flops = 4.0 * B * H * S * S * D * (0.5 if causal else 1.0)
            iters = 40 if S == 2048 else (15 if S == 8192 else 8)
            with sdpa_kernel([sdpa_be]):
                g_pt_sdpa = capture_pt(torch, lambda: F.scaled_dot_product_attention(q_pt, k_pt, v_pt, is_causal=causal, enable_gqa=True))
            m_bf, m_pt, ra_bf, rb_pt = abba_pair(gid_bf, g_pt_sdpa, iters=iters)
            key = f"{'causal' if causal else 'full'}_S{S}"
            fa_entry: Dict[str, Any] = {
                "bf16_kernel": bf_obs,
                "pytorch_sdpa_backend": sdpa_be_name,
                "bf16_ms": m_bf, "bf16_spread_pct": spread_pct(ra_bf, m_bf),
                "bf16_tflops": round(flops / (m_bf * 1e9), 1),
                "pytorch_sdpa_ms": m_pt, "pytorch_sdpa_tflops": round(flops / (m_pt * 1e9), 1),
                "bf16_speedup_vs_pytorch_sdpa": round(m_pt / m_bf, 3),
                "bf16_cosine_parity": cos_bf, "bf16_rel_l2_err": rel_bf,
                "raw_bf16_ms": ra_bf, "raw_pytorch_sdpa_ms": rb_pt,
            }
            if is_hopper:
                qf, kf, vf = q_j.to(torch.float8_e4m3fn), k_j.to(torch.float8_e4m3fn), v_j.to(torch.float8_e4m3fn)
                qh8, kh8, vh8 = upload_torch(qf.view(torch.uint8), DT_U8), upload_torch(kf.view(torch.uint8), DT_U8), upload_torch(vf.view(torch.uint8), DT_U8)
                oh8 = int(rpc(f"V1 1 ALLOC bf16 {B * S * H * D}"))
                os.environ["ALIEN_ML_DISABLE_HSOC_FA3"] = "0"
                gid_f8, f8_d = capture_aln_counted(
                    lambda: rpc(f"V1 1 FLASH_ATTN_FP8_FWD {qh8} {kh8} {vh8} {oh8} {lh} {B} {H} {H_kv} {S} {S} {D} {eff_sc} 1.0 {c_flag} bshd"),
                    ("hsoc_fa3_fp8_launches", "legacy_fa3_fp8_launches"),
                )
                if f8_d["hsoc_fa3_fp8_launches"] == 1:
                    f8_obs = "alien_hopper_fa3_fp8_bc128"
                else:
                    require(f8_d["legacy_fa3_fp8_launches"] == 1, f"H100 FP8 FA3 S={S} capture launched neither modular nor legacy Hopper FA3: {f8_d}")
                    f8_obs = "alien_sm90a_jag_attn_fwd_e4m3_bf16_d128"
                if S == 2048:
                    require(f8_obs == "alien_hopper_fa3_fp8_bc128", f"H100 S=2048 FP8 capture did not launch alien_hopper_fa3_fp8_bc128 (got {f8_obs})")
                o_f8 = download_tensor(oh8, (B, S, H, D), torch.bfloat16)
                cos_f8, rel_f8 = check_parity_regions(
                    [("early", o_f8[:, :8], ref[:, :8]), ("late", o_f8[:, -8:], ref[:, -8:])],
                    0.995, 0.12, f"fa3_fp8_{'c' if causal else 'f'}_S{S}",
                )
                m_f8, m_pt8, ra_f8, rb_pt8 = abba_pair(gid_f8, g_pt_sdpa, iters=iters)
                fa_entry["fp8_kernel"] = f8_obs
                fa_entry["fp8_ms"] = m_f8
                fa_entry["fp8_spread_pct"] = spread_pct(ra_f8, m_f8)
                fa_entry["fp8_tflops"] = round(flops / (m_f8 * 1e9), 1)
                fa_entry["pytorch_sdpa_for_fp8_ms"] = m_pt8
                fa_entry["fp8_speedup_vs_pytorch_sdpa"] = round(m_pt8 / m_f8, 3)
                fa_entry["fp8_cosine_parity"] = cos_f8
                fa_entry["fp8_rel_l2_err"] = rel_f8
                fa_entry["raw_fp8_ms"] = ra_f8
                fa_entry["raw_pytorch_sdpa_for_fp8_ms"] = rb_pt8

                if S == 2048:
                    os.environ["ALIEN_ML_DISABLE_HSOC_FA3"] = "1"
                    gid_bf_prev, bf_pd = capture_aln_counted(
                        lambda: rpc(f"V1 1 FLASH_ATTN_FWD {qh} {kh} {vh} {oh} {lh} 0 {B} {H} {H_kv} {S} {S} {D} {eff_sc} {c_flag} bshd"),
                        ("hsoc_fa3_bf16_launches", "legacy_fa3_bf16_launches"),
                    )
                    require(bf_pd["hsoc_fa3_bf16_launches"] == 0 and bf_pd["legacy_fa3_bf16_launches"] == 1,
                            f"ALIEN_ML_DISABLE_HSOC_FA3=1 BF16 capture expected legacy FA3: {bf_pd}")
                    gid_f8_prev, f8_pd = capture_aln_counted(
                        lambda: rpc(f"V1 1 FLASH_ATTN_FP8_FWD {qh8} {kh8} {vh8} {oh8} {lh} {B} {H} {H_kv} {S} {S} {D} {eff_sc} 1.0 {c_flag} bshd"),
                        ("hsoc_fa3_fp8_launches", "legacy_fa3_fp8_launches"),
                    )
                    require(f8_pd["hsoc_fa3_fp8_launches"] == 0 and f8_pd["legacy_fa3_fp8_launches"] == 1,
                            f"ALIEN_ML_DISABLE_HSOC_FA3=1 FP8 capture expected legacy FA3: {f8_pd}")
                    os.environ["ALIEN_ML_DISABLE_HSOC_FA3"] = "0"
                    m_nbf, m_obf, ra_nbf, rb_obf = abba_aln_pair(gid_bf, gid_bf_prev, iters=iters)
                    m_nf8, m_of8, ra_nf8, rb_of8 = abba_aln_pair(gid_f8, gid_f8_prev, iters=iters)
                    fa_entry["bf16_new_vs_prev_ms"] = m_nbf
                    fa_entry["bf16_prev_ms"] = m_obf
                    fa_entry["bf16_gain_vs_prev"] = round(m_obf / m_nbf, 3)
                    fa_entry["raw_bf16_new_vs_prev_ms"] = ra_nbf
                    fa_entry["raw_bf16_prev_ms"] = rb_obf
                    fa_entry["fp8_new_vs_prev_ms"] = m_nf8
                    fa_entry["fp8_prev_ms"] = m_of8
                    fa_entry["fp8_gain_vs_prev"] = round(m_of8 / m_nf8, 3)
                    fa_entry["raw_fp8_new_vs_prev_ms"] = ra_nf8
                    fa_entry["raw_fp8_prev_ms"] = rb_of8
                    lib.alien_ml_ffi_cgraph_free(st, gid_bf_prev)
                    lib.alien_ml_ffi_cgraph_free(st, gid_f8_prev)

                lib.alien_ml_ffi_cgraph_free(st, gid_f8)
                for h in [qh8, kh8, vh8, oh8]:
                    lib.alien_ml_ffi_free(st, h)
                del qf, kf, vf, o_f8
            results["persistent_fa3_d128"][key] = fa_entry
            del g_pt_sdpa
            lib.alien_ml_ffi_cgraph_free(st, gid_bf)
            for h in [qh, kh, vh, oh, lh]:
                lib.alien_ml_ffi_free(st, h)
            del q_j, k_j, v_j, q_pt, k_pt, v_pt, ref, o_bf

    lib.alien_ml_ffi_free(st, sa_h)
    lib.alien_ml_ffi_free(st, sb_h)
    ah_end = parse_info("active_handles")
    require(ah_end == 0, f"handle leak: active_handles={ah_end}")
    results["active_handles"] = ah_end
    results["steady_state_cuda_allocs"] = 0
    lib.alien_ml_ffi_destroy(st)
    return results


def _is_sha256_hex(val: Any) -> bool:
    return isinstance(val, str) and len(val) == 64 and all(c in "0123456789abcdef" for c in val)


def _is_num(val: Any) -> bool:
    return isinstance(val, (int, float)) and not isinstance(val, bool) and math.isfinite(val)


def _check_raw_samples(val: Any, ctx: str) -> None:
    if not isinstance(val, list) or len(val) != 6 or not all(_is_num(x) and x > 0.0 for x in val):
        raise ValueError(f"{ctx} must be a list of 6 positive finite floats")


def _check_ratio(got: float, base_ms: float, aln_ms: float, ctx: str) -> None:
    exp = round(base_ms / aln_ms, 3)
    if got != exp:
        raise ValueError(f"{ctx}={_short(got)} != round({base_ms}/{aln_ms}, 3)={_short(exp)}")


def _check_raw_median(row: Dict[str, Any], raw_k: str, med_k: str, ctx: str, spread_k: str = "") -> None:
    raw = row.get(raw_k)
    _check_raw_samples(raw, f"{ctx}.{raw_k}")
    exp_med = round(statistics.median(raw), 4)
    if row[med_k] != exp_med:
        raise ValueError(f"{ctx}.{med_k}={_short(row[med_k])} != median({raw_k})={_short(exp_med)}")
    if spread_k:
        exp_sp = spread_pct(raw, row[med_k])
        if row[spread_k] != exp_sp:
            raise ValueError(f"{ctx}.{spread_k}={_short(row[spread_k])} != spread({raw_k})={_short(exp_sp)}")


def _check_exact(got: float, exp: float, ctx: str) -> None:
    if got != exp:
        raise ValueError(f"{ctx}={_short(got)} != expected {_short(exp)}")


def _check_parity_bounds(cos_v: float, rel_v: float, min_cos: float, max_rel: float, ctx: str) -> None:
    if cos_v < min_cos or rel_v > max_rel:
        raise ValueError(f"{ctx} parity out of gate: cos={_short(cos_v)} (min {min_cos}), rel_l2={_short(rel_v)} (max {max_rel})")


def _require_exact_keys(d: Dict[str, Any], expected: Any, ctx: str) -> None:
    """O(|expected|) exact key-set check with O(1) bounded diagnostics (no sorting)."""
    if len(d) != len(expected) or any(k not in d for k in expected):
        raise ValueError(f"{ctx} keys mismatch (got {len(d)}, expected {len(expected)})")


def _validate_row_fields(row: Dict[str, Any], ctx: str) -> None:
    """Apply fail-closed bounds to EVERY key present in a benchmark row dict."""
    for k, val in row.items():
        if k.startswith("raw_"):
            _check_raw_samples(val, f"{ctx}.{k}")
        elif k.endswith("_spread_pct"):
            if not _is_num(val) or val < 0.0:
                raise ValueError(f"{ctx}.{k} must be >= 0, got {_short(val)}")
        elif k.startswith("pct_"):
            if not _is_num(val) or not (0.0 < val <= 100.0):
                raise ValueError(f"{ctx}.{k} must be in (0, 100], got {_short(val)}")
        elif k.endswith(("_ms", "_tflops", "_tb_s")) or k.startswith("ratio_") or "speedup" in k or "gain" in k:
            if not _is_num(val) or val <= 0.0:
                raise ValueError(f"{ctx}.{k} must be > 0, got {_short(val)}")
        elif "cosine" in k:
            if not _is_num(val) or not (-1.0 <= val <= 1.0):
                raise ValueError(f"{ctx}.{k} out of [-1, 1], got {_short(val)}")
        elif "rel_l2" in k:
            if not _is_num(val) or not (0.0 <= val <= 1.0):
                raise ValueError(f"{ctx}.{k} out of [0, 1], got {_short(val)}")


def _short(val: Any, limit: int = 64) -> str:
    """Return a bounded repr so malformed inputs can never produce unbounded diagnostics."""
    if isinstance(val, str):
        return repr(val[:limit] + ("..." if len(val) > limit else ""))
    if isinstance(val, (dict, list, tuple, set)):
        return f"<{type(val).__name__} len={len(val)}>"
    s = repr(val)
    return s if len(s) <= limit else (s[:limit] + "...")


def _load_json_strict(path: str) -> Any:
    """Decode JSON while rejecting duplicate object keys with bounded diagnostics."""
    def _no_dups(pairs: List[Tuple[str, Any]]) -> Dict[str, Any]:
        out: Dict[str, Any] = {}
        for k, v in pairs:
            if k in out:
                raise ValueError(f"duplicate JSON object key {_short(k)} in {_short(path)}")
            out[k] = v
        return out
    with open(path) as f:
        return json.load(f, object_pairs_hook=_no_dups)


def merge_dual_arch(h100_path: str, a100_path: str, verification_path: str, script_sha: str) -> Dict[str, Any]:
    h100 = _load_json_strict(h100_path)
    a100 = _load_json_strict(a100_path)
    req_regs_h100 = {
        "cold_capture_recovery_and_typed_lse_qkv_overlap",
        "rmsnorm_unrounded_fp32_numerator",
        "rmsnorm_4thread_cache_stress",
        "fp8_bshd_v_scale_separation_sk256_sk4224",
        "fa3_fp8_and_bf16_peaked_large_finite_pos_neg_1e30_and_overflow_1e31",
        "bf16_bshd_nonpositive_scale",
        "grouped_gemm_hostile_and_overlapping_offsets_all_paths_bf16_and_fp8_all_out_dtypes",
    }
    req_regs_a100 = {
        "rmsnorm_unrounded_fp32_numerator",
        "rmsnorm_4thread_cache_stress",
        "grouped_gemm_hostile_and_overlapping_offsets_all_paths_bf16_and_fp8_all_out_dtypes",
    }
    row_schema = {
        "residual_rmsnorm_bf16": (
            ["alien_ms", "alien_spread_pct", "alien_hbm_tb_s", "pytorch_ms", "pytorch_hbm_tb_s",
             "speedup_vs_pytorch", "ratio_vs_tensor_copy", "pct_hbm_peak", "cosine_parity", "rel_l2_err",
             "raw_alien_ms", "raw_pytorch_ms"],
            ["observed_kernel"],
            [("speedup_vs_pytorch", "pytorch_ms", "alien_ms")],
        ),
        "dense_gemm": (
            ["alien_ms", "alien_spread_pct", "alien_tflops", "pytorch_ms", "pytorch_tflops",
             "speedup_vs_pytorch", "cosine_parity", "rel_l2_err", "raw_alien_ms", "raw_pytorch_ms"],
            ["observed_kernel"],
            [("speedup_vs_pytorch", "pytorch_ms", "alien_ms")],
        ),
        "persistent_grouped_gemm": (
            ["alien_ms", "alien_spread_pct", "alien_tflops", "pytorch_loop_ms", "pytorch_loop_tflops",
             "speedup_vs_pytorch_loop", "cosine_parity", "rel_l2_err", "raw_alien_ms", "raw_pytorch_loop_ms"],
            ["observed_kernel", "pytorch_loop_op"],
            [("speedup_vs_pytorch_loop", "pytorch_loop_ms", "alien_ms")],
        ),
        "persistent_fa3_d128": (
            ["bf16_ms", "bf16_spread_pct", "bf16_tflops", "pytorch_sdpa_ms", "pytorch_sdpa_tflops",
             "bf16_speedup_vs_pytorch_sdpa", "bf16_cosine_parity", "bf16_rel_l2_err",
             "raw_bf16_ms", "raw_pytorch_sdpa_ms"],
            ["bf16_kernel", "pytorch_sdpa_backend"],
            [("bf16_speedup_vs_pytorch_sdpa", "pytorch_sdpa_ms", "bf16_ms")],
        ),
    }
    h100_req = {
        "residual_rmsnorm_bf16": ["8192x8192", "8192x4096", "8192x5120"],
        "dense_gemm": [
            "bf16_4096x4096x4096", "fp8_fa0_4096x4096x4096", "fp8_fa1_4096x4096x4096",
            "bf16_8192x8192x8192", "fp8_fa0_8192x8192x8192", "fp8_fa1_8192x8192x8192",
            "bf16_8192x8192x28672", "fp8_fa0_8192x8192x28672", "fp8_fa1_8192x8192x28672",
        ],
        "persistent_grouped_gemm": [
            "bf16_G8_8192x4096x4096", "bf16_G4_8192x4096x4096", "bf16_G1_8192x8192x28672",
            "e4m3_G8_8192x4096x4096", "e4m3_G4_8192x4096x4096", "e4m3_G1_8192x8192x28672",
        ],
        "persistent_fa3_d128": [
            "full_S2048", "full_S8192", "full_S16384",
            "causal_S2048", "causal_S8192", "causal_S16384",
        ],
    }
    a100_req = {
        "residual_rmsnorm_bf16": ["8192x8192", "8192x4096", "8192x5120"],
        "dense_gemm": ["bf16_4096x4096x4096", "bf16_8192x8192x8192", "bf16_8192x8192x28672"],
        "persistent_fa3_d128": ["full_S2048", "causal_S2048"],
    }
    worker_keys = {
        "py_script_sha256", "libalien_ml_rt_sha256", "hardware", "regression_tests_passed",
        "residual_rmsnorm_bf16", "dense_gemm", "persistent_grouped_gemm", "persistent_fa3_d128",
        "active_handles", "steady_state_cuda_allocs",
    }
    hw_keys = {
        "gpu_name", "compute_capability", "sm_count", "l2_cache_mb", "mem_clock_khz",
        "mem_bus_width_bits", "sm_clock_khz", "hbm_peak_tb_s", "hbm_tensor_copy_roofline_tb_s",
        "sdpa_backends", "sdpa_observed_backend", "torch_version", "cuda_version",
    }
    sdpa_flag_keys = {"cudnn_sdp_enabled", "flash_sdp_enabled", "mem_efficient_sdp_enabled", "math_sdp_enabled"}
    for tag, obj, exp_cc, req_map, req_regs in [
        ("--h100", h100, "9.0", h100_req, req_regs_h100),
        ("--a100", a100, "8.0", a100_req, req_regs_a100),
    ]:
        if not isinstance(obj, dict):
            raise ValueError(f"{tag} JSON root must be an object")
        _require_exact_keys(obj, worker_keys, tag)
        hw = obj.get("hardware")
        if not isinstance(hw, dict) or hw.get("compute_capability") != exp_cc:
            raise ValueError(f"{tag} must be compute_capability {exp_cc}, got {_short(hw.get('compute_capability') if isinstance(hw, dict) else hw)}")
        _require_exact_keys(hw, hw_keys, f"{tag}.hardware")
        sbe = hw.get("sdpa_backends")
        if not isinstance(sbe, dict):
            raise ValueError(f"{tag} hardware.sdpa_backends must be a dict")
        _require_exact_keys(sbe, sdpa_flag_keys, f"{tag}.hardware.sdpa_backends")
        for sfk in sdpa_flag_keys:
            if type(sbe[sfk]) is not bool:
                raise ValueError(f"{tag} hardware.sdpa_backends.{sfk} must be bool")
        for ik in ["sm_count", "l2_cache_mb", "mem_clock_khz", "mem_bus_width_bits", "sm_clock_khz"]:
            if type(hw.get(ik)) is not int or hw.get(ik) <= 0:
                raise ValueError(f"{tag} hardware.{ik} must be a positive int, got {_short(hw.get(ik))}")
        for hk in ["hbm_peak_tb_s", "hbm_tensor_copy_roofline_tb_s"]:
            if not _is_num(hw.get(hk)) or hw.get(hk) <= 0.0:
                raise ValueError(f"{tag} hardware.{hk} must be > 0, got {_short(hw.get(hk))}")
        exp_peak = round((hw["mem_clock_khz"] * 1e3 * 2.0 * (hw["mem_bus_width_bits"] / 8.0)) / 1e12, 3)
        _check_exact(hw["hbm_peak_tb_s"], exp_peak, f"{tag}.hardware.hbm_peak_tb_s")
        for hsk in ["gpu_name", "sdpa_observed_backend", "torch_version", "cuda_version"]:
            if not isinstance(hw.get(hsk), str) or not hw.get(hsk):
                raise ValueError(f"{tag} hardware.{hsk} must be a non-empty string")
        valid_sdpa = {"cudnn_attention", "flash_attention", "efficient_attention", "math"}
        if hw["sdpa_observed_backend"] not in valid_sdpa:
            raise ValueError(f"{tag} hardware.sdpa_observed_backend={_short(hw['sdpa_observed_backend'])} not in {sorted(valid_sdpa)}")
        if obj.get("py_script_sha256") != script_sha:
            raise ValueError(f"{tag} py_script_sha256 mismatch: {_short(obj.get('py_script_sha256'))} != {_short(script_sha)}")
        if not _is_sha256_hex(obj.get("libalien_ml_rt_sha256")):
            raise ValueError(f"{tag} libalien_ml_rt_sha256 must be a 64-char lowercase hex SHA-256")
        if type(obj.get("active_handles")) is not int or obj.get("active_handles") != 0:
            raise ValueError(f"{tag} active_handles must be integer 0, got {_short(obj.get('active_handles'))}")
        if type(obj.get("steady_state_cuda_allocs")) is not int or obj.get("steady_state_cuda_allocs") != 0:
            raise ValueError(f"{tag} steady_state_cuda_allocs must be integer 0, got {_short(obj.get('steady_state_cuda_allocs'))}")
        regs = obj.get("regression_tests_passed")
        if not isinstance(regs, list) or not all(isinstance(r, str) and len(r) > 0 for r in regs):
            raise ValueError(f"{tag} regression_tests_passed must be a list of non-empty strings")
        if len(regs) != len(req_regs) or len(set(regs)) != len(req_regs) or set(regs) != req_regs:
            raise ValueError(f"{tag} regression_tests_passed mismatch (got {len(regs)} entries, expected {len(req_regs)})")
        if tag == "--a100":
            agg = obj.get("persistent_grouped_gemm")
            if not isinstance(agg, dict):
                raise ValueError(f"{tag} persistent_grouped_gemm must be a dict")
            _require_exact_keys(agg, (), f"{tag}.persistent_grouped_gemm")
        for sec, req_rows in req_map.items():
            sval = obj.get(sec)
            if not isinstance(sval, dict):
                raise ValueError(f"{tag} benchmark section {_short(sec)} must be a dict")
            _require_exact_keys(sval, req_rows, f"{tag}.{sec}")
            req_keys, str_fields, ratio_checks = row_schema[sec]
            for rk in req_rows:
                row = sval.get(rk)
                if not isinstance(row, dict):
                    raise ValueError(f"{tag} section {_short(sec)} missing required row dict {_short(rk)}")
                ctx = f"{tag} {sec}[{_short(rk)}]"
                rc_local = list(ratio_checks)
                expected_keys = set(req_keys) | set(str_fields)
                for k in req_keys:
                    if k not in row:
                        raise ValueError(f"{ctx} missing required field {_short(k)}")
                for sf in str_fields:
                    if not isinstance(row.get(sf), str) or not row.get(sf):
                        raise ValueError(f"{ctx} missing/empty string field {_short(sf)}")
                if tag == "--h100" and sec == "residual_rmsnorm_bf16" and row.get("observed_kernel") != "alien_hopper_res_rmsnorm_bf16":
                    raise ValueError(f"{ctx} expected alien_hopper_res_rmsnorm_bf16, got {_short(row.get('observed_kernel'))}")
                if tag == "--a100" and sec == "residual_rmsnorm_bf16" and row.get("observed_kernel") != "rt_xf_fast":
                    raise ValueError(f"{ctx} expected rt_xf_fast, got {_short(row.get('observed_kernel'))}")
                if sec == "dense_gemm":
                    exp_dk = "alien_hopper_ggemm_fp8_c1" if rk.startswith("fp8_fa1_") else ("cublaslt_fp8" if rk.startswith("fp8_fa0_") else "cublas_cublaslt_bf16")
                    if row.get("observed_kernel") != exp_dk:
                        raise ValueError(f"{ctx} expected observed_kernel {_short(exp_dk)}, got {_short(row.get('observed_kernel'))}")
                    if rk.startswith("fp8_fa"):
                        expected_keys.add("fast_accum")
                        exp_fa = rk.startswith("fp8_fa1_")
                        if type(row.get("fast_accum")) is not bool or row.get("fast_accum") is not exp_fa:
                            raise ValueError(f"{ctx} expected fast_accum={_short(exp_fa)}, got {_short(row.get('fast_accum'))}")
                if tag == "--h100" and sec == "persistent_grouped_gemm":
                    exp_gk = "alien_hopper_ggemm_fp8_c1" if rk.startswith("e4m3_") else "alien_hopper_ggemm_bf16_c1"
                    if row.get("observed_kernel") != exp_gk:
                        raise ValueError(f"{ctx} expected observed_kernel {_short(exp_gk)}, got {_short(row.get('observed_kernel'))}")
                    exp_lop = "torch._scaled_mm_loop" if rk.startswith("e4m3_") else "torch.matmul_loop"
                    if row.get("pytorch_loop_op") != exp_lop:
                        raise ValueError(f"{ctx} expected pytorch_loop_op {_short(exp_lop)}, got {_short(row.get('pytorch_loop_op'))}")
                    if rk.startswith("bf16_"):
                        gmm_keys = ["alien_vs_gmm_ms", "pytorch_grouped_mm_ms", "pytorch_grouped_mm_tflops",
                                    "speedup_vs_pytorch_grouped_mm", "raw_alien_vs_gmm_ms", "raw_pytorch_grouped_mm_ms"]
                        expected_keys.update(gmm_keys)
                        for gf in gmm_keys:
                            if gf not in row:
                                raise ValueError(f"{ctx} missing grouped_mm field {_short(gf)}")
                        rc_local.append(("speedup_vs_pytorch_grouped_mm", "pytorch_grouped_mm_ms", "alien_vs_gmm_ms"))
                if sec == "persistent_fa3_d128":
                    exp_bf = ("alien_hopper_fa3_bf16_s2q2" if rk.endswith("_S2048") else "alien_sm90a_jag_attn_fwd_bf16_bf16_d128") if tag == "--h100" else "alien_fa2_sm80"
                    if row.get("bf16_kernel") != exp_bf:
                        raise ValueError(f"{ctx} expected bf16_kernel {_short(exp_bf)}, got {_short(row.get('bf16_kernel'))}")
                    if row.get("pytorch_sdpa_backend") not in valid_sdpa:
                        raise ValueError(f"{ctx} pytorch_sdpa_backend {_short(row.get('pytorch_sdpa_backend'))} not in {sorted(valid_sdpa)}")
                if tag == "--h100" and sec == "persistent_fa3_d128":
                    exp_f8 = "alien_hopper_fa3_fp8_bc128" if rk.endswith("_S2048") else "alien_sm90a_jag_attn_fwd_e4m3_bf16_d128"
                    if row.get("fp8_kernel") != exp_f8:
                        raise ValueError(f"{ctx} expected fp8_kernel {_short(exp_f8)}, got {_short(row.get('fp8_kernel'))}")
                    fp8_keys = ["fp8_kernel", "fp8_ms", "fp8_spread_pct", "fp8_tflops", "pytorch_sdpa_for_fp8_ms",
                                "fp8_speedup_vs_pytorch_sdpa", "fp8_cosine_parity", "fp8_rel_l2_err",
                                "raw_fp8_ms", "raw_pytorch_sdpa_for_fp8_ms"]
                    expected_keys.update(fp8_keys)
                    for fk in fp8_keys:
                        if fk not in row:
                            raise ValueError(f"{ctx} missing FP8 field {_short(fk)}")
                    rc_local.append(("fp8_speedup_vs_pytorch_sdpa", "pytorch_sdpa_for_fp8_ms", "fp8_ms"))
                    if rk in ("full_S2048", "causal_S2048"):
                        gain_keys = ["bf16_new_vs_prev_ms", "bf16_prev_ms", "bf16_gain_vs_prev",
                                     "raw_bf16_new_vs_prev_ms", "raw_bf16_prev_ms",
                                     "fp8_new_vs_prev_ms", "fp8_prev_ms", "fp8_gain_vs_prev",
                                     "raw_fp8_new_vs_prev_ms", "raw_fp8_prev_ms"]
                        expected_keys.update(gain_keys)
                        for gk in gain_keys:
                            if gk not in row:
                                raise ValueError(f"{ctx} missing S=2048 gain field {_short(gk)}")
                        rc_local += [
                            ("bf16_gain_vs_prev", "bf16_prev_ms", "bf16_new_vs_prev_ms"),
                            ("fp8_gain_vs_prev", "fp8_prev_ms", "fp8_new_vs_prev_ms"),
                        ]
                _require_exact_keys(row, expected_keys, ctx)
                _validate_row_fields(row, ctx)
                for raw_k in [k for k in row if k.startswith("raw_")]:
                    med_k = raw_k[4:]
                    if med_k not in row:
                        raise ValueError(f"{ctx} raw key {_short(raw_k)} missing summary key {_short(med_k)}")
                    sp_k = med_k[:-3] + "_spread_pct" if med_k.endswith("_ms") and (med_k[:-3] + "_spread_pct") in row else ""
                    _check_raw_median(row, raw_k, med_k, ctx, spread_k=sp_k)
                for rk_sp, bk, ak in rc_local:
                    _check_ratio(row[rk_sp], row[bk], row[ak], f"{ctx}.{rk_sp}")
                if sec == "residual_rmsnorm_bf16":
                    m_dim, d_dim = (int(p) for p in rk.split("x"))
                    exp_bw_a = round((4 * m_dim * d_dim * 2) / (row["alien_ms"] * 1e9), 3)
                    exp_bw_p = round((4 * m_dim * d_dim * 2) / (row["pytorch_ms"] * 1e9), 3)
                    _check_exact(row["alien_hbm_tb_s"], exp_bw_a, f"{ctx}.alien_hbm_tb_s")
                    _check_exact(row["pytorch_hbm_tb_s"], exp_bw_p, f"{ctx}.pytorch_hbm_tb_s")
                    _check_exact(row["ratio_vs_tensor_copy"], round(exp_bw_a / hw["hbm_tensor_copy_roofline_tb_s"], 3), f"{ctx}.ratio_vs_tensor_copy")
                    _check_exact(row["pct_hbm_peak"], round(100.0 * exp_bw_a / hw["hbm_peak_tb_s"], 1), f"{ctx}.pct_hbm_peak")
                    _check_parity_bounds(row["cosine_parity"], row["rel_l2_err"], 0.99999, 0.01, ctx)
                elif sec == "dense_gemm":
                    m_dim, k_dim, n_dim = (int(p) for p in rk.rsplit("_", 1)[1].split("x"))
                    flops = 2.0 * m_dim * k_dim * n_dim
                    _check_exact(row["alien_tflops"], round(flops / (row["alien_ms"] * 1e9), 1), f"{ctx}.alien_tflops")
                    _check_exact(row["pytorch_tflops"], round(flops / (row["pytorch_ms"] * 1e9), 1), f"{ctx}.pytorch_tflops")
                    is_fp8_d = rk.startswith("fp8_")
                    _check_parity_bounds(row["cosine_parity"], row["rel_l2_err"], 0.999 if is_fp8_d else 0.9999, 0.05 if is_fp8_d else 0.02, ctx)
                elif sec == "persistent_grouped_gemm":
                    m_dim, k_dim, n_dim = (int(p) for p in rk.rsplit("_", 1)[1].split("x"))
                    flops = 2.0 * m_dim * k_dim * n_dim
                    _check_exact(row["alien_tflops"], round(flops / (row["alien_ms"] * 1e9), 1), f"{ctx}.alien_tflops")
                    _check_exact(row["pytorch_loop_tflops"], round(flops / (row["pytorch_loop_ms"] * 1e9), 1), f"{ctx}.pytorch_loop_tflops")
                    if rk.startswith("bf16_"):
                        _check_exact(row["pytorch_grouped_mm_tflops"], round(flops / (row["pytorch_grouped_mm_ms"] * 1e9), 1), f"{ctx}.pytorch_grouped_mm_tflops")
                    is_fp8_g = rk.startswith("e4m3_")
                    _check_parity_bounds(row["cosine_parity"], row["rel_l2_err"], 0.998 if is_fp8_g else 0.9999, 0.06 if is_fp8_g else 0.02, ctx)
                elif sec == "persistent_fa3_d128":
                    is_c = rk.startswith("causal_")
                    s_dim = int(rk.split("_S", 1)[1])
                    b_dim = 4 if s_dim == 2048 else (2 if s_dim == 8192 else 1)
                    flops = 4.0 * b_dim * 32 * s_dim * s_dim * 128 * (0.5 if is_c else 1.0)
                    _check_exact(row["bf16_tflops"], round(flops / (row["bf16_ms"] * 1e9), 1), f"{ctx}.bf16_tflops")
                    _check_exact(row["pytorch_sdpa_tflops"], round(flops / (row["pytorch_sdpa_ms"] * 1e9), 1), f"{ctx}.pytorch_sdpa_tflops")
                    _check_parity_bounds(row["bf16_cosine_parity"], row["bf16_rel_l2_err"], 0.9999, 0.02, f"{ctx}.bf16")
                    if tag == "--h100":
                        _check_exact(row["fp8_tflops"], round(flops / (row["fp8_ms"] * 1e9), 1), f"{ctx}.fp8_tflops")
                        _check_parity_bounds(row["fp8_cosine_parity"], row["fp8_rel_l2_err"], 0.995, 0.12, f"{ctx}.fp8")
    if h100["libalien_ml_rt_sha256"] != a100["libalien_ml_rt_sha256"]:
        raise ValueError("libalien_ml_rt_sha256 mismatch between --h100 and --a100")
    doc: Dict[str, Any] = {
        "benchmark": "hopper_sm90a_and_ampere_sm80_microkernel_soc_oss",
        "provenance": {
            "driver_script": "bench/ml/bench_hopper_soc_dual_arch_oss.py",
            "py_script_sha256": script_sha,
            "libalien_ml_rt_sha256": h100["libalien_ml_rt_sha256"],
            "methodology": "strict_abba_interleaved_cuda_graph_3rounds_6samples_median_matched_loop_sync_and_bf16_reduction",
            "inputs": "shared_high_entropy_randn",
            "active_handles": 0,
            "steady_state_cuda_allocs": 0,
            "sdpa_baseline_note": "Worker PyTorch SDPA runs BF16 (PyTorch SDPA has no FP8 kernel; each FA3 row records the exact forced backend in pytorch_sdpa_backend, while hardware.sdpa_observed_backend records the single-shape probe). FA3 S=2048 also includes self-contained same-worker A-B-B-A vs prior Alien sm_90a PTX via ALIEN_ML_DISABLE_HSOC_FA3=1.",
        },
        "h100_sm90a": h100,
        "a100_sm80": a100,
    }
    if verification_path:
        verif = _load_json_strict(verification_path)
        if not isinstance(verif, dict):
            raise ValueError("--verification-json root must be an object")
        _require_exact_keys(verif, {"ptx_spills", "ptx_entries_sm90a", "host_mock_tests_passed", "compute_sanitizer_h100", "compute_sanitizer_a100"}, "verification")
        if type(verif.get("ptx_spills")) is not int or verif.get("ptx_spills") != 0:
            raise ValueError(f"verification.ptx_spills must be integer 0, got {_short(verif.get('ptx_spills'))}")
        if type(verif.get("ptx_entries_sm90a")) is not int or verif.get("ptx_entries_sm90a") != 6:
            raise ValueError(f"verification.ptx_entries_sm90a must be integer 6, got {_short(verif.get('ptx_entries_sm90a'))}")
        exp_hm = "18/18 (14/14 test_rt_sm90a_wgmma + 4/4 test_rt_hopper_soc mock_libcuda.so)"
        if verif.get("host_mock_tests_passed") != exp_hm:
            raise ValueError(f"verification.host_mock_tests_passed must be {_short(exp_hm)}, got {_short(verif.get('host_mock_tests_passed'))}")
        req_tools = ["memcheck", "racecheck", "initcheck", "synccheck"]
        cs_keys = {"workload", "tools", "memcheck_errors", "racecheck_hazards", "initcheck_errors", "synccheck_errors"}
        exp_workloads = {
            "compute_sanitizer_h100": "Pure-Alien .aln->PTX residual_rmsnorm (D=8192/4096) + grouped_gemm BF16/FP8 (incl. [0,128,0,128] overlap) + 4D-TMA FA3 BF16/FP8 (B=2 cross-batch isolation)",
            "compute_sanitizer_a100": "residual_rmsnorm sm_80 (D=8192/4096)",
        }
        for sk, exp_wl in exp_workloads.items():
            cs = verif.get(sk)
            if not isinstance(cs, dict) or cs.get("workload") != exp_wl:
                raise ValueError(f"verification.{sk}.workload must be {_short(exp_wl)}, got {_short(cs.get('workload') if isinstance(cs, dict) else cs)}")
            _require_exact_keys(cs, cs_keys, f"verification.{sk}")
            if cs.get("tools") != req_tools:
                raise ValueError(f"verification.{sk}.tools must be {_short(req_tools)}, got {_short(cs.get('tools'))}")
            for ck in ["memcheck_errors", "racecheck_hazards", "initcheck_errors", "synccheck_errors"]:
                if type(cs.get(ck)) is not int or cs.get(ck) != 0:
                    raise ValueError(f"verification.{sk}.{ck} must be integer 0, got {_short(cs.get(ck))}")
        doc["verification"] = verif
    return doc


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--lib", default="", help="Path to libalien_ml_rt.so (single-GPU run mode)")
    ap.add_argument("--merge-dual-arch", action="store_true", help="Merge --h100 and --a100 JSON outputs")
    ap.add_argument("--h100", default="", help="Path to H100 single-GPU JSON output")
    ap.add_argument("--a100", default="", help="Path to A100 single-GPU JSON output")
    ap.add_argument("--verification-json", default="", help="Optional path to external verification summary JSON")
    ap.add_argument("--out", default="", help="Optional path to write JSON output")
    args = ap.parse_args()
    script_sha = hashlib.sha256(open(os.path.abspath(__file__), "rb").read()).hexdigest()
    if args.merge_dual_arch:
        require(bool(args.h100 and args.a100), "--merge-dual-arch requires --h100 and --a100")
        res = merge_dual_arch(args.h100, args.a100, args.verification_json, script_sha)
    else:
        require(bool(args.lib), "--lib is required in single-GPU benchmark mode")
        res = run_benchmark(args.lib)
        res["py_script_sha256"] = script_sha
    txt = json.dumps(res, indent=2)
    if args.out:
        with open(args.out, "w") as f:
            f.write(txt + "\n")
    print(txt)


if __name__ == "__main__":
    main()
