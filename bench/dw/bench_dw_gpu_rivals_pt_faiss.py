#!/usr/bin/env python3
"""Isolated PyTorch GPU + FAISS-GPU rival adapter & Paired A-B-B-A 28-cell orchestrator
for Pure-Alien AlienDW-GPU (bench/dw only, 100% OSS-clean)."""

import argparse
from decimal import Decimal
import hashlib
import json
import math
import os
import random
import shutil
import subprocess
import sys
import tempfile
from typing import Any, Callable, Dict, List, Optional, Tuple

import numpy as np
import torch

try:
    import faiss  # type: ignore
except Exception:
    faiss = None


ALL_28_CELLS = [
    # Family 1: Filter / Scan (4)
    "R1a_Filter_i32_100M_50pct",
    "R1b_Filter_i32_100M_10pct",
    "R1c_Filter_f64_50M_50pct",
    "R1d_Filter_i32_Null3VL_50M",
    # Family 2: Radix / Top-K Sort (4)
    "R2a_RadixSort_u32_u32_50M",
    "R2b_RadixSort_u64_u64_25M",
    "R2c_RadixSort_f32_u32_50M",
    "R2d_BitonicTopK_f32_10M_K64",
    # Family 3: Hash Join (4)
    "R3a_HashJoin_Inner_60Mx1M_4B",
    "R3b_HashJoin_LeftOuter_60Mx1M_4B",
    "R3c_HashJoin_Semi_60Mx1M_4B",
    "R3d_HashJoin_Inner_60Mx15M_TierB",
    # Family 4: Group-By Aggregate (4)
    "R4a_GroupBy_100M_16g_f64",
    "R4b_GroupBy_100M_100Kg_Zipf",
    "R4c_GroupBy_50M_10Mg_HighCard",
    "R4d_GroupBy_50M_16g_MultiAgg_i64",
    # Family 5: Fused Analytical, Jagged DW & DLPack Bridge (5)
    "R5a_TPCH_Q6_60M",
    "R5b_TPCH_Q1_60M",
    "R5c_TPCH_Q9_60M",
    "R5d_Jagged_DW_Preproc_1M",
    "R5e_DLPack_ZeroCopy_Slab_Pipe",
    # Family 6: Vector Search (7)
    "V1a_Exact_L2_FP32_1Mx128_Q1",
    "V1b_Exact_L2_FP32_1Mx128_Q64",
    "V1c_Exact_L2_FP16_1Mx128_Q1024",
    "V1d_Exact_Cosine_BF16_980Kx768_Q64",
    "V2a_IVFPQ_L2_1Mx128_Q64",
    "V2b_IVFPQ_IP_1Mx128_Q1024",
    "V3a_GraphANN_CAGRA_HNSW_1Mx128_Q64",
]

CUB_CELLS = {
    "R1a_Filter_i32_100M_50pct",
    "R1b_Filter_i32_100M_10pct",
    "R1c_Filter_f64_50M_50pct",
    "R1d_Filter_i32_Null3VL_50M",
    "R2a_RadixSort_u32_u32_50M",
    "R2b_RadixSort_u64_u64_25M",
    "R2c_RadixSort_f32_u32_50M",
    "R5a_TPCH_Q6_60M",
}

EXPORTED_VEC_CELLS = {
    "V1a_Exact_L2_FP32_1Mx128_Q1",
    "V1b_Exact_L2_FP32_1Mx128_Q64",
    "V1c_Exact_L2_FP16_1Mx128_Q1024",
    "V1d_Exact_Cosine_BF16_980Kx768_Q64",
    "V2a_IVFPQ_L2_1Mx128_Q64",
    "V2b_IVFPQ_IP_1Mx128_Q1024",
    "V3a_GraphANN_CAGRA_HNSW_1Mx128_Q64",
}


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            b = f.read(65536)
            if not b:
                break
            h.update(b)
    return h.hexdigest()


