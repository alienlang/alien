#!/usr/bin/env python3
"""Dual-Arch (A100 sm_80 + Hopper H100 sm_90) Pure-Alien Tier P1-B Batch 2B
Composed Pipeline Benchmark, Unweakened PyTorch CUDA-Graph Comparator (Eager CG
+ torch.compile default & max-autotune-no-cudagraphs), Live Float64 Whole-Tensor
Parity Verifier, and Fail-Closed Deterministic Reducer for all 15 cells across 3 suites:
  - recsys_e2e          (5 cells: 3 serve / 4 train PTX modules: PLE -> 2L DCN-v2 -> Listwise Self-Attn -> Masked BCE)
  - recsys_fullstack    (5 cells: 5 serve / 6 train PTX modules: 26-table EmbeddingBag + PLE -> 2L DCN-v2 -> Listwise Self-Attn -> 8x6 MMoE -> Masked BCE)
  - recsys_fullstack_v2 (5 cells: 7 serve / 9 train PTX modules: 26-table EmbeddingBag + PLE -> 2L DCN-v2 -> synthetic BHLD-reinterpreted Causal HSTU+RAB -> Fused RMSNorm+SiLU -> Packed SwiGLU -> 8x6 MMoE -> Masked BCE -> Fused AdamW)
"""

from __future__ import annotations

import argparse
import datetime
import hashlib
import importlib.metadata as importlib_metadata
import json
import math
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import types
from typing import Any, Callable, Dict, List, Optional, Tuple

import numpy as np
import torch
import torch.nn.functional as F

DT_BF16 = torch.bfloat16
DT_F32 = torch.float32

CANONICAL_SOURCE_FILES = frozenset({
    "lib/ml/cuda_recsys_mods/cuda_recsys_sparse_emb.aln",
    "lib/ml/cuda_rank_mods/cuda_ple.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_cross.aln",
    "lib/ml/cuda_recsys_mods/cuda_listwise_attn.aln",
    "lib/ml/cuda_recsys_mods/cuda_listwise_attn_tc.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_hstu.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_fused_ln.aln",
    "lib/ml/cuda_attn_mods/cuda_fused_swiglu.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_mmoe.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_loss.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_adamw_fused.aln",
    "bench/ml/recsys/recsys_a100_fused_ptx.aln",
})

CANONICAL_CLOSURE_FILES = frozenset(CANONICAL_SOURCE_FILES | {
    "bench/ml/recsys_p1b/bench_p1b_b2b_pipelines_pure_aln.aln",
    "bench/ml/recsys_p1b/bench_p1b_b2b_pipelines_pt.py",
    "bench/ml/recsys_p1b/test_p1b_b2b_pure_aln_cert.aln",
})

CANONICAL_BINARY_FILES = frozenset({
    "alien-ml-rt",
    "bench_p1b_b2b_pipelines_pure_aln",
    "cert_p1b_b2b",
})

CANONICAL_GATE_S_KERNELS = frozenset({
    f"{a}_{k}"
    for a in ("sm_80", "sm_90")
    for k in (
        "alien_hstu_tc_bwd_dkv_bf16_d64", "alien_hstu_tc_bwd_dq_bf16_d64", "alien_hstu_tc_fwd_bf16_d64",
        "alien_ple_fwd_bf16", "alien_rc_add2_bf16", "alien_rc_colsum_s2_bf16",
        "alien_rc_cross_bwd_none_bf16", "alien_rc_cross_fwd_none_bf16",
        "alien_rl_bce_fb_bf16", "alien_rl_stats_reduce_f32",
        "faw_gnorm_s1_bf16", "faw_gnorm_s2", "faw_step_bf16",
        "fln_bwd_s1_bf16_d256", "fln_fwd_bf16_d256", "fln_param_s2_bf16",
        "fsg_bwd_bf16", "fsg_fwd_bf16",
        "lw_attn_tc_bwd_dkv_bf16_mf_d64", "lw_attn_tc_bwd_dq_bf16_mf_d64", "lw_attn_tc_fwd_bf16_mf_d64",
        "rmmoe_bwd_bf16", "rmmoe_fwd_bf16",
        "rse_bwd_scatter_bf16_sum_d64", "rse_fwd_bf16_sum_d64",
        "alien_rcopt_bce_t8_bf16", "alien_rcopt_bce_reduce_t8", "alien_rcopt_head_fwd_tc_bf16",
        "alien_rcopt_lw_attn_bwd_l32_d64_bf16", "alien_rcopt_lw_fwd_l32_d64_bf16",
        "alien_rcopt_dcn_2l_serve_bf16", "alien_rcopt_ple_dcn_2l_serve_bf16",
        "alien_rcopt_qkv_3way_v2_bf16", "alien_rcopt_dcn_dz_db_bf16", "alien_rcopt_dcn_db_red_bf16",
        "alien_rcopt_dcn_zv_cross_bf16", "alien_rcopt_dcn_l1_to_l0_dz_bf16",
        "alien_rcopt_head_bwd_do_tc_bf16", "alien_rcopt_pack_qkv_w_bf16", "alien_rcopt_unpack_qkv_w_bf16",
        "alien_rcopt_lw_fwd_l32_qkv_bf16", "alien_rcopt_lw_bwd_l32_qkv_bf16",
        "alien_rcopt_qkv768_to_bhsd_bf16", "alien_rcopt_bhsd_add_to_qkv768_bf16",
        "alien_rcopt_lw_head_fwd_l32_qkv_bf16",
    )
})

CELLS = [
    ("recsys_e2e", "serve_b16_l20_t8_bf16", 16, 20, False),
    ("recsys_e2e", "serve_b64_l20_t8_bf16", 64, 20, False),
    ("recsys_e2e", "serve_b256_l20_t8_bf16", 256, 20, False),
    ("recsys_e2e", "train_b256_l20_t8_bf16", 256, 20, True),
    ("recsys_e2e", "train_b512_l20_t8_bf16", 512, 20, True),
    ("recsys_fullstack", "fullstack_serve_b16_l20_t26_mmoe8", 16, 20, False),
    ("recsys_fullstack", "fullstack_serve_b64_l20_t26_mmoe8", 64, 20, False),
    ("recsys_fullstack", "fullstack_serve_b256_l20_t26_mmoe8", 256, 20, False),
    ("recsys_fullstack", "fullstack_train_b128_l20_t26_mmoe8", 128, 20, True),
    ("recsys_fullstack", "fullstack_train_b256_l20_t26_mmoe8", 256, 20, True),
    ("recsys_fullstack_v2", "fullstack_v2_serve_b16_l64_hstu_swiglu", 16, 64, False),
    ("recsys_fullstack_v2", "fullstack_v2_serve_b64_l64_hstu_swiglu", 64, 64, False),
    ("recsys_fullstack_v2", "fullstack_v2_serve_b128_l64_hstu_swiglu", 128, 64, False),
    ("recsys_fullstack_v2", "fullstack_v2_train_b32_l64_hstu_adamw", 32, 64, True),
    ("recsys_fullstack_v2", "fullstack_v2_train_b64_l64_hstu_adamw", 64, 64, True),
]

CANONICAL_CELLS: Dict[str, List[str]] = {
    "recsys_e2e": [c[1] for c in CELLS if c[0] == "recsys_e2e"],
    "recsys_fullstack": [c[1] for c in CELLS if c[0] == "recsys_fullstack"],
    "recsys_fullstack_v2": [c[1] for c in CELLS if c[0] == "recsys_fullstack_v2"],
}
CELL_SPEC_MAP = {c[1]: c for c in CELLS}

_ROW_KEY_ORDER: Tuple[str, ...] = (
    "suite", "cell", "mode", "b_req", "seq_len", "cands",
    "arch", "kernel_backend",
    "graph_mechanism", "plan_info_checked", "cgraph", "cg_patch",
    "alien_copied_bytes_per_replay",
    "trials", "reps",
    "alien_us", "alien_p95_us", "pt_us", "pt_p95_us",
    "pt_best_arm", "pt_eager_cg_us", "pt_arms",
    "speedup", "ci95_lo", "ci95_hi", "status",
    "parity_reference", "parity_rel_l2", "max_rel_l2",
    "alien_trials_us", "pt_trials_us",
    "alien_round_trials_us", "pt_round_trials_us",
    "alien_round_medians_us", "pt_round_medians_us",
)

SUITE_MODULE_COUNTS: Dict[str, Dict[str, int]] = {
    "recsys_e2e": {"serve": 4, "train": 13},
    "recsys_fullstack": {"serve": 7, "train": 13},
    "recsys_fullstack_v2": {"serve": 7, "train": 9},
}

CANONICAL_OUTPUT_NAMES: Dict[str, Tuple[str, ...]] = {
    "serve_b16_l20_t8_bf16": ("logits",),
    "serve_b64_l20_t8_bf16": ("logits",),
    "serve_b256_l20_t8_bf16": ("logits",),
    "train_b256_l20_t8_bf16": ("loss", "d_wh", "d_wq", "d_wk", "d_wv", "d_u0", "d_v0", "d_b0", "d_u1", "d_v1", "d_b1"),
    "train_b512_l20_t8_bf16": ("loss", "d_wh", "d_wq", "d_wk", "d_wv", "d_u0", "d_v0", "d_b0", "d_u1", "d_v1", "d_b1"),
    "fullstack_serve_b16_l20_t26_mmoe8": ("logits",),
    "fullstack_serve_b64_l20_t26_mmoe8": ("logits",),
    "fullstack_serve_b256_l20_t26_mmoe8": ("logits",),
    "fullstack_train_b128_l20_t26_mmoe8": ("loss", "d_wh", "d_w_emb", "d_u0", "d_v0", "d_b0", "d_u1", "d_v1", "d_b1"),
    "fullstack_train_b256_l20_t26_mmoe8": ("loss", "d_wh", "d_w_emb", "d_u0", "d_v0", "d_b0", "d_u1", "d_v1", "d_b1"),
    "fullstack_v2_serve_b16_l64_hstu_swiglu": ("logits",),
    "fullstack_v2_serve_b64_l64_hstu_swiglu": ("logits",),
    "fullstack_v2_serve_b128_l64_hstu_swiglu": ("logits",),
    "fullstack_v2_train_b32_l64_hstu_adamw": (
        "loss", "d_wh", "d_w_emb", "d_wgu", "step_ctx",
        "d_u0", "d_v0", "d_b0", "d_u1", "d_v1", "d_b1", "d_ln_g",
        "w_gu_updated", "p_m_updated", "m_m_updated", "v_m_updated", "state_s1", "delta_p_m", "delta_v_m",
        "w_gu_updated_s2", "p_m_updated_s2", "m_m_updated_s2", "v_m_updated_s2", "step_ctx_s2", "state_s2",
        "delta_p_m_s2", "delta_v_m_s2",
    ),
    "fullstack_v2_train_b64_l64_hstu_adamw": (
        "loss", "d_wh", "d_w_emb", "d_wgu", "step_ctx",
        "d_u0", "d_v0", "d_b0", "d_u1", "d_v1", "d_b1", "d_ln_g",
        "w_gu_updated", "p_m_updated", "m_m_updated", "v_m_updated", "state_s1", "delta_p_m", "delta_v_m",
        "w_gu_updated_s2", "p_m_updated_s2", "m_m_updated_s2", "v_m_updated_s2", "step_ctx_s2", "state_s2",
        "delta_p_m_s2", "delta_v_m_s2",
    ),
}


def _expected_timed_gemms_for(suite: str, b_req: int, l_seq: int) -> Tuple[str, ...]:
    n = b_req * l_seq
    if suite == "recsys_e2e":
        # 8 fwd GEMMs + 15 bwd GEMMs (all 10 weights differentiated) = 23
        g = [
            f"mm({n}x384,384x64)", f"mm({n}x64,64x384)", f"mm({n}x384,384x64)", f"mm({n}x64,64x384)",
            f"mm({n}x384,384x256)", f"mm({n}x384,384x256)", f"mm({n}x384,384x256)", f"mm({n}x256,256x8)",
            f"mm(256x{n},{n}x8)", f"mm({n}x8,8x256)",
            f"mm(384x{n},{n}x256)", f"mm({n}x256,256x384)",
            f"mm(384x{n},{n}x256)", f"mm({n}x256,256x384)",
            f"mm(384x{n},{n}x256)", f"mm({n}x256,256x384)",
            f"mm(64x{n},{n}x384)", f"mm({n}x384,384x64)", f"mm(384x{n},{n}x64)", f"mm({n}x64,64x384)",
            f"mm(64x{n},{n}x384)", f"mm({n}x384,384x64)", f"mm(384x{n},{n}x64)",
        ]
        return tuple(sorted(g))
    if suite == "recsys_fullstack":
        # 12 fwd GEMMs/BMMs + 18 bwd GEMMs/BMMs (wh, emb_w, u0..b1 only; zero d_w_sp/d_wq/k/v/d_w_exp/d_w_gate) = 30
        g = [
            f"mm({n}x1664,1664x384)",
            f"mm({n}x384,384x64)", f"mm({n}x64,64x384)", f"mm({n}x384,384x64)", f"mm({n}x64,64x384)",
            f"mm({n}x384,384x256)", f"mm({n}x384,384x256)", f"mm({n}x384,384x256)",
            f"mm({n}x256,256x1536)", f"mm({n}x256,256x48)", f"bmm({n}x8x6,{n}x6x256)", f"mm({n}x2048,2048x8)",
            f"mm(2048x{n},{n}x8)", f"mm({n}x8,8x2048)",
            f"bmm({n}x6x8,{n}x8x256)", f"bmm({n}x8x256,{n}x256x6)",
            f"mm({n}x48,48x256)", f"mm({n}x1536,1536x256)",
            f"mm({n}x256,256x384)", f"mm({n}x256,256x384)", f"mm({n}x256,256x384)",
            f"mm(64x{n},{n}x384)", f"mm({n}x384,384x64)", f"mm(384x{n},{n}x64)", f"mm({n}x64,64x384)",
            f"mm(64x{n},{n}x384)", f"mm({n}x384,384x64)", f"mm(384x{n},{n}x64)", f"mm({n}x64,64x384)",
            f"mm({n}x384,384x1664)",
        ]
        return tuple(sorted(g))
    if suite == "recsys_fullstack_v2":
        bh = b_req * 4
        # 16 fwd GEMMs/BMMs + 25 bwd GEMMs/BMMs (wh, emb_w, w_gu, u0..b1, ln_g only; zero d_w_sp/d_wq/k/v/d_w_dn/d_w_exp/d_w_gate) = 41
        g = [
            f"mm({n}x1664,1664x384)",
            f"mm({n}x384,384x64)", f"mm({n}x64,64x384)", f"mm({n}x384,384x64)", f"mm({n}x64,64x384)",
            f"mm({n}x384,384x256)", f"mm({n}x384,384x256)", f"mm({n}x384,384x256)",
            f"bmm({bh}x{l_seq}x64,{bh}x64x{l_seq})", f"bmm({bh}x{l_seq}x{l_seq},{bh}x{l_seq}x64)",
            f"mm({n}x256,256x1024)", f"mm({n}x512,512x256)",
            f"mm({n}x256,256x1536)", f"mm({n}x256,256x48)", f"bmm({n}x8x6,{n}x6x256)", f"mm({n}x2048,2048x8)",
            f"mm(2048x{n},{n}x8)", f"mm({n}x8,8x2048)",
            f"bmm({n}x6x8,{n}x8x256)", f"bmm({n}x8x256,{n}x256x6)",
            f"mm({n}x48,48x256)", f"mm({n}x1536,1536x256)",
            f"mm({n}x256,256x512)", f"mm(256x{n},{n}x1024)", f"mm({n}x1024,1024x256)",
            f"bmm({bh}x{l_seq}x64,{bh}x64x{l_seq})", f"bmm({bh}x{l_seq}x{l_seq},{bh}x{l_seq}x64)",
            f"bmm({bh}x{l_seq}x{l_seq},{bh}x{l_seq}x64)", f"bmm({bh}x{l_seq}x64,{bh}x64x{l_seq})",
            f"mm({n}x256,256x384)", f"mm({n}x256,256x384)", f"mm({n}x256,256x384)",
            f"mm(64x{n},{n}x384)", f"mm({n}x384,384x64)", f"mm(384x{n},{n}x64)", f"mm({n}x64,64x384)",
            f"mm(64x{n},{n}x384)", f"mm({n}x384,384x64)", f"mm(384x{n},{n}x64)", f"mm({n}x64,64x384)",
            f"mm({n}x384,384x1664)",
        ]
        return tuple(sorted(g))
    raise ValueError(f"Unknown suite {suite}")


CANONICAL_TIMED_GEMMS: Dict[str, Tuple[str, ...]] = {
    c[1]: _expected_timed_gemms_for(c[0], c[2], c[3]) for c in CELLS if c[4]
}

CANONICAL_COPIED_BYTES: Dict[str, int] = {
    "serve_b16_l20_t8_bf16": 5120,
    "serve_b64_l20_t8_bf16": 20480,
    "serve_b256_l20_t8_bf16": 81920,
    "train_b256_l20_t8_bf16": 792068,
    "train_b512_l20_t8_bf16": 792068,
    "fullstack_serve_b16_l20_t26_mmoe8": 5120,
    "fullstack_serve_b64_l20_t26_mmoe8": 20480,
    "fullstack_serve_b256_l20_t26_mmoe8": 81920,
    "fullstack_train_b128_l20_t26_mmoe8": 109282820,
    "fullstack_train_b256_l20_t26_mmoe8": 109282820,
    "fullstack_v2_serve_b16_l64_hstu_swiglu": 16384,
    "fullstack_v2_serve_b64_l64_hstu_swiglu": 65536,
    "fullstack_v2_serve_b128_l64_hstu_swiglu": 131072,
    "fullstack_v2_train_b32_l64_hstu_adamw": 109807652,
    "fullstack_v2_train_b64_l64_hstu_adamw": 109807652,
}

CANONICAL_GRAPH_BREAKS: Dict[str, int] = {
    c[1]: (1 if c[1] in ("fullstack_v2_train_b32_l64_hstu_adamw", "fullstack_v2_train_b64_l64_hstu_adamw") else 0)
    for c in CELLS
}

_PCI_BUS_RE = re.compile(r"^[0-9a-fA-F]{4,8}:[0-9a-fA-F]{2}:[0-9a-fA-F]{2}$", re.ASCII)


def _is_strict_int(v: Any) -> bool:
    return isinstance(v, int) and not isinstance(v, bool)


def _loads_strict(text: str) -> Any:
    def _no_dups(pairs: List[Tuple[str, Any]]) -> Dict[str, Any]:
        out: Dict[str, Any] = {}
        for k, v in pairs:
            if k in out:
                raise ValueError(f"Duplicate JSON key rejected: {k!r}")
            out[k] = v
        return out

    def _no_const(tok: str) -> Any:
        raise ValueError(f"Non-finite JSON constant rejected: {tok!r}")

    return json.loads(text, object_pairs_hook=_no_dups, parse_constant=_no_const)


_SHA256_RE = re.compile(r"\A[0-9a-f]{64}\Z", re.ASCII)
_ISO_UTC_RE = re.compile(r"^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$", re.ASCII)
_LOCAL_PATH_RE = re.compile(
    r"(?:(?:^|[\s\"'(=:\[{,;<])/[A-Za-z0-9._-]+|[A-Za-z]:[/\\]|\\\\[A-Za-z0-9._-]+\\)",
    re.ASCII,
)
ROUND_ORDER = ["PT->ALN", "ALN->PT", "PT->ALN", "ALN->PT", "PT->ALN", "ALN->PT"]
PT_ARMS_REQ = ("eager_cudagraph", "compile_default_cudagraph", "compile_max-autotune-no-cudagraphs_cudagraph")


def _valid_sha256(s: Any) -> bool:
    return isinstance(s, str) and bool(_SHA256_RE.fullmatch(s)) and s != ("0" * 64)


def _valid_iso_utc(s: Any) -> bool:
    if not isinstance(s, str) or not _ISO_UTC_RE.fullmatch(s):
        return False
    try:
        dt = datetime.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ")
    except ValueError:
        return False
    return dt.year == 2026


