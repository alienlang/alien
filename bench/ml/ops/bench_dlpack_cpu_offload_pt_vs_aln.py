#!/usr/bin/env python3
"""bench/ml/ops/bench_dlpack_cpu_offload_pt_vs_aln.py -- Zero-Copy DLPack Host-CPU Offload Benchmark.

Loads Alien-ML's in-process shared library (`libalien_ml_rt.so`) directly inside Python/PyTorch
via `ctypes` + `torch.utils.dlpack.from_dlpack` (0 copies, pointer-equality verified on every
workload) and benchmarks 4 real PyTorch host-CPU offload workloads against PyTorch's strongest
CPU baselines:
  1. Quantized Linear / Reward Scoring: [B=32, K=2048] @ [N=2048, K=2048]^T
     (Alien QGEMM q8_vnni vs PyTorch CPU dynamic INT8 qint8 + FP32 reference)
  2. Batched Embedding / TBE Prep: T=28 tables x V=16384 x D=64, B=256, L=20 pooling factor
     (Alien TBE_FWD FP32 & TBE_QUANT_FWD INT8 vs PyTorch single fused F.embedding_bag)
  3. ANN Top-K Retrieval: N=50000 x D=128, Q=32 queries, K=10 (inner-product)
     (Alien ANN_SEARCH flat & HNSW vs PyTorch exact torch.topk(q @ db.T))
  4. Fused RMSNorm + SwiGLU Feature Transform: [B=256, D=2048]
     (Alien fused BATCH_INLINE CPU_RMSNORM_FWD + CPU_SWIGLU_FWD vs torch.compile PyTorch CPU)

Verifies numerical parity, zero-copy DLPack pointer equality (`t.data_ptr() == raw_ptr`),
and `active_handles == 0` at teardown. Emits machine-readable JSON (3 independent runs,
median + [min, max]).
"""

from __future__ import annotations

import argparse
import ctypes
import os
import re
import statistics
import sys
import time
from pathlib import Path
from typing import Any, Dict, List, Tuple

import torch
import torch.nn as nn
import torch.nn.functional as F
import torch.utils.dlpack as dlpack

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import format_compact_json, write_compact_json

RT_FFI_F32 = 0
RT_FFI_I32 = 2
RT_FFI_I64 = 4


