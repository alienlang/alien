#!/usr/bin/env python3
"""Matched-input Alien-ML and external PyTorch benchmarks on four NVIDIA B300 GPUs.

Runs CUDA Graph roofline kernels, full-layer 70B/405B serving, NVLink all-reduce,
and full-backward DP4/CP4 training. Reports three trials per cell. This is a
synthetic-input benchmark, not a comparison of pretrained model quality.
"""

from __future__ import annotations

import argparse
import contextlib
import ctypes
import gc
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import statistics
import subprocess
import tempfile
import time
from datetime import timedelta

import torch
import torch._dynamo
import torch.distributed as dist
import torch.distributed._functional_collectives as funcol
import torch.multiprocessing as mp
import torch.nn.functional as F

GIB = 1 << 30
WORLD = 4
GEMM_SETTLE_S = 2.5
S70 = (80, 8192, 64, 8, 128, 28672, 128256)
S405 = (126, 16384, 128, 8, 128, 53248, 128256)
NV_QUANT_NOTE = "PyTorch activation NVFP4 quantization is the Inductor-compiled pack_nvfp4 reference, not a fused vendor kernel"


def configure_torch():
    """Use the same BF16 precision policy on every rank."""
    torch.set_num_threads(4)
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.backends.cuda.matmul.allow_bf16_reduced_precision_reduction = False
    # fullgraph pack/prefill compiles see many layer widths (405B has K=16384 and 53248): lift Dynamo's per-function cap.
    for name, limit in (("recompile_limit", 256), ("accumulated_recompile_limit", 4096)):
        if hasattr(torch._dynamo.config, name):
            setattr(torch._dynamo.config, name, limit)


def fmix32(i, seed, fac):
    """Apply the uint32 mix and signed f32 conversion used by FILL_RAND (seed pre-multiplied, xor before last multiply)."""
    seed_a = (seed * 0x9E3779B9) & 0xFFFFFFFF
    seed_b = (seed * 0xC2B2AE35) & 0xFFFFFFFF
    x = ((i + seed_a) * 0x9E3779B1) & 0xFFFFFFFF
    x = ((x ^ (x >> 16)) * 0x85EBCA6B) & 0xFFFFFFFF
    x = (((x >> 13) ^ x ^ seed_b) * 0xC2B2AE35) & 0xFFFFFFFF
    return (x ^ (x >> 16)).to(torch.int32).float() * fac


def det_rand(numel, seed, scale, dtype, dev, *, offset=0):
    """Match FILL_RAND's signed f32 multiplication and rounding with bounded temporaries."""
    out = torch.empty(numel, device=dev, dtype=dtype)
    stride = 1 << 23
    for lo in range(0, numel, stride):
        hi = min(lo + stride, numel)
        i = torch.arange(lo + offset, hi + offset, device=dev, dtype=torch.int64)
        out[lo:hi] = fmix32(i, seed & 0xFFFFFFFF, scale * 2**-31).to(dtype)
    return out


def bf16(shape, seed, dev, scale=0.02, *, offset=0):
    """Allocate a shaped tensor using the same flattened indices on both sides."""
    return det_rand(math.prod(shape), seed, scale, torch.bfloat16, dev, offset=offset).view(shape)


def norm_weight(d, seed, dev):
    """Match the BF16 residual add used to initialize Alien's norm weights."""
    return bf16((d,), seed, dev) + 1