def _assert_no_local_paths(obj: Any, where: str) -> None:
    if isinstance(obj, str):
        if _LOCAL_PATH_RE.search(obj):
            raise ValueError(f"Public-scope hygiene violation at {where}: {obj!r}")
    elif isinstance(obj, dict):
        for k, v in obj.items():
            if isinstance(k, str) and _LOCAL_PATH_RE.search(k):
                raise ValueError(f"Public-scope hygiene violation in key {where}.{k!r}")
            _assert_no_local_paths(v, f"{where}.{k}")
    elif isinstance(obj, (list, tuple)):
        for i, item in enumerate(obj):
            _assert_no_local_paths(item, f"{where}[{i}]")


def _dumps_compact(obj: Any) -> str:
    raw = json.dumps(obj, indent=2, allow_nan=False) + "\n"
    return re.sub(
        r"\[\s+((?:-?\d+(?:\.\d+)?(?:e[+-]?\d+)?,\s+)*-?\d+(?:\.\d+)?(?:e[+-]?\d+)?)\s+\]",
        lambda m: "[" + re.sub(r"\s+", " ", m.group(1).strip()) + "]",
        raw,
    )


def _dist_raw_provenance(pkg: str) -> Dict[str, Any]:
    dist = importlib_metadata.distribution(pkg)
    rec_raw = dist.read_text("RECORD")
    meta_raw = dist.read_text("METADATA")
    whl_raw = dist.read_text("WHEEL")
    inst_raw = (dist.read_text("INSTALLER") or "").strip()
    tags = [ln.split(":", 1)[1].strip() for ln in (whl_raw or "").splitlines() if ln.startswith("Tag:")]
    return {
        "dist_name": f"{dist.metadata['Name']}=={dist.version}",
        "wheel_tags": tags,
        "installer": inst_raw,
        "installed_record_raw_sha256": hashlib.sha256((rec_raw or "").encode("utf-8")).hexdigest() if rec_raw else "",
        "dist_info_metadata_sha256": hashlib.sha256((meta_raw or "").encode("utf-8")).hexdigest() if meta_raw else "",
        "dist_info_wheel_file_sha256": hashlib.sha256((whl_raw or "").encode("utf-8")).hexdigest() if whl_raw else "",
    }


def _torch_wheel_info() -> Dict[str, Any]:
    return {
        "dist_origin": "official_pytorch_cu128_wheel_installed_dist_info",
        "provenance_note": (
            "Raw-byte hashes of installed dist-info RECORD/METADATA/WHEEL files; "
            "original .whl archives are not retained after pip install."
        ),
        "torch_version": torch.__version__,
        **_dist_raw_provenance("torch"),
        "triton": _dist_raw_provenance("triton"),
    }


def _triton_version() -> str:
    try:
        import triton
        return str(triton.__version__)
    except Exception:
        return "unknown"


def _gpu_pci_bus_id() -> Optional[str]:
    try:
        out = subprocess.check_output(
            ["nvidia-smi", "--query-gpu=pci.bus_id", "--format=csv,noheader"],
            text=True, timeout=10,
        ).strip().splitlines()
        if out:
            val = out[0].strip().split(".")[0]
            if _PCI_BUS_RE.fullmatch(val) and not val.endswith(":00:00"):
                return val
    except Exception:
        pass
    return None


def _gpu_sm_clock_mhz() -> Optional[int]:
    try:
        out = subprocess.check_output(
            ["nvidia-smi", "--query-gpu=clocks.sm", "--format=csv,noheader,nounits"],
            text=True, timeout=10,
        ).strip().splitlines()
        if out:
            return int(out[0].strip())
    except Exception:
        pass
    return None