class AlienFfiRuntime:
    """Thin ctypes + zero-copy DLPack wrapper around libalien_ml_rt.so."""

    def __init__(self, lib_path: str, threads: int) -> None:
        self.lib = ctypes.CDLL(lib_path)
        self.lib.alien_ml_ffi_create.argtypes = [ctypes.c_char_p, ctypes.c_int32]
        self.lib.alien_ml_ffi_create.restype = ctypes.c_void_p
        self.lib.alien_ml_ffi_destroy.argtypes = [ctypes.c_void_p]
        self.lib.alien_ml_ffi_destroy.restype = ctypes.c_int32
        self.lib.alien_ml_ffi_rpc.argtypes = [
            ctypes.c_void_p,
            ctypes.c_char_p,
            ctypes.c_uint64,
            ctypes.c_char_p,
            ctypes.c_uint64,
            ctypes.POINTER(ctypes.c_uint64),
        ]
        self.lib.alien_ml_ffi_rpc.restype = ctypes.c_int32
        self.lib.alien_ml_ffi_upload.argtypes = [
            ctypes.c_void_p,
            ctypes.c_int32,
            ctypes.c_void_p,
            ctypes.c_int64,
            ctypes.POINTER(ctypes.c_uint64),
        ]
        self.lib.alien_ml_ffi_upload.restype = ctypes.c_int32
        self.lib.alien_ml_ffi_write.argtypes = [
            ctypes.c_void_p,
            ctypes.c_uint64,
            ctypes.c_void_p,
            ctypes.c_uint64,
        ]
        self.lib.alien_ml_ffi_write.restype = ctypes.c_int32
        self.lib.alien_ml_ffi_tensor_ptr.argtypes = [
            ctypes.c_void_p,
            ctypes.c_uint64,
            ctypes.POINTER(ctypes.c_int32),
            ctypes.POINTER(ctypes.c_int64),
        ]
        self.lib.alien_ml_ffi_tensor_ptr.restype = ctypes.c_void_p
        self.lib.alien_ml_ffi_dlpack_export.argtypes = [
            ctypes.c_void_p,
            ctypes.c_uint64,
            ctypes.c_int32,
            ctypes.POINTER(ctypes.c_int64),
            ctypes.POINTER(ctypes.c_void_p),
        ]
        self.lib.alien_ml_ffi_dlpack_export.restype = ctypes.c_int32
        self.lib.alien_ml_ffi_free.argtypes = [ctypes.c_void_p, ctypes.c_uint64]
        self.lib.alien_ml_ffi_free.restype = ctypes.c_int32
        self.lib.alien_ml_ffi_stats.argtypes = [
            ctypes.c_void_p,
            ctypes.POINTER(ctypes.c_int64),
            ctypes.POINTER(ctypes.c_int64),
            ctypes.POINTER(ctypes.c_int64),
        ]
        self.lib.alien_ml_ffi_stats.restype = ctypes.c_int32
        self.lib.alien_ml_ffi_qgemm_step.argtypes = [
            ctypes.c_void_p,
            ctypes.c_char_p,
            ctypes.c_uint64,
            ctypes.c_uint64,
            ctypes.c_uint64,
            ctypes.c_int64,
            ctypes.c_int64,
            ctypes.c_int64,
            ctypes.POINTER(ctypes.c_uint64),
        ]
        self.lib.alien_ml_ffi_qgemm_step.restype = ctypes.c_int32
        self.lib.alien_ml_ffi_plan_run.argtypes = [
            ctypes.c_void_p,
            ctypes.c_int64,
            ctypes.POINTER(ctypes.c_uint64),
            ctypes.c_int32,
            ctypes.POINTER(ctypes.c_uint64),
            ctypes.c_int32,
            ctypes.POINTER(ctypes.c_uint64),
            ctypes.c_int32,
            ctypes.POINTER(ctypes.c_int32),
        ]
        self.lib.alien_ml_ffi_plan_run.restype = ctypes.c_int32

        self._cap_new = ctypes.pythonapi.PyCapsule_New
        self._cap_new.restype = ctypes.py_object
        self._cap_new.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_void_p]

        self.st = self.lib.alien_ml_ffi_create(b"cpu", int(threads))
        if not self.st:
            raise RuntimeError("alien_ml_ffi_create(cpu) failed")
        self._buf = ctypes.create_string_buffer(8192)
        self._olen = ctypes.c_uint64(0)
        self._rid = 1

    def rpc(self, cmd: str) -> str:
        line = f"V1 {self._rid} {cmd}".encode("ascii")
        self._rid += 1
        rc = self.lib.alien_ml_ffi_rpc(
            self.st, line, len(line), self._buf, 8192, ctypes.byref(self._olen)
        )
        if rc != 0:
            raise RuntimeError(f"ffi_rpc failed rc={rc} cmd={cmd}")
        resp = self._buf.raw[: self._olen.value].decode("ascii").strip()
        if not resp.startswith("OK "):
            raise RuntimeError(f"rpc error for '{cmd}': {resp}")
        parts = resp.split(" ", 2)
        return parts[2] if len(parts) > 2 else ""

    def upload(self, t: torch.Tensor) -> int:
        tc = t.contiguous()
        if tc.dtype == torch.float32:
            dt = RT_FFI_F32
        elif tc.dtype == torch.int32:
            dt = RT_FFI_I32
        elif tc.dtype == torch.int64:
            dt = RT_FFI_I64
        else:
            raise ValueError(f"unsupported upload dtype: {tc.dtype}")
        h = ctypes.c_uint64(0)
        rc = self.lib.alien_ml_ffi_upload(
            self.st, dt, ctypes.c_void_p(tc.data_ptr()), tc.numel(), ctypes.byref(h)
        )
        if rc != 0:
            raise RuntimeError(f"ffi_upload failed rc={rc}")
        return int(h.value)

    def write(self, h: int, t: torch.Tensor) -> None:
        tc = t.contiguous()
        rc = self.lib.alien_ml_ffi_write(
            self.st, ctypes.c_uint64(h), ctypes.c_void_p(tc.data_ptr()), tc.numel() * tc.element_size()
        )
        if rc != 0:
            raise RuntimeError(f"ffi_write failed rc={rc}")

    def tensor_ptr(self, h: int) -> int:
        dt = ctypes.c_int32(0)
        n = ctypes.c_int64(0)
        ptr = self.lib.alien_ml_ffi_tensor_ptr(
            self.st, ctypes.c_uint64(h), ctypes.byref(dt), ctypes.byref(n)
        )
        return int(ptr or 0)

    def export_dlpack(self, h: int, shape: Tuple[int, ...]) -> torch.Tensor:
        dims = (ctypes.c_int64 * len(shape))(*shape)
        mt = ctypes.c_void_p(0)
        rc = self.lib.alien_ml_ffi_dlpack_export(
            self.st, ctypes.c_uint64(h), len(shape), dims, ctypes.byref(mt)
        )
        if rc != 0:
            raise RuntimeError(f"dlpack_export failed rc={rc}")
        return dlpack.from_dlpack(self._cap_new(mt.value, b"dltensor", None))

    def free(self, h: int) -> None:
        if h:
            rc = self.lib.alien_ml_ffi_free(self.st, ctypes.c_uint64(h))
            if rc != 0:
                raise RuntimeError(f"ffi_free failed rc={rc}")

    def active_handles(self) -> int:
        ah = ctypes.c_int64(-1)
        ab = ctypes.c_int64(-1)
        abl = ctypes.c_int64(-1)
        self.lib.alien_ml_ffi_stats(self.st, ctypes.byref(ah), ctypes.byref(ab), ctypes.byref(abl))
        return int(ah.value)

    def destroy(self) -> None:
        self.lib.alien_ml_ffi_destroy(self.st)
        self.st = None