def sha256_file_chunked(path: str, chunk: int = 16 * 1024 * 1024) -> str:
    """16 MiB chunked Merkle SHA-256 matching Alien hash-buf-chunks-go bit-for-bit."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            b = f.read(chunk)
            if not b:
                break
            h.update(hashlib.sha256(b).digest())
    return h.hexdigest()


def sha256_files(paths: List[str]) -> str:
    """Manifest SHA-256 over basename + chunked per-file SHA-256 (verified in-memory by Alien)."""
    lines = [f"{os.path.basename(p)}:{sha256_file_chunked(p)}\n" for p in paths]
    return hashlib.sha256("".join(lines).encode("ascii")).hexdigest()


def time_gpu_fn(fn: Callable[[], Any], l2_buf: torch.Tensor, warmup: int, iters: int) -> List[float]:
    for _ in range(warmup):
        fn()
    if warmup > 0:
        torch.cuda.synchronize()
    ev0 = torch.cuda.Event(enable_timing=True)
    ev1 = torch.cuda.Event(enable_timing=True)
    out: List[float] = []
    for i in range(iters):
        l2_buf.fill_(i & 255)
        ev0.record()
        fn()
        ev1.record()
        torch.cuda.synchronize()
        out.append(float(ev0.elapsed_time(ev1)))
    return out


def bca_ci_geomean(ratios: List[float], seed: int = 20261220, n_boot: int = 2000) -> Tuple[float, float, float]:
    arr = np.array([math.log(max(r, 1e-12)) for r in ratios], dtype=np.float64)
    n = len(arr)
    obs = float(np.mean(arr))
    if n < 2 or float(np.std(arr)) == 0.0:
        gm = math.exp(obs)
        return gm, gm, gm
    rng = np.random.default_rng(seed)
    idx = rng.integers(0, n, size=(n_boot, n))
    boots = np.mean(arr[idx], axis=1)
    # Bias-correction z0 + O(B) jackknife acceleration a
    prop = float(np.mean(boots < obs))
    prop = min(max(prop, 1e-6), 1.0 - 1e-6)
    z0 = _norm_ppf(prop)
    total = float(np.sum(arr))
    jk = (total - arr) / (n - 1)
    jmean = float(np.mean(jk))
    num = float(np.sum((jmean - jk) ** 3))
    den = float(np.sum((jmean - jk) ** 2))
    acc = num / (6.0 * (den ** 1.5)) if den > 0.0 else 0.0
    a1 = _norm_cdf(z0 + (z0 - 1.959963984540054) / max(1e-6, 1.0 - acc * (z0 - 1.959963984540054)))
    a2 = _norm_cdf(z0 + (z0 + 1.959963984540054) / max(1e-6, 1.0 - acc * (z0 + 1.959963984540054)))
    lo = float(np.quantile(boots, min(max(a1, 0.0), 1.0)))
    hi = float(np.quantile(boots, min(max(a2, 0.0), 1.0)))
    return math.exp(obs), math.exp(lo), math.exp(hi)


def _norm_cdf(x: float) -> float:
    return 0.5 * (1.0 + math.erf(x / math.sqrt(2.0)))


def _norm_ppf(p: float) -> float:
    # Acklam rational approximation
    a = [-3.969683028665376e01, 2.209460984245205e02, -2.759285104469687e02,
         1.383577518672690e02, -3.066479806614716e01, 2.506628277459239e00]
    b = [-5.447609879822406e01, 1.615858368580409e02, -1.556989798598866e02,
         6.680131188771972e01, -1.328068155288572e01]
    c = [-7.784894002430293e-03, -3.223964580411365e-01, -2.400758277161838e00,
         -2.549732539343734e00, 4.374664141464968e00, 2.938163982698783e00]
    d = [7.784695709041462e-03, 3.224671290700398e-01, 2.445134137142996e00, 3.754408661907416e00]
    plow = 0.02425
    phigh = 1.0 - plow
    if p < plow:
        q = math.sqrt(-2.0 * math.log(p))
        return (((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / (
            ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q) + 1.0
        )
    if p <= phigh:
        q = p - 0.5
        r = q * q
        return (((((a[0] * r + a[1]) * r + a[2]) * r + a[3]) * r + a[4]) * r + a[5]) * q / (
            (((((b[0] * r + b[1]) * r + b[2]) * r + b[3]) * r + b[4]) * r) + 1.0
        )
    q = math.sqrt(-2.0 * math.log(1.0 - p))
    return -(((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / (
        ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q) + 1.0
    )


def faiss_preflight() -> Dict[str, Any]:
    info: Dict[str, Any] = {
        "faiss_imported": faiss is not None,
        "gpu_count": 0,
        "has_gpu_flat": False,
        "has_gpu_ivfpq": False,
        "has_gpu_cagra": False,
    }
    if faiss is not None:
        try:
            info["gpu_count"] = int(faiss.get_num_gpus())
            info["has_gpu_flat"] = hasattr(faiss, "GpuIndexFlatL2") and info["gpu_count"] > 0
            info["has_gpu_ivfpq"] = hasattr(faiss, "GpuIndexIVFPQ") and info["gpu_count"] > 0
            info["has_gpu_cagra"] = hasattr(faiss, "GpuIndexCagra") and info["gpu_count"] > 0
        except Exception as exc:
            info["error"] = str(exc)
    return info


def compute_exact_gt_topk(
    xb_np: np.ndarray, xq_np: np.ndarray, k: int, metric: str, dev: torch.device, chunk: int = 50_000
) -> np.ndarray:
    """Compute exact FP64 brute-force top-K ground truth on GPU in chunks (l2, ip, or cos)."""
    n = xb_np.shape[0]
    q_gpu = torch.from_numpy(np.ascontiguousarray(xq_np, dtype=np.float64)).to(dev)
    qn2 = (q_gpu * q_gpu).sum(dim=1, keepdim=True) if metric == "l2" else None
    qn1 = q_gpu.norm(dim=1, keepdim=True).clamp_min_(1e-30) if metric == "cos" else None
    best_vals: Optional[torch.Tensor] = None
    best_ids: Optional[torch.Tensor] = None
    largest = metric != "l2"
    for start in range(0, n, chunk):
        end = min(start + chunk, n)
        xb_c = torch.from_numpy(np.ascontiguousarray(xb_np[start:end], dtype=np.float64)).to(dev)
        if metric == "l2":
            xn2 = (xb_c * xb_c).sum(dim=1).unsqueeze(0)
            scores = qn2 + xn2 - 2.0 * torch.matmul(q_gpu, xb_c.t())
        elif metric == "cos":
            xn1 = xb_c.norm(dim=1).clamp_min_(1e-30).unsqueeze(0)
            scores = torch.matmul(q_gpu, xb_c.t()) / (qn1 * xn1)
        else:
            scores = torch.matmul(q_gpu, xb_c.t())
        ck = min(k, end - start)
        vals, idx = torch.topk(scores, ck, dim=1, largest=largest)
        ids = idx + start
        if best_vals is None:
            best_vals = vals
            best_ids = ids
        else:
            cat_v = torch.cat([best_vals, vals], dim=1)
            cat_i = torch.cat([best_ids, ids], dim=1)
            best_vals, top_pos = torch.topk(cat_v, k, dim=1, largest=largest)
            best_ids = torch.gather(cat_i, 1, top_pos)
        del xb_c, scores, vals, idx, ids
    assert best_ids is not None
    gt = best_ids.cpu().numpy().astype(np.int64)
    del q_gpu, qn2, qn1, best_vals, best_ids
    torch.cuda.empty_cache()
    return gt


def compute_per_query_recall(pred_ids: np.ndarray, gt_ids: np.ndarray) -> np.ndarray:
    q, k = gt_ids.shape
    out = np.zeros(q, dtype=np.float64)
    for i in range(q):
        gt_set = set(int(x) for x in gt_ids[i])
        seen = set()
        hits = 0
        for x in pred_ids[i, :k]:
            ix = int(x)
            if ix in gt_set and ix not in seen:
                hits += 1
                seen.add(ix)
        out[i] = float(hits) / float(k)
    return out


def compute_recall_at_k(pred_ids: np.ndarray, gt_ids: np.ndarray) -> float:
    return float(np.mean(compute_per_query_recall(pred_ids, gt_ids)))


def paired_recall_diff_ci95(a_pq: np.ndarray, r_pq: np.ndarray, n_boot: int = 2000) -> Tuple[float, float]:
    diffs = a_pq - r_pq
    q = diffs.shape[0]
    if q <= 1:
        d = float(diffs[0]) if q == 1 else 0.0
        return (d, d)
    rng = np.random.default_rng(1337)
    idx = rng.integers(0, q, size=(n_boot, q))
    means = np.mean(diffs[idx], axis=1)
    return (float(np.percentile(means, 2.5)), float(np.percentile(means, 97.5)))


def export_ivfpq_index(
    cpu_idx: Any, xq: np.ndarray, vec_dir: str, tag: str, nlist: int, m_sub: int, metric_tag: str
) -> str:
    """Export trained FAISS IndexIVFPQ to binary files + digest matching bench_dw_gpu_pure_aln.aln."""
    if not hasattr(cpu_idx, "by_residual") or cpu_idx.by_residual is not True:
        raise RuntimeError(f"IVFPQ export fail-closed: cpu_idx.by_residual must be True (tag={tag})")
    cent = np.ascontiguousarray(cpu_idx.quantizer.reconstruct_n(0, nlist), dtype=np.float32)
    cb = np.ascontiguousarray(
        faiss.vector_to_array(cpu_idx.pq.centroids).reshape(m_sub, 256, 4), dtype=np.float32
    )
    if metric_tag == "l2":
        cpu_idx.precompute_table()
        precomp = np.ascontiguousarray(
            faiss.vector_to_array(cpu_idx.precomputed_table), dtype=np.float32
        )
    else:
        precomp = np.zeros((nlist, m_sub, 256), dtype=np.float32)

    il = cpu_idx.invlists
    sizes = np.empty(nlist, dtype=np.uint32)
    ids_parts: List[np.ndarray] = []
    codes_parts: List[np.ndarray] = []
    for lst in range(nlist):
        sz = int(il.list_size(lst))
        sizes[lst] = sz
        if sz > 0:
            ids_ptr = il.get_ids(lst)
            codes_ptr = il.get_codes(lst)
            ids_arr = np.array(faiss.rev_swig_ptr(ids_ptr, sz), dtype=np.uint32, copy=True)
            codes_arr = np.array(faiss.rev_swig_ptr(codes_ptr, sz * m_sub), dtype=np.uint8, copy=True)
            ids_parts.append(ids_arr)
            codes_parts.append(codes_arr.reshape(sz, m_sub))

    lo = np.zeros(nlist + 1, dtype=np.uint32)
    np.cumsum(sizes, out=lo[1:])
    all_ids = np.ascontiguousarray(
        np.concatenate(ids_parts) if ids_parts else np.zeros(0, dtype=np.uint32), dtype=np.uint32
    )
    all_codes = np.ascontiguousarray(
        np.vstack(codes_parts) if codes_parts else np.zeros((0, m_sub), dtype=np.uint8), dtype=np.uint8
    )
    xq_f32 = np.ascontiguousarray(xq, dtype=np.float32)

    if metric_tag == "l2":
        paths = [
            os.path.join(vec_dir, f"{tag}_cent.bin"),
            os.path.join(vec_dir, f"{tag}_cb.bin"),
            os.path.join(vec_dir, f"{tag}_precomp.bin"),
            os.path.join(vec_dir, f"{tag}_lo.bin"),
            os.path.join(vec_dir, f"{tag}_ids.bin"),
            os.path.join(vec_dir, f"{tag}_codes.bin"),
            os.path.join(vec_dir, f"{tag}_xq.bin"),
        ]
        arrays = [cent, cb, precomp, lo, all_ids, all_codes, xq_f32]
    else:
        paths = [
            os.path.join(vec_dir, f"{tag}_cent.bin"),
            os.path.join(vec_dir, f"{tag}_cb.bin"),
            os.path.join(vec_dir, f"{tag}_lo.bin"),
            os.path.join(vec_dir, f"{tag}_ids.bin"),
            os.path.join(vec_dir, f"{tag}_codes.bin"),
            os.path.join(vec_dir, f"{tag}_xq.bin"),
        ]
        arrays = [cent, cb, lo, all_ids, all_codes, xq_f32]
    for p, arr in zip(paths, arrays):
        arr.tofile(p)
    return sha256_files(paths)


def export_cagra_index(
    xb: np.ndarray, xq: np.ndarray, graph: np.ndarray, seeds: np.ndarray, vec_dir: str
) -> str:
    """Export trained FAISS CAGRA degree-32 graph + dataset + seeds for V3a."""
    paths = [
        os.path.join(vec_dir, "v3a_xb.bin"),
        os.path.join(vec_dir, "v3a_xq.bin"),
        os.path.join(vec_dir, "v3a_graph.bin"),
        os.path.join(vec_dir, "v3a_seeds.bin"),
    ]
    arrays = [
        np.ascontiguousarray(xb, dtype=np.float32),
        np.ascontiguousarray(xq, dtype=np.float32),
        np.ascontiguousarray(graph, dtype=np.uint32),
        np.ascontiguousarray(seeds, dtype=np.uint32),
    ]
    for p, arr in zip(paths, arrays):
        arr.tofile(p)
    return sha256_files(paths)


class AlienServeClient:
    """Persistent subprocess client for Alien --serve <cid> --warmup W [--vec-dir D --vec-digest H]."""

    def __init__(
        self,
        alien_bin: str,
        cid: str,
        warmup: int,
        vec_dir: Optional[str],
        env: Dict[str, str],
        vec_digest: Optional[str] = None,
    ) -> None:
        self.alien_bin = alien_bin
        self.cid = cid
        self.warmup = warmup
        self.vec_dir = vec_dir
        self.vec_digest = vec_digest
        self.env = env
        self.proc: Optional[subprocess.Popen] = None
        self.parity: Optional[float] = None

    def start(self) -> None:
        cmd = [self.alien_bin, "--serve", self.cid, "--warmup", str(self.warmup)]
        if self.vec_dir and self.cid in EXPORTED_VEC_CELLS:
            cmd.extend(["--vec-dir", self.vec_dir])
            if self.vec_digest:
                cmd.extend(["--vec-digest", self.vec_digest])
        self.proc = subprocess.Popen(
            cmd,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            env=self.env,
            text=True,
            bufsize=1,
        )
        assert self.proc.stdout is not None
        while True:
            line = self.proc.stdout.readline()
            if not line:
                err = self.proc.stderr.read() if self.proc.stderr else ""
                raise RuntimeError(f"Alien --serve {self.cid} exited before READY: {err.strip()}")
            if line.strip() == "READY":
                return

    def run_iters(self, k: int) -> List[float]:
        assert self.proc is not None and self.proc.stdin is not None and self.proc.stdout is not None
        self.proc.stdin.write(f"RUN {k}\n")
        self.proc.stdin.flush()
        line = self.proc.stdout.readline()
        if not line:
            err = self.proc.stderr.read() if self.proc.stderr else ""
            raise RuntimeError(f"Alien --serve {self.cid} closed during RUN {k}: {err.strip()}")
        data = json.loads(line, parse_float=Decimal)
        if "cells" in data and self.cid in data["cells"]:
            rec = data["cells"][self.cid]
        else:
            rec = data
        if "parity" in rec and rec["parity"] is not None:
            self.parity = rec["parity"]
        samples = rec.get("samples_ms")
        if samples is not None and len(samples) > 0:
            return [float(x) for x in samples]
        if "median_ms" in rec and rec["median_ms"] is not None:
            return [float(rec["median_ms"])] * k
        raise RuntimeError(f"Alien --serve {self.cid} returned no samples: {line.strip()}")

    def close(self) -> None:
        if self.proc is None:
            return
        try:
            if self.proc.poll() is None and self.proc.stdin is not None:
                self.proc.stdin.write("QUIT\n")
                self.proc.stdin.flush()
            self.proc.wait(timeout=10)
        except Exception:
            try:
                self.proc.kill()
                self.proc.wait(timeout=5)
            except Exception:
                pass
        finally:
            self.proc = None


def build_rival_runner(
    cid: str,
    dev: torch.device,
    l2_buf: torch.Tensor,
    pf: Dict[str, Any],
    res_faiss: Any,
    vec_dir: str,
    cub_bin: str,
    env: Dict[str, str],
    warmup: int = 10,
) -> Dict[str, Any]:
    """Prepare a cell's rival (CUB, PyTorch, or GPU-resident FAISS) and return a runner dict."""
    # CUB-primary cells: persistent --serve subprocess warming up ONCE per cell (matching AlienServeClient)
    if cid in CUB_CELLS:
        if not cub_bin or not os.path.isfile(cub_bin):
            return {"rival_name": "CUB_12.8", "status": "UNVERIFIED_MISSING_RIVAL"}
        cub_client = AlienServeClient(cub_bin, cid, warmup, "", env)
        cub_client.start()

        def _run_cub(k: int) -> List[float]:
            return cub_client.run_iters(k)

        return {
            "rival_name": "CUB_12.8",
            "status": "OK",
            "is_subprocess": True,
            "run_sub": _run_cub,
            "get_parity": lambda: cub_client.parity,
            "cleanup": cub_client.close,
        }

    # R2d: PyTorch torch.topk(10M, K=64)
    if cid == "R2d_BitonicTopK_f32_10M_K64":
        n = 10_000_000
        idx_r = torch.arange(n, dtype=torch.int64, device=dev)
        h = ((idx_r * 2654435761) & 0xFFFFFFFF) % 1_000_000
        x = h.to(torch.float32) * (1.0 / 256.0)
        del idx_r, h
        last_out: Dict[str, Any] = {"val": None}

        def _topk():
            vals, _ = torch.topk(x, 64, largest=True, sorted=True)
            last_out["val"] = vals

        def _cleanup():
            del last_out["val"]

        return {
            "rival_name": "PyTorch_GPU",
            "status": "OK",
            "fn": _topk,
            "get_parity": lambda: float(last_out["val"].sum().item()) if last_out["val"] is not None else None,
            "cleanup": _cleanup,
        }

    # R3a/b/c/d: PyTorch GPU sort + searchsorted join equivalent
    r3_specs = {
        "R3a_HashJoin_Inner_60Mx1M_4B": (1_000_000, "inner"),
        "R3b_HashJoin_LeftOuter_60Mx1M_4B": (1_000_000, "left"),
        "R3c_HashJoin_Semi_60Mx1M_4B": (1_000_000, "semi"),
        "R3d_HashJoin_Inner_60Mx15M_TierB": (15_000_000, "inner"),
    }
    if cid in r3_specs:
        nb, mode = r3_specs[cid]
        np_rows = 60_000_000
        bk = torch.arange(nb, dtype=torch.int64, device=dev)
        i_p = torch.arange(np_rows, dtype=torch.int64, device=dev)
        pk = (i_p * 2654435761) % (nb + (nb >> 2))
        del i_p
        last_p: Dict[str, Any] = {"pos": None, "bids": None}

        def _join():
            idx = torch.searchsorted(bk, pk).clamp_(max=nb - 1)
            m = bk[idx] == pk
            if mode == "inner":
                pos = torch.nonzero(m, as_tuple=False).squeeze(-1)
                b_ids = idx[pos]
                last_p["pos"] = pos
                last_p["bids"] = b_ids
                return pos, b_ids
            if mode == "semi":
                pos = torch.nonzero(m, as_tuple=False).squeeze(-1)
                last_p["pos"] = pos
                last_p["bids"] = None
                return pos
            # LeftOuter: materialize BOTH probe row IDs and build row IDs (0xFFFFFFFF for unmatched DW_NULL_ROW)
            p_ids = torch.arange(len(pk), dtype=torch.int64, device=dev)
            b_ids = torch.where(m, idx, 0xFFFFFFFF)
            last_p["pos"] = p_ids
            last_p["bids"] = b_ids
            return p_ids, b_ids

        def _r3_parity() -> Optional[int]:
            pos = last_p["pos"]
            if pos is None:
                return None
            cnt = int(pos.numel())
            p32 = pos.to(torch.int64) & 0xFFFFFFFF
            pm = ((p32 ^ (p32 >> 16)) * 2654435761) & 0xFFFFFFFF
            pm = (pm ^ (pm >> 13)) & 0x1FFFFFF
            if mode == "semi":
                h = int(pm.sum().item()) & 0x1FFFFFF
            else:
                b32 = last_p["bids"].to(torch.int64) & 0xFFFFFFFF
                bm = ((b32 ^ (b32 >> 16)) * 2246822519) & 0xFFFFFFFF
                bm = (bm ^ (bm >> 13)) & 0x1FFFFFF
                term = (((pm | 1) * (bm | 1)) ^ (pm << 7) ^ (bm << 3)) & 0x1FFFFFF
                h = int(term.sum().item()) & 0x1FFFFFF
            return ((cnt & 0xFFFFFFF) << 25) | h

        return {
            "rival_name": "PyTorch_GPU",
            "status": "OK",
            "fn": _join,
            "get_parity": _r3_parity,
            "cleanup": lambda: None,
        }

    # R4a/b/c/d: PyTorch 5-aggregate SQL Group-By with EXACT deterministic hash-permuted Zipf
    r4_specs = {
        "R4a_GroupBy_100M_16g_f64": (100_000_000, 16, torch.float64),
        "R4b_GroupBy_100M_100Kg_Zipf": (100_000_000, 100_000, torch.float64),
        "R4c_GroupBy_50M_10Mg_HighCard": (50_000_000, 10_000_000, torch.float64),
        "R4d_GroupBy_50M_16g_MultiAgg_i64": (50_000_000, 16, torch.int64),
    }
    if cid in r4_specs:
        n, ng, dtype = r4_specs[cid]
        idx_r = torch.arange(n, dtype=torch.int64, device=dev)
        h = ((idx_r * 2654435761) ^ 1640531527) & 0xFFFFFFFF
        u = h.to(torch.float32) / 4294967296.0
        rank = (torch.exp2(u * math.log2(ng + 1)) - 1.0).to(torch.int64).clamp_(0, ng - 1)
        g = (rank * 100003 + 12345) % ng
        if dtype == torch.float64:
            v = 1.0 + ((h >> 8) & 255).to(torch.float64) * 0.01
        else:
            v = 1 + ((h >> 8) & 255)
        del idx_r, h, u, rank
        acc = torch.zeros(ng, dtype=dtype, device=dev)
        cnt = torch.zeros(ng, dtype=torch.int64, device=dev)
        ones_i = torch.ones(n, dtype=torch.int64, device=dev)
        if dtype == torch.int64:
            acc_mn = torch.full((ng,), 1 << 60, dtype=torch.int64, device=dev)
            acc_mx = torch.full((ng,), -(1 << 60), dtype=torch.int64, device=dev)

            def _agg_i64():
                acc.zero_()
                cnt.zero_()
                cnt.scatter_add_(0, g, ones_i)
                acc.scatter_add_(0, g, v)
                acc_mn.scatter_reduce_(0, g, v, reduce="amin", include_self=False)
                acc_mx.scatter_reduce_(0, g, v, reduce="amax", include_self=False)

            fn_r4: Callable[[], Any] = _agg_i64
        else:
            acc_mn = torch.full((ng,), float("inf"), dtype=dtype, device=dev)
            acc_mx = torch.full((ng,), float("-inf"), dtype=dtype, device=dev)

            def _agg_f64():
                if ng <= 256:
                    c_bc = torch.bincount(g, minlength=ng)
                    s_bc = torch.bincount(g, weights=v, minlength=ng)
                    acc.copy_(s_bc)
                    cnt.copy_(c_bc)
                else:
                    acc.zero_()
                    cnt.zero_()
                    cnt.scatter_add_(0, g, ones_i)
                    acc.scatter_add_(0, g, v)
                acc_mn.scatter_reduce_(0, g, v, reduce="amin", include_self=False)
                acc_mx.scatter_reduce_(0, g, v, reduce="amax", include_self=False)
                return acc / cnt.clamp_min(1).to(dtype)

            fn_r4 = _agg_f64

        def _r4_parity() -> Any:
            if dtype == torch.int64:
                w = torch.arange(1, ng + 1, dtype=torch.int64, device=dev)
                return int((acc * w).sum().item())
            w = (1 + (torch.arange(ng, dtype=torch.int64, device=dev) & 1023)).to(torch.float64)
            return float((acc * w).sum().item())

        return {
            "rival_name": "PyTorch_GPU",
            "status": "OK",
            "fn": fn_r4,
            "get_parity": _r4_parity,
            "cleanup": lambda: None,
        }

    # R5b TPC-H Q1 (60M) with exact deterministic h = i * 2654435761 formulas (all 6 Q1 aggregates)
    if cid == "R5b_TPCH_Q1_60M":
        n = 60_000_000
        i_r = torch.arange(n, dtype=torch.int64, device=dev)
        h = (i_r * 2654435761) & 0xFFFFFFFF
        sd = 19920101 + (h % 70000).to(torch.int32)
        gid = ((h >> 16) % 6).to(torch.int64)
        qty = (1 + ((h >> 8) % 50)).to(torch.float64)
        ep = 100.0 + ((h >> 12) % 10000).to(torch.float64) * 0.01
        disc = ((h >> 20) % 11).to(torch.float64) * 0.01
        tax = ((h >> 24) % 9).to(torch.float64) * 0.01
        del i_r, h
        o_q = torch.zeros(6, dtype=torch.float64, device=dev)
        o_p = torch.zeros(6, dtype=torch.float64, device=dev)
        o_dp = torch.zeros(6, dtype=torch.float64, device=dev)
        o_ch = torch.zeros(6, dtype=torch.float64, device=dev)
        o_di = torch.zeros(6, dtype=torch.float64, device=dev)
        o_cn = torch.zeros(6, dtype=torch.float64, device=dev)

        def _q1():
            m = (sd <= 19980902).to(torch.float64)
            dp = ep * (1.0 - disc) * m
            o_q.zero_()
            o_p.zero_()
            o_dp.zero_()
            o_ch.zero_()
            o_di.zero_()
            o_cn.zero_()
            o_q.scatter_add_(0, gid, qty * m)
            o_p.scatter_add_(0, gid, ep * m)
            o_dp.scatter_add_(0, gid, dp)
            o_ch.scatter_add_(0, gid, dp * (1.0 + tax))
            o_di.scatter_add_(0, gid, disc * m)
            o_cn.scatter_add_(0, gid, m)

        def _q1_parity() -> float:
            w = torch.arange(1, 7, dtype=torch.float64, device=dev)
            return float(((o_q + o_p + o_dp + o_ch + o_di + o_cn) * w).sum().item())

        return {
            "rival_name": "PyTorch_GPU",
            "status": "OK",
            "fn": _q1,
            "get_parity": _q1_parity,
            "cleanup": lambda: None,
        }

    # R5c TPC-H Q9 (60M) with exact deterministic h = i * 2654435761 formulas
    if cid == "R5c_TPCH_Q9_60M":
        n = 60_000_000
        i_r = torch.arange(n, dtype=torch.int64, device=dev)
        h = (i_r * 2654435761) & 0xFFFFFFFF
        lpk = (h % 200_000).to(torch.int64)
        lsk = ((lpk * 7 + ((h >> 20) & 3) * 2500) % 10_000).to(torch.int64)
        lok = (((h >> 4) + i_r) % 15_000_000).to(torch.int64)
        p_idx = torch.arange(200_000, dtype=torch.int64, device=dev)
        pmask = (((p_idx * 2654435761) & 1) == 0)
        s_idx = torch.arange(10_000, dtype=torch.int64, device=dev)
        snat = ((s_idx * 2654435761) & 0xFFFFFFFF) % 25
        o_idx = torch.arange(15_000_000, dtype=torch.int64, device=dev)
        oyr = ((o_idx * 2654435761) & 0xFFFFFFFF) % 7
        ep = 100.0 + ((h >> 8) % 10_000).to(torch.float64) * 0.01
        disc = ((h >> 16) % 11).to(torch.float64) * 0.01
        qty = (1 + ((h >> 12) % 50)).to(torch.float64)
        sc = torch.full((n,), 50.0, dtype=torch.float64, device=dev)
        del i_r, h, p_idx, s_idx, o_idx
        out_p = torch.zeros(175, dtype=torch.float64, device=dev)

        def _q9():
            m = pmask[lpk].to(torch.float64)
            grp = snat[lsk] * 7 + oyr[lok]
            prof = (ep * (1.0 - disc) - sc * qty) * m
            out_p.zero_()
            out_p.scatter_add_(0, grp, prof)

        return {
            "rival_name": "PyTorch_GPU",
            "status": "OK",
            "fn": _q9,
            "get_parity": lambda: float(out_p.sum().item()),
            "cleanup": lambda: None,
        }

    # R5d Jagged DW Preproc (1M rows, L=16) -- exact deterministic fmix64 matching Alien
    if cid == "R5d_Jagged_DW_Preproc_1M":
        B, L = 1_000_000, 16
        vals = torch.arange(B * L, dtype=torch.int64, device=dev) * 2654435761
        c1 = -49064778989728563  # 0xFF51AFD7ED558CCD as signed i64
        c2 = -4265267296055464877  # 0xC4CEB9FE1A85EC53 as signed i64
        pow32_mod = (1 << 32) % 100003
        last_j: Dict[str, Any] = {"out": None}

        def _jagged():
            h = (vals ^ 12345) * 2654435761
            h = (h ^ ((h >> 33) & 0x7FFFFFFF)) * c1
            h = (h ^ ((h >> 33) & 0x7FFFFFFF)) * c2
            h = h ^ ((h >> 33) & 0x7FFFFFFF)
            lo = h & 0xFFFFFFFF
            hi = (h >> 32) & 0xFFFFFFFF
            out = ((lo + (hi % 100003) * pow32_mod) % 100003).view(B, L)
            last_j["out"] = out
            return out

        def _r5d_parity() -> Optional[int]:
            out = last_j["out"]
            if out is None:
                return None
            flat = out.view(-1).to(torch.int64)
            pos = torch.arange(flat.numel(), dtype=torch.int64, device=dev)
            lo = flat & 0xFFFFFFFF
            hi = (flat >> 32) & 0xFFFFFFFF
            vf = (lo ^ ((hi * 2654435761) & 0xFFFFFFFF)) & 0xFFFFFFFF
            w = ((pos * 131) + 1) & 0xFFFFFFFF
            term = (vf * w) & 0xFFFFFFFF
            return int(term.sum().item()) & 0xFFFFFFFFFFFF

        return {
            "rival_name": "PyTorch_GPU",
            "status": "OK",
            "fn": _jagged,
            "get_parity": _r5d_parity,
            "cleanup": lambda: last_j.clear(),
        }

    # R5e DLPack Zero-Copy Slab Pipe (16M prime-modulus non-constant f32 feature norm + untimed bit-exact elementwise check)
    if cid == "R5e_DLPack_ZeroCopy_Slab_Pipe":
        idx5e = torch.arange(16_000_000, dtype=torch.int64, device=dev)
        pat = ((idx5e * 2654435761) & 0xFFFFFFFF) % 1021
        x = pat.to(torch.float32) * (1.0 / 256.0)
        y = torch.empty_like(x)
        expected_y = (x - 0.5) * 1.25
        del idx5e, pat

        def _norm():
            torch.mul(x - 0.5, 1.25, out=y)

        return {
            "rival_name": "PyTorch_GPU",
            "status": "OK",
            "fn": _norm,
            "get_parity": lambda: int(torch.eq(y, expected_y).sum().item()),
            "cleanup": lambda: None,
        }

    # V1a / V1b / V1c / V1d Exact Vector Search: bit-identical exported Gaussian bytes + FP64 GT oracle + Recall@10
    v1_specs = {
        "V1a_Exact_L2_FP32_1Mx128_Q1": (1, 1_000_000, 128, torch.float32, "l2", "v1a", "v1_xb.bin"),
        "V1b_Exact_L2_FP32_1Mx128_Q64": (64, 1_000_000, 128, torch.float32, "l2", "v1b", "v1_xb.bin"),
        "V1c_Exact_L2_FP16_1Mx128_Q1024": (1024, 1_000_000, 128, torch.float16, "l2", "v1c", "v1c_xb.bin"),
        "V1d_Exact_Cosine_BF16_980Kx768_Q64": (64, 980_000, 768, torch.bfloat16, "cos", "v1d", "v1d_xb.bin"),
    }
    if cid in v1_specs:
        qn, n, d, dt, metric, tag, xb_fname = v1_specs[cid]
        xb_path = os.path.join(vec_dir, xb_fname)
        xq_path = os.path.join(vec_dir, f"{tag}_xq.bin")
        if dt == torch.float32:
            xb = np.random.default_rng(42).standard_normal((n, d), dtype=np.float32)
            xq = np.random.default_rng(43 if tag == "v1a" else 44).standard_normal((qn, d), dtype=np.float32)
            if not os.path.isfile(xb_path):
                np.ascontiguousarray(xb, dtype=np.float32).tofile(xb_path)
            np.ascontiguousarray(xq, dtype=np.float32).tofile(xq_path)
            idx_sha = sha256_files([xb_path, xq_path])
            gt = compute_exact_gt_topk(xb, xq, 10, "l2", dev)
            if res_faiss is not None:
                cfg = faiss.GpuIndexFlatConfig()
                cfg.device = 0
                idx = faiss.GpuIndexFlatL2(res_faiss, d, cfg)
                idx.add(xb)
                xq_gpu = torch.from_numpy(np.ascontiguousarray(xq, dtype=np.float32)).to(dev)
                D_gpu = torch.empty((qn, 10), dtype=torch.float32, device=dev)
                I_gpu = torch.empty((qn, 10), dtype=torch.int64, device=dev)
                xq_ptr = faiss.cast_integer_to_float_ptr(xq_gpu.data_ptr())
                D_ptr = faiss.cast_integer_to_float_ptr(D_gpu.data_ptr())
                I_ptr = faiss.cast_integer_to_idx_t_ptr(I_gpu.data_ptr())
                del xb, xq

                def _v1_faiss():
                    idx.search_c(qn, xq_ptr, 10, D_ptr, I_ptr)

                _v1_faiss()
                torch.cuda.synchronize()
                r_pq = compute_per_query_recall(I_gpu.cpu().numpy(), gt)
                keepalive = [idx, xq_gpu, D_gpu, I_gpu]

                def _cleanup_v1():
                    idx.reset()
                    keepalive.clear()

                return {
                    "rival_name": "FAISS_GPU",
                    "status": "OK",
                    "fn": _v1_faiss,
                    "keepalive": keepalive,
                    "gt": gt,
                    "vec_tag": tag,
                    "vec_qn": qn,
                    "rival_per_q": r_pq,
                    "rival_recall10": round(float(np.mean(r_pq)), 6),
                    "index_sha256": idx_sha,
                    "extra": {"gpu_resident_search_c": True},
                    "cleanup": _cleanup_v1,
                }
            x = torch.from_numpy(xb).to(dev)
            q = torch.from_numpy(xq).to(dev)
            del xb, xq
        else:
            gen = torch.Generator(device=dev)
            gen.manual_seed(45 if tag == "v1c" else 46)
            x = torch.randn((n, d), dtype=dt, device=dev, generator=gen)
            q = torch.randn((qn, d), dtype=dt, device=dev, generator=gen)
            x.view(torch.uint16).cpu().numpy().tofile(xb_path)
            q.view(torch.uint16).cpu().numpy().tofile(xq_path)
            idx_sha = sha256_files([xb_path, xq_path])
            gt = compute_exact_gt_topk(x.float().cpu().numpy(), q.float().cpu().numpy(), 10, metric, dev)
        if metric == "l2":
            if pf["has_gpu_flat"] and res_faiss is not None:
                fcfg = faiss.GpuIndexFlatConfig()
                fcfg.device = 0
                fcfg.useFloat16 = True
                fidx = faiss.GpuIndexFlatL2(res_faiss, d, fcfg)
                fidx.add(x.float().cpu().numpy())
                q_f32 = q.float().contiguous()
                D_gpu = torch.empty((qn, 10), dtype=torch.float32, device=dev)
                I_gpu = torch.empty((qn, 10), dtype=torch.int64, device=dev)
                q_ptr = faiss.cast_integer_to_float_ptr(q_f32.data_ptr())
                D_ptr = faiss.cast_integer_to_float_ptr(D_gpu.data_ptr())
                I_ptr = faiss.cast_integer_to_idx_t_ptr(I_gpu.data_ptr())

                def _v1c_faiss():
                    fidx.search_c(qn, q_ptr, 10, D_ptr, I_ptr)

                _v1c_faiss()
                torch.cuda.synchronize()
                r_pq = compute_per_query_recall(I_gpu.cpu().numpy(), gt)
                keepalive = [fidx, q_f32, D_gpu, I_gpu]

                def _cleanup_v1c():
                    fidx.reset()
                    keepalive.clear()

                return {
                    "rival_name": "FAISS_GPU_FlatL2_FP16",
                    "status": "OK",
                    "fn": _v1c_faiss,
                    "keepalive": keepalive,
                    "gt": gt,
                    "vec_tag": tag,
                    "vec_qn": qn,
                    "rival_per_q": r_pq,
                    "rival_recall10": round(float(np.mean(r_pq)), 6),
                    "index_sha256": idx_sha,
                    "cleanup": _cleanup_v1c,
                }
            xn = (x.float() * x.float()).sum(dim=1)

            def _v1_l2():
                qn2 = (q.float() * q.float()).sum(dim=1, keepdim=True)
                dists = qn2 + xn.unsqueeze(0) - 2.0 * torch.matmul(q, x.t()).float()
                return torch.topk(dists, 10, dim=1, largest=False)

            fn_v1: Callable[[], Any] = _v1_l2
        else:
            xn = x.float().norm(dim=1).clamp_min_(1e-12)

            def _v1_cos():
                qn1 = q.float().norm(dim=1, keepdim=True).clamp_min_(1e-12)
                sims = torch.matmul(q, x.t()).float() / (qn1 * xn.unsqueeze(0))
                return torch.topk(sims, 10, dim=1, largest=True)

            fn_v1 = _v1_cos
        _, r_ids = fn_v1()
        torch.cuda.synchronize()
        r_pq = compute_per_query_recall(r_ids.cpu().numpy(), gt)
        return {
            "rival_name": "PyTorch_GPU",
            "status": "OK",
            "fn": fn_v1,
            "gt": gt,
            "vec_tag": tag,
            "vec_qn": qn,
            "rival_per_q": r_pq,
            "rival_recall10": round(float(np.mean(r_pq)), 6),
            "index_sha256": idx_sha,
            "cleanup": lambda: None,
        }

    # V2a / V2b IVF-PQ: GPU-resident FAISS search_c + exported index + exact Recall@10
    v2_specs = {
        "V2a_IVFPQ_L2_1Mx128_Q64": (64, "l2", "v2a"),
        "V2b_IVFPQ_IP_1Mx128_Q1024": (1024, "ip", "v2b"),
    }
    if cid in v2_specs:
        if not pf["has_gpu_ivfpq"] or res_faiss is None:
            return {"rival_name": "FAISS_GPU_IVFPQ", "status": "UNVERIFIED_MISSING_RIVAL"}
        qn, metric_tag, tag = v2_specs[cid]
        n, d, nlist, m_sub, nprobe, k = 1_000_000, 128, 4096, 32, 32, 10
        rng = np.random.default_rng(77 if tag == "v2a" else 78)
        x_train = rng.standard_normal((65536, d), dtype=np.float32)
        xb = rng.standard_normal((n, d), dtype=np.float32)
        xq = rng.standard_normal((qn, d), dtype=np.float32)
        fmetric = faiss.METRIC_L2 if metric_tag == "l2" else faiss.METRIC_INNER_PRODUCT
        cfg = faiss.GpuIndexIVFPQConfig()
        cfg.device = 0
        cfg.interleavedLayout = True
        cfg.usePrecomputedTables = metric_tag == "l2"
        idx = faiss.GpuIndexIVFPQ(res_faiss, d, nlist, m_sub, 8, fmetric, cfg)
        idx.train(x_train)
        idx.add(xb)
        idx.nprobe = nprobe

        cpu_idx = faiss.index_gpu_to_cpu(idx)
        # Fail-closed live FAISS GPU + CPU IVFPQ contract verification BEFORE export (zero silent defaults)
        has_by_res = hasattr(cpu_idx, "by_residual")
        by_res = bool(cpu_idx.by_residual) if has_by_res else None
        live_precomp = bool(idx.getPrecomputedCodes()) if hasattr(idx, "getPrecomputedCodes") else None
        live_msub = int(idx.getNumSubQuantizers()) if hasattr(idx, "getNumSubQuantizers") else None
        live_nbits = int(idx.getBitsPerCode()) if hasattr(idx, "getBitsPerCode") else None
        live_nlist = int(idx.getNumLists()) if hasattr(idx, "getNumLists") else None
        live_ok = (
            has_by_res
            and by_res is True
            and bool(idx.is_trained)
            and int(idx.ntotal) == n
            and live_nlist == nlist
            and int(idx.nprobe) == nprobe
            and int(idx.metric_type) == int(fmetric)
            and live_msub == m_sub
            and live_nbits == 8
            and live_precomp is (metric_tag == "l2")
            and bool(cfg.interleavedLayout) is True
        )
        if not live_ok:
            del cpu_idx, x_train
            idx.reset()
            return {"rival_name": "FAISS_GPU_IVFPQ", "status": "PREFLIGHT_MISMATCH"}
        index_sha256 = export_ivfpq_index(cpu_idx, xq, vec_dir, tag, nlist, m_sub, metric_tag)
        del cpu_idx, x_train
        if not index_sha256 or len(index_sha256) != 64:
            idx.reset()
            return {"rival_name": "FAISS_GPU_IVFPQ", "status": "PREFLIGHT_MISMATCH"}

        gt = compute_exact_gt_topk(xb, xq, k, metric_tag, dev)
        del xb

        xq_gpu = torch.from_numpy(np.ascontiguousarray(xq, dtype=np.float32)).to(dev)
        D_gpu = torch.empty((qn, k), dtype=torch.float32, device=dev)
        I_gpu = torch.empty((qn, k), dtype=torch.int64, device=dev)
        xq_ptr = faiss.cast_integer_to_float_ptr(xq_gpu.data_ptr())
        D_ptr = faiss.cast_integer_to_float_ptr(D_gpu.data_ptr())
        I_ptr = faiss.cast_integer_to_idx_t_ptr(I_gpu.data_ptr())
        del xq

        def _v2_faiss():
            idx.search_c(qn, xq_ptr, k, D_ptr, I_ptr)

        # Measure FAISS Recall@10 once (per-query for paired CI)
        _v2_faiss()
        torch.cuda.synchronize()
        rival_pq = compute_per_query_recall(I_gpu.cpu().numpy(), gt)
        rival_recall10 = float(np.mean(rival_pq))

        pre_meta = {
            "by_residual": by_res,
            "live_getPrecomputedCodes": live_precomp,
            "live_getNumSubQuantizers": live_msub,
            "live_getBitsPerCode": live_nbits,
            "live_getNumLists": live_nlist,
            "interleavedLayout": bool(cfg.interleavedLayout),
            "gpu_resident_search_c": True,
            "nlist": nlist,
            "m_sub": m_sub,
            "nprobe": nprobe,
            "K": k,
        }

        keepalive = [idx, xq_gpu, D_gpu, I_gpu]

        def _cleanup_v2():
            idx.reset()
            keepalive.clear()

        return {
            "rival_name": "FAISS_GPU_IVFPQ",
            "status": "OK",
            "fn": _v2_faiss,
            "keepalive": keepalive,
            "gt": gt,
            "vec_tag": tag,
            "vec_qn": qn,
            "rival_per_q": rival_pq,
            "rival_recall10": round(rival_recall10, 6),
            "index_sha256": index_sha256,
            "extra": {"faiss_preflight": pre_meta},
            "cleanup": _cleanup_v2,
        }

    # V3a Graph ANN CAGRA: GPU-resident FAISS search_c + exported degree-32 graph + exact Recall@10
    if cid == "V3a_GraphANN_CAGRA_HNSW_1Mx128_Q64":
        if not pf["has_gpu_cagra"] or res_faiss is None:
            return {"rival_name": "FAISS_GpuIndexCagra", "status": "UNVERIFIED_MISSING_RIVAL"}
        try:
            n, d, deg, qn, k = 1_000_000, 128, 32, 64, 10
            rng = np.random.default_rng(99)
            xb = rng.standard_normal((n, d), dtype=np.float32)
            xq = rng.standard_normal((qn, d), dtype=np.float32)
            c_cfg = faiss.GpuIndexCagraConfig()
            c_cfg.device = 0
            c_cfg.build_algo = faiss.graph_build_algo_NN_DESCENT
            c_cfg.graph_degree = deg
            c_cfg.intermediate_graph_degree = 64
            idx = faiss.GpuIndexCagra(res_faiss, d, faiss.METRIC_L2, c_cfg)
            host_ds = faiss.Dataset.viewHost(xb)
            dev_ds = faiss.Dataset.makeDevicePadded(res_faiss, host_ds, 0)
            idx.train(dev_ds)
            sp = faiss.SearchParametersCagra()
            sp.itopk_size = 64
            sp.search_width = 1

            # Extract exact degree-32 neighbor graph
            graph = np.ascontiguousarray(
                faiss.vector_to_array(idx.get_knngraph()).astype(np.uint32).reshape(n, deg)
            )
            seeds = rng.integers(0, n, size=(qn, 32), dtype=np.uint32)
            graph_sha256 = export_cagra_index(xb, xq, graph, seeds, vec_dir)
            del graph, seeds

            gt = compute_exact_gt_topk(xb, xq, k, "l2", dev)
            del xb, host_ds

            xq_gpu = torch.from_numpy(np.ascontiguousarray(xq, dtype=np.float32)).to(dev)
            D_gpu = torch.empty((qn, k), dtype=torch.float32, device=dev)
            I_gpu = torch.empty((qn, k), dtype=torch.int64, device=dev)
            xq_ptr = faiss.cast_integer_to_float_ptr(xq_gpu.data_ptr())
            D_ptr = faiss.cast_integer_to_float_ptr(D_gpu.data_ptr())
            I_ptr = faiss.cast_integer_to_idx_t_ptr(I_gpu.data_ptr())
            del xq

            def _v3_cagra():
                idx.search_c(qn, xq_ptr, k, D_ptr, I_ptr, sp)

            _v3_cagra()
            torch.cuda.synchronize()
            rival_pq = compute_per_query_recall(I_gpu.cpu().numpy(), gt)
            rival_recall10 = float(np.mean(rival_pq))

            keepalive = [idx, dev_ds, sp, xq_gpu, D_gpu, I_gpu]

            def _cleanup_v3():
                idx.reset()
                keepalive.clear()

            return {
                "rival_name": "FAISS_GpuIndexCagra",
                "status": "MATCHED_RECALL_COMPARISON",
                "fn": _v3_cagra,
                "keepalive": keepalive,
                "gt": gt,
                "vec_tag": "v3a",
                "vec_qn": qn,
                "rival_per_q": rival_pq,
                "rival_recall10": round(rival_recall10, 6),
                "index_sha256": graph_sha256,
                "extra": {"graph_sha256": graph_sha256, "gpu_resident_search_c": True},
                "cleanup": _cleanup_v3,
            }
        except Exception as exc:
            print("V3a CAGRA ERROR:", repr(exc), file=sys.stderr)
            return {
                "rival_name": "FAISS_GpuIndexCagra",
                "status": "UNVERIFIED_MISSING_RIVAL",
                "extra": {"error": str(exc)},
            }

    return {"rival_name": "NONE", "status": "UNVERIFIED_MISSING_RIVAL"}