def _dump_tensor(t: torch.Tensor, path: pathlib.Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    arr = t.detach().contiguous().cpu()
    raw = arr.view(torch.uint16).numpy().tobytes() if arr.dtype == torch.bfloat16 else arr.numpy().tobytes()
    path.write_bytes(raw)


def _load_tensor(path: pathlib.Path, shape: Tuple[int, ...], dt: torch.dtype) -> torch.Tensor:
    raw = path.read_bytes()
    if dt == torch.bfloat16:
        return torch.from_numpy(np.frombuffer(raw, dtype=np.uint16).copy()).view(torch.bfloat16).reshape(shape)
    np_dt = {torch.float32: np.float32, torch.float64: np.float64}[dt]
    return torch.from_numpy(np.frombuffer(raw, dtype=np_dt).copy()).reshape(shape)


def _rel_l2_f64(a: torch.Tensor, ref: torch.Tensor) -> Tuple[float, float]:
    af = a.detach().cpu().to(torch.float64).reshape(-1)
    rf = ref.detach().cpu().to(torch.float64).reshape(-1)
    if af.shape != rf.shape:
        raise RuntimeError(f"Shape mismatch: {tuple(af.shape)} vs {tuple(rf.shape)}")
    if not (torch.isfinite(af).all() and torch.isfinite(rf).all()):
        return float("inf"), float("inf")
    diff = af - rf
    dn = float(torch.linalg.vector_norm(diff).item())
    rn = float(torch.linalg.vector_norm(rf).item())
    ma = float(diff.abs().max().item()) if diff.numel() else 0.0
    return dn / max(rn, 1e-12), ma


def _bootstrap_ci_paired(pt_rounds: List[List[float]], aln_rounds: List[List[float]], n_boot: int = 2000) -> Tuple[float, float, float]:
    rng = np.random.default_rng(20261227)
    p_arr = np.asarray(pt_rounds, dtype=np.float64)
    a_arr = np.asarray(aln_rounds, dtype=np.float64)
    n_r, n_t = p_arr.shape
    sp = float(np.median(p_arr.reshape(-1)) / np.median(a_arr.reshape(-1)))
    r_idx = rng.integers(0, n_r, size=(n_boot, n_r))
    t_idx = rng.integers(0, n_t, size=(n_boot, n_r, n_t))
    p_draw = p_arr[r_idx[:, :, None], t_idx].reshape(n_boot, n_r * n_t)
    a_draw = a_arr[r_idx[:, :, None], t_idx].reshape(n_boot, n_r * n_t)
    ratios = np.median(p_draw, axis=1) / np.median(a_draw, axis=1)
    lo, hi = np.percentile(ratios, [2.5, 97.5])
    return float(sp), float(lo), float(hi)


def _classify(sp: float, lo: float, hi: float) -> str:
    if sp >= 1.03 and lo > 1.0:
        return "WIN"
    if sp <= 0.97 or hi < 1.0:
        return "ACTIVE_WIP"
    return "TIE"


def _det_w(shape: Tuple[int, ...], gen: torch.Generator, dt: torch.dtype, scale: float = 0.05,
           requires_grad: bool = False, bias: float = 0.0) -> torch.Tensor:
    vals = (torch.randn(shape, device="cuda", generator=gen) * scale + bias).to(dt)
    return vals.detach().requires_grad_(requires_grad)


def _fused_sdpa_aligned(q: torch.Tensor, k: torch.Tensor, v: torch.Tensor, amask: torch.Tensor, dh: int) -> torch.Tensor:
    out, _lse, _seed, _off = torch.ops.aten._scaled_dot_product_efficient_attention(
        q, k, v, amask, True, 0.0, False, scale=dh ** -0.5
    )
    return out


def compute_b2b_manifest(repo_root: pathlib.Path, bins_dir: pathlib.Path) -> Dict[str, Any]:
    sfiles: Dict[str, str] = {}
    cfiles: Dict[str, str] = {}
    for rel in sorted(CANONICAL_CLOSURE_FILES):
        p = repo_root / rel
        if not p.is_file():
            raise RuntimeError(f"Missing Batch 2B closure file: {p}")
        h = hashlib.sha256(p.read_bytes()).hexdigest()
        cfiles[rel] = h
        if rel in CANONICAL_SOURCE_FILES:
            sfiles[rel] = h
    bfiles: Dict[str, str] = {}
    for bn in sorted(CANONICAL_BINARY_FILES):
        bp = bins_dir / bn
        if not bp.is_file():
            raise RuntimeError(f"Missing staged Batch 2B binary: {bp}")
        bfiles[bn] = hashlib.sha256(bp.read_bytes()).hexdigest()
    hs = hashlib.sha256("".join(f"{k}:{sfiles[k]}\n" for k in sorted(sfiles)).encode()).hexdigest()
    hc = hashlib.sha256("".join(f"{k}:{cfiles[k]}\n" for k in sorted(cfiles)).encode()).hexdigest()
    hb = hashlib.sha256("".join(f"{k}:{bfiles[k]}\n" for k in sorted(bfiles)).encode()).hexdigest()
    return {
        "implementation": (
            "0 non-.aln LOC growth under ext/ml/; composes 3 to 9 Pure-Alien (.aln -> PTX) RecSys modules "
            "with cuBLASLt projection/DCN GEMMs inside one PLAN_CREATE CUDA Graph per cell (all 15 cells "
            "tagged arch_ptx+cublaslt with pure_alien_gpu=false)."
        ),
        "reproduce_build": (
            "make ml-runtime && ./build/alien --lib-dir lib --lib-dir bench/ml/recsys "
            "--lib-dir lib/ml/cuda_recsys_mods --lib-dir lib/ml/cuda_ops_mods --lib-dir lib/ml/cuda_rank_mods "
            "--lib-dir lib/ml/cuda_attn_mods --lib-dir lib/ptx_mods "
            "--file bench/ml/recsys_p1b/bench_p1b_b2b_pipelines_pure_aln.aln --bin <out>"
        ),
        "closure_scope": (
            "15 selected Batch-2B files (12 kernel modules including recsys_a100_fused_ptx.aln plus "
            "pipeline benchmark driver, Python orchestrator/reducer, and sanitizer cert driver); compiled "
            "executables alien-ml-rt, bench_p1b_b2b_pipelines_pure_aln, and cert_p1b_b2b are independently "
            "bound by whole-binary SHA-256 across bins-dir, checkout, raw captures, and Gate M receipts."
        ),
        "source_count": len(sfiles),
        "closure_count": len(cfiles),
        "source_manifest_sha256": hs,
        "closure_manifest_sha256": hc,
        "binary_manifest_sha256": hb,
        "runner_sha256": cfiles["bench/ml/recsys_p1b/bench_p1b_b2b_pipelines_pt.py"],
        "source_files": sfiles,
        "closure_files": cfiles,
        "binary_files": bfiles,
    }


def _verify_manifest(manifest: Dict[str, Any], runner_sha: str, repo_root: Optional[pathlib.Path], bins_dir: pathlib.Path) -> None:
    if not _valid_sha256(runner_sha) or manifest.get("runner_sha256") != runner_sha:
        raise ValueError("Manifest runner_sha256 mismatch")
    sfiles = manifest.get("source_files")
    cfiles = manifest.get("closure_files")
    bfiles = manifest.get("binary_files")
    if (not isinstance(sfiles, dict) or set(sfiles.keys()) != CANONICAL_SOURCE_FILES
            or not isinstance(cfiles, dict) or set(cfiles.keys()) != CANONICAL_CLOSURE_FILES
            or not isinstance(bfiles, dict) or set(bfiles.keys()) != CANONICAL_BINARY_FILES):
        raise ValueError("Manifest canonical file/binary sets mismatch")
    for k, v in sfiles.items():
        if not _valid_sha256(v) or cfiles.get(k) != v:
            raise ValueError(f"Manifest source digest mismatch: {k}")
    for k, v in cfiles.items():
        if not _valid_sha256(v):
            raise ValueError(f"Manifest closure digest invalid: {k}")
    for k, v in bfiles.items():
        if not _valid_sha256(v):
            raise ValueError(f"Manifest binary digest invalid: {k}")
    if cfiles["bench/ml/recsys_p1b/bench_p1b_b2b_pipelines_pt.py"] != runner_sha:
        raise ValueError("Manifest runner closure mismatch")
    hs = hashlib.sha256("".join(f"{k}:{sfiles[k]}\n" for k in sorted(sfiles)).encode()).hexdigest()
    hc = hashlib.sha256("".join(f"{k}:{cfiles[k]}\n" for k in sorted(cfiles)).encode()).hexdigest()
    hb = hashlib.sha256("".join(f"{k}:{bfiles[k]}\n" for k in sorted(bfiles)).encode()).hexdigest()
    if (hs != manifest.get("source_manifest_sha256")
            or hc != manifest.get("closure_manifest_sha256")
            or hb != manifest.get("binary_manifest_sha256")):
        raise ValueError("Manifest aggregate digest mismatch")
    if repo_root is not None and ((repo_root / ".git").exists() or ((repo_root / "lib").is_dir() and (repo_root / "bench").is_dir())):
        for rel, exp in cfiles.items():
            p = repo_root / rel
            if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest() != exp:
                raise ValueError(f"Disk closure mismatch for {rel}")
    for bn, exp in bfiles.items():
        bp = bins_dir / bn
        if not bp.is_file() or hashlib.sha256(bp.read_bytes()).hexdigest() != exp:
            raise ValueError(f"Staged binary mismatch for {bn}")


def _capture_default_stream_cg(fn: Callable[[], Tuple[torch.Tensor, ...]], prewarm: int = 3) -> Tuple[torch.cuda.CUDAGraph, Tuple[torch.Tensor, ...]]:
    torch.cuda.synchronize()
    s = torch.cuda.Stream()
    s.wait_stream(torch.cuda.current_stream())
    with torch.cuda.stream(s):
        for _ in range(prewarm):
            fn()
    torch.cuda.current_stream().wait_stream(s)
    torch.cuda.synchronize()
    g = torch.cuda.CUDAGraph()
    with torch.cuda.graph(g):
        outs = fn()
    torch.cuda.synchronize()
    return g, outs


def _time_cg_default(g: torch.cuda.CUDAGraph, warmup: int, trials: int, reps: int) -> List[float]:
    for _ in range(warmup):
        g.replay()
    torch.cuda.synchronize()
    ev0 = torch.cuda.Event(enable_timing=True)
    ev1 = torch.cuda.Event(enable_timing=True)
    out: List[float] = []
    for _ in range(trials):
        ev0.record()
        for _ in range(reps):
            g.replay()
        ev1.record()
        torch.cuda.synchronize()
        out.append(round(ev0.elapsed_time(ev1) * 1000.0 / reps, 3))
    return out


def _count_graph_breaks(fn: Callable[[], Any]) -> Optional[int]:
    try:
        return int(torch._dynamo.explain(fn)().graph_break_count)
    except Exception:
        return None


def _clone_fn_unique(fn: Callable[..., Any], tag: str) -> Callable[..., Any]:
    c = fn.__code__.replace(co_name=tag)
    return types.FunctionType(c, fn.__globals__, tag, fn.__defaults__, fn.__closure__)


def _build_pt_cases(data_dir: pathlib.Path) -> Tuple[Dict[str, Dict[str, Any]], Dict[str, Dict[str, torch.Tensor]]]:
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch._dynamo.config.cache_size_limit = 512
    torch._dynamo.config.recompile_limit = 512
    torch._dynamo.config.accumulated_cache_size_limit = 1024
    torch._dynamo.config.accumulated_recompile_limit = 1024
    torch._dynamo.config.fail_on_recompile_limit_hit = True

    pending: List[Dict[str, Any]] = []
    cases: Dict[str, Dict[str, Any]] = {}
    pt_refs: Dict[str, Dict[str, torch.Tensor]] = {}

    def _queue_cell(
        suite: str, cell: str, train: bool,
        eager_fn: Callable[[], Tuple[torch.Tensor, ...]],
        compile_target: Callable[[], Tuple[torch.Tensor, ...]],
        ref_snap: Tuple[torch.Tensor, ...],
        copied_bytes: int,
        n_check: int,
        reset_fn: Optional[Callable[[], None]] = None,
        ref_snap_s2: Optional[Tuple[torch.Tensor, ...]] = None,
    ) -> None:
        gb_by_arm: Dict[str, int] = {}
        for ak in ("compile_default_cudagraph", "compile_max-autotune-no-cudagraphs_cudagraph"):
            pfn = _clone_fn_unique(compile_target, f"b2b_probe_{cell}_{ak}")
            if reset_fn is not None:
                reset_fn()
            gb = _count_graph_breaks(pfn)
            if gb is None:
                raise RuntimeError(f"GRAPH BREAK COUNT FAILED [{suite}/{cell}/{ak}]")
            gb_by_arm[ak] = gb
        pending.append({
            "suite": suite, "cell": cell, "train": train,
            "eager_fn": eager_fn, "compile_target": compile_target,
            "ref_snap": ref_snap, "ref_snap_s2": ref_snap_s2,
            "copied_bytes": copied_bytes, "n_check": n_check,
            "gb_by_arm": gb_by_arm, "reset_fn": reset_fn,
        })

    for suite, cell, b_req, l_seq, train in CELLS:
        cdir = data_dir / cell
        cdir.mkdir(parents=True, exist_ok=True)
        n = b_req * l_seq
        d_raw, d_ple, rank, nh, dh, d_attn, nt = 48, 384, 64, 4, 64, 256, 8
        gen = torch.Generator(device="cuda").manual_seed(
            20261220 + (int(hashlib.sha256(cell.encode()).hexdigest()[:8], 16) % 100000)
        )

        x_raw = (torch.rand((n, d_raw), device="cuda", generator=gen) * 0.9 + 0.05).to(DT_BF16)
        col_idx = (torch.arange(d_ple, device="cuda", dtype=torch.int32) % d_raw)
        col_idx_l = col_idx.to(torch.long)
        bin_lo = torch.zeros((d_ple,), device="cuda", dtype=DT_F32)
        bin_iw = torch.ones((d_ple,), device="cuda", dtype=DT_F32)

        # Exact 1-to-1 requires_grad parity with Alien's backward plan:
        #   - DCN weights (u0..b1): differentiated by Alien in ALL 3 suites.
        #   - Q/K/V projection weights (wq, wk, wv): differentiated ONLY in recsys_e2e.
        qkv_grad = train and (suite == "recsys_e2e")
        u0 = _det_w((d_ple, rank), gen, DT_BF16, 0.06, train)
        v0 = _det_w((rank, d_ple), gen, DT_BF16, 0.06, train)
        b0 = _det_w((d_ple,), gen, DT_BF16, 0.05, train, bias=0.02)
        u1 = _det_w((d_ple, rank), gen, DT_BF16, 0.06, train)
        v1 = _det_w((rank, d_ple), gen, DT_BF16, 0.06, train)
        b1 = _det_w((d_ple,), gen, DT_BF16, 0.05, train, bias=0.02)
        wq = _det_w((d_ple, d_attn), gen, DT_BF16, 0.06, qkv_grad)
        wk = _det_w((d_ple, d_attn), gen, DT_BF16, 0.06, qkv_grad)
        wv = _det_w((d_ple, d_attn), gen, DT_BF16, 0.06, qkv_grad)
        for nm, t in [
            ("x_raw", x_raw), ("col_idx", col_idx), ("bin_lo", bin_lo), ("bin_iw", bin_iw),
            ("u0", u0), ("v0", v0), ("b0", b0), ("u1", u1), ("v1", v1), ("b1", b1),
            ("wq", wq), ("wk", wk), ("wv", wv),
        ]:
            _dump_tensor(t, cdir / f"{nm}.bin")

        y = rw = tw = None
        if train:
            y = (torch.rand((n, nt), device="cuda", generator=gen) > 0.65).to(DT_BF16)
            rw = (0.5 + torch.rand((n,), device="cuda", generator=gen)).to(DT_F32)
            tw = (0.5 + torch.rand((nt,), device="cuda", generator=gen)).to(DT_F32)
            _dump_tensor(y, cdir / "y.bin")
            _dump_tensor(rw, cdir / "rw.bin")
            _dump_tensor(tw, cdir / "tw.bin")

        arms: Dict[str, Dict[str, Any]] = {}

        if suite == "recsys_e2e":
            wh = _det_w((d_attn, nt), gen, DT_BF16, 0.08, train)
            _dump_tensor(wh, cdir / "wh.bin")
            bi = torch.arange(b_req, device="cuda")[:, None]
            ki = torch.arange(l_seq, device="cuda")[None, :]
            valid_k = (l_seq // 4) + ((bi * 17) % ((l_seq * 3) // 4 + 1))
            m_raw = (ki < valid_k).to(DT_F32)
            _dump_tensor(m_raw, cdir / "mask.bin")
            lk_pad = ((l_seq + 7) // 8) * 8
            am_buf = torch.empty((b_req, lk_pad), device="cuda", dtype=DT_BF16)
            torch.where(m_raw > 0.0, torch.tensor(0.0, device="cuda", dtype=DT_BF16),
                        torch.tensor(float("-inf"), device="cuda", dtype=DT_BF16), out=am_buf[:, :l_seq])
            amask = am_buf[:, :l_seq].view(b_req, 1, 1, l_seq).expand(b_req, nh, l_seq, l_seq)
            params = (wh, wq, wk, wv, u0, v0, b0, u1, v1, b1)
            out_names = ("logits",) if not train else ("loss", "d_wh", "d_wq", "d_wk", "d_wv", "d_u0", "d_v0", "d_b0", "d_u1", "d_v1", "d_b1")

            def _make_e2e(x_r, ci_l, blo, biw, u0_, v0_, b0_, u1_, v1_, b1_, wq_, wk_, wv_, wh_, am_, y_, rw_, tw_, prms, b_n, l_n, n_n, tr_f):
                def _step():
                    gathered = x_r.index_select(1, ci_l).float()
                    x0 = (((gathered - blo) * biw).clamp(0.0, 1.0) - 0.5).to(DT_BF16)
                    x1 = x0 * ((x0 @ u0_) @ v0_ + b0_) + x0
                    x2 = x0 * ((x1 @ u1_) @ v1_ + b1_) + x1
                    q = (x2 @ wq_).view(b_n, l_n, 4, 64).transpose(1, 2)
                    k = (x2 @ wk_).view(b_n, l_n, 4, 64).transpose(1, 2)
                    v = (x2 @ wv_).view(b_n, l_n, 4, 64).transpose(1, 2)
                    ao = _fused_sdpa_aligned(q, k, v, am_, 64)
                    logits = ao.transpose(1, 2).reshape(n_n, 256) @ wh_
                    if not tr_f:
                        return (logits,)
                    w_loss = (F.binary_cross_entropy_with_logits(logits.float(), y_.float(), reduction="none") * rw_.unsqueeze(1)).sum(dim=0)
                    loss = (tw_ * (w_loss / rw_.sum().clamp(min=1e-12))).sum().reshape(1)
                    grads = torch.autograd.grad((tw_ * w_loss).sum(), prms)
                    return (loss,) + grads
                return _step

            step_fn = _make_e2e(x_raw, col_idx_l, bin_lo, bin_iw, u0, v0, b0, u1, v1, b1, wq, wk, wv, wh, amask, y, rw, tw, params, b_req, l_seq, n, train)
            ctx = torch.enable_grad() if train else torch.no_grad()
            with ctx:
                g_e, outs_e = _capture_default_stream_cg(step_fn)
                with torch.no_grad():
                    for t in outs_e: t.zero_()
                torch.cuda.synchronize(); g_e.replay(); torch.cuda.synchronize()
                ref_snap = tuple(t.detach().cpu().clone() for t in outs_e)
                del g_e, outs_e
            pt_refs[cell] = {nm: t for nm, t in zip(out_names, ref_snap)}
            cbytes = sum(int(t.numel()) * int(t.element_size()) for t in ref_snap)
            _queue_cell(suite, cell, train, step_fn, step_fn, ref_snap, cbytes, len(ref_snap))
            continue

        # Shared sparse embedding + MMoE setup for recsys_fullstack and recsys_fullstack_v2
        t_emb, d_emb, pool, rows_pt = 26, 64, 4, 16384
        tot_rows, nbags = t_emb * rows_pt, n * t_emb
        nnz, d_sparse = nbags * pool, t_emb * d_emb
        ne, h_mm = 6, 256

        emb_w = _det_w((tot_rows, d_emb), gen, DT_BF16, 0.08, train)
        idx_ar = torch.arange(nnz, device="cuda", dtype=torch.int64)
        bag = idx_ar // pool
        tbl = bag % t_emb
        emb_idx = (tbl * rows_pt + ((idx_ar * 131 + 17) % rows_pt)).to(torch.int32)
        emb_off = (torch.arange(nbags + 1, device="cuda", dtype=torch.int32) * pool)
        emb_idx_l = emb_idx.to(torch.long)
        emb_off_l = emb_off[:-1].to(torch.long)
        # w_sp, w_exp, w_gate are NOT differentiated by Alien's fullstack/v2 plans (requires_grad=False).
        w_sp = _det_w((d_sparse, d_ple), gen, DT_BF16, 0.04, False)
        w_exp = _det_w((d_attn, ne * h_mm), gen, DT_BF16, 0.06, False)
        w_gate = _det_w((d_attn, nt * ne), gen, DT_BF16, 0.06, False)
        wh = _det_w((nt * h_mm, nt), gen, DT_BF16, 0.05, train)
        for nm, t in [("emb_w", emb_w), ("emb_idx", emb_idx), ("emb_off", emb_off),
                      ("w_sp", w_sp), ("w_exp", w_exp), ("w_gate", w_gate), ("wh", wh)]:
            _dump_tensor(t, cdir / f"{nm}.bin")

        if suite == "recsys_fullstack":
            bi = torch.arange(b_req, device="cuda")[:, None]
            ki = torch.arange(l_seq, device="cuda")[None, :]
            valid_k = (l_seq // 4) + ((bi * 17) % ((l_seq * 3) // 4 + 1))
            m_raw = (ki < valid_k).to(DT_F32)
            _dump_tensor(m_raw, cdir / "mask.bin")
            lk_pad = ((l_seq + 7) // 8) * 8
            am_buf = torch.empty((b_req, lk_pad), device="cuda", dtype=DT_BF16)
            torch.where(m_raw > 0.0, torch.tensor(0.0, device="cuda", dtype=DT_BF16),
                        torch.tensor(float("-inf"), device="cuda", dtype=DT_BF16), out=am_buf[:, :l_seq])
            amask = am_buf[:, :l_seq].view(b_req, 1, 1, l_seq).expand(b_req, nh, l_seq, l_seq)

            def _make_fs(ew_, ei_, eo_, wsp_, xr_, cil_, blo_, biw_, u0_, v0_, b0_, u1_, v1_, b1_, wq_, wk_, wv_, am_, wex_, wgt_, wh_, y_, rw_, tw_, b_n, l_n, n_n, dsp_n, tr_f):
                def _step():
                    e = F.embedding_bag(ei_, ew_, eo_, mode="sum").view(n_n, dsp_n)
                    ple_v = (((xr_.index_select(1, cil_).float() - blo_) * biw_).clamp(0.0, 1.0) - 0.5).to(DT_BF16)
                    x0 = e @ wsp_ + ple_v
                    x1 = x0 * ((x0 @ u0_) @ v0_ + b0_) + x0
                    x2 = x0 * ((x1 @ u1_) @ v1_ + b1_) + x1
                    q = (x2 @ wq_).view(b_n, l_n, 4, 64).transpose(1, 2)
                    k = (x2 @ wk_).view(b_n, l_n, 4, 64).transpose(1, 2)
                    v = (x2 @ wv_).view(b_n, l_n, 4, 64).transpose(1, 2)
                    ao = _fused_sdpa_aligned(q, k, v, am_, 64).transpose(1, 2).reshape(n_n, 256)
                    exps = (ao @ wex_).view(n_n, 6, 256)
                    gates = F.softmax((ao @ wgt_).view(n_n, 8, 6).float(), dim=-1).to(DT_BF16)
                    logits = torch.bmm(gates, exps).reshape(n_n, 8 * 256) @ wh_
                    if not tr_f:
                        return (logits,)
                    w_loss = (F.binary_cross_entropy_with_logits(logits.float(), y_.float(), reduction="none") * rw_.unsqueeze(1)).sum(dim=0)
                    loss = (tw_ * (w_loss / rw_.sum().clamp(min=1e-12))).sum().reshape(1)
                    grads = torch.autograd.grad((tw_ * w_loss).sum(), (wh_, ew_, u0_, v0_, b0_, u1_, v1_, b1_))
                    return (loss,) + grads
                return _step

            step_fn = _make_fs(emb_w, emb_idx_l, emb_off_l, w_sp, x_raw, col_idx_l, bin_lo, bin_iw,
                               u0, v0, b0, u1, v1, b1, wq, wk, wv, amask, w_exp, w_gate, wh, y, rw, tw,
                               b_req, l_seq, n, d_sparse, train)
            ctx = torch.enable_grad() if train else torch.no_grad()
            with ctx:
                g_e, outs_e = _capture_default_stream_cg(step_fn)
                with torch.no_grad():
                    for t in outs_e: t.zero_()
                torch.cuda.synchronize(); g_e.replay(); torch.cuda.synchronize()
                ref_snap = tuple(t.detach().cpu().clone() for t in outs_e)
                del g_e, outs_e
            if not train:
                pt_refs[cell] = {"logits": ref_snap[0]}
            else:
                fs_names = ("loss", "d_wh", "d_w_emb", "d_u0", "d_v0", "d_b0", "d_u1", "d_v1", "d_b1")
                pt_refs[cell] = {nm: (t.to(DT_F32) if nm == "d_w_emb" else t) for nm, t in zip(fs_names, ref_snap)}
            cbytes = sum(int(t.numel()) * int(t.element_size()) for t in pt_refs[cell].values())
            _queue_cell(suite, cell, train, step_fn, step_fn, ref_snap, cbytes, len(ref_snap))
            continue

        # Suite 3: recsys_fullstack_v2 (synthetic BHLD-reinterpreted BF16 TensorCore HSTU + SwiGLU + in-place AdamW)
        h_ffn = 512
        seq_lens = torch.tensor([(l_seq // 2) + (i % (l_seq // 2 + 1)) for i in range(b_req)], device="cuda", dtype=torch.int32)
        rab = _det_w((l_seq, l_seq), gen, DT_F32, 0.05, False)
        ln_g = _det_w((d_attn,), gen, DT_BF16, 0.15, train, bias=1.0)
        w_gu_init = _det_w((d_attn, 2 * h_ffn), gen, DT_BF16, 0.06, False)
        # w_dn is NOT differentiated by Alien's v2 training plan (requires_grad=False).
        w_dn = _det_w((h_ffn, d_attn), gen, DT_BF16, 0.06, False)
        for nm, t in [("seq_lens", seq_lens), ("rab", rab), ("ln_g", ln_g), ("w_gu", w_gu_init), ("w_dn", w_dn)]:
            _dump_tensor(t, cdir / f"{nm}.bin")

        causal_mask = torch.tril(torch.ones((l_seq, l_seq), device="cuda", dtype=torch.bool))
        pos = torch.arange(l_seq, device="cuda", dtype=torch.int32)
        valid_q = pos.unsqueeze(0) < seq_lens.unsqueeze(1)
        valid_m = (valid_q.unsqueeze(2) & valid_q.unsqueeze(1) & causal_mask.unsqueeze(0)).unsqueeze(1)
        rab_4d = rab.view(1, 1, l_seq, l_seq)
        scale, alpha = 0.125, 1.0 / float(l_seq)

        if not train:
            def _make_v2_serve(ew_, ei_, eo_, wsp_, xr_, cil_, blo_, biw_, u0_, v0_, b0_, u1_, v1_, b1_, wq_, wk_, wv_, vm_, rab4_, lng_, wgu_, wdn_, wex_, wgt_, wh_, b_n, l_n, n_n, dsp_n, sc_f, al_f):
                def _step():
                    e = F.embedding_bag(ei_, ew_, eo_, mode="sum").view(n_n, dsp_n)
                    ple_v = (((xr_.index_select(1, cil_).float() - blo_) * biw_).clamp(0.0, 1.0) - 0.5).to(DT_BF16)
                    x0 = e @ wsp_ + ple_v
                    x1 = x0 * ((x0 @ u0_) @ v0_ + b0_) + x0
                    x2 = x0 * ((x1 @ u1_) @ v1_ + b1_) + x1
                    q = (x2 @ wq_).view(b_n, 4, l_n, 64)
                    k = (x2 @ wk_).view(b_n, 4, l_n, 64)
                    v = (x2 @ wv_).view(b_n, 4, l_n, 64)
                    # Unweakened BF16 TensorCore Q@K^T!
                    sc = torch.matmul(q, k.transpose(-2, -1)).float() * sc_f + rab4_
                    att = torch.where(vm_, F.silu(sc) * al_f, torch.zeros_like(sc))
                    ho = torch.matmul(att.to(DT_BF16), v).reshape(n_n, 256)
                    xf = (ho + q.reshape(n_n, 256)).float()
                    r = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + 1e-5)
                    ln = F.silu((xf * r) * lng_.float()).to(DT_BF16)
                    gu = ln @ wgu_
                    g_part, u_part = gu.chunk(2, dim=-1)
                    ffn = (F.silu(g_part.float()) * u_part.float()).to(DT_BF16) @ wdn_
                    exps = (ffn @ wex_).view(n_n, 6, 256)
                    gates = F.softmax((ffn @ wgt_).view(n_n, 8, 6).float(), dim=-1).to(DT_BF16)
                    return (torch.bmm(gates, exps).reshape(n_n, 8 * 256) @ wh_,)
                return _step

            step_fn = _make_v2_serve(emb_w, emb_idx_l, emb_off_l, w_sp, x_raw, col_idx_l, bin_lo, bin_iw,
                                     u0, v0, b0, u1, v1, b1, wq, wk, wv, valid_m, rab_4d, ln_g, w_gu_init, w_dn,
                                     w_exp, w_gate, wh, b_req, l_seq, n, d_sparse, scale, alpha)
            with torch.no_grad():
                g_e, outs_e = _capture_default_stream_cg(step_fn)
                outs_e[0].zero_()
                torch.cuda.synchronize(); g_e.replay(); torch.cuda.synchronize()
                ref_snap = (outs_e[0].detach().cpu().clone(),)
                del g_e, outs_e
            pt_refs[cell] = {"logits": ref_snap[0]}
            cbytes = int(ref_snap[0].numel()) * int(ref_snap[0].element_size())
            _queue_cell(suite, cell, False, step_fn, step_fn, ref_snap, cbytes, 1)
            continue

        # Train v2: dump initial AdamW state + use identical in-place state-advancing policy on BOTH Alien and PyTorch!
        p_m_init = w_gu_init.detach().float().clone()
        m_m_init = torch.zeros_like(p_m_init)
        v_m_init = torch.full_like(p_m_init, 0.001)
        ctrl_t = torch.tensor([1e-3, 0.9, 0.999, 1e-8, 0.01, 1.0, 1.0, 1.0], device="cuda", dtype=DT_F32)
        state_t = torch.tensor([0.0, 1.0, 1.0], device="cuda", dtype=torch.float64)
        for nm, t in [("p_m", p_m_init), ("m_m", m_m_init), ("v_m", v_m_init), ("ctrl", ctrl_t), ("state", state_t)]:
            _dump_tensor(t, cdir / f"{nm}.bin")

        # Mutable resident GPU buffers matching Alien's in-place AdamW handles (reset to exact t=0 before every parity check)
        wgu_buf = w_gu_init.clone().detach().requires_grad_(True)
        pm_buf = p_m_init.clone()
        mm_buf = m_m_init.clone()
        vm_buf = v_m_init.clone()
        step_buf = torch.zeros((1,), device="cuda", dtype=torch.float64)
        c_one_f32 = torch.tensor(1.0, device="cuda", dtype=DT_F32)
        c_zero_f32 = torch.tensor(0.0, device="cuda", dtype=DT_F32)
        c_wd_f32 = torch.tensor(1.0 - 1e-5, device="cuda", dtype=DT_F32)

        def _make_reset_v2(wgu_b, pm_b, mm_b, vm_b, st_b, wgu0, pm0, mm0, vm0):
            def _reset() -> None:
                with torch.no_grad():
                    wgu_b.copy_(wgu0)
                    pm_b.copy_(pm0)
                    mm_b.copy_(mm0)
                    vm_b.copy_(vm0)
                    st_b.zero_()
            return _reset

        reset_v2 = _make_reset_v2(wgu_buf, pm_buf, mm_buf, vm_buf, step_buf, w_gu_init, p_m_init, m_m_init, v_m_init)

        def _make_v2_train_func(ew_, ei_, eo_, wsp_, xr_, cil_, blo_, biw_, u0_, v0_, b0_, u1_, v1_, b1_, wq_, wk_, wv_, vm_, rab4_, lng_, wdn_, wex_, wgt_, wh_, y_, rw_, tw_, b_n, l_n, n_n, dsp_n, sc_f, al_f, c_one_, c_zero_, c_wd_):
            def _fwd_bwd_opt(wgu_t, pm_t, mm_t, vm_t, step_t):
                e = F.embedding_bag(ei_, ew_, eo_, mode="sum").view(n_n, dsp_n)
                ple_v = (((xr_.index_select(1, cil_).float() - blo_) * biw_).clamp(0.0, 1.0) - 0.5).to(DT_BF16)
                x0 = e @ wsp_ + ple_v
                x1 = x0 * ((x0 @ u0_) @ v0_ + b0_) + x0
                x2 = x0 * ((x1 @ u1_) @ v1_ + b1_) + x1
                q = (x2 @ wq_).view(b_n, 4, l_n, 64)
                k = (x2 @ wk_).view(b_n, 4, l_n, 64)
                v = (x2 @ wv_).view(b_n, 4, l_n, 64)
                sc = torch.matmul(q, k.transpose(-2, -1)).float() * sc_f + rab4_
                att = torch.where(vm_, F.silu(sc) * al_f, torch.zeros_like(sc))
                ho = torch.matmul(att.to(DT_BF16), v).reshape(n_n, 256)
                xf = (ho + q.reshape(n_n, 256)).float()
                r = torch.rsqrt((xf * xf).mean(dim=-1, keepdim=True) + 1e-5)
                ln = F.silu((xf * r) * lng_.float()).to(DT_BF16)
                gu = ln @ wgu_t
                g_part, u_part = gu.chunk(2, dim=-1)
                ffn = (F.silu(g_part.float()) * u_part.float()).to(DT_BF16) @ wdn_
                exps = (ffn @ wex_).view(n_n, 6, 256)
                gates = F.softmax((ffn @ wgt_).view(n_n, 8, 6).float(), dim=-1).to(DT_BF16)
                logits = torch.bmm(gates, exps).reshape(n_n, 8 * 256) @ wh_
                w_loss = (F.binary_cross_entropy_with_logits(logits.float(), y_.float(), reduction="none") * rw_.unsqueeze(1)).sum(dim=0)
                loss = (tw_ * (w_loss / rw_.sum().clamp(min=1e-12))).sum().reshape(1)
                d_wh, d_w_emb, d_wgu, d_u0, d_v0, d_b0, d_u1, d_v1, d_b1, d_ln_g = torch.autograd.grad(
                    (tw_ * w_loss).sum(),
                    (wh_, ew_, wgu_t, u0_, v0_, b0_, u1_, v1_, b1_, lng_),
                )
                with torch.no_grad():
                    gf = d_wgu.float()
                    gn = torch.linalg.vector_norm(gf)
                    clip_scale = torch.clamp(1.0 / gn.clamp(min=1e-12), max=1.0)
                    g_clip = gf * clip_scale
                    t_nxt = step_t + 1.0
                    bc1 = (1.0 - (0.9 ** t_nxt)).clamp(min=1e-12)
                    bc2 = (1.0 - (0.999 ** t_nxt)).clamp(min=1e-12)
                    lr_bc1 = (1e-3 / bc1).float().reshape(())
                    inv_sbc2 = (1.0 / bc2.sqrt()).float().reshape(())
                    m_nxt = mm_t * 0.9 + g_clip * 0.1
                    v_nxt = vm_t * 0.999 + g_clip * g_clip * 0.001
                    p_nxt = pm_t * c_wd_ - lr_bc1 * (m_nxt / (v_nxt.sqrt() * inv_sbc2 + 1e-8))
                    wgu_nxt = p_nxt.to(DT_BF16)
                    step_ctx = torch.stack((clip_scale, lr_bc1, inv_sbc2, c_wd_, gn, c_zero_, c_one_, c_zero_))
                    wgu_t.copy_(wgu_nxt)
                    pm_t.copy_(p_nxt)
                    mm_t.copy_(m_nxt)
                    vm_t.copy_(v_nxt)
                    step_t.copy_(t_nxt)
                return (
                    loss.reshape(1), d_wh, d_w_emb, d_wgu, step_ctx,
                    d_u0, d_v0, d_b0, d_u1, d_v1, d_b1, d_ln_g,
                    wgu_t.detach(), pm_t, mm_t, vm_t, step_t,
                )
            return _fwd_bwd_opt

        core_v2_tr = _make_v2_train_func(
            emb_w, emb_idx_l, emb_off_l, w_sp, x_raw, col_idx_l, bin_lo, bin_iw,
            u0, v0, b0, u1, v1, b1, wq, wk, wv, valid_m, rab_4d, ln_g, w_dn, w_exp, w_gate, wh, y, rw, tw,
            b_req, l_seq, n, d_sparse, scale, alpha, c_one_f32, c_zero_f32, c_wd_f32,
        )

        def _make_bound(fn_core, wgu_b, pm_b, mm_b, vm_b, st_b):
            def _call():
                return fn_core(wgu_b, pm_b, mm_b, vm_b, st_b)
            return _call

        eager_v2_fn = _make_bound(core_v2_tr, wgu_buf, pm_buf, mm_buf, vm_buf, step_buf)
        with torch.enable_grad():
            reset_v2()
            g_e, outs_e = _capture_default_stream_cg(eager_v2_fn)
            with torch.no_grad():
                for t in outs_e[:12]: t.zero_()
            reset_v2()
            torch.cuda.synchronize(); g_e.replay(); torch.cuda.synchronize()
            if float(outs_e[16].item()) != 1.0:
                raise RuntimeError(f"{cell} eager ref step-1 expected step=1.0, got {outs_e[16].item()}")
            ref_snap = tuple(t.detach().cpu().clone() for t in outs_e)
            # Second replay without reset verifies multi-step AdamW state progression (t=1 -> t=2).
            g_e.replay(); torch.cuda.synchronize()
            if float(outs_e[16].item()) != 2.0:
                raise RuntimeError(f"{cell} eager ref step-2 expected step=2.0, got {outs_e[16].item()}")
            ref_snap_s2 = tuple(t.detach().cpu().clone() for t in outs_e)
            del g_e, outs_e

        v2_out_names = (
            "loss", "d_wh", "d_w_emb", "d_wgu", "step_ctx",
            "d_u0", "d_v0", "d_b0", "d_u1", "d_v1", "d_b1", "d_ln_g",
            "w_gu_updated", "p_m_updated", "m_m_updated", "v_m_updated",
        )
        pt_refs[cell] = {nm: (t.to(DT_F32) if nm == "d_w_emb" else t) for nm, t in zip(v2_out_names, ref_snap[:16])}
        pt_refs[cell]["state_s1"] = ref_snap[16]
        pt_refs[cell]["step_ctx_s2"] = ref_snap_s2[4]
        pt_refs[cell]["w_gu_updated_s2"] = ref_snap_s2[12]
        pt_refs[cell]["p_m_updated_s2"] = ref_snap_s2[13]
        pt_refs[cell]["m_m_updated_s2"] = ref_snap_s2[14]
        pt_refs[cell]["v_m_updated_s2"] = ref_snap_s2[15]
        pt_refs[cell]["state_s2"] = ref_snap_s2[16]
        # Alien plan outputs on v2_train are the first 12 tensors (loss..d_ln_g, with step_ctx = 8*f32 = 32 B)
        cbytes = sum(int(pt_refs[cell][nm].numel()) * int(pt_refs[cell][nm].element_size()) for nm in v2_out_names[:12])
        _queue_cell(suite, cell, True, eager_v2_fn, eager_v2_fn, ref_snap, cbytes, len(ref_snap), reset_fn=reset_v2, ref_snap_s2=ref_snap_s2)

    # Phase 2: single clean Dynamo reset after all explain() probes, then compile every (cell, arm) with a unique PyCodeObject
    # and audit explicit matrix products before Inductor fusion on the ACTUAL timed FX graphs via post_grad_custom_pre_pass.
    # (Note: Alien's recsys_e2e training plan computes one extra DCN product relative to PyTorch, which counts against Alien.)
    import torch._inductor.config as _icfg
    torch._dynamo.reset()
    for item in pending:
        suite, cell, train = item["suite"], item["cell"], item["train"]
        ref_snap, ref_snap_s2, n_chk, reset_fn = item["ref_snap"], item["ref_snap_s2"], item["n_check"], item["reset_fn"]
        ctx = torch.enable_grad() if train else torch.no_grad()
        arms_c: Dict[str, Dict[str, Any]] = {
            "eager_cudagraph": {"status": "ok", "fn": item["eager_fn"], "train": train, "graph_breaks": 0, "replay_rel_l2": 0.0, "replay_max_abs": 0.0}
        }
        for ak, mode in (("compile_default_cudagraph", "default"), ("compile_max-autotune-no-cudagraphs_cudagraph", "max-autotune-no-cudagraphs")):
            utarget = _clone_fn_unique(item["compile_target"], f"b2b_{cell}_{ak}")
            cfn = torch.compile(utarget, mode=mode)
            arm_gemms: List[str] = []
            prev_pass = _icfg.post_grad_custom_pre_pass

            def _record_timed_gemms(graph: torch.fx.Graph) -> None:
                if prev_pass is not None:
                    prev_pass(graph)
                for nd in graph.nodes:
                    if nd.op == "call_function" and nd.target in (
                        torch.ops.aten.mm.default, torch.ops.aten.addmm.default, torch.ops.aten.bmm.default,
                    ):
                        args_t = nd.args[1:3] if nd.target == torch.ops.aten.addmm.default else nd.args[0:2]
                        shs = []
                        for a in args_t:
                            val = a.meta.get("val") if hasattr(a, "meta") else None
                            shs.append("x".join(str(int(d)) for d in val.shape) if val is not None else "?")
                        kind = "bmm" if nd.target == torch.ops.aten.bmm.default else "mm"
                        arm_gemms.append(f"{kind}({shs[0]},{shs[1]})")

            with ctx:
                if reset_fn is not None:
                    reset_fn()
                if train:
                    _icfg.post_grad_custom_pre_pass = _record_timed_gemms
                try:
                    g_c, outs_c = _capture_default_stream_cg(cfn)
                finally:
                    if train:
                        _icfg.post_grad_custom_pre_pass = prev_pass
                if train:
                    obs_sorted = tuple(sorted(arm_gemms))
                    exp_sorted = CANONICAL_TIMED_GEMMS[cell]
                    if obs_sorted != exp_sorted:
                        raise RuntimeError(
                            f"TIMED GEMM AUDIT FAIL [{suite}/{cell}/{ak}]: "
                            f"observed ({len(obs_sorted)}) != expected ({len(exp_sorted)}); "
                            f"obs={list(obs_sorted)} exp={list(exp_sorted)}"
                        )
                    print(f"  [TIMED_GEMM_AUDIT_PASS:{suite}/{cell}/{ak}] gemm_count={len(obs_sorted)} gemms={','.join(obs_sorted)}", flush=True)
                with torch.no_grad():
                    n_zero = 12 if reset_fn is not None else len(outs_c)
                    for t in outs_c[:n_zero]: t.zero_()
                if reset_fn is not None:
                    reset_fn()
                torch.cuda.synchronize(); g_c.replay(); torch.cuda.synchronize()
                if ref_snap_s2 is not None and float(outs_c[16].item()) != 1.0:
                    raise RuntimeError(f"COMPILED STEP-1 COUNTER FAIL [{suite}/{cell}/{ak}]: got {outs_c[16].item()}")
                snap_c = tuple(t.detach().cpu().clone() for t in outs_c)
                snap_c_s2: Optional[Tuple[torch.Tensor, ...]] = None
                if ref_snap_s2 is not None:
                    g_c.replay(); torch.cuda.synchronize()
                    if float(outs_c[16].item()) != 2.0:
                        raise RuntimeError(f"COMPILED STEP-2 COUNTER FAIL [{suite}/{cell}/{ak}]: got {outs_c[16].item()}")
                    snap_c_s2 = tuple(t.detach().cpu().clone() for t in outs_c)
                del g_c, outs_c
            mrl = mma = 0.0
            for g_t, r_t in zip(snap_c[:n_chk], ref_snap[:n_chk]):
                rl, ma = _rel_l2_f64(g_t, r_t)
                mrl = max(mrl, rl); mma = max(mma, ma)
            if snap_c_s2 is not None and ref_snap_s2 is not None:
                for g_t, r_t in zip(snap_c_s2[:n_chk], ref_snap_s2[:n_chk]):
                    rl, ma = _rel_l2_f64(g_t, r_t)
                    mrl = max(mrl, rl); mma = max(mma, ma)
            if not math.isfinite(mrl) or mrl > 0.03 or not math.isfinite(mma) or mma > 2.0:
                raise RuntimeError(f"COMPILED REPLAY PARITY FAIL [{suite}/{cell}/{ak}]: rel_l2={mrl:.6f} max_abs={mma:.6f}")
            arms_c[ak] = {"status": "ok", "fn": cfn, "train": train, "graph_breaks": item["gb_by_arm"][ak], "replay_rel_l2": round(mrl, 6), "replay_max_abs": round(mma, 6)}
        cases[cell] = {
            "suite": suite, "arms": arms_c, "ref_snap": ref_snap, "ref_snap_s2": ref_snap_s2,
            "n_check": n_chk, "copied_bytes": item["copied_bytes"], "reset_fn": reset_fn,
        }

    return cases, pt_refs


def verify_parity(cell: str, cdir: pathlib.Path, refs: Dict[str, torch.Tensor]) -> Dict[str, float]:
    dumped = sorted(p.name[len("alien_"):-len(".bin")] for p in cdir.glob("alien_*.bin"))
    expected = sorted(refs.keys())
    if dumped != expected:
        raise RuntimeError(f"{cell}: dumped outputs {dumped} != expected {expected}")
    res: Dict[str, float] = {}
    for nm, ref in refs.items():
        if nm in ("state_s1", "state_s2"):
            aln_st = _load_tensor(cdir / f"alien_{nm}.bin", (3,), torch.float64)
            exp_t = 1.0 if nm == "state_s1" else 2.0
            got_aln = float(aln_st[0].item())
            got_pt = float(ref.reshape(-1)[0].item())
            if got_aln != exp_t or got_pt != exp_t:
                raise RuntimeError(f"{cell} step counter FAIL on {nm}: alien={got_aln} pt={got_pt} expected={exp_t}")
            res[nm] = 0.0
            continue
        aln = _load_tensor(cdir / f"alien_{nm}.bin", tuple(ref.shape), ref.dtype)
        rel, ma = _rel_l2_f64(aln, ref)
        tol = 0.005 if ref.dtype == torch.float32 else 0.03
        if nm in ("d_w_emb", "d_ln_g"):
            tol = 0.03
        elif nm in ("m_m_updated", "v_m_updated", "step_ctx", "m_m_updated_s2", "v_m_updated_s2", "step_ctx_s2"):
            tol = 0.015
        if not math.isfinite(rel) or rel > tol:
            raise RuntimeError(f"{cell} parity FAIL on {nm}: rel_l2={rel:.6f} > tol={tol} (max_abs={ma:.6f})")
        res[nm] = round(rel, 6)
    if "p_m_updated" in refs:
        p0 = _load_tensor(cdir / "p_m.bin", tuple(refs["p_m_updated"].shape), torch.float32)
        aln_p1 = _load_tensor(cdir / "alien_p_m_updated.bin", tuple(refs["p_m_updated"].shape), torch.float32)
        d_ref = refs["p_m_updated"].detach().cpu().float() - p0.float()
        d_aln = aln_p1.float() - p0.float()
        if not (float(torch.linalg.vector_norm(d_ref.double()).item()) > 0.0):
            raise RuntimeError(f"{cell}: zero step-1 AdamW delta norm")
        d_rel, d_ma = _rel_l2_f64(d_aln, d_ref)
        if not math.isfinite(d_rel) or d_rel > 0.015:
            raise RuntimeError(f"{cell} parity FAIL on delta_p_m: rel_l2={d_rel:.6f} > 0.015 (max_abs={d_ma:.6f})")
        res["delta_p_m"] = round(d_rel, 6)
        # Step-2 incremental parameter & second-moment deltas prove non-trivial multi-step AdamW updates.
        aln_p2 = _load_tensor(cdir / "alien_p_m_updated_s2.bin", tuple(refs["p_m_updated_s2"].shape), torch.float32)
        d2_ref = refs["p_m_updated_s2"].detach().cpu().float() - refs["p_m_updated"].detach().cpu().float()
        d2_aln = aln_p2.float() - aln_p1.float()
        if not (float(torch.linalg.vector_norm(d2_ref.double()).item()) > 0.0):
            raise RuntimeError(f"{cell}: zero step-2 AdamW delta_p_m norm")
        d2_rel, d2_ma = _rel_l2_f64(d2_aln, d2_ref)
        if not math.isfinite(d2_rel) or d2_rel > 0.015:
            raise RuntimeError(f"{cell} parity FAIL on delta_p_m_s2: rel_l2={d2_rel:.6f} > 0.015 (max_abs={d2_ma:.6f})")
        res["delta_p_m_s2"] = round(d2_rel, 6)

        aln_v1 = _load_tensor(cdir / "alien_v_m_updated.bin", tuple(refs["v_m_updated"].shape), torch.float32)
        v0 = _load_tensor(cdir / "v_m.bin", tuple(refs["v_m_updated"].shape), torch.float32)
        dv1_ref = refs["v_m_updated"].detach().cpu().float() - v0.float()
        dv1_aln = aln_v1.float() - v0.float()
        if not (float(torch.linalg.vector_norm(dv1_ref.double()).item()) > 0.0):
            raise RuntimeError(f"{cell}: zero step-1 AdamW delta_v_m norm")
        dv1_rel, dv1_ma = _rel_l2_f64(dv1_aln, dv1_ref)
        if not math.isfinite(dv1_rel) or dv1_rel > 0.015:
            raise RuntimeError(f"{cell} parity FAIL on delta_v_m: rel_l2={dv1_rel:.6f} > 0.015 (max_abs={dv1_ma:.6f})")
        res["delta_v_m"] = round(dv1_rel, 6)

        aln_v2 = _load_tensor(cdir / "alien_v_m_updated_s2.bin", tuple(refs["v_m_updated_s2"].shape), torch.float32)
        dv2_ref = refs["v_m_updated_s2"].detach().cpu().float() - refs["v_m_updated"].detach().cpu().float()
        dv2_aln = aln_v2.float() - aln_v1.float()
        if not (float(torch.linalg.vector_norm(dv2_ref.double()).item()) > 0.0):
            raise RuntimeError(f"{cell}: zero step-2 AdamW delta_v_m norm")
        dv2_rel, dv2_ma = _rel_l2_f64(dv2_aln, dv2_ref)
        if not math.isfinite(dv2_rel) or dv2_rel > 0.015:
            raise RuntimeError(f"{cell} parity FAIL on delta_v_m_s2: rel_l2={dv2_rel:.6f} > 0.015 (max_abs={dv2_ma:.6f})")
        res["delta_v_m_s2"] = round(dv2_rel, 6)
    return res


def _shim_env(rt_bin: str, shim_dir: pathlib.Path) -> Dict[str, str]:
    shim_dir.mkdir(parents=True, exist_ok=True)
    wanted = ("libcuda.so", "libcublasLt.so", "libcublas.so", "libnvidia-ptxjitcompiler.so")
    search_dirs: List[str] = []
    try:
        for line in pathlib.Path("/proc/self/maps").read_text().splitlines():
            tok = line.split()[-1]
            if tok.startswith("/") and any(w in tok for w in wanted):
                d = str(pathlib.Path(tok).parent)
                if d not in search_dirs:
                    search_dirs.append(d)
    except Exception:
        pass
    for fallback in ("/usr/local/cuda/lib64", "/usr/local/nvidia/lib64", "/usr/lib64/nvidia", "/usr/lib64"):
        if os.path.isdir(fallback) and fallback not in search_dirs:
            search_dirs.append(fallback)
    for d in os.environ.get("LD_LIBRARY_PATH", "").split(":"):
        if d and os.path.isdir(d) and d not in search_dirs:
            search_dirs.append(d)
    for d in search_dirs:
        for fn in os.listdir(d):
            if any(fn.startswith(w) for w in wanted):
                dst = shim_dir / fn
                if not dst.exists():
                    try:
                        os.symlink(os.path.join(d, fn), dst)
                    except OSError:
                        pass
    env = dict(os.environ)
    env["ALIEN_ML_RT_BIN"] = rt_bin
    env["ALIEN_ML_PLAN_CG_PATCH"] = "0"
    env["ALIEN_ML_LT_TUNE_MIN_HITS"] = "1"
    env["LD_LIBRARY_PATH"] = f"{shim_dir}:{env.get('LD_LIBRARY_PATH', '')}"
    return env


def run_full_suite(bins_dir: pathlib.Path, out_path: Optional[pathlib.Path], warmup: int = 20, reps: int = 20) -> Dict[str, Any]:
    rt_bin = str((bins_dir / "alien-ml-rt").resolve())
    bench_bin = str((bins_dir / "bench_p1b_b2b_pipelines_pure_aln").resolve())
    mpath = bins_dir / "b2b_pipelines_manifest.json"
    if not mpath.is_file():
        raise RuntimeError(f"Missing manifest: {mpath}")
    manifest = json.loads(mpath.read_text(encoding="utf-8"))
    runner_sha = hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()
    cand_root = pathlib.Path(__file__).resolve().parents[3] if len(pathlib.Path(__file__).resolve().parents) >= 4 else None
    _verify_manifest(manifest, runner_sha, cand_root, bins_dir)

    expected_cells = [c[1] for c in CELLS]
    pt_round_trials: Dict[str, Dict[str, List[List[float]]]] = {c: {ak: [] for ak in PT_ARMS_REQ} for c in expected_cells}
    aln_round_trials: Dict[str, List[List[float]]] = {c: [] for c in expected_cells}
    aln_meta: Dict[str, Dict[str, Any]] = {}

    with tempfile.TemporaryDirectory(prefix="p1b_b2b_pipe_") as td:
        tdir = pathlib.Path(td)
        data_dir = tdir / "data"
        ind_cache = tdir / "inductor_cache"
        tri_cache = tdir / "triton_cache"
        ind_cache.mkdir(parents=True, exist_ok=True)
        tri_cache.mkdir(parents=True, exist_ok=True)
        os.environ["TORCHINDUCTOR_CACHE_DIR"] = str(ind_cache)
        os.environ["TRITON_CACHE_DIR"] = str(tri_cache)
        from torch._inductor.runtime import cache_dir_utils as _cdu
        active_ind_cache = pathlib.Path(_cdu.cache_dir())
        if active_ind_cache.resolve() != ind_cache.resolve() or any(active_ind_cache.iterdir()) or any(tri_cache.iterdir()):
            raise RuntimeError(f"Fresh compiler cache initialization failed: active={active_ind_cache} expected={ind_cache}")
        print(
            f"=== Fresh compiler caches initialized (inductor_cache={ind_cache}, inductor_empty=True, "
            f"triton_cache={tri_cache}, triton_empty=True) ===",
            flush=True,
        )
        env = _shim_env(rt_bin, tdir / "shim")
        cases, pt_refs = _build_pt_cases(data_dir)
        dynamo_frames_baseline = dict(torch._dynamo.utils.counters["frames"])
        parity_worst: Dict[str, Dict[str, float]] = {}

        # GPU clock pre-stabilization warmup before round 0 (500 iters locks A100 at 1410 MHz)
        wa = torch.full((4096, 4096), 0.01, device="cuda", dtype=torch.bfloat16)
        wb = torch.full((4096, 4096), 0.01, device="cuda", dtype=torch.bfloat16)
        for _ in range(500):
            _ = wa @ wb
        torch.cuda.synchronize()
        del wa, wb
        pre_clk = _gpu_sm_clock_mhz()
        round_start_clks: List[Optional[int]] = []
        round_end_clks: List[Optional[int]] = []
        print(f"=== GPU pre-stabilization complete (sm_clock_mhz={pre_clk}) ===", flush=True)

        def _run_pt_round(r_idx: int) -> None:
            # Symmetric 500-iter GPU boost-clock pre-stabilization (matches Alien side of every ABBA round).
            sa = torch.full((4096, 4096), 0.01, device="cuda", dtype=DT_BF16)
            sb = torch.full((4096, 4096), 0.01, device="cuda", dtype=DT_BF16)
            for _ in range(500):
                _ = sa @ sb
            torch.cuda.synchronize()
            del sa, sb
            for c in expected_cells:
                cinfo = cases[c]
                ref_snap = cinfo["ref_snap"]
                ref_snap_s2 = cinfo["ref_snap_s2"]
                n_chk = cinfo["n_check"]
                reset_fn = cinfo["reset_fn"]
                for ak in PT_ARMS_REQ:
                    arm = cinfo["arms"][ak]
                    ctx = torch.enable_grad() if arm["train"] else torch.no_grad()
                    with ctx:
                        if reset_fn is not None:
                            reset_fn()
                        g_r, outs_r = _capture_default_stream_cg(arm["fn"], prewarm=2)
                        if len(outs_r) < n_chk or len(ref_snap) < n_chk:
                            raise RuntimeError(f"ROUND-{r_idx} output count mismatch [{c}/{ak}]")
                        with torch.no_grad():
                            n_zero = 12 if reset_fn is not None else len(outs_r)
                            for t in outs_r[:n_zero]: t.zero_()
                        if reset_fn is not None:
                            reset_fn()
                        torch.cuda.synchronize(); g_r.replay(); torch.cuda.synchronize()
                        if ref_snap_s2 is not None and float(outs_r[16].item()) != 1.0:
                            raise RuntimeError(f"ROUND-{r_idx} STEP-1 COUNTER FAIL [{c}/{ak}]: got {outs_r[16].item()}")
                        mrl = mma = 0.0
                        for g_t, r_t in zip(outs_r[:n_chk], ref_snap[:n_chk]):
                            rl, ma = _rel_l2_f64(g_t, r_t)
                            mrl = max(mrl, rl); mma = max(mma, ma)
                        if ref_snap_s2 is not None:
                            g_r.replay(); torch.cuda.synchronize()
                            if float(outs_r[16].item()) != 2.0:
                                raise RuntimeError(f"ROUND-{r_idx} STEP-2 COUNTER FAIL [{c}/{ak}]: got {outs_r[16].item()}")
                            for g_t, r_t in zip(outs_r[:n_chk], ref_snap_s2[:n_chk]):
                                rl, ma = _rel_l2_f64(g_t, r_t)
                                mrl = max(mrl, rl); mma = max(mma, ma)
                        if not math.isfinite(mrl) or mrl > 0.03 or not math.isfinite(mma) or mma > 2.0:
                            raise RuntimeError(f"ROUND-{r_idx} TIMED-GRAPH PARITY FAIL [{c}/{ak}]: rel_l2={mrl:.6f} max_abs={mma:.6f}")
                        arm["replay_rel_l2"] = round(max(float(arm["replay_rel_l2"]), mrl), 6)
                        arm["replay_max_abs"] = round(max(float(arm["replay_max_abs"]), mma), 6)
                        # Advance state identically to Alien across warmup + 5*reps replays!
                        if reset_fn is not None:
                            reset_fn()
                        t_vals = _time_cg_default(g_r, warmup, 5, reps)
                        del g_r, outs_r
                    pt_round_trials[c][ak].append(t_vals)
            cur_frames = dict(torch._dynamo.utils.counters["frames"])
            if cur_frames != dynamo_frames_baseline:
                raise RuntimeError(f"UNEXPECTED DYNAMO RECOMPILE IN TIMED ROUND {r_idx}: {dynamo_frames_baseline} -> {cur_frames}")

        def _run_aln_round(r_idx: int) -> None:
            for c in expected_cells:
                cdir = data_dir / c
                if cdir.is_dir():
                    for old_f in cdir.glob("alien_*.bin"):
                        old_f.unlink()
            out_j = tdir / f"alien_r{r_idx}.json"
            cmd = [bench_bin, "--data", str(data_dir), "--out", str(out_j),
                   "--warmup", str(warmup), "--trials", "5", "--reps", str(reps),
                   "--dump", "1"]
            proc = subprocess.run(cmd, env=env, capture_output=True, text=True)
            if r_idx == 0:
                print(proc.stdout, flush=True)
            if proc.returncode != 0:
                raise RuntimeError(f"Alien B2B round {r_idx} failed rc={proc.returncode}:\n{proc.stdout}\n{proc.stderr}")
            doc = json.loads(out_j.read_text(encoding="utf-8"))
            if doc.get("active_handles") != 0:
                raise RuntimeError(f"Alien B2B leaked GPU handles: {doc.get('active_handles')}")
            rows = doc.get("rows") or []
            if [r["cell"] for r in rows] != expected_cells:
                raise RuntimeError(f"Alien B2B cell list mismatch on round {r_idx}")
            for r in rows:
                cid = r["cell"]
                if r.get("cgraph") != 1 or r.get("cg_patch") != 0 or r.get("plan_info_checked") is not True:
                    raise RuntimeError(f"Alien B2B {cid} violated cgraph=1 cg_patch=0")
                samps = [round(float(x), 3) for x in r["samples_us"]]
                if len(samps) != 5 or not all(math.isfinite(x) and x >= 1.0 for x in samps):
                    raise RuntimeError(f"Alien B2B {cid} invalid samples")
                aln_round_trials[cid].append(samps)
                if cid not in aln_meta:
                    aln_meta[cid] = {"suite": r["suite"], "arch": r["arch"], "kernel_backend": r["kernel_backend"], "reps": int(r["reps"])}
            for c in expected_cells:
                pmap = verify_parity(c, data_dir / c, pt_refs[c])
                if c not in parity_worst:
                    parity_worst[c] = dict(pmap)
                else:
                    for k, v in pmap.items():
                        parity_worst[c][k] = round(max(parity_worst[c][k], v), 6)

        tot_parity_checks = sum(len(CANONICAL_OUTPUT_NAMES[c]) for c in expected_cells)
        for r_idx, order in enumerate(ROUND_ORDER):
            s_clk = _gpu_sm_clock_mhz()
            round_start_clks.append(s_clk)
            print(f"=== B2B Interleaved Round {r_idx + 1}/6 ({order}, sm_clock_mhz={s_clk}) ===", flush=True)
            if order == "PT->ALN":
                _run_pt_round(r_idx)
                _run_aln_round(r_idx)
            else:
                _run_aln_round(r_idx)
                _run_pt_round(r_idx)
            e_clk = _gpu_sm_clock_mhz()
            round_end_clks.append(e_clk)
            print(f"=== Round {r_idx + 1}/6 complete (sm_clock_mhz={e_clk}, {tot_parity_checks}/{tot_parity_checks} Alien+PT parity PASS) ===", flush=True)

        parity_map = parity_worst

    suites_out: Dict[str, List[Dict[str, Any]]] = {k: [] for k in CANONICAL_CELLS}
    wins = ties = wips = 0
    for suite, cid, b_req, l_seq, train in CELLS:
        am = aln_meta[cid]
        a_rtr = aln_round_trials[cid]
        a_flat = [x for blk in a_rtr for x in blk]
        a_rmeds = [round(float(np.median(blk)), 3) for blk in a_rtr]
        a_med = round(float(np.median(a_flat)), 3)

        pt_arms_out: Dict[str, Dict[str, Any]] = {}
        ok_arms: Dict[str, float] = {}
        for ak in PT_ARMS_REQ:
            ar_rtr = pt_round_trials[cid][ak]
            ar_flat = [x for blk in ar_rtr for x in blk]
            ar_rmeds = [round(float(np.median(blk)), 3) for blk in ar_rtr]
            ar_med = round(float(np.median(ar_flat)), 3)
            ok_arms[ak] = ar_med
            src_arm = cases[cid]["arms"][ak]
            pt_arms_out[ak] = {
                "status": "ok",
                "us": ar_med,
                "round_trials_us": ar_rtr,
                "round_medians_us": ar_rmeds,
                "graph_breaks": int(src_arm["graph_breaks"]),
                "replay_rel_l2": float(src_arm["replay_rel_l2"]),
                "replay_max_abs": float(src_arm["replay_max_abs"]),
            }
        best_arm = min(ok_arms.items(), key=lambda kv: (kv[1], kv[0]))[0]
        p_rtr = pt_round_trials[cid][best_arm]
        p_flat = [x for blk in p_rtr for x in blk]
        p_rmeds = [round(float(np.median(blk)), 3) for blk in p_rtr]
        p_med = round(float(np.median(p_flat)), 3)
        sp, lo, hi = _bootstrap_ci_paired(p_rtr, a_rtr)
        st = _classify(sp, lo, hi)
        wins += (st == "WIN"); ties += (st == "TIE"); wips += (st == "ACTIVE_WIP")
        row = {
            "suite": suite, "cell": cid, "mode": "train" if train else "serve",
            "b_req": b_req, "seq_len": l_seq, "cands": b_req * l_seq,
            "arch": am["arch"], "kernel_backend": am["kernel_backend"],
            "graph_mechanism": "plan_info_cgraph", "plan_info_checked": True, "cgraph": 1, "cg_patch": 0,
            "alien_copied_bytes_per_replay": int(cases[cid]["copied_bytes"]),
            "trials": 30, "reps": int(am["reps"]),
            "alien_us": a_med, "alien_p95_us": round(float(np.percentile(a_flat, 95)), 3),
            "pt_us": p_med, "pt_p95_us": round(float(np.percentile(p_flat, 95)), 3),
            "pt_best_arm": best_arm, "pt_eager_cg_us": ok_arms["eager_cudagraph"], "pt_arms": pt_arms_out,
            "speedup": round(sp, 3), "ci95_lo": round(lo, 3), "ci95_hi": round(hi, 3), "status": st,
            "parity_reference": "canonical_eager_cudagraph",
            "parity_rel_l2": parity_map[cid], "max_rel_l2": round(max(parity_map[cid].values()), 6),
            "alien_trials_us": a_flat, "pt_trials_us": p_flat,
            "alien_round_trials_us": a_rtr, "pt_round_trials_us": p_rtr,
            "alien_round_medians_us": a_rmeds, "pt_round_medians_us": p_rmeds,
        }
        suites_out[suite].append(row)
        print(f"  [CMP:{suite:19s}] {cid:40s} aln={a_med:7.2f} pt={p_med:7.2f} ({best_arm[:16]:16s}) {sp:5.3f}x [{lo:.3f},{hi:.3f}] {st:10s} max_l2={row['max_rel_l2']:.5f}", flush=True)

    props = torch.cuda.get_device_properties(0)
    cc = f"sm_{props.major}{props.minor}"
    doc = {
        "schema": "alien_ml_p1b_b2b_pipelines_pure_aln_v2",
        "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "benchmark_status": "certified_public_pypi_pytorch",
        "gpu": props.name,
        "compute_capability": cc,
        "sm_count": int(props.multi_processor_count),
        "total_memory_gib": round(props.total_memory / (1024 ** 3), 2),
        "pci_bus_id": _gpu_pci_bus_id(),
        "pytorch": torch.__version__,
        "cuda": str(torch.version.cuda),
        "triton": _triton_version(),
        "tf32_enabled": False,
        "torch_wheel": _torch_wheel_info(),
        "interleaving": {
            "schedule": "6 interleaved alternating suite rounds (PT->ALN, ALN->PT x3; 12 exposures)",
            "rounds": 6, "round_order": list(ROUND_ORDER), "trials_per_round": 5, "pooled_trials": 30,
            "warmup_replays": int(warmup), "reps_per_trial": int(reps),
            "ci_method": "paired_block_bootstrap_2000",
        },
        "clock_telemetry": {
            "pre_stabilization_mhz": pre_clk,
            "round_start_mhz": round_start_clks,
            "round_end_mhz": round_end_clks,
        },
        "fresh_inductor_cache": True,
        "provenance": manifest,
        "summary": {
            "total_cells": len(CELLS), "wins": wins, "ties": ties, "active_wip": wips,
            "win_rate": f"{wins}/{len(CELLS)} ({100.0 * wins / len(CELLS):.1f}%)",
        },
        "suites": suites_out,
    }
    if out_path is not None:
        out_path.write_text(json.dumps(doc, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    print(f"=== B2B SUMMARY ({props.name} / {cc}): {doc['summary']['win_rate']} WIN, {ties} TIE, {wips} ACTIVE_WIP (15/15 LIVE PARITY PASS) ===", flush=True)
    print("===VERBATIM_B2B_PIPELINES_JSON_START===", flush=True)
    print(json.dumps(doc, allow_nan=False), flush=True)
    print("===VERBATIM_B2B_PIPELINES_JSON_END===", flush=True)
    return doc


def _parse_opt_clk(s: str) -> Optional[int]:
    return None if s == "None" else int(s)


def _extract_verbatim_json_from_log(log_path: pathlib.Path, label: str) -> Dict[str, Any]:
    if not log_path.is_file():
        raise ValueError(f"{label} log missing: {log_path}")
    txt = log_path.read_text(encoding="utf-8", errors="replace")
    m = re.search(
        r"===VERBATIM_B2B_PIPELINES_JSON_START===\s*(?:\[[^\]]+\]\s*)?(\{.*?\})\s*(?:\[[^\]]+\]\s*)?===VERBATIM_B2B_PIPELINES_JSON_END===",
        txt, re.S,
    )
    if not m:
        raise ValueError(f"{label} log lacks VERBATIM_B2B_PIPELINES_JSON markers")
    pre_json = txt[:m.start()]
    post_json = txt[m.end():]
    # Verify non-JSON log lines (both before and after the JSON block, case-insensitively, excluding Inductor's
    # expected select_algorithm.py shared-memory autotune choice-skip tracebacks and Buck2 "Fail 0"/"Fatal 0" counts).
    non_json_lines = [
        ln for ln in (pre_json + "\n" + post_json).splitlines()
        if "torch/_inductor/select_algorithm.py" not in ln
    ]
    non_json = "\n".join(non_json_lines)
    non_json_low = non_json.lower()
    for bad_pat in (
        "traceback (most recent call last)", "fatal:", "parity fail", "counter fail",
        "timed gemm audit fail", "bwd gemm audit fail", "unexpected dynamo recompile",
        "graph break count failed", "fresh compiler cache initialization failed",
    ):
        if bad_pat in non_json_low:
            raise ValueError(f"{label} log contains failure marker {bad_pat!r}")
    post_norm = re.sub(r"\b(?:fail|fatal|infra failure|build failure)\s+0\b", "", post_json.lower())
    if re.search(r"\b(?:fail|failed|failure|fatal|error)\b", post_norm):
        raise ValueError(f"{label} log contains post-JSON failure marker: {post_json.strip()[:200]!r}")
    doc = _loads_strict(m.group(1))
    if doc.get("fresh_inductor_cache") is not True:
        raise ValueError(f"{label} JSON missing fresh_inductor_cache=True")
    if not re.search(r"=== Fresh compiler caches initialized \(inductor_cache=[^,]+, inductor_empty=True, triton_cache=[^,]+, triton_empty=True\) ===", pre_json):
        raise ValueError(f"{label} log missing empty Inductor/Triton cache initialization banner")
    clk_doc = doc.get("clock_telemetry")
    if not isinstance(clk_doc, dict):
        raise ValueError(f"{label} JSON missing clock_telemetry")
    pre_matches = re.findall(r"=== GPU pre-stabilization complete \(sm_clock_mhz=(None|[0-9]+)\) ===", pre_json)
    if len(pre_matches) != 1 or _parse_opt_clk(pre_matches[0]) != clk_doc.get("pre_stabilization_mhz"):
        raise ValueError(f"{label} log pre-stabilization clock mismatch: log={pre_matches!r} json={clk_doc.get('pre_stabilization_mhz')!r}")
    tot_par = sum(len(CANONICAL_OUTPUT_NAMES[c[1]]) for c in CELLS)
    log_starts: List[Optional[int]] = []
    log_ends: List[Optional[int]] = []
    for r_i in range(1, 7):
        exp_ord = ROUND_ORDER[r_i - 1]
        sm = re.findall(rf"=== B2B Interleaved Round {r_i}/6 \({re.escape(exp_ord)}, sm_clock_mhz=(None|[0-9]+)\) ===", pre_json)
        em = re.findall(rf"=== Round {r_i}/6 complete \(sm_clock_mhz=(None|[0-9]+), {tot_par}/{tot_par} Alien\+PT parity PASS\) ===", pre_json)
        if len(sm) != 1 or len(em) != 1:
            raise ValueError(f"{label} log round {r_i}/6 start/end banners invalid: starts={len(sm)} ends={len(em)}")
        log_starts.append(_parse_opt_clk(sm[0]))
        log_ends.append(_parse_opt_clk(em[0]))
    if log_starts != clk_doc.get("round_start_mhz") or log_ends != clk_doc.get("round_end_mhz"):
        raise ValueError(f"{label} log SM clock readings contradict JSON clock_telemetry")
    # Reject any stray/contradictory sm_clock_mhz= lines beyond the exact 13 bound readings.
    all_clk_lines = re.findall(r"sm_clock_mhz=(None|[0-9]+)", pre_json)
    if len(all_clk_lines) != 13:
        raise ValueError(f"{label} log expected exactly 13 sm_clock_mhz readings, found {len(all_clk_lines)}")
    # Verify exact timed Inductor FX GEMM lists for EVERY training cell and BOTH compiled arms!
    audit_matches = re.findall(
        r"\[TIMED_GEMM_AUDIT_PASS:([a-z0-9_]+)/([a-z0-9_]+)/([a-z0-9_-]+)\]\s+gemm_count=([0-9]+)\s+gemms=([^\s\r\n]+)",
        pre_json,
    )
    compiled_arms = ("compile_default_cudagraph", "compile_max-autotune-no-cudagraphs_cudagraph")
    expected_keys = {(c[0], c[1], ak) for c in CELLS if c[4] for ak in compiled_arms}
    seen_keys = set()
    for sk, cid, ak, cnt_s, gemms_s in audit_matches:
        key = (sk, cid, ak)
        if key in seen_keys or key not in expected_keys:
            raise ValueError(f"{label} log unexpected/duplicate TIMED_GEMM_AUDIT_PASS key {key!r}")
        seen_keys.add(key)
        obs_raw = re.findall(r"(?:mm|bmm)\([^)]+\)", gemms_s)
        if ",".join(obs_raw) != gemms_s:
            raise ValueError(f"{label} log malformed TIMED_GEMM_AUDIT list for {key}: {gemms_s!r}")
        obs = tuple(sorted(obs_raw))
        exp = CANONICAL_TIMED_GEMMS[cid]
        if int(cnt_s) != len(obs) or obs != exp:
            raise ValueError(f"{label} log TIMED_GEMM_AUDIT mismatch for {key}: obs={obs} != exp={exp}")
    if seen_keys != expected_keys:
        raise ValueError(f"{label} log missing TIMED_GEMM_AUDIT_PASS entries: {sorted(expected_keys - seen_keys)}")
    return doc


def _validate_and_project_wheel_info(w: Any, live_w: Dict[str, Any], label: str) -> Dict[str, Any]:
    if not isinstance(w, dict) or not isinstance(w.get("triton"), dict):
        raise ValueError(f"{label}: invalid torch_wheel")
    tr = w["triton"]
    ltr = live_w["triton"]
    if live_w.get("torch_version") != "2.11.0+cu128" or w.get("torch_version") != "2.11.0+cu128":
        raise ValueError(f"{label}: unpinned torch_version raw={w.get('torch_version')!r} live={live_w.get('torch_version')!r}")
    if live_w.get("dist_name") != "torch==2.11.0+cu128" or w.get("dist_name") != "torch==2.11.0+cu128":
        raise ValueError(f"{label}: unpinned torch dist_name raw={w.get('dist_name')!r} live={live_w.get('dist_name')!r}")
    if ltr.get("dist_name") != "triton==3.6.0" or tr.get("dist_name") != "triton==3.6.0":
        raise ValueError(f"{label}: unpinned triton dist_name raw={tr.get('dist_name')!r} live={ltr.get('dist_name')!r}")
    for k in ("torch_version", "dist_name", "installer", "installed_record_raw_sha256", "dist_info_metadata_sha256", "dist_info_wheel_file_sha256"):
        if not isinstance(w.get(k), str) or w[k] != live_w[k]:
            raise ValueError(f"{label}: torch_wheel.{k} mismatch")
    if not isinstance(w.get("wheel_tags"), list) or w["wheel_tags"] != live_w["wheel_tags"]:
        raise ValueError(f"{label}: torch_wheel.wheel_tags mismatch")
    for k in ("dist_name", "installer", "installed_record_raw_sha256", "dist_info_metadata_sha256", "dist_info_wheel_file_sha256"):
        if not isinstance(tr.get(k), str) or tr[k] != ltr[k]:
            raise ValueError(f"{label}: torch_wheel.triton.{k} mismatch")
    if not isinstance(tr.get("wheel_tags"), list) or tr["wheel_tags"] != ltr["wheel_tags"]:
        raise ValueError(f"{label}: torch_wheel.triton.wheel_tags mismatch")
    return {
        "dist_origin": "official_pytorch_cu128_wheel_installed_dist_info",
        "provenance_note": "Raw-byte hashes of installed dist-info RECORD/METADATA/WHEEL files; original .whl archives are not retained after pip install.",
        "torch_version": live_w["torch_version"], "dist_name": live_w["dist_name"],
        "wheel_tags": list(live_w["wheel_tags"]), "installer": live_w["installer"],
        "installed_record_raw_sha256": live_w["installed_record_raw_sha256"],
        "dist_info_metadata_sha256": live_w["dist_info_metadata_sha256"],
        "dist_info_wheel_file_sha256": live_w["dist_info_wheel_file_sha256"],
        "triton": {
            "dist_name": ltr["dist_name"], "wheel_tags": list(ltr["wheel_tags"]), "installer": ltr["installer"],
            "installed_record_raw_sha256": ltr["installed_record_raw_sha256"],
            "dist_info_metadata_sha256": ltr["dist_info_metadata_sha256"],
            "dist_info_wheel_file_sha256": ltr["dist_info_wheel_file_sha256"],
        },
    }


def _validate_and_reduce_b2b(
    repo: pathlib.Path, bins_dir: pathlib.Path,
    h100_raw_path: pathlib.Path, a100_raw_path: pathlib.Path,
    h100_log_path: pathlib.Path, a100_log_path: pathlib.Path,
    gate_s_path: pathlib.Path, gate_m_h100_path: pathlib.Path, gate_m_a100_path: pathlib.Path,
) -> None:
    h_bytes = h100_raw_path.read_bytes()
    a_bytes = a100_raw_path.read_bytes()
    h_sha = hashlib.sha256(h_bytes).hexdigest()
    a_sha = hashlib.sha256(a_bytes).hexdigest()
    h_doc = _loads_strict(h_bytes.decode("utf-8"))
    a_doc = _loads_strict(a_bytes.decode("utf-8"))

    if h_doc != _extract_verbatim_json_from_log(h100_log_path, "H100"):
        raise ValueError("H100 raw JSON does not match verbatim capture log")
    if a_doc != _extract_verbatim_json_from_log(a100_log_path, "A100"):
        raise ValueError("A100 raw JSON does not match verbatim capture log")

    gs = _loads_strict(gate_s_path.read_text(encoding="utf-8"))
    gmh = _loads_strict(gate_m_h100_path.read_text(encoding="utf-8"))
    gma = _loads_strict(gate_m_a100_path.read_text(encoding="utf-8"))

    disk_bins = {}
    for bn in ("bench_p1b_b2b_pipelines_pure_aln", "cert_p1b_b2b", "alien-ml-rt"):
        bp = bins_dir / bn
        if not bp.is_file():
            raise ValueError(f"Missing staged binary: {bp}")
        disk_bins[bn] = hashlib.sha256(bp.read_bytes()).hexdigest()
    if hashlib.sha256((repo / "ext/ml/build/alien-ml-rt").read_bytes()).hexdigest() != disk_bins["alien-ml-rt"]:
        raise ValueError("Checkout alien-ml-rt SHA != staged SHA")

    exp_m = compute_b2b_manifest(repo, bins_dir)
    runner_sha = exp_m["runner_sha256"]
    live_wheel = _torch_wheel_info()
    live_tr = live_wheel.get("triton") or {}
    if (live_wheel.get("torch_version") != "2.11.0+cu128"
            or live_wheel.get("dist_name") != "torch==2.11.0+cu128"
            or live_tr.get("dist_name") != "triton==3.6.0"):
        raise ValueError(f"Reducer must run in pinned torch==2.11.0+cu128 + triton==3.6.0 env; got {live_wheel!r}")

    gsk = gs.get("kernels") or []
    if (gs.get("status") != "PASS" or not isinstance(gsk, list) or len(gsk) != len(CANONICAL_GATE_S_KERNELS)
            or set(gsk) != CANONICAL_GATE_S_KERNELS
            or not _is_strict_int(gs.get("ptx_files")) or gs.get("ptx_files") != len(CANONICAL_GATE_S_KERNELS)
            or set(gs.get("toolchains") or []) != {"12.8", "13.0"}
            or not _is_strict_int(gs.get("total")) or gs.get("total") != len(CANONICAL_GATE_S_KERNELS) * 2
            or not _is_strict_int(gs.get("passed")) or gs.get("passed") != gs.get("total")
            or any((not _is_strict_int(gs.get(k)) or gs.get(k) != 0) for k in ("warns", "stacks", "spills", "fails"))):
        raise ValueError("Gate S failed exact 50-kernel invariants")

    def _check_gm(gm: Dict[str, Any], label: str, exact_gpu: str, exp_cc: str, exact_sms: int) -> Dict[str, Any]:
        gs_name = gm.get("gpu")
        sms = gm.get("sm_count")
        tools = gm.get("tools") or {}
        if (gm.get("status") != "PASS" or gm.get("cert_pass") is not True
                or gm.get("scope") != "cert_p1b_b2b_smoke_cg_patch_0"
                or not _is_strict_int(gm.get("cg_patch")) or gm.get("cg_patch") != 0
                or gs_name != exact_gpu
                or gm.get("compute_capability") != exp_cc
                or not _is_strict_int(sms) or sms != exact_sms
                or gm.get("cert_binary_sha256") != disk_bins["cert_p1b_b2b"]
                or gm.get("rt_binary_sha256") != disk_bins["alien-ml-rt"]
                or any((not _is_strict_int(tools.get(t)) or tools.get(t) != 0) for t in ("memcheck", "racecheck", "initcheck", "synccheck"))):
            raise ValueError(f"Gate M {label} failed invariants")
        return {
            "status": "PASS", "scope": "cert_p1b_b2b_smoke_cg_patch_0",
            "gpu": gs_name, "compute_capability": exp_cc, "sm_count": sms, "cg_patch": 0, "cert_pass": True,
            "cert_binary_sha256": disk_bins["cert_p1b_b2b"], "rt_binary_sha256": disk_bins["alien-ml-rt"],
            "tools": {t: 0 for t in ("memcheck", "racecheck", "initcheck", "synccheck")},
        }

    proj_gm_h = _check_gm(gmh, "H100", "NVIDIA H100", "sm_90", 132)
    proj_gm_a = _check_gm(gma, "A100", "NVIDIA PG509-210", "sm_80", 108)
    proj_gs = {
        "status": "PASS", "toolchains": ["12.8", "13.0"], "ptx_files": int(gs["ptx_files"]),
        "total": int(gs["total"]), "passed": int(gs["passed"]), "warns": 0, "stacks": 0, "spills": 0, "fails": 0,
        "kernels": sorted(gsk),
    }

    def _val_rt(rtr: Any, flat: Any, rmeds: Any, tag: str) -> Tuple[List[List[float]], List[float], float]:
        if not isinstance(rtr, list) or len(rtr) != 6:
            raise ValueError(f"{tag}: expected 6 rounds")
        cr: List[List[float]] = []
        rm: List[float] = []
        for blk in rtr:
            if not isinstance(blk, list) or len(blk) != 5:
                raise ValueError(f"{tag}: expected 5 trials/round")
            cb = []
            for x in blk:
                if isinstance(x, bool) or not isinstance(x, (int, float)) or not math.isfinite(float(x)) or float(x) < 1.0:
                    raise ValueError(f"{tag}: invalid trial {x!r} (< 1.0 us)")
                cb.append(round(float(x), 3))
            cr.append(cb); rm.append(round(float(np.median(cb)), 3))
        concat = [x for blk in cr for x in blk]
        if flat is not None and (not isinstance(flat, list) or len(flat) != 30 or any(abs(a - float(b)) > 0.002 for a, b in zip(concat, flat))):
            raise ValueError(f"{tag}: flat trials mismatch")
        if rmeds is not None and (not isinstance(rmeds, list) or len(rmeds) != 6 or any(abs(a - float(b)) > 0.002 for a, b in zip(rm, rmeds))):
            raise ValueError(f"{tag}: round medians mismatch")
        med = float(np.median(concat))
        if max(concat) > 2.0 * med or max(rm) > 2.0 * float(np.median(rm)):
            raise ValueError(f"{tag}: trial/round spread > 2.0x")
        return cr, rm, med

    def _clean(doc: Dict[str, Any], label: str, exact_gpu: str, exp_cc: str, exact_sms: int, mem_lo: float, mem_hi: float) -> Dict[str, List[Dict[str, Any]]]:
        if (doc.get("benchmark_status") != "certified_public_pypi_pytorch"
                or doc.get("pytorch") != "2.11.0+cu128" or doc.get("cuda") != "12.8"
                or doc.get("triton") != "3.6.0" or doc.get("tf32_enabled") is not False):
            raise ValueError(f"{label}: invalid software header")
        if not _valid_iso_utc(doc.get("date_utc")):
            raise ValueError(f"{label}: invalid date_utc")
        mem = doc.get("total_memory_gib")
        if isinstance(mem, bool) or not isinstance(mem, (int, float)) or not math.isfinite(float(mem)) or not (mem_lo <= float(mem) <= mem_hi):
            raise ValueError(f"{label}: invalid total_memory_gib")
        _validate_and_project_wheel_info(doc.get("torch_wheel"), live_wheel, label)
        gn, cc, sms, pci = doc.get("gpu"), doc.get("compute_capability"), doc.get("sm_count"), doc.get("pci_bus_id")
        pci_ok = (pci is None) or (isinstance(pci, str) and bool(_PCI_BUS_RE.fullmatch(pci)) and not pci.endswith(":00:00"))
        if gn != exact_gpu or cc != exp_cc or isinstance(sms, bool) or sms != exact_sms or not pci_ok:
            raise ValueError(f"{label}: invalid GPU identity")
        inter = doc.get("interleaving") or {}
        if (not _is_strict_int(inter.get("rounds")) or inter.get("rounds") != 6
                or not _is_strict_int(inter.get("trials_per_round")) or inter.get("trials_per_round") != 5
                or not _is_strict_int(inter.get("warmup_replays")) or inter.get("warmup_replays") != 20
                or not _is_strict_int(inter.get("reps_per_trial")) or inter.get("reps_per_trial") != 20
                or inter.get("round_order") != ROUND_ORDER):
            raise ValueError(f"{label}: invalid interleaving")
        clk = doc.get("clock_telemetry")
        if not isinstance(clk, dict):
            raise ValueError(f"{label}: missing clock_telemetry")
        def _ok_clk(v: Any) -> bool:
            return v is None or (_is_strict_int(v) and 100 <= v <= 4000)
        rs, re_ = clk.get("round_start_mhz"), clk.get("round_end_mhz")
        if (not _ok_clk(clk.get("pre_stabilization_mhz"))
                or not isinstance(rs, list) or len(rs) != 6 or not all(_ok_clk(x) for x in rs)
                or not isinstance(re_, list) or len(re_) != 6 or not all(_ok_clk(x) for x in re_)):
            raise ValueError(f"{label}: invalid clock_telemetry {clk!r}")
        if doc.get("fresh_inductor_cache") is not True:
            raise ValueError(f"{label}: fresh_inductor_cache must be True")
        _verify_manifest(doc.get("provenance") or {}, runner_sha, repo, bins_dir)

        suites = doc.get("suites") or {}
        if set(suites.keys()) != set(CANONICAL_CELLS.keys()):
            raise ValueError(f"{label}: suite keys mismatch")
        out: Dict[str, List[Dict[str, Any]]] = {}
        for sk, exp_ids in CANONICAL_CELLS.items():
            rows = suites[sk]
            if not isinstance(rows, list) or [r.get("cell") for r in rows] != exp_ids:
                raise ValueError(f"{label}.{sk}: cell list mismatch")
            crows = []
            for row in rows:
                cid = row["cell"]
                _, _, b_req, l_seq, train = CELL_SPEC_MAP[cid]
                if (row.get("arch") != exp_cc or row.get("kernel_backend") != f"{exp_cc}_ptx+cublaslt"
                        or row.get("graph_mechanism") != "plan_info_cgraph" or row.get("plan_info_checked") is not True
                        or not _is_strict_int(row.get("cgraph")) or row.get("cgraph") != 1
                        or not _is_strict_int(row.get("cg_patch")) or row.get("cg_patch") != 0
                        or not _is_strict_int(row.get("trials")) or row.get("trials") != 30
                        or not _is_strict_int(row.get("reps")) or row.get("reps") != 20):
                    raise ValueError(f"{label}.{sk}.{cid}: canonical metadata mismatch")
                a_rtr, a_rm, a_med = _val_rt(row.get("alien_round_trials_us"), row.get("alien_trials_us"), row.get("alien_round_medians_us"), f"{label}.{cid}.alien")
                a_flat = [x for blk in a_rtr for x in blk]
                pt_arms = row.get("pt_arms")
                if not isinstance(pt_arms, dict) or set(pt_arms.keys()) != set(PT_ARMS_REQ):
                    raise ValueError(f"{label}.{cid}: pt_arms keys mismatch")
                c_arms: Dict[str, Dict[str, Any]] = {}
                ok_arms: Dict[str, float] = {}
                arm_rtrs: Dict[str, List[List[float]]] = {}
                for ak in PT_ARMS_REQ:
                    av = pt_arms[ak]
                    if not isinstance(av, dict) or av.get("status") != "ok":
                        raise ValueError(f"{label}.{cid}.{ak}: arm must be ok")
                    ar_rtr, ar_rm, ar_med = _val_rt(av.get("round_trials_us"), None, av.get("round_medians_us"), f"{label}.{cid}.{ak}")
                    if isinstance(av.get("us"), bool) or not isinstance(av.get("us"), (int, float)) or abs(round(ar_med, 3) - float(av["us"])) > 0.005:
                        raise ValueError(f"{label}.{cid}.{ak}: us mismatch")
                    gb = av.get("graph_breaks")
                    exp_gb = 0 if ak == "eager_cudagraph" else CANONICAL_GRAPH_BREAKS[cid]
                    rrl, rma = av.get("replay_rel_l2"), av.get("replay_max_abs")
                    if (isinstance(gb, bool) or not isinstance(gb, int) or gb != exp_gb
                            or isinstance(rrl, bool) or not isinstance(rrl, (int, float)) or not (0.0 <= float(rrl) <= 0.03)
                            or isinstance(rma, bool) or not isinstance(rma, (int, float)) or not (0.0 <= float(rma) <= 2.0)):
                        raise ValueError(f"{label}.{cid}.{ak}: invalid gb/replay parity")
                    ok_arms[ak] = round(ar_med, 3); arm_rtrs[ak] = ar_rtr
                    c_arms[ak] = {
                        "status": "ok", "us": round(ar_med, 3), "round_trials_us": ar_rtr, "round_medians_us": ar_rm,
                        "graph_breaks": gb, "replay_rel_l2": round(float(rrl), 6), "replay_max_abs": round(float(rma), 6),
                    }
                best_arm = min(ok_arms.items(), key=lambda kv: (kv[1], kv[0]))[0]
                if row.get("pt_best_arm") != best_arm:
                    raise ValueError(f"{label}.{cid}: pt_best_arm mismatch")
                p_rtr, p_rm, p_med = _val_rt(row.get("pt_round_trials_us"), row.get("pt_trials_us"), row.get("pt_round_medians_us"), f"{label}.{cid}.pt")
                if p_rtr != arm_rtrs[best_arm]:
                    raise ValueError(f"{label}.{cid}: row pt_round_trials_us != selected arm")
                p_flat = [x for blk in p_rtr for x in blk]
                pr = row.get("parity_rel_l2")
                exp_outs = CANONICAL_OUTPUT_NAMES[cid]
                if not isinstance(pr, dict) or set(pr.keys()) != set(exp_outs):
                    raise ValueError(f"{label}.{cid}: parity_rel_l2 keys mismatch")
                c_pr = {}
                for pk in sorted(pr):
                    pv = pr[pk]
                    if pk in ("state_s1", "state_s2"):
                        ptol = 0.0
                    elif pk in ("loss", "p_m_updated", "p_m_updated_s2"):
                        ptol = 0.005
                    elif pk in (
                        "m_m_updated", "v_m_updated", "step_ctx", "delta_p_m", "delta_v_m",
                        "m_m_updated_s2", "v_m_updated_s2", "step_ctx_s2", "delta_p_m_s2", "delta_v_m_s2",
                    ):
                        ptol = 0.015
                    else:
                        ptol = 0.03
                    if isinstance(pv, bool) or not isinstance(pv, (int, float)) or not math.isfinite(float(pv)) or not (0.0 <= float(pv) <= ptol):
                        raise ValueError(f"{label}.{cid}: invalid parity_rel_l2[{pk}]={pv!r}")
                    c_pr[pk] = round(float(pv), 6)
                cbytes = row.get("alien_copied_bytes_per_replay")
                if isinstance(cbytes, bool) or not isinstance(cbytes, int) or cbytes != CANONICAL_COPIED_BYTES[cid]:
                    raise ValueError(f"{label}.{cid}: invalid alien_copied_bytes_per_replay={cbytes!r}")
                sp, lo, hi = _bootstrap_ci_paired(p_rtr, a_rtr)
                comp = {
                    "suite": sk, "cell": cid, "mode": "train" if train else "serve",
                    "b_req": b_req, "seq_len": l_seq, "cands": b_req * l_seq,
                    "arch": exp_cc, "kernel_backend": f"{exp_cc}_ptx+cublaslt",
                    "graph_mechanism": "plan_info_cgraph", "plan_info_checked": True, "cgraph": 1, "cg_patch": 0,
                    "alien_copied_bytes_per_replay": cbytes,
                    "trials": 30, "reps": 20,
                    "alien_us": round(a_med, 3), "alien_p95_us": round(float(np.percentile(a_flat, 95)), 3),
                    "pt_us": round(p_med, 3), "pt_p95_us": round(float(np.percentile(p_flat, 95)), 3),
                    "pt_best_arm": best_arm, "pt_eager_cg_us": ok_arms["eager_cudagraph"], "pt_arms": c_arms,
                    "speedup": round(sp, 3), "ci95_lo": round(lo, 3), "ci95_hi": round(hi, 3), "status": _classify(sp, lo, hi),
                    "parity_reference": "canonical_eager_cudagraph",
                    "parity_rel_l2": c_pr, "max_rel_l2": round(max(c_pr.values()), 6),
                    "alien_trials_us": a_flat, "pt_trials_us": p_flat,
                    "alien_round_trials_us": a_rtr, "pt_round_trials_us": p_rtr,
                    "alien_round_medians_us": a_rm, "pt_round_medians_us": p_rm,
                }
                crows.append({k: comp[k] for k in _ROW_KEY_ORDER})
            out[sk] = crows
        return out

    h_suites = _clean(h_doc, "H100", "NVIDIA H100", "sm_90", 132, 90.0, 97.0)
    a_suites = _clean(a_doc, "A100", "NVIDIA PG509-210", "sm_80", 108, 78.0, 82.0)

    def _sum(rows: List[Dict[str, Any]]) -> Dict[str, Any]:
        w = sum(1 for r in rows if r["status"] == "WIN")
        t = sum(1 for r in rows if r["status"] == "TIE")
        l = sum(1 for r in rows if r["status"] == "ACTIVE_WIP")
        gm = math.exp(sum(math.log(float(np.median(r["pt_trials_us"])) / float(np.median(r["alien_trials_us"]))) for r in rows) / len(rows))
        return {"total_cells": len(rows), "wins": w, "ties": t, "active_wip": l, "win_rate": f"{w}/{len(rows)} ({100.0 * w / len(rows):.1f}%)", "geomean_vs_best_pt": round(gm, 4)}

    a_all = [r for rows in a_suites.values() for r in rows]
    h_all = [r for rows in h_suites.values() for r in rows]
    tot_par = sum(len(r["parity_rel_l2"]) for r in h_all)
    if tot_par != sum(len(r["parity_rel_l2"]) for r in a_all):
        raise ValueError("Parity entry count mismatch across GPUs")

    a_max_par = round(max(r["max_rel_l2"] for r in a_all), 6)
    h_max_par = round(max(r["max_rel_l2"] for r in h_all), 6)

    gate_m_note = (
        "cert_p1b_b2b smoke scope (CUDA Graph capture enabled via rt-set-plan-cgraph, single execution "
        "per plan, no repeated timed replay, no cuBLASLt GEMMs; exercises all 10 Pure-Alien PTX pipeline "
        "kernel families plus rc_add2; cuBLASLt GEMM stages excluded from smoke to avoid external CUTLASS "
        f"racecheck noise and parity-verified live across all {tot_par} parity checks on all 6 rounds in "
        "bench_p1b_b2b_pipelines_pt.py; verified 4/4 tools 0/0/0/0 on both H100 and A100)."
    )
    proj_prov = {k: exp_m[k] for k in ("implementation", "reproduce_build", "closure_scope", "source_count", "closure_count", "source_manifest_sha256", "closure_manifest_sha256", "binary_manifest_sha256", "runner_sha256", "binary_files", "source_files", "closure_files")}
    proj_inter = {"schedule": "6 interleaved alternating suite rounds (PT->ALN, ALN->PT x3; 12 exposures)", "rounds": 6, "round_order": list(ROUND_ORDER), "trials_per_round": 5, "pooled_trials": 30, "warmup_replays": 20, "reps_per_trial": 20, "ci_method": "paired_block_bootstrap_2000"}
    proj_wh = _validate_and_project_wheel_info(h_doc["torch_wheel"], live_wheel, "H100")
    proj_wa = _validate_and_project_wheel_info(a_doc["torch_wheel"], live_wheel, "A100")

    staged_objs: Dict[pathlib.Path, Dict[str, Any]] = {}
    staged_outputs: Dict[pathlib.Path, str] = {}

    a_sms, h_sms = int(a_doc["sm_count"]), int(h_doc["sm_count"])

    a_comb_proto = (
        "Combined 15-cell A100 P1-B Batch-2B composed RecSys pipelines (recsys_e2e: 3 serve / 4 train PTX modules; "
        "recsys_fullstack: 5 serve / 6 train; recsys_fullstack_v2: 7 serve / 9 train; all paired with cuBLASLt GEMMs): "
        "6 interleaved alternating suite rounds (PT->ALN, ALN->PT x3; 5 trials/round = 30 pooled trials/side; "
        "20 warmup replays; 20 reps/trial; paired-block 2000-resample bootstrap CI; WIN if speedup>=1.03 and ci95_lo>1.0, "
        "ACTIVE_WIP if speedup<=0.97 or ci95_hi<1.0, else TIE), allow_tf32=False, live PLAN_INFO cgraph=1 cg_patch=0, "
        "ALIEN_ML_LT_TUNE_MIN_HITS=1, fresh empty per-run Inductor/Triton caches, matched 1-to-1 backward weight "
        "gradients audited on explicit matrix products before fusion in the actual timed compiled Inductor FX graphs "
        "of both torch.compile arms (matched 1-to-1 DCN/QKV/Head backward gradients on both sides), "
        "recsys_e2e and recsys_fullstack using fused stride-8-aligned "
        "aten._scaled_dot_product_efficient_attention, and recsys_fullstack_v2 using a synthetic BHLD-reinterpreted "
        "Causal HSTU+RAB composition (contiguous [B*L, H*D] Q/K/V fed directly as [B, H, L, D] without transpose on "
        "either side) with in-place AdamW verified across 2 consecutive replays (t=0 -> t=1 -> t=2) on every arm "
        f"({tot_par} live float64 parity checks on all 6 rounds, observed max_rel_l2={a_max_par:.6f})."
    )
    a_comb = {
        "schema": "alien_ml_p1b_b2b_pipelines_pure_aln_v2",
        "date_utc": str(a_doc["date_utc"]), "benchmark_status": "certified_public_pypi_pytorch",
        "gpu": str(a_doc["gpu"]), "compute_capability": "sm_80", "sm_count": a_sms,
        "total_memory_gib": round(float(a_doc["total_memory_gib"]), 2), "pci_bus_id": a_doc["pci_bus_id"],
        "pytorch": "2.11.0+cu128", "cuda": "12.8", "triton": "3.6.0", "tf32_enabled": False,
        "torch_wheel": proj_wa, "interleaving": proj_inter, "clock_telemetry": a_doc["clock_telemetry"],
        "fresh_inductor_cache": True, "provenance": proj_prov, "raw_capture_sha256": a_sha,
        "protocol": a_comb_proto,
        "summary": _sum(a_all),
        "certification": {
            "pure_alien_gpu": False, "execution_scope": "mixed_pure_alien_ptx_and_cublaslt_pipelines",
            "module_counts_by_suite": SUITE_MODULE_COUNTS,
            "parity_checks_verified": tot_par, "max_parity_rel_l2": a_max_par,
            "cu_budget": 0, "graph_mechanism": "plan_info_cgraph", "cg_patch": 0,
            "gate_m_scope_note": gate_m_note, "gate_s_ptxas_12_8_and_13_0": proj_gs, "gate_m_compute_sanitizer": proj_gm_a,
        },
        "suites": a_suites,
    }
    p_ac = repo / "bench/ml/results/results_a100_p1b_b2b_pipelines_pure_aln.json"
    staged_objs[p_ac] = a_comb; staged_outputs[p_ac] = _dumps_compact(a_comb)

    for sk in ("recsys_e2e", "recsys_fullstack", "recsys_fullstack_v2"):
        mc = SUITE_MODULE_COUNTS[sk]
        for arch_tag, doc_src, raw_sha, suites_src, other_src, wheel_src, gm_src, sms_n, cc_s, rel_out in (
            ("h100", h_doc, h_sha, h_suites, a_suites, proj_wh, proj_gm_h, h_sms, "sm_90", f"bench/ml/results/results_h100_{sk}.json"),
            ("a100", a_doc, a_sha, a_suites, h_suites, proj_wa, proj_gm_a, a_sms, "sm_80", f"bench/ml/results/results_a100_{sk}_pure_aln.json"),
        ):
            sk_max_par = round(max(r["max_rel_l2"] for r in suites_src[sk]), 6)
            sk_tot_par = sum(len(r["parity_rel_l2"]) for r in suites_src[sk])
            if sk == "recsys_fullstack_v2":
                attn_clause = (
                    "and BF16 TensorCore torch.matmul HSTU+RAB using a synthetic BHLD-reinterpreted layout "
                    "(both Alien and PyTorch feed contiguous [B*L, H*D] Q/K/V projections directly as "
                    "[B, H, L, D] without a [B, L, H, D] <-> [B, H, L, D] transpose, and both advance "
                    "AdamW state in-place on every replay, verified across 2 consecutive replays t=0 -> t=1 -> t=2 "
                    "on every arm)"
                )
            else:
                attn_clause = "and fused stride-8-aligned aten._scaled_dot_product_efficient_attention with zero math fallback"
            proto_str = (
                f"{sk} ({mc['serve']} serve / {mc['train']} train Pure-Alien PTX modules plus cuBLASLt GEMMs): "
                "6 interleaved alternating suite rounds (PT->ALN, ALN->PT x3; 5 trials/round = 30 pooled "
                "trials/side; 20 warmup replays; 20 reps/trial; paired-block 2000-resample bootstrap CI) using "
                "queued async on-device CUDA-event CUDA-Graph replay timing on both Alien (live PLAN_INFO "
                "cgraph=1 cg_patch=0, allow_tf32=False, ALIEN_ML_LT_TUNE_MIN_HITS=1; note: cg_patch=0 copies "
                "every output buffer per replay inside Alien's timed window, recorded in "
                "alien_copied_bytes_per_replay, whereas PyTorch writes outputs in-place, strictly penalizing "
                "Alien) and official PyTorch cu128 wheel 2.11.0+cu128 (allow_tf32=False, fresh empty per-run "
                "Inductor/Triton caches, matched 1-to-1 backward weight gradients verified on explicit matrix "
                "products before fusion in the actual timed Inductor FX graphs of both compiled arms, "
                "fastest valid arm across Eager CG, torch.compile(default)+CG, and "
                "torch.compile(max-autotune-no-cudagraphs)+CG with unique per-(cell,arm) code objects, "
                "zero-recompile assertion across all 6 rounds, per-round timed-graph parity verification, "
                f"{attn_clause}; backward gradients use unnormalized weighted sum matching Alien rl-bce-bwd "
                "while reported loss divides by row-weight sum). Classified under the 3% tie band "
                "(WIN if speedup>=1.03 and ci95_lo>1.0, ACTIVE_WIP if speedup<=0.97 or ci95_hi<1.0, else TIE) "
                f"and verified live in float64 across all {sk_tot_par} suite parity checks on all 6 rounds "
                f"(observed max_rel_l2={sk_max_par:.6f})."
            )
            sdoc = {
                "schema": f"alien_ml_{arch_tag}_{sk}_pure_aln_v2",
                "suite": sk, "date_utc": str(doc_src["date_utc"]),
                "benchmark_status": "certified_public_pypi_pytorch",
                "hardware": {
                    "gpu": str(doc_src["gpu"]), "compute_capability": cc_s, "sm_count": sms_n,
                    "total_memory_gib": round(float(doc_src["total_memory_gib"]), 2),
                    "pci_bus_id": doc_src["pci_bus_id"],
                    "allocation": f"single_gpu_captured_{sms_n}sm",
                },
                "software": {"pytorch_version": "2.11.0+cu128", "cuda_version": "12.8", "triton_version": "3.6.0", "tf32_enabled": False, "torch_wheel": wheel_src},
                "interleaving": proj_inter, "clock_telemetry": doc_src["clock_telemetry"],
                "fresh_inductor_cache": True, "provenance": proj_prov, "raw_capture_sha256": raw_sha,
                "certification": {
                    "pure_alien_gpu": False, "execution_scope": "mixed_pure_alien_ptx_and_cublaslt_pipelines",
                    "ptx_modules_serve": mc["serve"], "ptx_modules_train": mc["train"],
                    "parity_checks_verified": sk_tot_par, "max_parity_rel_l2": sk_max_par,
                    "cu_budget": 0, "graph_mechanism": "plan_info_cgraph", "cg_patch": 0,
                    "device_capability": cc_s, "gate_m_scope_note": gate_m_note,
                    "gate_s_ptxas_12_8_and_13_0": proj_gs, "gate_m_compute_sanitizer": gm_src,
                    "companion_other_arch_summary": _sum(other_src[sk]),
                },
                "protocol": proto_str,
                "summary": _sum(suites_src[sk]),
                "rows": suites_src[sk],
            }
            dp = repo / rel_out
            staged_objs[dp] = sdoc; staged_outputs[dp] = _dumps_compact(sdoc)

    for dp, sobj in staged_objs.items():
        _assert_no_local_paths(sobj, dp.name)
    for dp, payload in staged_outputs.items():
        if _LOCAL_PATH_RE.search(payload):
            raise ValueError(f"Public-scope hygiene violation in {dp.name}")
    for dp in staged_outputs:
        if dp.exists() and dp.is_dir():
            raise IsADirectoryError(f"Destination is a directory: {dp}")

    pid = os.getpid()
    tmp_pairs: List[Tuple[pathlib.Path, pathlib.Path, pathlib.Path]] = []
    replaced: List[Tuple[pathlib.Path, pathlib.Path, bool]] = []
    try:
        for dp, payload in staged_outputs.items():
            tp = dp.with_suffix(dp.suffix + f".tmp.{pid}")
            bp = dp.with_suffix(dp.suffix + f".bak.{pid}")
            tp.write_text(payload, encoding="utf-8")
            if dp.is_file():
                bp.write_bytes(dp.read_bytes())
            tmp_pairs.append((tp, dp, bp))
        for tp, dp, bp in tmp_pairs:
            had_bak = bp.is_file()
            os.replace(tp, dp)
            replaced.append((dp, bp, had_bak))
    except Exception:
        ok = True
        for dp, bp, had_bak in reversed(replaced):
            try:
                if had_bak and bp.is_file():
                    os.replace(bp, dp)
                elif dp.is_file():
                    dp.unlink()
            except OSError:
                ok = False
        for tp, _, bp in tmp_pairs:
            try:
                if tp.exists(): tp.unlink()
            except OSError:
                pass
            if ok:
                try:
                    if bp.exists(): bp.unlink()
                except OSError:
                    pass
        raise

    for _, _, bp in tmp_pairs:
        try:
            if bp.exists(): bp.unlink()
        except OSError:
            pass

    hs, as_ = _sum(h_all), _sum(a_all)
    print(f"B2B_REDUCED_OK: H100={hs['win_rate']} gm={hs['geomean_vs_best_pt']}x | A100={as_['win_rate']} gm={as_['geomean_vs_best_pt']}x")


def _validate_and_reduce_b2b_a100_only(
    repo: pathlib.Path, bins_dir: pathlib.Path,
    a100_raw: pathlib.Path, a100_log: pathlib.Path,
    gate_s_path: pathlib.Path, gate_m_a100_path: pathlib.Path,
) -> None:
    """Fail-closed A100-only B2B reducer (leaves committed H100 JSONs untouched)."""
    runner_sha = hashlib.sha256(pathlib.Path(__file__).resolve().read_bytes()).hexdigest()
    exp_m = compute_b2b_manifest(repo, bins_dir)
    disk_bins = exp_m["binary_files"]
    live_wheel = _torch_wheel_info()

    a_text = a100_raw.read_text(encoding="utf-8")
    a_doc = _loads_strict(a_text)
    a_sha = hashlib.sha256(a_text.encode("utf-8")).hexdigest()
    a_log_doc = _extract_verbatim_json_from_log(a100_log, "A100")
    if a_log_doc != a_doc:
        raise ValueError("A100 raw JSON does not match verbatim log capture")
    _verify_manifest(a_doc.get("provenance") or {}, runner_sha, repo, bins_dir)
    if a_doc.get("provenance") != exp_m:
        raise ValueError("A100 raw provenance does not match live checkout + bins")

    gs = _loads_strict(gate_s_path.read_text(encoding="utf-8"))
    gma = _loads_strict(gate_m_a100_path.read_text(encoding="utf-8"))
    gsk = gs.get("kernels") or []
    if (gs.get("status") != "PASS" or gs.get("toolchains") != ["12.8", "13.0"]
            or not _is_strict_int(gs.get("ptx_files")) or not _is_strict_int(gs.get("total"))
            or not _is_strict_int(gs.get("passed")) or gs.get("passed") != gs.get("total")
            or gs.get("ptx_files") != len(CANONICAL_GATE_S_KERNELS)
            or gs.get("total") != 2 * len(CANONICAL_GATE_S_KERNELS)
            or set(gsk) != CANONICAL_GATE_S_KERNELS
            or any((not _is_strict_int(gs.get(k)) or gs.get(k) != 0) for k in ("warns", "stacks", "spills", "fails"))):
        raise ValueError("Gate S receipt failed invariants")

    tools = gma.get("tools") or {}
    if (gma.get("status") != "PASS" or gma.get("cert_pass") is not True
            or gma.get("scope") != "cert_p1b_b2b_smoke_cg_patch_0"
            or not _is_strict_int(gma.get("cg_patch")) or gma.get("cg_patch") != 0
            or str(gma.get("gpu", "")) != "NVIDIA PG509-210"
            or gma.get("compute_capability") != "sm_80"
            or not _is_strict_int(gma.get("sm_count")) or gma.get("sm_count") != 108
            or gma.get("cert_binary_sha256") != disk_bins["cert_p1b_b2b"]
            or gma.get("rt_binary_sha256") != disk_bins["alien-ml-rt"]
            or any((not _is_strict_int(tools.get(t)) or tools.get(t) != 0) for t in ("memcheck", "racecheck", "initcheck", "synccheck"))):
        raise ValueError("Gate M A100 failed invariants")

    proj_gm_a = {
        "status": "PASS", "scope": "cert_p1b_b2b_smoke_cg_patch_0",
        "gpu": "NVIDIA PG509-210", "compute_capability": "sm_80", "sm_count": 108, "cg_patch": 0, "cert_pass": True,
        "cert_binary_sha256": disk_bins["cert_p1b_b2b"], "rt_binary_sha256": disk_bins["alien-ml-rt"],
        "tools": {t: 0 for t in ("memcheck", "racecheck", "initcheck", "synccheck")},
    }
    proj_gs = {
        "status": "PASS", "toolchains": ["12.8", "13.0"], "ptx_files": int(gs["ptx_files"]),
        "total": int(gs["total"]), "passed": int(gs["passed"]), "warns": 0, "stacks": 0, "spills": 0, "fails": 0,
        "kernels": sorted(gsk),
    }

    if (a_doc.get("benchmark_status") != "certified_public_pypi_pytorch"
            or a_doc.get("pytorch") != "2.11.0+cu128" or a_doc.get("cuda") != "12.8"
            or a_doc.get("triton") != "3.6.0" or a_doc.get("tf32_enabled") is not False):
        raise ValueError("A100: invalid software header")
    if not _valid_iso_utc(a_doc.get("date_utc")):
        raise ValueError("A100: invalid date_utc")
    mem = a_doc.get("total_memory_gib")
    if isinstance(mem, bool) or not isinstance(mem, (int, float)) or not math.isfinite(float(mem)) or not (78.0 <= float(mem) <= 82.0):
        raise ValueError("A100: invalid total_memory_gib")
    proj_wa = _validate_and_project_wheel_info(a_doc.get("torch_wheel"), live_wheel, "A100")
    gn, cc, sms, pci = a_doc.get("gpu"), a_doc.get("compute_capability"), a_doc.get("sm_count"), a_doc.get("pci_bus_id")
    pci_ok = (pci is None) or (isinstance(pci, str) and bool(_PCI_BUS_RE.fullmatch(pci)) and not pci.endswith(":00:00"))
    if gn != "NVIDIA PG509-210" or cc != "sm_80" or not _is_strict_int(sms) or sms != 108 or not pci_ok:
        raise ValueError("A100: invalid GPU identity")
    inter = a_doc.get("interleaving") or {}
    if (not _is_strict_int(inter.get("rounds")) or inter.get("rounds") != 6
            or not _is_strict_int(inter.get("trials_per_round")) or inter.get("trials_per_round") != 5
            or not _is_strict_int(inter.get("warmup_replays")) or inter.get("warmup_replays") != 20
            or not _is_strict_int(inter.get("reps_per_trial")) or inter.get("reps_per_trial") != 20
            or inter.get("round_order") != ROUND_ORDER):
        raise ValueError("A100: invalid interleaving")
    clk = a_doc.get("clock_telemetry")
    if not isinstance(clk, dict):
        raise ValueError("A100: missing clock_telemetry")
    def _ok_clk(v: Any) -> bool:
        return v is None or (_is_strict_int(v) and 100 <= v <= 4000)
    rs, re_ = clk.get("round_start_mhz"), clk.get("round_end_mhz")
    if (not _ok_clk(clk.get("pre_stabilization_mhz"))
            or not isinstance(rs, list) or len(rs) != 6 or not all(_ok_clk(x) for x in rs)
            or not isinstance(re_, list) or len(re_) != 6 or not all(_ok_clk(x) for x in re_)):
        raise ValueError(f"A100: invalid clock_telemetry {clk!r}")
    if a_doc.get("fresh_inductor_cache") is not True:
        raise ValueError("A100: fresh_inductor_cache must be True")

    def _val_rt(rtr: Any, flat: Any, rmeds: Any, tag: str) -> Tuple[List[List[float]], List[float], float]:
        if not isinstance(rtr, list) or len(rtr) != 6:
            raise ValueError(f"{tag}: need 6 rounds")
        cr: List[List[float]] = []
        rm: List[float] = []
        for blk in rtr:
            if not isinstance(blk, list) or len(blk) != 5:
                raise ValueError(f"{tag}: need 5 trials/round")
            cb = []
            for x in blk:
                if isinstance(x, bool) or not isinstance(x, (int, float)) or not math.isfinite(float(x)) or float(x) < 1.0:
                    raise ValueError(f"{tag}: invalid trial {x!r} (< 1.0 us)")
                cb.append(round(float(x), 3))
            cr.append(cb); rm.append(round(float(np.median(cb)), 3))
        concat = [x for blk in cr for x in blk]
        if flat is not None and (not isinstance(flat, list) or len(flat) != 30 or any(abs(a - float(b)) > 0.002 for a, b in zip(concat, flat))):
            raise ValueError(f"{tag}: flat trials mismatch")
        if rmeds is not None and (not isinstance(rmeds, list) or len(rmeds) != 6 or any(abs(a - float(b)) > 0.002 for a, b in zip(rm, rmeds))):
            raise ValueError(f"{tag}: round medians mismatch")
        med = float(np.median(concat))
        if max(concat) > 2.0 * med or max(rm) > 2.0 * float(np.median(rm)):
            raise ValueError(f"{tag}: trial/round spread > 2.0x")
        return cr, rm, med

    suites = a_doc.get("suites") or {}
    if set(suites.keys()) != set(CANONICAL_CELLS.keys()):
        raise ValueError("A100: suite keys mismatch")

    a_suites: Dict[str, List[Dict[str, Any]]] = {}
    for sk in ("recsys_e2e", "recsys_fullstack", "recsys_fullstack_v2"):
        rows = suites[sk]
        if not isinstance(rows, list) or [r.get("cell") for r in rows] != CANONICAL_CELLS[sk]:
            raise ValueError(f"A100.{sk}: cell list mismatch")
        crows: List[Dict[str, Any]] = []
        for row in rows:
            cid = row["cell"]
            _, _, b_req, l_seq, train = CELL_SPEC_MAP[cid]
            if (row.get("arch") != "sm_80" or row.get("kernel_backend") != "sm_80_ptx+cublaslt"
                    or row.get("graph_mechanism") != "plan_info_cgraph" or row.get("plan_info_checked") is not True
                    or not _is_strict_int(row.get("cgraph")) or row.get("cgraph") != 1
                    or not _is_strict_int(row.get("cg_patch")) or row.get("cg_patch") != 0
                    or not _is_strict_int(row.get("trials")) or row.get("trials") != 30
                    or not _is_strict_int(row.get("reps")) or row.get("reps") != 20):
                raise ValueError(f"A100.{sk}.{cid}: canonical metadata mismatch")
            a_rtr, a_rm, a_med = _val_rt(row.get("alien_round_trials_us"), row.get("alien_trials_us"), row.get("alien_round_medians_us"), f"A100.{cid}.alien")
            a_flat = [x for blk in a_rtr for x in blk]
            pt_arms = row.get("pt_arms")
            if not isinstance(pt_arms, dict) or set(pt_arms.keys()) != set(PT_ARMS_REQ):
                raise ValueError(f"A100.{cid}: pt_arms keys mismatch")
            c_arms: Dict[str, Dict[str, Any]] = {}
            ok_arms: Dict[str, float] = {}
            arm_rtrs: Dict[str, List[List[float]]] = {}
            for ak in PT_ARMS_REQ:
                av = pt_arms[ak]
                if not isinstance(av, dict) or av.get("status") != "ok":
                    raise ValueError(f"A100.{cid}.{ak}: arm must be ok")
                ar_rtr, ar_rm, ar_med = _val_rt(av.get("round_trials_us"), None, av.get("round_medians_us"), f"A100.{cid}.{ak}")
                if isinstance(av.get("us"), bool) or not isinstance(av.get("us"), (int, float)) or abs(round(ar_med, 3) - float(av["us"])) > 0.005:
                    raise ValueError(f"A100.{cid}.{ak}: us mismatch")
                gb = av.get("graph_breaks")
                exp_gb = 0 if ak == "eager_cudagraph" else CANONICAL_GRAPH_BREAKS[cid]
                rrl, rma = av.get("replay_rel_l2"), av.get("replay_max_abs")
                if (isinstance(gb, bool) or not isinstance(gb, int) or gb != exp_gb
                        or isinstance(rrl, bool) or not isinstance(rrl, (int, float)) or not math.isfinite(float(rrl)) or not (0.0 <= float(rrl) <= 0.03)
                        or isinstance(rma, bool) or not isinstance(rma, (int, float)) or not math.isfinite(float(rma)) or not (0.0 <= float(rma) <= 2.0)):
                    raise ValueError(f"A100.{cid}.{ak}: invalid gb/replay parity")
                ok_arms[ak] = round(ar_med, 3); arm_rtrs[ak] = ar_rtr
                c_arms[ak] = {
                    "status": "ok", "us": round(ar_med, 3), "round_trials_us": ar_rtr, "round_medians_us": ar_rm,
                    "graph_breaks": gb, "replay_rel_l2": round(float(rrl), 6), "replay_max_abs": round(float(rma), 6),
                }
            best_arm = min(ok_arms.items(), key=lambda kv: (kv[1], kv[0]))[0]
            if row.get("pt_best_arm") != best_arm:
                raise ValueError(f"A100.{cid}: pt_best_arm mismatch")
            p_rtr, p_rm, p_med = _val_rt(row.get("pt_round_trials_us"), row.get("pt_trials_us"), row.get("pt_round_medians_us"), f"A100.{cid}.pt")
            if p_rtr != arm_rtrs[best_arm]:
                raise ValueError(f"A100.{cid}: row pt_round_trials_us != selected arm")
            p_flat = [x for blk in p_rtr for x in blk]
            pr = row.get("parity_rel_l2")
            exp_outs = CANONICAL_OUTPUT_NAMES[cid]
            if not isinstance(pr, dict) or set(pr.keys()) != set(exp_outs):
                raise ValueError(f"A100.{cid}: parity_rel_l2 keys mismatch")
            c_pr = {}
            for pk in sorted(pr):
                pv = pr[pk]
                if pk in ("state_s1", "state_s2"):
                    ptol = 0.0
                elif pk in ("loss", "p_m_updated", "p_m_updated_s2"):
                    ptol = 0.005
                elif pk in (
                    "m_m_updated", "v_m_updated", "step_ctx", "delta_p_m", "delta_v_m",
                    "m_m_updated_s2", "v_m_updated_s2", "step_ctx_s2", "delta_p_m_s2", "delta_v_m_s2",
                ):
                    ptol = 0.015
                else:
                    ptol = 0.03
                if isinstance(pv, bool) or not isinstance(pv, (int, float)) or not math.isfinite(float(pv)) or not (0.0 <= float(pv) <= ptol):
                    raise ValueError(f"A100.{cid}: invalid parity_rel_l2[{pk}]={pv!r}")
                c_pr[pk] = round(float(pv), 6)
            cbytes = row.get("alien_copied_bytes_per_replay")
            if isinstance(cbytes, bool) or not isinstance(cbytes, int) or cbytes != CANONICAL_COPIED_BYTES[cid]:
                raise ValueError(f"A100.{cid}: invalid alien_copied_bytes_per_replay={cbytes!r}")
            sp, lo, hi = _bootstrap_ci_paired(p_rtr, a_rtr)
            comp = {
                "suite": sk, "cell": cid, "mode": "train" if train else "serve",
                "b_req": b_req, "seq_len": l_seq, "cands": b_req * l_seq,
                "arch": "sm_80", "kernel_backend": "sm_80_ptx+cublaslt",
                "graph_mechanism": "plan_info_cgraph", "plan_info_checked": True, "cgraph": 1, "cg_patch": 0,
                "alien_copied_bytes_per_replay": cbytes,
                "trials": 30, "reps": 20,
                "alien_us": round(a_med, 3), "alien_p95_us": round(float(np.percentile(a_flat, 95)), 3),
                "pt_us": round(p_med, 3), "pt_p95_us": round(float(np.percentile(p_flat, 95)), 3),
                "pt_best_arm": best_arm, "pt_eager_cg_us": ok_arms["eager_cudagraph"], "pt_arms": c_arms,
                "speedup": round(sp, 3), "ci95_lo": round(lo, 3), "ci95_hi": round(hi, 3), "status": _classify(sp, lo, hi),
                "parity_reference": "canonical_eager_cudagraph",
                "parity_rel_l2": c_pr, "max_rel_l2": round(max(c_pr.values()), 6),
                "alien_trials_us": a_flat, "pt_trials_us": p_flat,
                "alien_round_trials_us": a_rtr, "pt_round_trials_us": p_rtr,
                "alien_round_medians_us": a_rm, "pt_round_medians_us": p_rm,
            }
            crows.append({k: comp[k] for k in _ROW_KEY_ORDER})
        a_suites[sk] = crows

    def _sum(rows: List[Dict[str, Any]]) -> Dict[str, Any]:
        w = sum(1 for r in rows if r["status"] == "WIN")
        t = sum(1 for r in rows if r["status"] == "TIE")
        l = sum(1 for r in rows if r["status"] == "ACTIVE_WIP")
        gm = math.exp(sum(math.log(float(np.median(r["pt_trials_us"])) / float(np.median(r["alien_trials_us"]))) for r in rows) / len(rows))
        return {"total_cells": len(rows), "wins": w, "ties": t, "active_wip": l, "win_rate": f"{w}/{len(rows)} ({100.0 * w / len(rows):.1f}%)", "geomean_vs_best_pt": round(gm, 4)}

    a_all = [r for rows in a_suites.values() for r in rows]
    tot_par = sum(len(r["parity_rel_l2"]) for r in a_all)
    a_max_par = round(max(r["max_rel_l2"] for r in a_all), 6)
    gate_m_note = (
        "cert_p1b_b2b smoke scope (CUDA Graph capture enabled via rt-set-plan-cgraph, single execution "
        "per plan, no repeated timed replay, no cuBLASLt GEMMs; exercises all 10 Pure-Alien PTX pipeline "
        "kernel families plus rc_add2 and all 20 recsys_a100_fused_ptx kernels; cuBLASLt GEMM stages "
        f"parity-verified live across all {tot_par} parity checks on all 6 rounds in "
        "bench_p1b_b2b_pipelines_pt.py; verified 4/4 tools 0/0/0/0 on A100)."
    )
    proj_prov = {k: exp_m[k] for k in ("implementation", "reproduce_build", "closure_scope", "source_count", "closure_count", "source_manifest_sha256", "closure_manifest_sha256", "binary_manifest_sha256", "runner_sha256", "binary_files", "source_files", "closure_files")}
    proj_inter = {"schedule": "6 interleaved alternating suite rounds (PT->ALN, ALN->PT x3; 12 exposures)", "rounds": 6, "round_order": list(ROUND_ORDER), "trials_per_round": 5, "pooled_trials": 30, "warmup_replays": 20, "reps_per_trial": 20, "ci_method": "paired_block_bootstrap_2000"}

    a_comb_proto = (
        "Combined 15-cell A100 P1-B Batch-2B composed RecSys pipelines (recsys_e2e, recsys_fullstack, "
        "recsys_fullstack_v2; Pure-Alien PTX modules including recsys_a100_fused_ptx paired with cuBLASLt GEMMs): "
        "6 interleaved alternating suite rounds (PT->ALN, ALN->PT x3; 5 trials/round = 30 pooled trials/side; "
        "20 warmup replays; 20 reps/trial; paired-block 2000-resample bootstrap CI; WIN if speedup>=1.03 and ci95_lo>1.0, "
        "ACTIVE_WIP if speedup<=0.97 or ci95_hi<1.0, else TIE), allow_tf32=False, live PLAN_INFO cgraph=1 cg_patch=0, "
        "ALIEN_ML_LT_TUNE_MIN_HITS=1, fresh empty per-run Inductor/Triton caches, matched 1-to-1 backward weight "
        f"gradients audited on both compiled arms ({tot_par} live float64 parity checks on all 6 rounds, "
        f"observed max_rel_l2={a_max_par:.6f})."
    )
    a_comb = {
        "schema": "alien_ml_p1b_b2b_pipelines_pure_aln_v2",
        "date_utc": str(a_doc["date_utc"]), "benchmark_status": "certified_public_pypi_pytorch",
        "gpu": str(a_doc["gpu"]), "compute_capability": "sm_80", "sm_count": 108,
        "total_memory_gib": round(float(a_doc["total_memory_gib"]), 2), "pci_bus_id": a_doc["pci_bus_id"],
        "pytorch": "2.11.0+cu128", "cuda": "12.8", "triton": "3.6.0", "tf32_enabled": False,
        "torch_wheel": proj_wa, "interleaving": proj_inter, "clock_telemetry": a_doc["clock_telemetry"],
        "fresh_inductor_cache": True, "provenance": proj_prov, "raw_capture_sha256": a_sha,
        "protocol": a_comb_proto, "summary": _sum(a_all),
        "certification": {
            "pure_alien_gpu": False, "execution_scope": "mixed_pure_alien_ptx_and_cublaslt_pipelines",
            "module_counts_by_suite": SUITE_MODULE_COUNTS,
            "parity_checks_verified": tot_par, "max_parity_rel_l2": a_max_par,
            "cu_budget": 0, "graph_mechanism": "plan_info_cgraph", "cg_patch": 0,
            "gate_m_scope_note": gate_m_note, "gate_s_ptxas_12_8_and_13_0": proj_gs, "gate_m_compute_sanitizer": proj_gm_a,
        },
        "suites": a_suites,
    }
    staged: Dict[pathlib.Path, Dict[str, Any]] = {
        repo / "bench/ml/results/results_a100_p1b_b2b_pipelines_pure_aln.json": a_comb,
    }
    h_existing = {}
    hp = repo / "bench/ml/results/results_h100_p1b_b2b_pipelines_pure_aln.json"
    if hp.is_file():
        h_existing = json.loads(hp.read_text(encoding="utf-8")).get("suites") or {}
    for sk in ("recsys_e2e", "recsys_fullstack", "recsys_fullstack_v2"):
        mc = SUITE_MODULE_COUNTS[sk]
        sk_max_par = round(max(r["max_rel_l2"] for r in a_suites[sk]), 6)
        sk_tot_par = sum(len(r["parity_rel_l2"]) for r in a_suites[sk])
        other_sum = _sum(h_existing[sk]) if sk in h_existing else {}
        sdoc = {
            "schema": f"alien_ml_a100_{sk}_pure_aln_v2",
            "suite": sk, "date_utc": str(a_doc["date_utc"]),
            "benchmark_status": "certified_public_pypi_pytorch",
            "hardware": {
                "gpu": str(a_doc["gpu"]), "compute_capability": "sm_80", "sm_count": 108,
                "total_memory_gib": round(float(a_doc["total_memory_gib"]), 2),
                "pci_bus_id": a_doc["pci_bus_id"], "allocation": "single_gpu_captured_108sm",
            },
            "software": {"pytorch_version": "2.11.0+cu128", "cuda_version": "12.8", "triton_version": "3.6.0", "tf32_enabled": False, "torch_wheel": proj_wa},
            "interleaving": proj_inter, "clock_telemetry": a_doc["clock_telemetry"],
            "fresh_inductor_cache": True, "provenance": proj_prov, "raw_capture_sha256": a_sha,
            "certification": {
                "pure_alien_gpu": False, "execution_scope": "mixed_pure_alien_ptx_and_cublaslt_pipelines",
                "ptx_modules_serve": mc["serve"], "ptx_modules_train": mc["train"],
                "parity_checks_verified": sk_tot_par, "max_parity_rel_l2": sk_max_par,
                "cu_budget": 0, "graph_mechanism": "plan_info_cgraph", "cg_patch": 0,
                "device_capability": "sm_80", "gate_m_scope_note": gate_m_note,
                "gate_s_ptxas_12_8_and_13_0": proj_gs, "gate_m_compute_sanitizer": proj_gm_a,
                "companion_other_arch_summary": other_sum,
            },
            "protocol": a_comb_proto,
            "summary": _sum(a_suites[sk]),
            "rows": a_suites[sk],
        }
        staged[repo / f"bench/ml/results/results_a100_{sk}_pure_aln.json"] = sdoc

    for dp, sobj in staged.items():
        _assert_no_local_paths(sobj, dp.name)
        payload = _dumps_compact(sobj)
        if _LOCAL_PATH_RE.search(payload):
            raise ValueError(f"Public-scope hygiene violation in {dp.name}")
        dp.write_text(payload, encoding="utf-8")
    as_ = _sum(a_all)
    print(f"B2B_A100_REDUCED_OK: A100={as_['win_rate']} gm={as_['geomean_vs_best_pt']}x")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=["write_manifest", "run_full", "reduce", "reduce_a100"], default="run_full")
    ap.add_argument("--repo", default=str(pathlib.Path(__file__).resolve().parents[3]))
    ap.add_argument("--bins", required=True)
    ap.add_argument("--out", default="")
    ap.add_argument("--h100-raw", default="")
    ap.add_argument("--a100-raw", default="")
    ap.add_argument("--h100-log", default="")
    ap.add_argument("--a100-log", default="")
    ap.add_argument("--gate-s-json", default="")
    ap.add_argument("--gate-m-h100-json", default="")
    ap.add_argument("--gate-m-a100-json", default="")
    ap.add_argument("--warmup", type=int, default=20)
    ap.add_argument("--reps", type=int, default=20)
    args = ap.parse_args()
    if args.mode == "write_manifest":
        m = compute_b2b_manifest(pathlib.Path(args.repo).resolve(), pathlib.Path(args.bins).resolve())
        pathlib.Path(args.out).write_text(json.dumps(m, indent=2) + "\n", encoding="utf-8")
        print(f"WROTE_B2B_MANIFEST: {args.out}")
    elif args.mode == "reduce":
        if not args.h100_log or not args.a100_log:
            raise SystemExit("--h100-log and --a100-log are required")
        _validate_and_reduce_b2b(
            pathlib.Path(args.repo).resolve(), pathlib.Path(args.bins).resolve(),
            pathlib.Path(args.h100_raw), pathlib.Path(args.a100_raw),
            pathlib.Path(args.h100_log), pathlib.Path(args.a100_log),
            pathlib.Path(args.gate_s_json), pathlib.Path(args.gate_m_h100_json), pathlib.Path(args.gate_m_a100_json),
        )
    elif args.mode == "reduce_a100":
        if not args.a100_log:
            raise SystemExit("--a100-log is required")
        _validate_and_reduce_b2b_a100_only(
            pathlib.Path(args.repo).resolve(), pathlib.Path(args.bins).resolve(),
            pathlib.Path(args.a100_raw), pathlib.Path(args.a100_log),
            pathlib.Path(args.gate_s_json), pathlib.Path(args.gate_m_a100_json),
        )
    else:
        run_full_suite(pathlib.Path(args.bins).resolve(), pathlib.Path(args.out).resolve() if args.out else None, args.warmup, args.reps)


if __name__ == "__main__":
    main()