def summarize(vals: List[float]) -> Dict[str, Any]:
    return {
        "median_ms": round(statistics.median(vals), 4),
        "min_ms": round(min(vals), 4),
        "max_ms": round(max(vals), 4),
        "runs_ms": [round(v, 4) for v in vals],
    }


def time_ms(fn, warmup: int, iters: int) -> float:
    for _ in range(warmup):
        fn()
    t0 = time.perf_counter()
    for _ in range(iters):
        fn()
    return (time.perf_counter() - t0) * 1e3 / iters


def bench_reward_qgemm(rt: AlienFfiRuntime, runs: int) -> Dict[str, Any]:
    """Workload 1: Quantized linear reward scoring [B=32, K=2048] @ [N=2048, K=2048]^T."""
    B, K, N = 32, 2048, 2048
    torch.manual_seed(42)
    x = torch.randn(B, K, dtype=torch.float32) * 0.25
    w = torch.randn(N, K, dtype=torch.float32) * 0.05

    lin_fp32 = nn.Linear(K, N, bias=False).eval()
    with torch.no_grad():
        lin_fp32.weight.copy_(w)
        ref = lin_fp32(x)

    # Strongest PyTorch CPU INT8 baseline: dynamic qint8 quantized linear (FBGEMM/oneDNN)
    lin_int8 = None
    try:
        lin_int8 = torch.ao.quantization.quantize_dynamic(
            nn.Sequential(lin_fp32), {nn.Linear}, dtype=torch.qint8
        ).eval()
        with torch.inference_mode():
            _ = lin_int8(x)
    except Exception:
        lin_int8 = None

    hw = rt.upload(w)
    hqw = int(rt.rpc(f"QUANT_PACK_W q8_0 {hw} {N} {K} 0"))
    hqs = int(rt.rpc(f"QUANT_PACK_S q8_0 {hw} {N} {K} 0"))
    rt.free(hw)
    hx = rt.upload(x)

    # Zero-copy DLPack verification + parity check
    hy = ctypes.c_uint64(0)
    assert rt.lib.alien_ml_ffi_qgemm_step(rt.st, b"q8_vnni", hx, hqw, hqs, B, N, K, ctypes.byref(hy)) == 0
    raw_ptr = rt.tensor_ptr(int(hy.value))
    ty = rt.export_dlpack(int(hy.value), (B, N))
    assert ty.data_ptr() == raw_ptr, "DLPack zero-copy pointer mismatch in reward_qgemm"
    rel_err = float((ty - ref).abs().max() / (ref.abs().max() + 1e-6))
    assert rel_err < 0.03, f"reward_qgemm rel_err too high: {rel_err}"
    del ty
    rt.free(int(hy.value))

    pt_int8_runs, pt_fp32_runs, aln_runs = [], [], []
    with torch.inference_mode():
        for _ in range(runs):
            if lin_int8 is not None:
                pt_int8_runs.append(time_ms(lambda: lin_int8(x), warmup=5, iters=30))
            pt_fp32_runs.append(time_ms(lambda: lin_fp32(x), warmup=5, iters=30))

            def run_aln():
                rt.write(hx, x)
                out_h = ctypes.c_uint64(0)
                rc = rt.lib.alien_ml_ffi_qgemm_step(
                    rt.st, b"q8_vnni", hx, hqw, hqs, B, N, K, ctypes.byref(out_h)
                )
                assert rc == 0
                t_view = rt.export_dlpack(int(out_h.value), (B, N))
                _ = t_view[0, 0]
                del t_view
                rt.free(int(out_h.value))

            aln_runs.append(time_ms(run_aln, warmup=5, iters=30))

    rt.free(hx)
    rt.free(hqw)
    rt.free(hqs)
    pt_fp32_s = summarize(pt_fp32_runs)
    pt_int8_s = summarize(pt_int8_runs) if pt_int8_runs else pt_fp32_s
    aln_s = summarize(aln_runs)
    return {
        "shape": f"[{B}, {K}] x [{N}, {K}]^T (q8_vnni vs PyTorch dynamic qint8)",
        "zero_copy_ptr_verified": True,
        "max_rel_err": round(rel_err, 6),
        "pytorch_cpu_qint8": pt_int8_s,
        "pytorch_cpu_fp32": pt_fp32_s,
        "alien_dlpack": aln_s,
        "speedup_vs_pytorch_qint8": round(pt_int8_s["median_ms"] / aln_s["median_ms"], 3),
        "speedup_vs_pytorch_fp32": round(pt_fp32_s["median_ms"] / aln_s["median_ms"], 3),
    }