def swizzle_scales(scales):
    """Lay out 128x4 scale tiles in cuBLASLt's interleaved order."""
    rows, cols = scales.shape
    pm, pc = (rows + 127) // 128 * 128, (cols + 3) // 4 * 4
    padded = F.pad(scales, (0, pc - cols, 0, pm - rows))
    return padded.view(pm // 128, 4, 32, pc // 4, 4).permute(0, 3, 2, 1, 4).contiguous().view(pm, pc)


def pack_nvfp4(x):
    """Quantize BF16 in groups of 16, using Alien's positive half-up rounding."""
    m, k = x.shape
    values = x.float().view(m, k // 16, 16)
    want = (values.abs().amax(dim=-1) * (1.0 / 6.0)).clamp(max=448)
    _, exp = torch.frexp(want)
    step = torch.exp2((exp - 4).clamp(min=-9).float())
    scale = torch.floor(want / step + 0.5) * step
    scaled = values * torch.where(scale > 0, scale.reciprocal(), 0)[..., None]
    mag = scaled.abs()
    code = (scaled < 0).to(torch.uint8) * 8
    for threshold in (0.25, 0.75, 1.25, 1.75, 2.5, 3.5, 5.0):
        code = code + (mag >= threshold).to(torch.uint8)
    code = code.view(m, k)
    packed = code[:, ::2] | (code[:, 1::2] << 4)
    return F.pad(packed, (0, 0, 0, (-m) % 16)), swizzle_scales(scale.to(torch.float8_e4m3fn).view(torch.uint8))


def nvfp4_weight(shape, seed, dev, pack):
    """Bound quantization scratch while keeping each range aligned to a scale tile."""
    m, k = shape
    if m % 128:
        raise ValueError("Projection weights must be 128-row aligned")
    q = torch.empty((m, k // 2), device=dev, dtype=torch.uint8)
    s = torch.empty((m, (k // 16 + 3) // 4 * 4), device=dev, dtype=torch.uint8)
    chunk = 1024
    for lo in range(0, m, chunk):
        hi = min(lo + chunk, m)
        q[lo:hi], s[lo:hi] = pack(bf16((hi-lo, k), seed, dev, offset=lo * k))
    return q, s


def scaled_fp4(a, b):
    """Run real Blackwell block-scaled NVFP4 GEMM; no BF16 dequantization."""
    aq, sa = a
    bq, sb = b
    return torch._scaled_mm(aq.view(torch.float4_e2m1fn_x2), bq.view(torch.float4_e2m1fn_x2).t(),
                            scale_a=sa.view(torch.float8_e4m3fn), scale_b=sb.view(torch.float8_e4m3fn),
                            out_dtype=torch.bfloat16)


def graph_trials(fn, steps, warm, *, distributed=False, settle_s=0.0):
    """Replay one warmed graph, timing three synchronized batches with wall clocks."""
    torch.cuda.synchronize()
    stream = torch.cuda.Stream()
    with torch.cuda.stream(stream):
        for _ in range(2):
            fn()
    stream.synchronize()
    if distributed:
        dist.barrier()
    graph = torch.cuda.CUDAGraph()
    with torch.cuda.graph(graph, stream=stream):
        result = fn()
    if settle_s > 0.0:
        torch.cuda.synchronize()
        time.sleep(settle_s)
    for _ in range(warm):
        graph.replay()
    torch.cuda.synchronize()
    reps = []
    for _ in range(3):
        if distributed:
            dist.barrier()
            torch.cuda.synchronize()
        start = time.perf_counter()
        for _ in range(steps):
            graph.replay()
        torch.cuda.synchronize()
        reps.append((time.perf_counter() - start) * 1000 / steps)
    del graph, result
    return reps


def timed_cell(fn, steps, warm, baseline, metric, numerator, *, distributed=False, settle_s=0.0, **metadata):
    """Reset the peak after input generation to exclude temporary initialization tensors."""
    torch.cuda.reset_peak_memory_stats()
    reps = graph_trials(fn, steps, warm, distributed=distributed, settle_s=settle_s)
    ms = statistics.median(reps)
    peak = torch.cuda.max_memory_allocated()
    return dict(ms_per_step=ms, reps_ms=reps, vram_peak_gib=peak / GIB,
                vram_delta_gib=(peak - baseline) / GIB, **{metric: numerator / ms}, **metadata)


def write_operand(root, name, tensor):
    """Write exactly the bytes that the Alien runtime will consume."""
    tensor.contiguous().view(torch.uint8).cpu().numpy().tofile(root / (name + ".bin"))


def bench_pt_roofline(root, dev):
    """Generate shared operands, time PyTorch and leave raw inputs for Alien."""
    cells = {}
    pack = torch.compile(pack_nvfp4, fullgraph=True)
    for precision, steps in (("bf16", (40, 25, 15)), ("fp8", (50, 30, 20)), ("nvfp4", (60, 40, 25))):
        for (m, n, k), iters in zip(((4096, 4096, 4096), (8192, 8192, 8192), (8192, 28672, 8192)), steps):
            shape = str(m) if m == n else f"{m}x{n}"
            lbl = f"{precision}_gemm_{shape}"
            baseline = torch.cuda.memory_allocated()
            if precision == "nvfp4":
                a = nvfp4_weight((m, k), 101, dev, pack)
                b = nvfp4_weight((n, k), 102, dev, pack)
                for suffix, operand in zip(("a", "b", "sa", "sb"), (a[0], b[0], a[1], b[1])):
                    write_operand(root, f"{lbl}_{suffix}", operand)
                fn = lambda: scaled_fp4(a, b)
            else:
                a = bf16((m, k), 101, dev, 1.0)
                b = bf16((n, k), 102, dev, 1.0)
                if precision == "fp8":
                    a, b = a.to(torch.float8_e4m3fn), b.to(torch.float8_e4m3fn)
                    one = torch.ones((), device=dev)
                    fn = lambda: torch._scaled_mm(a, b.t(), scale_a=one, scale_b=one, out_dtype=torch.bfloat16, use_fast_accum=True)
                else:
                    fn = lambda: F.linear(a, b)
                write_operand(root, f"{lbl}_a", a)
                write_operand(root, f"{lbl}_b", b)
            cells[lbl] = timed_cell(fn, iters, 10, baseline, "tflops", 2 * m * n * k / 1e9,
                                    settle_s=GEMM_SETTLE_S, precision=precision)
            del fn, a, b
    cells.update(bench_pt_low_precision(root, dev, pack))
    return cells


def mx_operands(m, k, seed, dev):
    """Pack matched E2M1 values and encodable power-of-two VEC32 scales."""
    codes = det_rand(m * (k // 2), seed, 128, torch.float32, dev).floor().to(torch.int16) + 128
    scales = det_rand(m * (k // 32), seed + 10, 2, torch.float32, dev).floor() - 4
    return (codes.clamp(0, 255).to(torch.uint8).view(m, k // 2),
            swizzle_scales(torch.exp2(scales).to(torch.float8_e4m3fn).view(m, k // 32)
                           .view(torch.uint8).repeat_interleave(2, dim=1)))


def probe_sdpa_backends(operands, flops_num, *, is_causal=True, enable_gqa=True):
    """Probe all PyTorch SDPA backends on Blackwell and pick the strictly fastest supported backend."""
    probe = {}
    candidates = [("DEFAULT", None)]
    sdp_mod = getattr(getattr(torch, "nn", None), "attention", None)
    sdp_kernel = getattr(sdp_mod, "sdpa_kernel", None) if sdp_mod is not None else None
    sdp_enum = getattr(sdp_mod, "SDPBackend", None) if sdp_mod is not None else None
    if sdp_kernel is not None and sdp_enum is not None:
        for name in ("CUDNN_ATTENTION", "FLASH_ATTENTION", "EFFICIENT_ATTENTION"):
            be = getattr(sdp_enum, name, None)
            if be is not None:
                candidates.append((name, be))

    best_name, best_be, best_ms = "DEFAULT", None, float("inf")
    best_exp_name, best_exp_ms = None, float("inf")
    for name, be in candidates:
        ctx = (lambda b=be: sdp_kernel([b])) if be is not None else contextlib.nullcontext
        try:
            with ctx():
                for _ in range(2):
                    F.scaled_dot_product_attention(*operands, is_causal=is_causal, enable_gqa=enable_gqa)
            torch.cuda.synchronize()
            ev0 = torch.cuda.Event(enable_timing=True)
            ev1 = torch.cuda.Event(enable_timing=True)
            samples = []
            for _ in range(5):
                ev0.record()
                with ctx():
                    F.scaled_dot_product_attention(*operands, is_causal=is_causal, enable_gqa=enable_gqa)
                ev1.record()
                ev1.synchronize()
                samples.append(float(ev0.elapsed_time(ev1)))
            med_ms = statistics.median(samples)
            probe[name] = {
                "supported": True,
                "probe_ms": round(med_ms, 4),
                "probe_tflops": round(flops_num / med_ms, 2),
            }
            if med_ms < best_ms:
                best_ms, best_name, best_be = med_ms, name, be
            if be is not None and med_ms < best_exp_ms:
                best_exp_ms, best_exp_name = med_ms, name
        except Exception as exc:  # noqa: BLE001
            probe[name] = {"supported": False, "error": str(exc).splitlines()[0][:140]}
    # If DEFAULT tied within 1% of the fastest explicit backend, run the explicit backend so metadata is unambiguous.
    if best_name == "DEFAULT" and best_exp_name is not None and best_exp_ms <= best_ms * 1.01:
        best_name = best_exp_name
        best_be = getattr(sdp_enum, best_exp_name)
    return best_name, best_be, best_exp_name, probe, sdp_kernel


def bench_pt_low_precision(root, dev, pack):
    """Time padded NVFP4 GEMV, MXFP4-equivalent NVFP4 and matched SDPA inputs."""
    cells = {}
    m, k = 8192, 8192
    for n, shape, steps in ((8192, "8192", 40), (28672, "8192x28672", 25)):
        lbl = f"mxfp4_ue8m0_to_nvfp4_{shape}"
        baseline = torch.cuda.memory_allocated()
        a = mx_operands(m, k, 111, dev)
        b = mx_operands(n, k, 112, dev)
        for suffix, operand in zip(("a", "b", "sa", "sb"), (a[0], b[0], a[1], b[1])):
            write_operand(root, f"{lbl}_{suffix}", operand)
        cells[lbl] = timed_cell(lambda: scaled_fp4(a, b), steps, 10, baseline, "tflops", 2*m*n*k / 1e9,
                                settle_s=GEMM_SETTLE_S, precision="nvfp4",
                                comparison="Identical E2M1 values and VEC32 powers of two encoded as E4M3 VEC16 pairs")
        del a, b
    lbl, n = "nvfp4_gemv_m1_28672", 28672
    baseline = torch.cuda.memory_allocated()
    x, w = bf16((1, k), 121, dev, 1.0), nvfp4_weight((n, k), 122, dev, pack)
    for suffix, operand in zip(("x", "w", "sw"), (x, w[0], w[1])):
        write_operand(root, f"{lbl}_{suffix}", operand)
    cells[lbl] = timed_cell(lambda: scaled_fp4(pack(x), w)[:1], 200, 20, baseline, "tb_per_s",
                            (n*k/2 + n*k/16 + 2*(k+n)) / 1e9, settle_s=GEMM_SETTLE_S, precision="nvfp4", padded_m=16)
    del x, w
    for b, sl, steps, fp8 in ((4, 2048, 20, False), (2, 8192, 10, False), (1, 32768, 5, False), (2, 8192, 10, True)):
        lbl = f"flash_attn_{'fp8' if fp8 else 'bf16'}_s{sl}"
        baseline = torch.cuda.memory_allocated()
        operands = []
        for name, heads, seed in (("q", 32, 131), ("k", 8, 132), ("v", 8, 133)):
            x = bf16((b, heads, sl, 128), seed, dev, 0.5)
            if fp8:
                x = x.to(torch.float8_e4m3fn)
            write_operand(root, f"{lbl}_{name}", x)
            operands.append(x.to(torch.bfloat16))
        del x
        flops_num = 2 * b * 32 * sl * sl * 128 / 1e9
        best_name, best_be, best_exp, probe_info, sdp_kernel = probe_sdpa_backends(
            operands, flops_num, is_causal=True, enable_gqa=True
        )
        print(f"SDPA_PROBE {lbl} chosen={best_name} fastest_explicit={best_exp} probe={json.dumps(probe_info)}", flush=True)
        notes = {"sdpa_backend": best_name, "sdpa_fastest_explicit": best_exp, "sdpa_backend_probe": probe_info}
        if fp8:
            notes["comparison"] = "BF16 SDPA on FP8-rounded inputs; no native FP8 SDPA timing"
        if best_be is not None and sdp_kernel is not None:
            def run_sdpa(ops=operands, be=best_be, sk=sdp_kernel):
                with sk([be]):
                    return F.scaled_dot_product_attention(*ops, is_causal=True, enable_gqa=True)
        else:
            def run_sdpa(ops=operands):
                return F.scaled_dot_product_attention(*ops, is_causal=True, enable_gqa=True)
        cells[lbl] = timed_cell(run_sdpa, steps, 3, baseline, "tflops", flops_num, precision="bf16", **notes)
        operands.clear()
    return cells


def rope_tables(dev, dh):
    """Build NeoX tables with the same theta, dimension and extent as Alien."""
    inv = 500000.0 ** (-torch.arange(dh // 2, device=dev, dtype=torch.float32) * (2 / dh))
    phase = torch.arange(4096, device=dev, dtype=torch.float32)[:, None] * inv
    return phase.cos(), phase.sin()


def rope(x, cos, sin):
    """Apply NeoX RoPE with FP32 intermediates."""
    a, b = x.float().chunk(2, dim=-1)
    return torch.cat((a*cos - b*sin, b*cos + a*sin), dim=-1).to(x.dtype)


def rms(x, w):
    """Round once after normalization and weighting, as in Alien RMSNorm."""
    f = x.float()
    return (f * (f.square().mean(dim=-1, keepdim=True) + 1e-5).rsqrt() * w).to(x.dtype)


def prefill_attention(q, k, v, c, s):
    """Compile the reusable per-layer RoPE and causal GQA prefill region."""
    a = F.scaled_dot_product_attention(rope(q, c, s), rope(k, c, s), v, is_causal=True, enable_gqa=True)
    return a.transpose(1, 2).flatten(2).squeeze(0)


def serving_weights(spec, rank, world, nv, pack, dev):
    """Allocate the exact Alien serving weights, including per-rank vocab shards."""
    nl, d, hq, hkv, dh, ff, vocab = spec
    q, kv, ff = hq // world * dh, hkv // world * dh, ff // world
    seed = 301 if nv and spec == S405 else 201 if nv else 101 + rank
    emb = bf16((vocab // world, d), seed, dev)
    head = bf16((vocab // world, d), seed + 1 if nv else 202 + rank, dev)
    norm = norm_weight(d, seed + 2 if nv else 103, dev)
    layers = []
    for i in range(nl):
        sid = (5000 if nv else 1000) + 16 * i
        shapes = ((q + 2*kv, d), (d, q), (2*ff, d), (d, ff))
        ws = tuple(nvfp4_weight(sh, sid*31 + j, dev, pack) if nv else bf16(sh, sid + j, dev)
                   for j, sh in enumerate(shapes, 1))
        layers.append((ws, norm_weight(d, sid + 5, dev), norm_weight(d, sid + 6, dev)))
    return emb, head, norm, layers


def serve_cells(spec, rank, world, nv, dev):
    """Run each full-layer serving cell with matched shapes, caches and activation flow."""
    nl, d, hq, hkv, dh, _, _ = spec
    hq, hkv = hq // world, hkv // world
    pack = torch.compile(pack_nvfp4, fullgraph=True) if nv else None
    emb, head, norm, layers = serving_weights(spec, rank, world, nv, pack, dev)
    cos, sin = rope_tables(dev, dh)
    compiled_prefill = torch.compile(prefill_attention, fullgraph=True)
    readout = {}
    tag = f"llama3_{'405b' if spec == S405 else '70b'}_{'1gpu' if world == 1 else 'tp4'}_{'nvfp4' if nv else 'bf16'}"

    def linear(x, w):
        return scaled_fp4(pack(x.contiguous()), w)[:x.shape[0]] if nv else F.linear(x, w)

    for bsz, steps in ((1, 10), (8, 8)) if spec == S405 else (((1, 15),) if nv else ((1, 15), (8, 12), (32, 10))):
        baseline = torch.cuda.memory_allocated()
        cache_shape = (bsz, hkv, 2049, dh)
        kvs = [(bf16(cache_shape, 9000+2*i, dev, 0.05), bf16(cache_shape, 9001+2*i, dev, 0.05))
               for i in range(nl, 0, -1)]
        tokens = torch.arange(1, bsz+1, device=dev)
        cp, sp = cos[2048], sin[2048]

        def decode():
            x = F.embedding(tokens, emb) if rank == 0 else torch.zeros((bsz, d), device=dev, dtype=emb.dtype)
            if world > 1:
                dist.all_reduce(x)
            for ((wq, wo, wg, wd), n1, n2), (km, vm) in zip(layers, kvs):
                h = linear(rms(x, n1), wq)
                q, k, v = h.split((hq*dh, hkv*dh, hkv*dh), dim=-1)
                q = rope(q.view(bsz, hq, 1, dh), cp, sp)
                km[:, :, -1:, :].copy_(rope(k.view(bsz, hkv, 1, dh), cp, sp))
                vm[:, :, -1:, :].copy_(v.view(bsz, hkv, 1, dh))
                h = F.scaled_dot_product_attention(q, km, vm, enable_gqa=True).reshape(bsz, hq*dh)
                h = linear(h, wo)
                if world > 1:
                    dist.all_reduce(h)
                x = x + h
                g, u = linear(rms(x, n2), wg).chunk(2, dim=-1)
                h = linear((F.silu(g.float()) * u.float()).to(x.dtype), wd)
                if world > 1:
                    dist.all_reduce(h)
                x = x + h
            return F.linear(rms(x, norm), head).argmax(dim=-1)

        readout[f"{tag}_decode_b{bsz}"] = timed_cell(decode, steps, 5, baseline, "tok_per_s", bsz*1000,
            distributed=world > 1, layers=nl, context_tokens=2048,
            **({"padded_m": 16, "activation_quantizer": NV_QUANT_NOTE} if nv else {}))
        del decode, kvs

    if spec == S70 or nv:
        baseline = torch.cuda.memory_allocated()
        sl = 512
        tokens = torch.arange(1, sl+1, device=dev)
        cp, sp = cos[:sl], sin[:sl]

        def prefill():
            x = F.embedding(tokens, emb) if rank == 0 else torch.zeros((sl, d), device=dev, dtype=emb.dtype)
            if world > 1:
                dist.all_reduce(x)
            for (wq, wo, wg, wd), n1, n2 in layers:
                h = linear(rms(x, n1), wq)
                q, k, v = h.split((hq*dh, hkv*dh, hkv*dh), dim=-1)
                q = q.view(1, sl, hq, dh).transpose(1, 2)
                k = k.view(1, sl, hkv, dh).transpose(1, 2)
                v = v.view(1, sl, hkv, dh).transpose(1, 2)
                h = linear(compiled_prefill(q, k, v, cp, sp), wo)
                if world > 1:
                    dist.all_reduce(h)
                x = x + h
                g, u = linear(rms(x, n2), wg).chunk(2, dim=-1)
                h = linear((F.silu(g.float()) * u.float()).to(x.dtype), wd)
                if world > 1:
                    dist.all_reduce(h)
                x = x + h
            return F.linear(rms(x, norm)[-1:], head).argmax(dim=-1)

        steps = 6 if spec == S405 else 10 if nv else 8
        readout[f"{tag}_prefill_s512"] = timed_cell(prefill, steps, 3, baseline, "tok_per_s", sl*1000,
            distributed=world > 1, layers=nl, compiled_region="RoPE and causal GQA per layer, Inductor fullgraph",
            **({"activation_quantizer": NV_QUANT_NOTE} if nv else {}))
    return readout


def bench_pt_allreduce(rank, dev):
    """Replay out-of-place NCCL all-reduce so every trial sees the same finite input."""
    result = {}
    for nbytes, steps in ((16384, 200), (65536, 200), (262144, 100), (524288, 100)):
        baseline = torch.cuda.memory_allocated()
        x = bf16((nbytes // 2,), 7000+nbytes+rank, dev, 0.1)
        result[f"nvlink5_ar_{nbytes // 1024}k"] = timed_cell(
            lambda: funcol.wait_tensor(funcol.all_reduce(x, "sum", dist.group.WORLD)), steps, 20,
            baseline, "busbw_gb_per_s", 1.5*nbytes / 1e6, distributed=True, operation="out-of-place")
    return result


def run_strict_parity(lib_path, dev):
    """Check bit-exact FILL_RAND and NVFP4 quantization independently of timing."""
    lib = ctypes.CDLL(str(lib_path))
    ptr, u64, i32 = ctypes.c_void_p, ctypes.c_uint64, ctypes.c_int32
    lib.alien_ml_ffi_create.argtypes = [ctypes.c_char_p, i32]
    lib.alien_ml_ffi_create.restype = ptr
    lib.alien_ml_ffi_last_error.argtypes = []
    lib.alien_ml_ffi_last_error.restype = ctypes.c_char_p
    lib.alien_ml_ffi_destroy.argtypes = [ptr]
    lib.alien_ml_ffi_destroy.restype = None
    lib.alien_ml_ffi_rpc.argtypes = [ptr, ctypes.c_char_p, u64, ptr, u64, ctypes.POINTER(u64)]
    lib.alien_ml_ffi_rpc.restype = i32
    lib.alien_ml_ffi_download.argtypes = [ptr, u64, ptr, u64, ctypes.POINTER(u64)]
    lib.alien_ml_ffi_download.restype = i32
    state = lib.alien_ml_ffi_create(b"cuda", 4)
    if not state:
        raise RuntimeError(f"Alien FFI create failed: {lib.alien_ml_ffi_last_error()!r}")

    def rpc(command):
        msg = f"V1 1 {command}".encode()
        buf, n = ctypes.create_string_buffer(32768), u64()
        rc = lib.alien_ml_ffi_rpc(state, msg, len(msg), buf, len(buf), ctypes.byref(n))
        txt = buf.raw[:n.value].decode().strip()
        if rc != 0 or txt.split()[:2] != ["OK", "1"]:
            raise RuntimeError(f"Alien {command}: {rc}: {txt}")
        return txt[4:].strip()

    def read(h, like):
        t = torch.empty(like.shape, dtype=like.dtype)
        cap, n = t.numel()*t.element_size(), u64()
        rc = lib.alien_ml_ffi_download(state, h, ptr(t.data_ptr()), cap, ctypes.byref(n))
        if rc or n.value != cap:
            raise RuntimeError(f"Alien download: {rc}, {n.value}/{cap} bytes")
        return t

    try:
        rpc("FP4_LT_PREPARE")
        m, k, seed = 128, 1024, 4242
        ref = bf16((m, k), seed, dev)
        rq, rs = pack_nvfp4(ref)
        x = int(rpc(f"FILL_RAND bf16 {m*k} {seed} 0.02"))
        q = int(rpc(f"ALLOC u8 {rq.numel()}"))
        s = int(rpc(f"ALLOC u8 {rs.numel()}"))
        rpc(f"FP4_QUANT_NVFP4 {x} {q} {s} 0 {m} {k}")
        rpc("SYNC")
        for name, h, target in (("FILL_RAND", x, ref), ("FP4 values", q, rq), ("FP4 scales", s, rs)):
            if not torch.equal(read(h, target), target.cpu()):
                raise RuntimeError(f"shared operand mismatch: {name}")
            rpc(f"FREE {h}")
        handles = int(dict(tok.split("=", 1) for tok in rpc("INFO").split() if "=" in tok)["active_handles"])
        if handles != 0:
            raise RuntimeError(f"Alien FFI parity leaked {handles} handles")
        return dict(fill_rand_bf16_bit_exact=True, nvfp4_packed_values_bit_exact=True,
                    nvfp4_swizzled_scales_bit_exact=True, active_handles=handles)
    finally:
        lib.alien_ml_ffi_destroy(state)


def pt_worker(rank, port, out, mode, parity_dir):
    """Run the external multi-GPU baseline on an isolated NCCL group."""
    configure_torch()
    torch.cuda.set_device(rank)
    dev = torch.device(f"cuda:{rank}")
    dist.init_process_group("nccl", init_method=f"tcp://127.0.0.1:{port}", rank=rank, world_size=WORLD,
                            timeout=timedelta(seconds=180), device_id=dev)
    try:
        if mode.startswith("train"):
            from bench_msl_4xgb300_blackwell_train import run_train, run_train_parity
            cells = run_train_parity(rank, dev, parity_dir) if mode == "train-parity" else run_train(rank, dev)
        else:
            with torch.inference_mode():
                cells = bench_pt_allreduce(rank, dev) if mode == "allreduce" else serve_cells(
                    S405 if mode == "405b" else S70, rank, WORLD, False, dev)
        if rank == 0:
            Path(out).write_text(json.dumps(cells, allow_nan=False))
    finally:
        dist.destroy_process_group()


def run_pt_multi(mode, port, root):
    """Give every PyTorch distributed mode its own fresh processes and output file."""
    out = root / f"torch-{mode}.json"
    mp.spawn(pt_worker, args=(port, str(out), mode, str(root)), nprocs=WORLD, join=True)
    return json.loads(out.read_text())


def run_alien(args, root, mode, port=0, extra=None):
    """Run the native Alien binary with the exact Alien CLI and nested output schema."""
    if mode == "train-parity":
        out = root / "alien_trpar.json"
    else:
        out = root / f"alien-{mode}-{port}.json"
    opt = ["--mode", mode, "--out", str(root if mode == "train-parity" else out), "--rand-dir", str(root)]
    if port:
        opt += ["--port", str(port), "--self-bin", str(args.alien_bin)]
    if extra:
        opt += ["--extra", extra]
    subprocess.run([args.alien_bin, "--call", "main", "--", "--rt-bin", args.rt_bin, *opt], check=True, timeout=840)
    doc = json.loads(out.read_text())
    if doc.get("active_handles") != 0:
        raise RuntimeError(f"Alien {mode} reported nonzero or missing active_handles")
    return doc


def run_native_parity(args):
    """Validate the native regression binary against the same runtime used for the benchmark."""
    flags = [args.parity_bin, "--call", "main", "--", "--rt-bin", args.rt_bin, "--skip-json", "1"]
    proc = subprocess.run(flags, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=300, check=True)
    print(proc.stdout, end="", flush=True)
    live_checks = [f"[PASS] Live Check {c}" for c in "ABCDEFG"]
    live_checks += ["[PASS] Live Check G1:", "[PASS] Live Check G2:", "[PASS] Live Check G3:"]
    if "[SKIP]" in proc.stdout or not all(marker in proc.stdout for marker in live_checks) or (
            "full parity & safety suite + active_handles=0 OK" not in proc.stdout):
        raise RuntimeError("Native parity did not execute all GPU checks (A..G) with zero remaining handles")
    return dict(active_handles=0, passed=True)


def check_train_parity(alien, pytorch):
    """Reject missing shared weights and vacuous loss/gradient values before scoring."""
    if pytorch.get("loaded_master_params") is not True:
        raise RuntimeError("PyTorch training parity did not load the Alien master weights")
    for k, tol in (("loss0", 0.01), ("loss1", 0.01), ("gnorm0", 0.05), ("gnorm1", 0.05)):
        a, b = alien[k], pytorch[k]
        if not (math.isfinite(a) and math.isfinite(b) and min(a, b) > 0 and math.isclose(a, b, rel_tol=tol)):
            raise RuntimeError(f"shared-weight CP4 mismatch: {k} Alien={a}, PyTorch={b}")
    return dict(alien_ml=alien, pytorch=pytorch, layers=2, cp=4, rel_tolerance_loss=0.01, rel_tolerance_grad_norm=0.05)


def paired_results(alien, pytorch):
    """Require every baseline, with an explicit no-score record for unsupported/OOM cells."""
    if alien.keys() != pytorch.keys():
        raise RuntimeError(f"unpaired cells: Alien only {alien.keys()-pytorch.keys()}; PyTorch only {pytorch.keys()-alien.keys()}")
    out, speedups = {}, []
    for name, a in alien.items():
        p = pytorch[name]
        for side in (a, p):
            if "unavailable" in side:
                continue
            if len(side["reps_ms"]) != 3 or not all(math.isfinite(x) and x > 0 for x in side["reps_ms"]):
                raise RuntimeError(f"bad trials: {name}: {side}")
        sp = p["ms_per_step"] / a["ms_per_step"] if "unavailable" not in p else None
        if sp is not None and name != "flash_attn_fp8_s8192":
            speedups.append(sp)
        out[name] = dict(alien_ml=a, pytorch=p, speedup_vs_pt=sp)
    return out, speedups


def main():
    """Run parity and all benchmark modes, then atomically publish exact generated results."""
    ap = argparse.ArgumentParser(description=__doc__)
    for flag in ("alien-bin", "parity-bin", "rt-bin", "rt-lib", "out-json"):
        ap.add_argument("--" + flag, required=True, type=lambda p: Path(p).resolve())
    args = ap.parse_args()
    configure_torch()
    if torch.cuda.device_count() != WORLD or any(torch.cuda.get_device_capability(i) != (10, 3) for i in range(WORLD)):
        raise RuntimeError("Expected exactly four sm_103 GPUs")
    dev = torch.device("cuda:0")
    props = torch.cuda.get_device_properties(dev)
    aln, pt = {}, {}
    with tempfile.TemporaryDirectory(prefix="b300-bench-") as temp:
        root = Path(temp)
        parity = run_strict_parity(args.rt_lib, dev)
        parity["native"] = run_native_parity(args)
        parity["train"] = check_train_parity(run_alien(args, root, "train-parity", 29841),
                                             run_pt_multi("train-parity", 29842, root))
        with torch.inference_mode():
            pt.update(bench_pt_roofline(root, dev))
            torch.cuda.empty_cache()
            aln.update(run_alien(args, root, "roofline")["cells"])
            for spec, mode in ((S70, "serve-70b-1gpu"), (S405, "serve-405b-nvfp4-1gpu")):
                a = run_alien(args, root, mode)["cells"]
                aln.update(a)
                torch.cuda.empty_cache()
                if spec == S70:
                    pt.update(serve_cells(spec, 0, 1, False, dev))
                try:
                    pt.update(serve_cells(spec, 0, 1, True, dev))
                except torch.OutOfMemoryError:
                    if spec != S405:
                        raise
                    note = "PyTorch NVFP4 serving ran out of memory; dense BF16 weights alone exceed a single B300. No timing substituted."
                    pt.update({k: dict(unavailable=note, layers=126) for k in a})
                gc.collect()
                torch.cuda.empty_cache()
        ar = run_alien(args, root, "allreduce", 29851)
        aln.update(ar["cells"])
        pt.update(run_pt_multi("allreduce", 29852, root))
        for i, model in enumerate(("70b", "405b")):
            aln.update(run_alien(args, root, "serve-tp4", 29861+i, model)["cells"])
            pt.update(run_pt_multi(model, 29863+i, root))
        aln.update(run_alien(args, root, "train-4gpu", 29870)["cells"])
        pt.update(run_pt_multi("train", 29910, root))
    results, speedups = paired_results(aln, pt)
    src = Path(__file__).resolve()
    repo = src.parents[2]
    sources = (src, src.with_suffix(".aln"), src.with_name("bench_msl_4xgb300_blackwell_train.py"),
               repo / "tests/ml/m15_msl_4xgb300_blackwell_oss_parity_test.aln")
    doc = dict(meta=dict(benchmark="4x B300: native Alien-ML vs external PyTorch", gpu=props.name, gpu_count=WORLD,
                         hbm_gib_per_gpu=props.total_memory/GIB, sm_count=props.multi_processor_count,
                         compute_cap="10.3", host_arch=platform.machine(), pytorch_version=str(torch.__version__),
                         cuda_version=torch.version.cuda, nccl_version=torch.cuda.nccl.version(),
                         cudnn_version=torch.backends.cudnn.version(), oneshot_transport=ar["oneshot_transport"],
                         alien_active_handles=0,
                         script_sha256={str(s.relative_to(repo)): hashlib.sha256(s.read_bytes()).hexdigest() for s in sources},
                         protocol=dict(trials=3, allow_tf32=False, inputs="synthetic and deterministic",
                                       gemm_thermal_settle_s=GEMM_SETTLE_S),
                         pytorch_notes="CUDAGraph inference; Inductor-compiled prefill RoPE/GQA and NVFP4 packing; "
                                       "compiled training compute regions; native _scaled_mm with padded M=16; "
                                       "MXFP4-equivalent NVFP4 with identical encoded values. FP8 attention uses "
                                       "BF16 SDPA on FP8-rounded inputs and is excluded from the aggregate. "
                                       "Memory is tracked live allocation on rank zero (not allocator reservation, "
                                       "CUDA context, or whole-device usage); delta is relative to cell entry. "
                                       "PyTorch NVFP4 serving quantizes activations with an Inductor-compiled "
                                       "pack_nvfp4 reference (see activation_quantizer), not a fused vendor kernel. "
                                       "PyTorch training keeps FP32 master weights with BF16 compute, uses the DDP "
                                       "bf16 comm hook for DP4 and a coalesced bf16 AVG all-reduce for CP4 with a "
                                       "zigzag ring FA2 fallback, and the faster of fused and foreach AdamW "
                                       "(timed once per run, see adamw_impl_probe; on this nightly the fused "
                                       "kernel was about 3x slower). Timed loops have no per-step "
                                       "host sync or loss collective (loss and grad norm are read once per trial). "
                                       "One extra untimed step per cell records phase_ms_probe (forward, backward "
                                       "with overlapped DDP all-reduce, grad_sync, clip, adamw) to explain the step time."),
               parity=parity, results=results,
               summary=dict(cells_total=len(results), cells_scored=len(speedups),
                            alien_wins=sum(s >= 1 for s in speedups), geomean_speedup=statistics.geometric_mean(speedups)))
    with tempfile.NamedTemporaryFile(mode="w", dir=args.out_json.parent, prefix=".b300-results-", delete=False) as f:
        try:
            json.dump(doc, f, indent=2, allow_nan=False)
            f.write("\n")
            f.close()
            os.replace(f.name, args.out_json)
        finally:
            Path(f.name).unlink(missing_ok=True)
    print("MSL15_JSON_BEGIN", json.dumps(doc, indent=2, allow_nan=False), "MSL15_JSON_END", sep="\n", flush=True)


if __name__ == "__main__":
    main()