def run_cell_interleaved(
    cid: str,
    args: argparse.Namespace,
    dev: torch.device,
    l2_buf: torch.Tensor,
    pf: Dict[str, Any],
    res_faiss: Any,
    vec_dir: str,
    env: Dict[str, str],
    sched_rng: random.Random,
) -> Dict[str, Any]:
    """Run one cell with TRUE interleaved balanced A-B-B-A / B-A-A-B blocks."""
    runner = build_rival_runner(cid, dev, l2_buf, pf, res_faiss, vec_dir, args.cub_bin, env, args.warmup)
    rival_name = runner.get("rival_name", "NONE")
    p_stat = runner.get("status", "UNVERIFIED_MISSING_RIVAL")
    extra = runner.get("extra") or {}

    if p_stat not in ("OK", "MATCHED_RECALL_COMPARISON"):
        return {
            "cell_id": cid,
            "alien_ms": None,
            "rival_name": rival_name,
            "rival_ms": None,
            "preflight_status": p_stat,
            "verdict": p_stat,
            **extra,
        }

    # Build deterministic balanced block schedule: B//2 ABBA + (B - B//2) BAAB
    n_blocks = max(1, int(args.blocks))
    schedule = ["ABBA"] * (n_blocks // 2) + ["BAAB"] * (n_blocks - n_blocks // 2)
    sched_rng.shuffle(schedule)

    is_sub = bool(runner.get("is_subprocess", False))
    rival_fn = runner.get("fn")
    run_sub = runner.get("run_sub")

    # Warm up rival and estimate per-iter cost to choose per_half without RE timeouts
    if is_sub:
        probe_s = run_sub(1)
        rival_est_ms = float(probe_s[0])
    else:
        probe_s = time_gpu_fn(rival_fn, l2_buf, args.warmup, 1)
        rival_est_ms = float(probe_s[0])

    if rival_est_ms < 20.0:
        per_half = max(1, args.iters // 2)
    elif rival_est_ms < 50.0:
        per_half = max(1, min(3, args.iters // 2))
    else:
        per_half = 1

    # Start persistent Alien --serve subprocess for this cell (passing independent --vec-digest for V2/V3)
    client = AlienServeClient(
        args.alien_bin, cid, args.warmup, vec_dir, env, vec_digest=runner.get("index_sha256")
    )
    all_a_samples: List[float] = []
    all_b_samples: List[float] = []
    block_ratios: List[float] = []
    r_par: Optional[float] = None
    try:
        client.start()
        for blk_pat in schedule:
            a_blk: List[float] = []
            b_blk: List[float] = []
            for arm in blk_pat:
                if arm == "A":
                    s_a = client.run_iters(per_half)
                    a_blk.extend(s_a)
                else:
                    if is_sub:
                        s_b = run_sub(per_half)
                    else:
                        s_b = time_gpu_fn(rival_fn, l2_buf, 0, per_half)
                    b_blk.extend(s_b)
            all_a_samples.extend(a_blk)
            all_b_samples.extend(b_blk)
            med_a = float(np.median(a_blk))
            med_b = float(np.median(b_blk))
            block_ratios.append(med_b / max(med_a, 1e-9))
        get_parity = runner.get("get_parity")
        if get_parity is not None:
            r_par = get_parity()
    finally:
        client.close()
        cleanup = runner.get("cleanup")
        if cleanup is not None:
            try:
                cleanup()
            except Exception:
                pass
        torch.cuda.empty_cache()

    a_ms = float(np.median(all_a_samples))
    r_ms = float(np.median(all_b_samples))
    gm, ci_lo, ci_hi = bca_ci_geomean(block_ratios)

    row: Dict[str, Any] = {
        "cell_id": cid,
        "alien_ms": round(a_ms, 6),
        "rival_name": rival_name,
        "rival_ms": round(r_ms, 6),
        "preflight_status": p_stat,
        "samples_per_block": 2 * per_half,
        "speedup_geomean": round(gm, 4),
        "bca_ci95": [round(ci_lo, 4), round(ci_hi, 4)],
        "block_ratios": [float(x) for x in block_ratios],
    }
    if extra:
        row.update(extra)

    # Parity gate for relational cells (strictly gates WIN; tol=0 exact integer equality on exact cells)
    exact_int_cells = {
        "R1a_Filter_i32_100M_50pct",
        "R1b_Filter_i32_100M_10pct",
        "R1c_Filter_f64_50M_50pct",
        "R1d_Filter_i32_Null3VL_50M",
        "R2a_RadixSort_u32_u32_50M",
        "R2b_RadixSort_u64_u64_25M",
        "R2c_RadixSort_f32_u32_50M",
        "R3a_HashJoin_Inner_60Mx1M_4B",
        "R3b_HashJoin_LeftOuter_60Mx1M_4B",
        "R3c_HashJoin_Semi_60Mx1M_4B",
        "R3d_HashJoin_Inner_60Mx15M_TierB",
        "R4d_GroupBy_50M_16g_MultiAgg_i64",
        "R5d_Jagged_DW_Preproc_1M",
        "R5e_DLPack_ZeroCopy_Slab_Pipe",
    }
    def _exact_int_val(v: Any) -> Optional[int]:
        if isinstance(v, bool) or v is None:
            return None
        if isinstance(v, int):
            return v if v >= 0 else None
        if isinstance(v, Decimal):
            if not v.is_finite():
                return None
            iv = int(v)
            return iv if (v == iv and iv >= 0) else None
        if isinstance(v, float):
            if not math.isfinite(v) or not v.is_integer() or v < 0.0:
                return None
            return int(v)
        return None

    if cid.startswith("R"):
        a_par_raw = client.parity
        r_par_raw = r_par
        if cid in exact_int_cells:
            row["parity_mode"] = "exact_int"
            ai = _exact_int_val(a_par_raw)
            ri = _exact_int_val(r_par_raw)
            row["alien_parity"] = ai if ai is not None else (float(a_par_raw) if a_par_raw is not None else None)
            row["rival_parity"] = ri if ri is not None else (float(r_par_raw) if r_par_raw is not None else None)
            row["parity_ok"] = (
                (ai is not None)
                and (ri is not None)
                and (ai == ri)
                and (cid != "R5e_DLPack_ZeroCopy_Slab_Pipe" or ai == 16_000_000)
            )
        elif a_par_raw is not None and r_par_raw is not None:
            a_par = float(a_par_raw)
            r_par_f = float(r_par_raw)
            row["alien_parity"] = a_par
            row["rival_parity"] = r_par_f
            if cid in ("R2d_BitonicTopK_f32_10M_K64", "R5e_DLPack_ZeroCopy_Slab_Pipe"):
                row["parity_mode"] = "f32_tol"
                tol = max(1e-3, 1e-4 * max(abs(a_par), abs(r_par_f)))
                row["parity_ok"] = abs(a_par - r_par_f) <= tol
            else:
                row["parity_mode"] = "f64_tol"
                tol = max(1e-5, 1e-6 * max(abs(a_par), abs(r_par_f)))
                row["parity_ok"] = abs(a_par - r_par_f) <= tol
        else:
            row["alien_parity"] = float(a_par_raw) if a_par_raw is not None else None
            row["rival_parity"] = float(r_par_raw) if r_par_raw is not None else None
            row["parity_ok"] = False
        if not row["parity_ok"]:
            row["verdict"] = "PARITY_FAIL"
            return row

    # Recall@10 + paired bootstrap 95% CI gate for ALL 7 exported vector cells (V1a-d, V2a-b, V3a)
    if cid in EXPORTED_VEC_CELLS:
        tag = runner["vec_tag"]
        qn = runner["vec_qn"]
        gt = runner["gt"]
        r_rec10 = runner.get("rival_recall10")
        r_pq = runner.get("rival_per_q")
        a_ids_path = os.path.join(vec_dir, f"{tag}_alien_ids.bin")
        a_rec10: Optional[float] = None
        a_pq: Optional[np.ndarray] = None
        d_lo, d_hi = -1.0, -1.0
        if os.path.isfile(a_ids_path):
            raw = np.fromfile(a_ids_path, dtype=np.uint32)
            if raw.size >= qn * 10:
                a_pq = compute_per_query_recall(raw[: qn * 10].reshape(qn, 10), gt)
                a_rec10 = round(float(np.mean(a_pq)), 6)
        row["alien_recall10"] = a_rec10
        row["rival_recall10"] = r_rec10
        if a_pq is not None and r_pq is not None:
            d_lo, d_hi = paired_recall_diff_ci95(a_pq, r_pq)
            row["paired_recall_diff_ci95"] = [round(d_lo, 6), round(d_hi, 6)]
            row["per_query_recall10"] = [[round(float(a), 4), round(float(r), 4)] for a, r in zip(a_pq, r_pq)]
        row["index_sha256"] = runner.get("index_sha256")
        recall_ok = (
            a_rec10 is not None
            and r_rec10 is not None
            and (a_rec10 >= r_rec10 - 0.005)
            and (d_hi >= 0.0)
        )
        row["recall_ok"] = recall_ok
        if cid == "V3a_GraphANN_CAGRA_HNSW_1Mx128_Q64":
            row["preflight_status"] = "MATCHED_RECALL_COMPARISON" if recall_ok else "ACTIVE_WIP_RECALL_GAP"
            row["verdict"] = "WIN" if (recall_ok and a_rec10 >= r_rec10 and ci_lo > 1.0) else ("ACTIVE_WIP" if recall_ok else "ACTIVE_WIP_RECALL_GAP")
            return row
        if not recall_ok:
            row["verdict"] = "RECALL_FAIL"
            return row

    if p_stat == "MATCHED_RECALL_COMPARISON":
        row["verdict"] = "MATCHED_RECALL_COMPARISON"
    elif ci_lo > 1.0:
        row["verdict"] = "WIN"
    else:
        row["verdict"] = "ACTIVE_WIP"
    return row


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--alien-bin", required=True)
    ap.add_argument("--cub-bin", default="")
    ap.add_argument("--out-json", required=True)
    ap.add_argument("--blocks", type=int, default=20)
    ap.add_argument("--warmup", type=int, default=10)
    ap.add_argument("--iters", type=int, default=30)
    ap.add_argument("--cells", default="all")
    ap.add_argument("--benchmark-status", default="provisional_offline_host_pytorch")
    ap.add_argument("--ld-library-path", default="")
    args = ap.parse_args()

    cells = ALL_28_CELLS if args.cells == "all" else [c.strip() for c in args.cells.split(",") if c.strip()]
    env = os.environ.copy()
    if args.ld_library_path:
        env["LD_LIBRARY_PATH"] = args.ld_library_path + ":" + env.get("LD_LIBRARY_PATH", "")

    dev = torch.device("cuda:0")
    l2_buf = torch.empty(64 * 1024 * 1024, dtype=torch.int32, device=dev)  # 256 MiB
    pf = faiss_preflight()
    res_faiss = faiss.StandardGpuResources() if pf["has_gpu_flat"] else None
    if res_faiss is not None:
        # Force FAISS GPU kernels onto CUDA stream 0 so L2 flush + ev0/ev1 bracket the full GPU work
        res_faiss.setDefaultNullStreamAllDevices()
    sched_rng = random.Random(20261220)

    vec_dir = tempfile.mkdtemp(prefix="alien_dw_vec_")
    results: List[Dict[str, Any]] = []
    wins = 0
    unverified = 0
    samples_per_block_map: Dict[str, int] = {}
    try:
        for cid in cells:
            row = run_cell_interleaved(cid, args, dev, l2_buf, pf, res_faiss, vec_dir, env, sched_rng)
            results.append(row)
            if "samples_per_block" in row:
                samples_per_block_map[cid] = int(row["samples_per_block"])
            if row["verdict"] == "WIN":
                wins += 1
            elif row["verdict"] == "UNVERIFIED_MISSING_RIVAL":
                unverified += 1
    finally:
        shutil.rmtree(vec_dir, ignore_errors=True)
        del l2_buf
        torch.cuda.empty_cache()

    props = torch.cuda.get_device_properties(0)
    drv_ver = ""
    for smi_bin in ("nvidia-smi", "/usr/bin/nvidia-smi", "/usr/local/nvidia/bin/nvidia-smi"):
        try:
            out_smi = subprocess.check_output(
                [smi_bin, "--query-gpu=driver_version", "--format=csv,noheader"],
                text=True,
                stderr=subprocess.DEVNULL,
            ).strip()
            if out_smi:
                drv_ver = out_smi.splitlines()[0].strip()
                break
        except Exception:
            pass
    if not drv_ver and os.path.isfile("/proc/driver/nvidia/version"):
        try:
            txt_nv = open("/proc/driver/nvidia/version", "r", encoding="utf-8", errors="ignore").read()
            import re as _re
            m_nv = _re.search(r"Module\s+([0-9]+\.[0-9]+(?:\.[0-9]+)?)", txt_nv)
            if m_nv:
                drv_ver = m_nv.group(1)
        except Exception:
            pass
    if not drv_ver:
        try:
            import ctypes as _ct
            _libcu = _ct.CDLL("libcuda.so.1")
            _ver = _ct.c_int(0)
            if _libcu.cuDriverGetVersion(_ct.byref(_ver)) == 0 and _ver.value > 0:
                drv_ver = f"cuda_driver_api_{_ver.value // 1000}.{(_ver.value % 1000) // 10}"
        except Exception:
            pass
    if not drv_ver:
        drv_ver = "unavailable"
    rt_lib_sha = None
    search_dirs = [os.path.dirname(os.path.abspath(args.alien_bin))]
    if env.get("LD_LIBRARY_PATH"):
        search_dirs.extend(p for p in env["LD_LIBRARY_PATH"].split(":") if p)
    for d_s in search_dirs:
        cand_rt = os.path.join(d_s, "libalien_ml_rt.so")
        if os.path.isfile(cand_rt):
            rt_lib_sha = sha256_file(cand_rt)
            break
    prov: Dict[str, Any] = {
        "alien_bin_sha256": sha256_file(args.alien_bin),
        "alien_rt_lib_sha256": rt_lib_sha,
        "harness_sha256": sha256_file(os.path.abspath(__file__)),
        "cuda_driver_version": drv_ver,
        "cuda_runtime_version": str(torch.version.cuda),
        "torch_cuda_version": str(torch.version.cuda),
        "gt_oracle_dtype": "float64",
    }
    if args.cub_bin and os.path.isfile(args.cub_bin):
        prov["cub_bin_sha256"] = sha256_file(args.cub_bin)
    payload = {
        "benchmark_status": args.benchmark_status,
        "gpu_name": props.name,
        "sm_arch": f"sm_{props.major}{props.minor}",
        "sm_count": props.multi_processor_count,
        "torch_version": torch.__version__.split("+")[0],
        "cuda_version": torch.version.cuda,
        "faiss_preflight": pf,
        "protocol": {
            "mode": "interleaved_balanced_ABBA_BAAB",
            "blocks": args.blocks,
            "warmup": args.warmup,
            "iters_cap": args.iters,
            "samples_per_block": samples_per_block_map,
            "l2_flush_mb": 256,
        },
        "provenance": prov,
        "summary": {"total_cells": len(results), "wins": wins, "unverified_missing_rival": unverified},
        "results": results,
    }
    with open(args.out_json, "w") as f:
        f.write(__import__("re").sub(r'("(?:block_ratios|per_query_recall10)": )(\[[\s0-9.,eE+\[\]-]+\])', lambda m: m.group(1) + __import__("re").sub(r"\s+", "", m.group(2)), json.dumps(payload, indent=2)))
    print(json.dumps(payload["summary"], indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