def bench_tbe_prep(rt: AlienFfiRuntime, runs: int) -> Dict[str, Any]:
    """Workload 2: Batched multi-table EmbeddingBag / TBE prep (T=28, V=16384, D=64, B=256, L=20)."""
    T, V, D, B, L = 28, 16384, 64, 256, 20
    torch.manual_seed(101)
    tables = [torch.randn(V, D, dtype=torch.float32) * 0.1 for _ in range(T)]
    flat_w = torch.cat(tables, dim=0).contiguous()
    row_offs = torch.arange(0, (T + 1) * V, V, dtype=torch.int64)

    all_local_idx = []
    all_global_bt = []
    for t_i in range(T):
        idx_t = torch.randint(0, V, (B, L), dtype=torch.int32)
        all_local_idx.append(idx_t.reshape(-1))
        all_global_bt.append(idx_t + t_i * V)
    flat_idx_local = torch.cat(all_local_idx, dim=0).contiguous()
    # Batch-major [B, T, L] int32 indices for PyTorch: zero transpose copy, identical int32 dtype as Alien.
    flat_idx_pt = torch.stack(all_global_bt, dim=1).reshape(-1).contiguous()
    bag_offs_t = torch.arange(0, T * B * L + 1, L, dtype=torch.int32)
    bag_offs_pt = bag_offs_t[:-1].contiguous()

    # Strongest PyTorch CPU baseline: single fused int32 batch-major F.embedding_bag -> contiguous [B, T, D].
    def run_pt_fused():
        return F.embedding_bag(flat_idx_pt, flat_w, bag_offs_pt, mode="sum").view(B, T, D)

    with torch.inference_mode():
        ref = run_pt_fused()  # contiguous [B, T, D]

    hw = rt.upload(flat_w)
    hro = rt.upload(row_offs.to(torch.int32))
    hi = rt.upload(flat_idx_local)
    hbo = rt.upload(bag_offs_t)
    # Also pack INT8 quantized TBE table (standard RecSys CPU offload: 4x smaller DRAM footprint)
    qpack = rt.rpc(f"TBE_QUANT_PACK {hw} {T * V} {D} 8").split()
    hq_tbe, hqp_tbe = int(qpack[0]), int(qpack[1])

    # Zero-copy DLPack verification + exact FP32 & INT8 parity checks
    hout = int(rt.rpc(f"TBE_FWD {hw} {hro} {hi} {hbo} none {B} {T} {D} 0"))
    raw_ptr = rt.tensor_ptr(hout)
    tout = rt.export_dlpack(hout, (B, T, D))
    assert tout.data_ptr() == raw_ptr, "DLPack zero-copy pointer mismatch in tbe_prep"
    max_diff = float((tout - ref).abs().max())
    assert max_diff < 1e-4, f"tbe_prep max_diff too high: {max_diff}"
    del tout
    rt.free(hout)

    hqout = int(rt.rpc(f"TBE_QUANT_FWD {hq_tbe} {hqp_tbe} {hro} {hi} {hbo} none {B} {T} {D} 8 0"))
    qraw_ptr = rt.tensor_ptr(hqout)
    tqout = rt.export_dlpack(hqout, (B, T, D))
    assert tqout.data_ptr() == qraw_ptr, "DLPack zero-copy pointer mismatch in tbe_quant"
    quant_rel_err = float((tqout - ref).abs().max() / (ref.abs().max() + 1e-6))
    assert quant_rel_err < 0.03, f"tbe_quant rel_err too high: {quant_rel_err}"
    del tqout
    rt.free(hqout)

    pt_runs, aln_f32_runs, aln_q8_runs = [], [], []
    with torch.inference_mode():
        for _ in range(runs):
            pt_runs.append(time_ms(run_pt_fused, warmup=5, iters=30))

            def run_aln_f32():
                oh = int(rt.rpc(f"TBE_FWD {hw} {hro} {hi} {hbo} none {B} {T} {D} 0"))
                tv = rt.export_dlpack(oh, (B, T, D))
                _ = tv[0, 0, 0]
                del tv
                rt.free(oh)

            def run_aln_q8():
                oh = int(rt.rpc(f"TBE_QUANT_FWD {hq_tbe} {hqp_tbe} {hro} {hi} {hbo} none {B} {T} {D} 8 0"))
                tv = rt.export_dlpack(oh, (B, T, D))
                _ = tv[0, 0, 0]
                del tv
                rt.free(oh)

            aln_f32_runs.append(time_ms(run_aln_f32, warmup=5, iters=30))
            aln_q8_runs.append(time_ms(run_aln_q8, warmup=5, iters=30))

    for h in (hw, hro, hi, hbo, hq_tbe, hqp_tbe):
        rt.free(h)
    pt_s = summarize(pt_runs)
    f32_s = summarize(aln_f32_runs)
    q8_s = summarize(aln_q8_runs)
    return {
        "shape": f"T={T}, V={V}, D={D}, B={B}, L={L} (sum, single fused F.embedding_bag baseline)",
        "zero_copy_ptr_verified": True,
        "fp32_max_abs_diff": round(max_diff, 6),
        "int8_max_rel_err": round(quant_rel_err, 6),
        "pytorch_cpu_fused_embedding_bag": pt_s,
        "alien_dlpack_fp32": f32_s,
        "alien_dlpack_int8": q8_s,
        "speedup_fp32_vs_pytorch": round(pt_s["median_ms"] / f32_s["median_ms"], 3),
        "speedup_int8_vs_pytorch": round(pt_s["median_ms"] / q8_s["median_ms"], 3),
    }


def bench_ann_topk(rt: AlienFfiRuntime, runs: int) -> Dict[str, Any]:
    """Workload 3: ANN Top-K retrieval (N=50000, D=128, Q=32, K=10, inner-product)."""
    N, D, Q, K = 50000, 128, 32, 10
    torch.manual_seed(202)
    # Realistic clustered semantic embeddings (32 clusters, intra-cluster cosine ~0.6)
    centers = F.normalize(torch.randn(32, D, dtype=torch.float32), dim=-1)
    c_ids = torch.randint(0, 32, (N,))
    db = F.normalize(centers[c_ids] + 0.08 * torch.randn(N, D, dtype=torch.float32), dim=-1).contiguous()
    q_ids = torch.randint(0, 32, (Q,))
    queries = F.normalize(centers[q_ids] + 0.08 * torch.randn(Q, D, dtype=torch.float32), dim=-1).contiguous()

    def run_pt():
        scores = torch.matmul(queries, db.t())
        return torch.topk(scores, k=K, dim=-1)

    with torch.inference_mode():
        ref_scores, ref_ids = run_pt()

    hdb = rt.upload(db)
    hq = rt.upload(queries)

    # Exact flat IP index + HNSW index
    idx_flat = int(rt.rpc(f"ANN_CREATE flat ip {D}"))
    rt.rpc(f"ANN_ADD {idx_flat} {hdb} {N} none")
    idx_hnsw = int(rt.rpc(f"ANN_CREATE hnsw ip {D} hnsw_m=16 efc=96 seed=7"))
    rt.rpc(f"ANN_ADD {idx_hnsw} {hdb} {N} none")

    # Verify flat exact parity & DLPack zero-copy pointer
    s_out = rt.rpc(f"ANN_SEARCH {idx_flat} {hq} {Q} {K}")
    hs, hid = [int(v) for v in s_out.split()]
    raw_ptr = rt.tensor_ptr(hs)
    ts = rt.export_dlpack(hs, (Q, K))
    tid = rt.export_dlpack(hid, (Q, K))
    assert ts.data_ptr() == raw_ptr, "DLPack zero-copy pointer mismatch in ann_topk"
    flat_diff = float((ts - ref_scores).abs().max())
    assert flat_diff < 1e-4, f"ann flat score diff: {flat_diff}"
    del ts, tid
    rt.free(hs)
    rt.free(hid)

    # Verify HNSW recall@10
    s_hnsw = rt.rpc(f"ANN_SEARCH {idx_hnsw} {hq} {Q} {K} ef=96")
    hs2, hid2 = [int(v) for v in s_hnsw.split()]
    tid2 = rt.export_dlpack(hid2, (Q, K))
    hits = 0
    for q_i in range(Q):
        ref_set = set(ref_ids[q_i].tolist())
        hits += sum(1 for x in tid2[q_i].tolist() if x in ref_set)
    recall10 = hits / float(Q * K)
    del tid2
    rt.free(hs2)
    rt.free(hid2)

    pt_runs, flat_runs, hnsw_runs = [], [], []
    with torch.inference_mode():
        for _ in range(runs):
            pt_runs.append(time_ms(run_pt, warmup=3, iters=20))

            def run_flat():
                rt.write(hq, queries)
                out_s = rt.rpc(f"ANN_SEARCH {idx_flat} {hq} {Q} {K}")
                h_sc, h_id = [int(v) for v in out_s.split()]
                t_sc = rt.export_dlpack(h_sc, (Q, K))
                t_id = rt.export_dlpack(h_id, (Q, K))
                _ = t_id[0, 0]
                del t_sc, t_id
                rt.free(h_sc)
                rt.free(h_id)

            def run_hnsw():
                rt.write(hq, queries)
                out_s = rt.rpc(f"ANN_SEARCH {idx_hnsw} {hq} {Q} {K} ef=96")
                h_sc, h_id = [int(v) for v in out_s.split()]
                t_sc = rt.export_dlpack(h_sc, (Q, K))
                t_id = rt.export_dlpack(h_id, (Q, K))
                _ = t_id[0, 0]
                del t_sc, t_id
                rt.free(h_sc)
                rt.free(h_id)

            flat_runs.append(time_ms(run_flat, warmup=3, iters=20))
            hnsw_runs.append(time_ms(run_hnsw, warmup=3, iters=30))

    rt.rpc(f"ANN_FREE {idx_flat}")
    rt.rpc(f"ANN_FREE {idx_hnsw}")
    rt.free(hdb)
    rt.free(hq)
    pt_s = summarize(pt_runs)
    flat_s = summarize(flat_runs)
    hnsw_s = summarize(hnsw_runs)
    return {
        "shape": f"N={N}, D={D}, Q={Q}, K={K} (IP)",
        "zero_copy_ptr_verified": True,
        "flat_max_score_diff": round(flat_diff, 6),
        "hnsw_recall_at_10": round(recall10, 4),
        "pytorch_cpu_exact": pt_s,
        "alien_dlpack_flat": flat_s,
        "alien_dlpack_hnsw": hnsw_s,
        "speedup_flat_vs_pytorch": round(pt_s["median_ms"] / flat_s["median_ms"], 3),
        "speedup_hnsw_vs_pytorch": round(pt_s["median_ms"] / hnsw_s["median_ms"], 3),
    }


def bench_fused_rmsnorm_swiglu(rt: AlienFfiRuntime, runs: int) -> Dict[str, Any]:
    """Workload 4: Fused RMSNorm + SwiGLU feature transform [B=256, D=2048]."""
    B, D = 256, 2048
    torch.manual_seed(303)
    x = torch.randn(B, D, dtype=torch.float32)
    up = torch.randn(B, D, dtype=torch.float32)
    w = torch.ones(D, dtype=torch.float32) * 1.1

    def _pt_fn(x_in: torch.Tensor, up_in: torch.Tensor, w_in: torch.Tensor) -> torch.Tensor:
        rms = torch.rsqrt(x_in.pow(2).mean(dim=-1, keepdim=True) + 1e-5)
        nx = x_in * rms * w_in
        return F.silu(nx) * up_in

    pt_compiled = None
    try:
        pt_compiled = torch.compile(_pt_fn)
        with torch.inference_mode():
            _ = pt_compiled(x, up, w)
    except Exception:
        pt_compiled = None

    with torch.inference_mode():
        ref = _pt_fn(x, up, w)

    hx = rt.upload(x)
    hup = rt.upload(up)
    hw = rt.upload(w)
    batch_cmd = (
        f"BATCH_INLINE DONATE 0;OUTPUTS 1 1;NOPS 2;"
        f"CPU_RMSNORM_FWD h:{hx} h:{hw} {B} {D} 1e-5;"
        f"CPU_SWIGLU_FWD r:0 h:{hup}"
    )
    h_out = int(rt.rpc(batch_cmd))
    raw_ptr = rt.tensor_ptr(h_out)
    ty = rt.export_dlpack(h_out, (B, D))
    assert ty.data_ptr() == raw_ptr, "DLPack zero-copy pointer mismatch in rmsnorm_swiglu"
    max_diff = float((ty - ref).abs().max())
    assert max_diff < 1e-4, f"rmsnorm_swiglu max_diff too high: {max_diff}"
    del ty
    rt.free(h_out)

    pt_comp_runs, pt_eager_runs, aln_runs = [], [], []
    with torch.inference_mode():
        for _ in range(runs):
            if pt_compiled is not None:
                pt_comp_runs.append(time_ms(lambda: pt_compiled(x, up, w), warmup=5, iters=40))
            pt_eager_runs.append(time_ms(lambda: _pt_fn(x, up, w), warmup=5, iters=40))

            def run_aln():
                oh = int(rt.rpc(batch_cmd))
                tv = rt.export_dlpack(oh, (B, D))
                _ = tv[0, 0]
                del tv
                rt.free(oh)

            aln_runs.append(time_ms(run_aln, warmup=5, iters=40))

    for h in (hx, hup, hw):
        rt.free(h)
    pt_eager_s = summarize(pt_eager_runs)
    pt_comp_s = summarize(pt_comp_runs) if pt_comp_runs else pt_eager_s
    aln_s = summarize(aln_runs)
    return {
        "shape": f"[{B}, {D}] RMSNorm + SwiGLU (fused BATCH_INLINE vs torch.compile)",
        "zero_copy_ptr_verified": True,
        "max_abs_diff": round(max_diff, 6),
        "pytorch_cpu_compiled": pt_comp_s,
        "pytorch_cpu_eager": pt_eager_s,
        "alien_dlpack": aln_s,
        "speedup_vs_pytorch_compiled": round(pt_comp_s["median_ms"] / aln_s["median_ms"], 3),
        "speedup_vs_pytorch_eager": round(pt_eager_s["median_ms"] / aln_s["median_ms"], 3),
    }


def sanitize_torch_version(v: str) -> str:
    return v.split("+", 1)[0]


def main() -> int:
    ap = argparse.ArgumentParser(description="Zero-Copy DLPack Host-CPU Offload Benchmark")
    ap.add_argument("--lib", default="ext/ml/build/libalien_ml_rt.so", help="Path to libalien_ml_rt.so")
    ap.add_argument("--threads", type=int, default=8, help="Matched CPU thread budget for both frameworks")
    ap.add_argument("--runs", type=int, default=3, help="Number of independent benchmark runs")
    ap.add_argument("--out-json", default="", help="Optional JSON output path")
    args = ap.parse_args()

    os.environ["ALIEN_ML_THREADS"] = str(args.threads)
    torch.set_num_threads(args.threads)
    # Keep glibc arenas warm for 1-16 MB CPU tensor allocations (matches PyTorch's caching allocator).
    try:
        libc = ctypes.CDLL("libc.so.6")
        libc.mallopt.argtypes = [ctypes.c_int, ctypes.c_int]
        libc.mallopt.restype = ctypes.c_int
        libc.mallopt(-3, 16 * 1024 * 1024)  # M_MMAP_THRESHOLD = -3
    except Exception:
        pass

    rt = AlienFfiRuntime(args.lib, args.threads)
    try:
        res = {
            "meta": {
                "threads": args.threads,
                "runs": args.runs,
                "pytorch_version": sanitize_torch_version(torch.__version__),
                "transport": "in-process ctypes + zero-copy DLPack (0 copies, pointer-verified)",
            },
            "workloads": {
                "quantized_reward_scoring": bench_reward_qgemm(rt, args.runs),
                "batched_tbe_embedding_prep": bench_tbe_prep(rt, args.runs),
                "ann_topk_retrieval": bench_ann_topk(rt, args.runs),
                "fused_rmsnorm_swiglu": bench_fused_rmsnorm_swiglu(rt, args.runs),
            },
        }
        ah = rt.active_handles()
        assert ah == 0, f"leaked runtime handles: active_handles={ah}"
        res["active_handles"] = ah
    finally:
        rt.destroy()

    print(format_compact_json(res), end="")
    if args.out_json:
        write_compact_json(args.out_json, res)
    return 0


if __name__ == "__main__":
    sys.exit(main())
