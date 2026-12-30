#!/usr/bin/env python3
"""Dual-Arch (A100 sm_80 + Hopper H100 sm_90) Pure-Alien Tier P1-B Batch 2A
Interleaved Orchestrator, Unweakened PyTorch CUDA-Graph Comparator (Eager CG +
torch.compile default & max-autotune-no-cudagraphs), Live Float64 Whole-Tensor
Parity Verifier, and Fail-Closed Deterministic Reducer for all 29 canonical cells:
  - recsys_cross  (7 cells: 4 Low-Rank DCN-v2 + 3 Dense Bilinear-FM; mixed PTX+cuBLASLt & Pure-Alien BF16 TC)
  - recsys_mmoe   (8 cells: Fused Multi-Task MMoE/PLE Gate + Combine; 100% Pure-Alien PTX)
  - recsys_loss   (6 cells: Fused Multi-Task BCE & Focal Loss + Calibration; 100% Pure-Alien PTX)
  - listwise_attn (8 cells: Short-List Self-Attention & PMA Cross-Attention; 100% Pure-Alien PTX)
"""

from __future__ import annotations

import time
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

CANONICAL_CELLS: Dict[str, List[str]] = {
    "recsys_cross": [
        "dcn_lr2_bf16_b4096_d1024_r128_fwd",
        "dcn_lr2_bf16_b4096_d1024_r128_train",
        "dcn_lr2_silu_bf16_b4096_d1024_r128_train",
        "dcn_lr2_bf16_b4096_d2048_r256_train",
        "bfm_bf16_b4096_d1024_r128_fwd",
        "bfm_bf16_b4096_d1024_r128_train",
        "bfm_f32_b4096_d1024_r128_train",
    ],
    "recsys_mmoe": [
        "mmoe_b4096_t4_e6_h512_bf16_fwd",
        "mmoe_b4096_t4_e6_h512_bf16_train",
        "mmoe_b4096_t7_e6_h512_bf16_fwd",
        "mmoe_b4096_t7_e6_h512_bf16_train",
        "mmoe_b2048_t15_e8_h512_bf16_fwd",
        "mmoe_b2048_t15_e8_h512_bf16_train",
        "mmoe_b2048_t7_e6_h512_f32_fwd",
        "mmoe_b2048_t7_e6_h512_f32_train",
    ],
    "recsys_loss": [
        "bce_f32_b4096_t7",
        "bce_bf16_b4096_t8",
        "bce_f32_b10240_t3",
        "focal_f32_b4096_t7",
        "focal_bf16_b4096_t8",
        "focal_f32_b10240_t3",
    ],
    "listwise_attn": [
        "self_20x20_d64_bf16_fwd",
        "self_20x20_d64_bf16_train",
        "self_15x15_d64_bf16_fwd",
        "self_15x15_d64_bf16_train",
        "self_20x20_d64_f32_train",
        "pma_16x128_d64_bf16_fwd",
        "pma_32x256_d128_bf16_fwd",
        "pma_32x256_d128_bf16_train",
    ],
}

DCN_SPECS = [
    ("dcn_lr2_bf16_b4096_d1024_r128_fwd", "bf16", "none", 4096, 1024, 128, 2, False),
    ("dcn_lr2_bf16_b4096_d1024_r128_train", "bf16", "none", 4096, 1024, 128, 2, True),
    ("dcn_lr2_silu_bf16_b4096_d1024_r128_train", "bf16", "silu", 4096, 1024, 128, 2, True),
    ("dcn_lr2_bf16_b4096_d2048_r256_train", "bf16", "none", 4096, 2048, 256, 2, True),
]
BFM_SPECS = [
    ("bfm_bf16_b4096_d1024_r128_fwd", "bf16", 4096, 1024, 128, False),
    ("bfm_bf16_b4096_d1024_r128_train", "bf16", 4096, 1024, 128, True),
    ("bfm_f32_b4096_d1024_r128_train", "f32", 4096, 1024, 128, True),
]
MMOE_SPECS = [
    ("mmoe_b4096_t4_e6_h512_bf16_fwd", "bf16", False, 4096, 4, 6, 512),
    ("mmoe_b4096_t4_e6_h512_bf16_train", "bf16", True, 4096, 4, 6, 512),
    ("mmoe_b4096_t7_e6_h512_bf16_fwd", "bf16", False, 4096, 7, 6, 512),
    ("mmoe_b4096_t7_e6_h512_bf16_train", "bf16", True, 4096, 7, 6, 512),
    ("mmoe_b2048_t15_e8_h512_bf16_fwd", "bf16", False, 2048, 15, 8, 512),
    ("mmoe_b2048_t15_e8_h512_bf16_train", "bf16", True, 2048, 15, 8, 512),
    ("mmoe_b2048_t7_e6_h512_f32_fwd", "f32", False, 2048, 7, 6, 512),
    ("mmoe_b2048_t7_e6_h512_f32_train", "f32", True, 2048, 7, 6, 512),
]
LOSS_SPECS = [
    ("bce_f32_b4096_t7", "f32", False, 4096, 7),
    ("bce_bf16_b4096_t8", "bf16", False, 4096, 8),
    ("bce_f32_b10240_t3", "f32", False, 10240, 3),
    ("focal_f32_b4096_t7", "f32", True, 4096, 7),
    ("focal_bf16_b4096_t8", "bf16", True, 4096, 8),
    ("focal_f32_b10240_t3", "f32", True, 10240, 3),
]
LA_SPECS = [
    ("self_20x20_d64_bf16_fwd", "bf16", False, 2048, 4, 20, 20, 64),
    ("self_20x20_d64_bf16_train", "bf16", True, 2048, 4, 20, 20, 64),
    ("self_15x15_d64_bf16_fwd", "bf16", False, 2048, 4, 15, 15, 64),
    ("self_15x15_d64_bf16_train", "bf16", True, 2048, 4, 15, 15, 64),
    ("self_20x20_d64_f32_train", "f32", True, 2048, 4, 20, 20, 64),
    ("pma_16x128_d64_bf16_fwd", "bf16", False, 2048, 4, 16, 128, 64),
    ("pma_32x256_d128_bf16_fwd", "bf16", False, 1024, 4, 32, 256, 128),
    ("pma_32x256_d128_bf16_train", "bf16", True, 1024, 4, 32, 256, 128),
]

CANONICAL_SOURCE_FILES = frozenset({
    "lib/ml/cuda_ops_mods/cuda_bfm_tc.aln",
    "lib/ml/cuda_recsys_mods/cuda_listwise_attn.aln",
    "lib/ml/cuda_recsys_mods/cuda_listwise_attn_tc.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_cross.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_loss.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_mmoe.aln",
    "bench/ml/recsys_p1b/cuda_b2a_loss_opt.aln",
    "bench/ml/recsys_p1b/cuda_b2a_mmoe_opt.aln",
    "bench/ml/recsys_p1b/cuda_b2a_mmoe_tc.aln",
    "bench/ml/recsys_p1b/cuda_b2a_cross_opt.aln",
    "bench/ml/recsys_p1b/cuda_b2a_cross_fused.aln",
})

CANONICAL_CLOSURE_FILES = frozenset(CANONICAL_SOURCE_FILES | {
    "bench/ml/recsys_p1b/bench_p1b_b2a_pure_aln.aln",
    "bench/ml/recsys_p1b/bench_p1b_b2a_pure_aln_pt.py",
    "bench/ml/recsys_p1b/test_p1b_b2a_pure_aln_cert.aln",
})

CANONICAL_BINARY_FILES = frozenset({
    "alien-ml-rt",
    "bench_p1b_b2a_pure_aln",
})

CANONICAL_GATE_S_KERNELS = frozenset({
    f"{a}_{k}"
    for a in ("sm_80", "sm_90")
    for k in (
        "rc_cross_fwd_bf16_none", "rc_cross_fwd_bf16_silu",
        "rc_cross_bwd_bf16_none", "rc_cross_bwd_bf16_silu",
        "rc_colsum_s2_bf16", "rc_add2_bf16", "rc_sq_f32",
        "rc_bfm_combine_f32", "rc_bfm_bwd_prep_f32", "rc_bfm_bwd_merge_f32",
        "bfm_tc_fwd_bf16_infer", "bfm_tc_fwd_bf16_train",
        "bfm_tc_bwd_dx_bf16", "bfm_tc_bwd_dv_s1_bf16", "bfm_tc_bwd_dv_s2_bf16",
        "rmmoe_fwd_f32", "rmmoe_bwd_f32", "rmmoe_fwd_bf16", "rmmoe_bwd_bf16", "rmmoe_tc_fwd_bf16",
        "rl_bce_f32", "rl_bce_bf16", "rl_focal_f32", "rl_focal_bf16", "rl_reduce",
        "lw_attn_fwd_bf16_d64", "lw_attn_bwd_dq_bf16_d64", "lw_attn_bwd_dkv_bf16_d64",
        "lw_attn_fwd_bf16_d128", "lw_attn_bwd_dq_bf16_d128", "lw_attn_bwd_dkv_bf16_d128",
        "lw_attn_fwd_f32_d64", "lw_attn_bwd_dq_f32_d64", "lw_attn_bwd_dkv_f32_d64",
        "b2a_rl_bce_fb_f32", "b2a_rl_bce_fb_bf16", "b2a_rl_focal_fb_f32", "b2a_rl_focal_fb_bf16", "b2a_rl_stats_reduce_f32",
        "b2a_mmoe_fwd_bf16", "b2a_mmoe_fwd_f32", "b2a_mmoe_bwd_f32", "b2a_mmoe_tc_bwd_bf16",
        "b2a_bfm_dv_s2_bf16", "b2a_bfm_f32_comb_prep", "b2a_bfm_f32_bwd_merge", "b2a_bfm_f32_bwd_dx",
        "b2a_dcn_hv_none_infer_bf16", "b2a_dcn_hv_none_train_bf16", "b2a_dcn_hv_silu_train_bf16", "b2a_dcn_dh_ut_acc_bf16",
        "b2a_dcn_colsum_bf16",
        "b2a_dcn_l1_fb_none_bf16", "b2a_dcn_l1_fb_silu_bf16", "b2a_dcn_bwd0_none_bf16", "b2a_dcn_bwd0_silu_bf16",
    )
})

_CANONICAL_BACKEND_SUFFIX: Dict[str, str] = {
    "dcn_lr2_bf16_b4096_d1024_r128_fwd": "ptx+cublaslt",
    "dcn_lr2_bf16_b4096_d1024_r128_train": "ptx+cublaslt",
    "dcn_lr2_silu_bf16_b4096_d1024_r128_train": "ptx+cublaslt",
    "dcn_lr2_bf16_b4096_d2048_r256_train": "ptx+cublaslt",
    "bfm_bf16_b4096_d1024_r128_fwd": "ptx_tc",
    "bfm_bf16_b4096_d1024_r128_train": "ptx_tc",
    "bfm_f32_b4096_d1024_r128_train": "ptx+cublaslt",
    "mmoe_b4096_t4_e6_h512_bf16_fwd": "ptx",
    "mmoe_b4096_t4_e6_h512_bf16_train": "ptx",
    "mmoe_b4096_t7_e6_h512_bf16_fwd": "ptx",
    "mmoe_b4096_t7_e6_h512_bf16_train": "ptx",
    "mmoe_b2048_t15_e8_h512_bf16_fwd": "ptx",
    "mmoe_b2048_t15_e8_h512_bf16_train": "ptx",
    "mmoe_b2048_t7_e6_h512_f32_fwd": "ptx",
    "mmoe_b2048_t7_e6_h512_f32_train": "ptx",
    "bce_f32_b4096_t7": "ptx",
    "bce_bf16_b4096_t8": "ptx",
    "bce_f32_b10240_t3": "ptx",
    "focal_f32_b4096_t7": "ptx",
    "focal_bf16_b4096_t8": "ptx",
    "focal_f32_b10240_t3": "ptx",
    "self_20x20_d64_bf16_fwd": "ptx_tc",
    "self_20x20_d64_bf16_train": "ptx_tc",
    "self_15x15_d64_bf16_fwd": "ptx_tc",
    "self_15x15_d64_bf16_train": "ptx_tc",
    "self_20x20_d64_f32_train": "ptx",
    "pma_16x128_d64_bf16_fwd": "ptx_tc",
    "pma_32x256_d128_bf16_fwd": "ptx_tc",
    "pma_32x256_d128_bf16_train": "ptx_tc",
}

_ROW_KEY_ORDER: Tuple[str, ...] = (
    "cell", "arch", "kernel_backend",
    "graph_mechanism", "graph_captured", "zero_staging_copies",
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

CANONICAL_OUTPUT_NAMES: Dict[str, Tuple[str, ...]] = {
    "dcn_lr2_bf16_b4096_d1024_r128_fwd": ("out",),
    "dcn_lr2_bf16_b4096_d1024_r128_train": ("out", "dx0", "l0_du", "l0_dv", "l0_db", "l1_du", "l1_dv", "l1_db"),
    "dcn_lr2_silu_bf16_b4096_d1024_r128_train": ("out", "dx0", "l0_du", "l0_dv", "l0_db", "l0_dg", "l1_du", "l1_dv", "l1_db", "l1_dg"),
    "dcn_lr2_bf16_b4096_d2048_r256_train": ("out", "dx0", "l0_du", "l0_dv", "l0_db", "l1_du", "l1_dv", "l1_db"),
    "bfm_bf16_b4096_d1024_r128_fwd": ("out",),
    "bfm_bf16_b4096_d1024_r128_train": ("out", "dx", "dv"),
    "bfm_f32_b4096_d1024_r128_train": ("out", "dx", "dv"),
    "mmoe_b4096_t4_e6_h512_bf16_fwd": ("out", "gate_probs"),
    "mmoe_b4096_t4_e6_h512_bf16_train": ("out", "gate_probs", "d_experts", "d_gate_logits"),
    "mmoe_b4096_t7_e6_h512_bf16_fwd": ("out", "gate_probs"),
    "mmoe_b4096_t7_e6_h512_bf16_train": ("out", "gate_probs", "d_experts", "d_gate_logits"),
    "mmoe_b2048_t15_e8_h512_bf16_fwd": ("out", "gate_probs"),
    "mmoe_b2048_t15_e8_h512_bf16_train": ("out", "gate_probs", "d_experts", "d_gate_logits"),
    "mmoe_b2048_t7_e6_h512_f32_fwd": ("out", "gate_probs"),
    "mmoe_b2048_t7_e6_h512_f32_train": ("out", "gate_probs", "d_experts", "d_gate_logits"),
    "bce_f32_b4096_t7": ("d_logits", "task_stats", "total_loss"),
    "bce_bf16_b4096_t8": ("d_logits", "task_stats", "total_loss"),
    "bce_f32_b10240_t3": ("d_logits", "task_stats", "total_loss"),
    "focal_f32_b4096_t7": ("d_logits", "task_stats", "total_loss"),
    "focal_bf16_b4096_t8": ("d_logits", "task_stats", "total_loss"),
    "focal_f32_b10240_t3": ("d_logits", "task_stats", "total_loss"),
    "self_20x20_d64_bf16_fwd": ("o", "lse"),
    "self_20x20_d64_bf16_train": ("o", "lse", "dq", "dk", "dv"),
    "self_15x15_d64_bf16_fwd": ("o", "lse"),
    "self_15x15_d64_bf16_train": ("o", "lse", "dq", "dk", "dv"),
    "self_20x20_d64_f32_train": ("o", "lse", "dq", "dk", "dv"),
    "pma_16x128_d64_bf16_fwd": ("o", "lse"),
    "pma_32x256_d128_bf16_fwd": ("o", "lse"),
    "pma_32x256_d128_bf16_train": ("o", "lse", "dq", "dk", "dv"),
}

CANONICAL_COPIED_BYTES: Dict[str, int] = {
    c: 0 for cells in CANONICAL_CELLS.values() for c in cells
}

_GB1_CELLS = frozenset({
    "bce_f32_b4096_t7", "bce_bf16_b4096_t8", "bce_f32_b10240_t3",
    "focal_f32_b4096_t7", "focal_bf16_b4096_t8", "focal_f32_b10240_t3",
    "self_20x20_d64_bf16_fwd", "self_20x20_d64_bf16_train",
    "self_15x15_d64_bf16_fwd", "self_15x15_d64_bf16_train",
    "self_20x20_d64_f32_train",
})

CANONICAL_GRAPH_BREAKS: Dict[str, int] = {
    c: (1 if c in _GB1_CELLS else 0)
    for cells in CANONICAL_CELLS.values()
    for c in cells
}

_DISCLOSED_H100_MAX_AUTOTUNE_PARITY_CELLS = frozenset({
    "bfm_bf16_b4096_d1024_r128_fwd",
    "bfm_bf16_b4096_d1024_r128_train",
})
_PCI_BUS_RE = re.compile(r"^[0-9a-fA-F]{4,8}:[0-9a-fA-F]{2}:[0-9a-fA-F]{2}$", re.ASCII)


def _loads_strict(text: str) -> Any:
    """Strict JSON loader rejecting duplicate object keys and NaN/Infinity constants."""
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
            raise ValueError(f"Public-scope hygiene violation: local path leaked at {where}: {obj!r}")
    elif isinstance(obj, dict):
        for k, v in obj.items():
            if isinstance(k, str) and _LOCAL_PATH_RE.search(k):
                raise ValueError(f"Public-scope hygiene violation: local path leaked in key {where}.{k!r}")
            _assert_no_local_paths(v, f"{where}.{k}")
    elif isinstance(obj, (list, tuple)):
        for idx, item in enumerate(obj):
            _assert_no_local_paths(item, f"{where}[{idx}]")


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
    tw = _dist_raw_provenance("torch")
    tr = _dist_raw_provenance("triton")
    return {
        "dist_origin": "official_pytorch_cu128_wheel_installed_dist_info",
        "provenance_note": (
            "Raw-byte hashes of installed dist-info RECORD/METADATA/WHEEL files; "
            "original .whl archives are not retained after pip install."
        ),
        "torch_version": torch.__version__,
        **tw,
        "triton": tr,
    }


def _triton_version() -> str:
    try:
        import triton
        return str(triton.__version__)
    except Exception:
        return "unknown"


def _active_gpu_uuid() -> Optional[str]:
    try:
        u = getattr(torch.cuda.get_device_properties(0), "uuid", None)
        if u is not None:
            s = str(u).strip()
            if s:
                return s if s.startswith("GPU-") else f"GPU-{s}"
    except Exception:
        pass
    return None


def _gpu_pci_bus_id() -> Optional[str]:
    u = _active_gpu_uuid()
    if not u:
        return None
    try:
        out = subprocess.check_output(
            ["nvidia-smi", "-i", u, "--query-gpu=pci.bus_id", "--format=csv,noheader"],
            text=True,
            timeout=10,
        ).strip().splitlines()
        if out:
            val = out[0].strip().split(".")[0]
            if _PCI_BUS_RE.fullmatch(val) and not val.endswith(":00:00"):
                return val
    except Exception:
        pass
    return None


def _gpu_sm_clock_mhz() -> Optional[int]:
    u = _active_gpu_uuid()
    if not u:
        return None
    try:
        out = subprocess.check_output(
            ["nvidia-smi", "-i", u, "--query-gpu=clocks.sm", "--format=csv,noheader,nounits"],
            text=True,
            timeout=10,
        ).strip().splitlines()
        if out:
            return int(out[0].strip())
    except Exception:
        pass
    return None


def _save_t(t: torch.Tensor, path: pathlib.Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tc = t.detach().cpu().contiguous()
    if tc.dtype == torch.bfloat16:
        path.write_bytes(tc.view(torch.uint16).numpy().tobytes())
    else:
        path.write_bytes(tc.numpy().tobytes())


def _load_t(path: pathlib.Path, shape: Tuple[int, ...], dtype: torch.dtype) -> torch.Tensor:
    raw = path.read_bytes()
    if dtype == torch.bfloat16:
        arr = np.frombuffer(raw, dtype=np.uint16).copy()
        return torch.from_numpy(arr).view(torch.bfloat16).reshape(shape)
    np_dt = {torch.float32: np.float32, torch.float16: np.float16}[dtype]
    arr = np.frombuffer(raw, dtype=np_dt).copy()
    return torch.from_numpy(arr).reshape(shape)


def _rel_l2_and_max_abs(got: torch.Tensor, ref: torch.Tensor) -> Tuple[float, float]:
    g = got.detach().cpu().to(torch.float64).reshape(-1)
    r = ref.detach().cpu().to(torch.float64).reshape(-1)
    if not torch.isfinite(g).all() or not torch.isfinite(r).all():
        return float("inf"), float("inf")
    diff = g - r
    denom = torch.linalg.norm(r).item()
    num = torch.linalg.norm(diff).item()
    return num / max(denom, 1e-12), float(diff.abs().max().item()) if diff.numel() else 0.0


def _bootstrap_ci_paired(pt_rounds: List[List[float]], aln_rounds: List[List[float]], n_boot: int = 2000) -> Tuple[float, float, float]:
    """Paired-block bootstrap preserving round pairing across the 6 alternating rounds."""
    rng = np.random.default_rng(20261226)
    p_arr = np.asarray(pt_rounds, dtype=np.float64)
    a_arr = np.asarray(aln_rounds, dtype=np.float64)
    n_r, n_t = p_arr.shape
    pt_med = float(np.median(p_arr.reshape(-1)))
    aln_med = float(np.median(a_arr.reshape(-1)))
    sp = pt_med / aln_med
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


def _torch_dt(dts: str) -> torch.dtype:
    return {"f32": torch.float32, "bf16": torch.bfloat16, "f16": torch.float16}[dts]


def compute_b2a_manifest(repo_root: pathlib.Path, bins_dir: pathlib.Path) -> Dict[str, Any]:
    files: Dict[str, str] = {}
    cfiles: Dict[str, str] = {}
    for rel in sorted(CANONICAL_CLOSURE_FILES):
        p = repo_root / rel
        if not p.is_file():
            raise RuntimeError(f"Missing Batch 2A closure file: {p}")
        h = hashlib.sha256(p.read_bytes()).hexdigest()
        cfiles[rel] = h
        if rel in CANONICAL_SOURCE_FILES:
            files[rel] = h
    bfiles: Dict[str, str] = {}
    for bname in sorted(CANONICAL_BINARY_FILES):
        bp = bins_dir / bname
        if not bp.is_file():
            raise RuntimeError(f"Missing staged Batch 2A binary: {bp}")
        bfiles[bname] = hashlib.sha256(bp.read_bytes()).hexdigest()
    hs = hashlib.sha256()
    for rel in sorted(files):
        hs.update(f"{rel}:{files[rel]}\n".encode())
    hc = hashlib.sha256()
    for rel in sorted(cfiles):
        hc.update(f"{rel}:{cfiles[rel]}\n".encode())
    hb = hashlib.sha256()
    for bn in sorted(bfiles):
        hb.update(f"{bn}:{bfiles[bn]}\n".encode())
    return {
        "implementation": (
            "0 non-.aln LOC growth under ext/ml/; 24/29 Batch-2A cells run 100% Pure-Alien (.aln -> PTX) "
            "kernels (all 8 recsys_mmoe, all 6 recsys_loss, all 8 listwise_attn, and both BF16 Bilinear-FM "
            "cells); the remaining 5/29 recsys_cross cells (4 DCN-v2 + 1 FP32 Bilinear-FM) combine Pure-Alien "
            "PTX fused ops with cuBLASLt GEMM stages (tagged arch_ptx+cublaslt per row)."
        ),
        "reproduce_build": (
            "make ml-runtime && ./build/alien --lib-dir lib --lib-dir lib/ml/cuda_recsys_mods "
            "--lib-dir lib/ml/cuda_ops_mods --lib-dir lib/ptx_mods --lib-dir bench/ml/recsys_p1b "
            "--file bench/ml/recsys_p1b/bench_p1b_b2a_pure_aln.aln --bin <out>"
        ),
        "closure_scope": (
            "14 selected Batch-2A files (11 kernel modules plus benchmark driver, Python orchestrator/reducer, "
            "and sanitizer cert driver); compiled executables alien-ml-rt, bench_p1b_b2a_pure_aln, and "
            "cert_p1b_b2a are independently bound by whole-binary SHA-256 across bins-dir, checkout, raw "
            "captures, and Gate M receipts."
        ),
        "source_count": len(files),
        "closure_count": len(cfiles),
        "source_manifest_sha256": hs.hexdigest(),
        "closure_manifest_sha256": hc.hexdigest(),
        "binary_manifest_sha256": hb.hexdigest(),
        "runner_sha256": cfiles["bench/ml/recsys_p1b/bench_p1b_b2a_pure_aln_pt.py"],
        "files": files,
        "closure_files": cfiles,
        "binary_files": bfiles,
    }


def _verify_manifest(
    manifest: Dict[str, Any],
    runner_sha: str,
    repo_root: Optional[pathlib.Path] = None,
    bins_dir: Optional[pathlib.Path] = None,
) -> None:
    if not _valid_sha256(runner_sha):
        raise ValueError(f"Invalid runner_sha: {runner_sha!r}")
    if manifest.get("runner_sha256") != runner_sha:
        raise ValueError(f"Manifest runner_sha256 mismatch: {manifest.get('runner_sha256')!r} != {runner_sha}")
    files = manifest.get("files")
    cfiles = manifest.get("closure_files")
    bfiles = manifest.get("binary_files")
    if not isinstance(files, dict) or not isinstance(cfiles, dict) or not isinstance(bfiles, dict):
        raise ValueError("Manifest missing files / closure_files / binary_files")
    if set(files.keys()) != CANONICAL_SOURCE_FILES or set(cfiles.keys()) != CANONICAL_CLOSURE_FILES or set(bfiles.keys()) != CANONICAL_BINARY_FILES:
        raise ValueError("Manifest canonical file/binary set mismatch")
    if manifest.get("source_count") != len(files) or manifest.get("closure_count") != len(cfiles):
        raise ValueError("Manifest count mismatch")
    for k, v in files.items():
        if not _valid_sha256(v) or cfiles.get(k) != v:
            raise ValueError(f"Manifest source digest mismatch for {k}")
    for k, v in cfiles.items():
        if not _valid_sha256(v):
            raise ValueError(f"Manifest closure digest invalid for {k}")
    for k, v in bfiles.items():
        if not _valid_sha256(v):
            raise ValueError(f"Manifest binary digest invalid for {k}")
    if cfiles.get("bench/ml/recsys_p1b/bench_p1b_b2a_pure_aln_pt.py") != runner_sha:
        raise ValueError("Manifest closure_files runner SHA mismatch")
    hs = hashlib.sha256()
    for rel in sorted(files):
        hs.update(f"{rel}:{files[rel]}\n".encode())
    hc = hashlib.sha256()
    for rel in sorted(cfiles):
        hc.update(f"{rel}:{cfiles[rel]}\n".encode())
    hb = hashlib.sha256()
    for bn in sorted(bfiles):
        hb.update(f"{bn}:{bfiles[bn]}\n".encode())
    if hs.hexdigest() != manifest.get("source_manifest_sha256"):
        raise ValueError("Manifest source_manifest_sha256 mismatch")
    if hc.hexdigest() != manifest.get("closure_manifest_sha256"):
        raise ValueError("Manifest closure_manifest_sha256 mismatch")
    if hb.hexdigest() != manifest.get("binary_manifest_sha256"):
        raise ValueError("Manifest binary_manifest_sha256 mismatch")
    if repo_root is not None and ((repo_root / ".git").exists() or ((repo_root / "lib").is_dir() and (repo_root / "bench").is_dir())):
        for rel, exp in cfiles.items():
            p = repo_root / rel
            if not p.is_file():
                raise ValueError(f"Missing closure file on disk: {p}")
            if hashlib.sha256(p.read_bytes()).hexdigest() != exp:
                raise ValueError(f"Disk SHA mismatch for {rel}")
    if bins_dir is not None:
        for bn, exp in bfiles.items():
            bp = bins_dir / bn
            if not bp.is_file():
                raise ValueError(f"Missing staged binary: {bp}")
            if hashlib.sha256(bp.read_bytes()).hexdigest() != exp:
                raise ValueError(f"Staged binary SHA mismatch for {bn}")


def _capture_default_stream_cg(fn: Callable[[], Tuple[torch.Tensor, ...]], prewarm: int = 4) -> Tuple[torch.cuda.CUDAGraph, Tuple[torch.Tensor, ...]]:
    """Prewarm on a dedicated side stream then capture on the default stream (required in PyTorch 2.11+cu128 for autograd AccumulateGrad safety)."""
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


def _verify_replay_zeroed(
    g: torch.cuda.CUDAGraph,
    outs: Tuple[torch.Tensor, ...],
    ref_outs: Optional[Tuple[torch.Tensor, ...]],
) -> Tuple[Tuple[torch.Tensor, ...], float, float]:
    with torch.no_grad():
        for t in outs:
            t.zero_()
    torch.cuda.synchronize()
    g.replay()
    torch.cuda.synchronize()
    snap = tuple(t.detach().cpu().clone() for t in outs)
    if ref_outs is None:
        return snap, 0.0, 0.0
    if len(snap) != len(ref_outs):
        raise RuntimeError(f"Output tuple length mismatch: got {len(snap)} != expected {len(ref_outs)}")
    max_rl = 0.0
    max_ma = 0.0
    for got, ref in zip(snap, ref_outs):
        rl, ma = _rel_l2_and_max_abs(got, ref)
        max_rl = max(max_rl, rl)
        max_ma = max(max_ma, ma)
    return snap, max_rl, max_ma


def _count_graph_breaks(fn: Callable[[], Any]) -> Optional[int]:
    try:
        exp = torch._dynamo.explain(fn)()
        return int(exp.graph_break_count)
    except Exception:
        return None


def _clone_fn_unique(fn: Callable[..., Any], tag: str) -> Callable[..., Any]:
    """Create a distinct Python PyCodeObject per (cell, arm) so Dynamo never shares frames across cells."""
    c = fn.__code__.replace(co_name=tag)
    return types.FunctionType(c, fn.__globals__, tag, fn.__defaults__, fn.__closure__)


def _build_pt_cases(data_dir: pathlib.Path) -> Tuple[Dict[str, Dict[str, Any]], Dict[str, Dict[str, torch.Tensor]]]:
    """Generate deterministic binary inputs (written to data_dir), build canonical eager + compiled
    PyTorch CUDA-Graph arms on ALL 29 cells (strict allow_tf32=False), verify post-replay outputs
    against canonical eager CG (plus independent FP32 logsumexp oracle on listwise_attn), and
    return reusable captured graphs ready for 6 interleaved rounds."""
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    # Raise Dynamo cache/recompile limits and fail loudly on any limit hit so ZERO of the 29x2 compile arms ever fall back silently to eager!
    torch._dynamo.config.cache_size_limit = 512
    torch._dynamo.config.recompile_limit = 512
    torch._dynamo.config.accumulated_cache_size_limit = 1024
    torch._dynamo.config.accumulated_recompile_limit = 1024
    torch._dynamo.config.fail_on_recompile_limit_hit = True

    gen = torch.Generator(device="cuda").manual_seed(20261220)
    pending: List[Dict[str, Any]] = []
    cases: Dict[str, Dict[str, Any]] = {}
    pt_refs: Dict[str, Dict[str, torch.Tensor]] = {}

    def _register_cell(
        suite: str,
        cell: str,
        eager_fn: Callable[[], Tuple[torch.Tensor, ...]],
        compile_target: Callable[[], Tuple[torch.Tensor, ...]],
        out_names: List[str],
        reps_mult: int = 1,
        extra_verify: Optional[Callable[[Tuple[torch.Tensor, ...]], None]] = None,
        replay_tol: float = 0.03,
        max_abs_tol: float = 2.0,
    ) -> None:
        # Phase 1: record eager reference & measure graph_breaks BEFORE any torch.compile
        # (torch._dynamo.explain calls torch._dynamo.reset(), so running it in a separate
        # pre-pass prevents wiping compiled caches of earlier cells!).
        g_e, outs_e = _capture_default_stream_cg(eager_fn)
        ref_snap, _, _ = _verify_replay_zeroed(g_e, outs_e, None)
        if extra_verify is not None:
            extra_verify(ref_snap)
        copied_bytes = sum(int(t.numel()) * int(t.element_size()) for t in ref_snap)
        del g_e, outs_e
        pt_refs[cell] = {nm: t for nm, t in zip(out_names, ref_snap)}

        gb_by_arm: Dict[str, int] = {}
        for arm_name in ("compile_default_cudagraph", "compile_max-autotune-no-cudagraphs_cudagraph"):
            probe_fn = _clone_fn_unique(compile_target, f"b2a_probe_{cell}_{arm_name}")
            gb = _count_graph_breaks(probe_fn)
            if gb is None:
                raise RuntimeError(f"GRAPH BREAK COUNT FAILED [{suite}/{cell}/{arm_name}]")
            gb_by_arm[arm_name] = gb

        pending.append({
            "suite": suite,
            "cell": cell,
            "eager_fn": eager_fn,
            "compile_target": compile_target,
            "reps_mult": reps_mult,
            "ref_snap": ref_snap,
            "extra_verify": extra_verify,
            "replay_tol": replay_tol,
            "max_abs_tol": max_abs_tol,
            "copied_bytes": copied_bytes,
            "gb_by_arm": gb_by_arm,
        })

    def _compile_all_pending() -> None:
        # One clean Dynamo reset after all explain() probes, then compile EVERY (cell, arm)
        # with its own unique PyCodeObject so zero recompilations occur in timed rounds 0..5!
        torch._dynamo.reset()
        for item in pending:
            suite = item["suite"]
            cell = item["cell"]
            ref_snap = item["ref_snap"]
            extra_verify = item["extra_verify"]
            replay_tol = item["replay_tol"]
            max_abs_tol = item["max_abs_tol"]
            arms: Dict[str, Dict[str, Any]] = {
                "eager_cudagraph": {
                    "status": "ok",
                    "fn": item["eager_fn"],
                    "graph_breaks": 0,
                    "replay_rel_l2": 0.0,
                    "replay_max_abs": 0.0,
                }
            }
            for arm_name, mode in (
                ("compile_default_cudagraph", "default"),
                ("compile_max-autotune-no-cudagraphs_cudagraph", "max-autotune-no-cudagraphs"),
            ):
                unique_target = _clone_fn_unique(item["compile_target"], f"b2a_{cell}_{arm_name}")
                compiled_fn = torch.compile(unique_target, mode=mode)
                g_c, outs_c = _capture_default_stream_cg(compiled_fn)
                snap_c, rrl, rma = _verify_replay_zeroed(g_c, outs_c, ref_snap)
                del g_c, outs_c
                parity_ok = (math.isfinite(rrl) and rrl <= replay_tol and math.isfinite(rma) and rma <= max_abs_tol)
                if parity_ok and extra_verify is not None:
                    try:
                        extra_verify(snap_c)
                    except RuntimeError:
                        parity_ok = False
                if not parity_ok:
                    if mode == "max-autotune-no-cudagraphs":
                        print(
                            f"  [WARN] [{suite}/{cell}/{arm_name}] excluded due to replay parity divergence: "
                            f"rel_l2={rrl:.6f} (tol={replay_tol}) max_abs={rma:.6f}",
                            flush=True,
                        )
                        arms[arm_name] = {
                            "status": "error",
                            "error": "inductor_max_autotune_replay_parity_fail",
                            "replay_rel_l2": round(rrl, 6) if math.isfinite(rrl) else None,
                            "replay_max_abs": round(rma, 6) if math.isfinite(rma) else None,
                        }
                        continue
                    raise RuntimeError(
                        f"COMPILED REPLAY PARITY FAIL [{suite}/{cell}/{arm_name}]: rel_l2={rrl:.6f} (tol={replay_tol}) max_abs={rma:.6f}"
                    )
                arms[arm_name] = {
                    "status": "ok",
                    "fn": compiled_fn,
                    "graph_breaks": item["gb_by_arm"][arm_name],
                    "replay_rel_l2": round(rrl, 6),
                    "replay_max_abs": round(rma, 6),
                }
            cases[cell] = {
                "suite": suite,
                "reps_mult": item["reps_mult"],
                "arms": arms,
                "ref_snap": ref_snap,
                "extra_verify": extra_verify,
                "replay_tol": replay_tol,
                "max_abs_tol": max_abs_tol,
                "copied_bytes": item["copied_bytes"],
            }

    # 1. recsys_cross: 4 DCN-v2 + 3 Bilinear-FM (allow_tf32=False everywhere!)
    for cell, dts, gate, bb, dd, rr, ll, train in DCN_SPECS:
        dt = _torch_dt(dts)
        cdir = data_dir / cell
        x0 = (torch.randn((bb, dd), device="cuda", generator=gen) * 0.25).to(dt).detach().requires_grad_(train)
        us = [(torch.randn((dd, rr), device="cuda", generator=gen) * 0.04).to(dt).detach().requires_grad_(train) for _ in range(ll)]
        vs = [(torch.randn((rr, dd), device="cuda", generator=gen) * 0.04).to(dt).detach().requires_grad_(train) for _ in range(ll)]
        bs = [(torch.randn((dd,), device="cuda", generator=gen) * 0.05).to(dt).detach().requires_grad_(train) for _ in range(ll)]
        gs = [(torch.randn((bb, dd), device="cuda", generator=gen) * 0.5).to(dt).detach().requires_grad_(train) for _ in range(ll)] if gate != "none" else []
        dy = (torch.randn((bb, dd), device="cuda", generator=gen) * 0.1).to(dt) if train else None
        _save_t(x0, cdir / "x0.bin")
        for l in range(ll):
            _save_t(us[l], cdir / f"u_{l}.bin")
            _save_t(vs[l], cdir / f"v_{l}.bin")
            _save_t(bs[l], cdir / f"b_{l}.bin")
            if gate != "none":
                _save_t(gs[l], cdir / f"g_{l}.bin")
        if train:
            _save_t(dy, cdir / "d_out.bin")
        params = [x0] + us + vs + bs + gs
        out_names = ["out"]
        if train:
            out_names.append("dx0")
            for l in range(ll):
                out_names.append(f"l{l}_du")
            for l in range(ll):
                out_names.append(f"l{l}_dv")
            for l in range(ll):
                out_names.append(f"l{l}_db")
            if gate != "none":
                for l in range(ll):
                    out_names.append(f"l{l}_dg")

        def _make_dcn(p_list, dy_t, ll_n, g_mode, tr_flag):
            def _step():
                if tr_flag:
                    x = p_list[0]
                    for li in range(ll_n):
                        z = (x @ p_list[1 + li]) @ p_list[1 + ll_n + li] + p_list[1 + 2 * ll_n + li]
                        prod = p_list[0] * z
                        if g_mode == "silu":
                            x = x + F.silu(p_list[1 + 3 * ll_n + li]) * prod
                        else:
                            x = x + prod
                    grads = torch.autograd.grad(x, p_list, dy_t)
                    return (x,) + grads
                with torch.no_grad():
                    x = p_list[0]
                    for li in range(ll_n):
                        z = (x @ p_list[1 + li]) @ p_list[1 + ll_n + li] + p_list[1 + 2 * ll_n + li]
                        prod = p_list[0] * z
                        if g_mode == "silu":
                            x = x + F.silu(p_list[1 + 3 * ll_n + li]) * prod
                        else:
                            x = x + prod
                    return (x,)
            return _step

        fn = _make_dcn(params, dy, ll, gate, train)
        _register_cell("recsys_cross", cell, fn, fn, out_names, replay_tol=0.03)

    for cell, dts, bb, dd, rr, train in BFM_SPECS:
        dt = _torch_dt(dts)
        cdir = data_dir / cell
        x = (torch.randn((bb, dd), device="cuda", generator=gen) * 0.25).to(dt).detach().requires_grad_(train)
        v = (torch.randn((dd, rr), device="cuda", generator=gen) * 0.05).to(dt).detach().requires_grad_(train)
        dy = (torch.randn((bb, rr), device="cuda", generator=gen) * 0.1).to(dt) if train else None
        _save_t(x, cdir / "x.bin")
        _save_t(v, cdir / "v.bin")
        if train:
            _save_t(dy, cdir / "d_out.bin")
        out_names = ["out", "dx", "dv"] if train else ["out"]

        def _make_bfm(x_t, v_t, dy_t, tr_flag):
            def _step():
                if tr_flag:
                    xv = x_t @ v_t
                    y = 0.5 * (xv * xv - (x_t * x_t) @ (v_t * v_t))
                    dx, dv = torch.autograd.grad(y, (x_t, v_t), dy_t)
                    return y, dx, dv
                with torch.no_grad():
                    xv = x_t @ v_t
                    return (0.5 * (xv * xv - (x_t * x_t) @ (v_t * v_t)),)
            return _step

        fn = _make_bfm(x, v, dy, train)
        _register_cell("recsys_cross", cell, fn, fn, out_names, replay_tol=0.005 if dts == "f32" else 0.03)

    # 2. recsys_mmoe (8 cells)
    for cell, dts, train, bb, tt, ee, hh in MMOE_SPECS:
        dt = _torch_dt(dts)
        cdir = data_dir / cell
        ex = (torch.randn((bb, ee, hh), device="cuda", generator=gen) * 0.3).to(dt).detach().requires_grad_(train)
        gl = (torch.randn((bb, tt, ee), device="cuda", generator=gen) * 0.6).to(dt).detach().requires_grad_(train)
        do = (torch.randn((bb, tt, hh), device="cuda", generator=gen) * 0.2).to(dt) if train else None
        _save_t(ex, cdir / "experts.bin")
        _save_t(gl, cdir / "gate_logits.bin")
        if train:
            _save_t(do, cdir / "d_out.bin")
        out_names = ["out", "gate_probs", "d_experts", "d_gate_logits"] if train else ["out", "gate_probs"]

        def _make_mmoe(ex_t, gl_t, do_t, dt_t, tr_flag):
            def _step():
                if tr_flag:
                    w_f32 = F.softmax(gl_t.float(), dim=-1)
                    out = torch.bmm(w_f32.to(dt_t), ex_t)
                    de, dg = torch.autograd.grad(out, (ex_t, gl_t), do_t)
                    return out, w_f32, de, dg
                with torch.no_grad():
                    w_f32 = F.softmax(gl_t.float(), dim=-1)
                    return torch.bmm(w_f32.to(dt_t), ex_t), w_f32
            return _step

        fn = _make_mmoe(ex, gl, do, dt, train)
        _register_cell("recsys_mmoe", cell, fn, fn, out_names, replay_tol=0.005 if dts == "f32" else 0.03)

    # 3. recsys_loss (6 cells; 2x reps matching Alien)
    for cell, dts, focal, bb, tt in LOSS_SPECS:
        dt = _torch_dt(dts)
        cdir = data_dir / cell
        z = (torch.randn((bb, tt), device="cuda", generator=gen) * 1.1).to(dt).detach().requires_grad_(True)
        y = (torch.rand((bb, tt), device="cuda", generator=gen) > 0.7).to(dt)
        rw = (torch.rand((bb,), device="cuda", generator=gen) > 0.1).to(torch.float32) * (0.5 + torch.rand((bb,), device="cuda", generator=gen))
        tw = 0.5 + torch.rand((tt,), device="cuda", generator=gen)
        _save_t(z, cdir / "logits.bin")
        _save_t(y, cdir / "labels.bin")
        _save_t(rw, cdir / "row_w.bin")
        _save_t(tw, cdir / "task_w.bin")
        rw2 = rw[:, None]

        def _make_loss(z_t, y_t, rw_t, rw2_t, tw_t, foc_flag, tt_n):
            def _step():
                zf = z_t.float()
                yf = y_t.float()
                bce = F.binary_cross_entropy_with_logits(zf, yf, reduction="none")
                p = torch.sigmoid(zf)
                loss_elem = ((p - yf).abs() ** 2) * bce if foc_flag else bce
                w_loss = (loss_elem * rw2_t).sum(dim=0)
                w_pred = (p.detach() * rw2_t).sum(dim=0)
                w_pos = (yf * rw2_t).sum(dim=0)
                w_sum_raw = rw_t.sum()
                w_sum = w_sum_raw.clamp_min(1e-12)
                tot = (tw_t * (w_loss / w_sum)).sum().reshape(1)
                raw_sum = (tw_t * w_loss).sum()
                g = torch.autograd.grad(raw_sum, (z_t,))[0]
                stats = torch.stack([w_loss, w_pred, w_pos, w_sum_raw.expand(tt_n)], dim=1).reshape(-1)
                return g, stats, tot
            return _step

        fn = _make_loss(z, y, rw, rw2, tw, focal, tt)
        _register_cell("recsys_loss", cell, fn, fn, ["d_logits", "task_stats", "total_loss"], reps_mult=2, replay_tol=0.005 if dts == "f32" else 0.03)

    # 4. listwise_attn (8 cells; fused efficient attention + independent FP32 logsumexp oracle)
    for cell, dts, train, b, h, lq, lk, d in LA_SPECS:
        dt = _torch_dt(dts)
        cdir = data_dir / cell
        scale = d ** -0.5
        q = (torch.randn((b, h, lq, d), device="cuda", generator=gen) * 0.35).to(dt).detach().requires_grad_(train)
        k = (torch.randn((b, h, lk, d), device="cuda", generator=gen) * 0.35).to(dt).detach().requires_grad_(train)
        v = (torch.randn((b, h, lk, d), device="cuda", generator=gen) * 0.35).to(dt).detach().requires_grad_(train)
        bi = torch.arange(b, device="cuda")[:, None]
        ki = torch.arange(lk, device="cuda")[None, :]
        valid_k = (lk // 4) + ((bi * 17) % ((lk * 3) // 4 + 1))
        m_raw = (ki < valid_k).to(torch.float32)
        do = (torch.randn((b, h, lq, d), device="cuda", generator=gen) * 0.2).to(dt) if train else None
        _save_t(q, cdir / "q.bin")
        _save_t(k, cdir / "k.bin")
        _save_t(v, cdir / "v.bin")
        _save_t(m_raw, cdir / "mask.bin")
        if train:
            _save_t(do, cdir / "do.bin")
        lk_pad = ((lk + 7) // 8) * 8
        am_buf = torch.empty((b, lk_pad), device="cuda", dtype=dt)
        z_dt = torch.tensor(0.0, device="cuda", dtype=dt)
        ni_dt = torch.tensor(float("-inf"), device="cuda", dtype=dt)

        with torch.no_grad():
            amask_f32 = torch.where(m_raw > 0.0, 0.0, float("-inf")).view(b, 1, 1, lk)
            scores_f32 = torch.matmul(q.float(), k.float().transpose(-2, -1)) * scale + amask_f32
            lse_oracle = torch.logsumexp(scores_f32, dim=-1).detach().cpu()

        def _make_la(q_t, k_t, v_t, m_t, do_t, amb_t, z_t, ni_t, b_n, h_n, lq_n, lk_n, sc_f, tr_flag):
            def _step():
                torch.where(m_t > 0.0, z_t, ni_t, out=amb_t[:, :lk_n])
                amask_exp = amb_t[:, :lk_n].view(b_n, 1, 1, lk_n).expand(b_n, h_n, lq_n, lk_n)
                if tr_flag:
                    o, lse = torch.ops.aten._scaled_dot_product_efficient_attention(
                        q_t, k_t, v_t, amask_exp, True, 0.0, False, scale=sc_f
                    )[:2]
                    lse_c = lse[..., :lq_n].contiguous()
                    dq, dk, dv = torch.autograd.grad(o, (q_t, k_t, v_t), do_t, retain_graph=False)
                    return o, lse_c, dq, dk, dv
                with torch.no_grad():
                    o, lse = torch.ops.aten._scaled_dot_product_efficient_attention(
                        q_t, k_t, v_t, amask_exp, True, 0.0, False, scale=sc_f
                    )[:2]
                    return o, lse[..., :lq_n].contiguous()
            return _step

        def _make_lse_check(oracle_t, cid):
            def _chk(snap: Tuple[torch.Tensor, ...]) -> None:
                rl, ma = _rel_l2_and_max_abs(snap[1], oracle_t)
                if not math.isfinite(rl) or rl > 0.005 or not math.isfinite(ma) or ma > 0.05:
                    raise RuntimeError(f"PYTORCH GRAPH LSE ORACLE FAIL [{cid}]: rel_l2={rl:.6f} max_abs={ma:.6f}")
            return _chk

        fn = _make_la(q, k, v, m_raw, do, am_buf, z_dt, ni_dt, b, h, lq, lk, scale, train)
        out_names = ["o", "lse", "dq", "dk", "dv"] if train else ["o", "lse"]
        _register_cell(
            "listwise_attn", cell, fn, fn, out_names,
            extra_verify=_make_lse_check(lse_oracle, cell),
            replay_tol=0.005 if dts == "f32" else 0.03,
        )

    _compile_all_pending()
    return cases, pt_refs


def verify_parity(data_dir: pathlib.Path, pt_refs: Dict[str, Dict[str, torch.Tensor]]) -> Dict[str, Dict[str, float]]:
    out: Dict[str, Dict[str, float]] = {}
    for cell, ref_map in pt_refs.items():
        cdir = data_dir / cell
        actual_files = sorted(p.name for p in cdir.glob("alien_*.bin"))
        expected_files = sorted(f"alien_{name}.bin" for name in ref_map.keys())
        if actual_files != expected_files:
            raise RuntimeError(f"PARITY FILE SET MISMATCH [{cell}]: actual={actual_files} expected={expected_files}")
        cell_p: Dict[str, float] = {}
        for name, ref_t in ref_map.items():
            got = _load_t(cdir / f"alien_{name}.bin", tuple(ref_t.shape), ref_t.dtype)
            err, max_abs = _rel_l2_and_max_abs(got, ref_t)
            tol = 0.03 if ref_t.dtype == torch.bfloat16 else 0.005
            if not math.isfinite(err) or err > tol:
                raise RuntimeError(f"PARITY FAIL [{cell}/{name}]: rel_l2={err:.6f} > tol={tol}")
            if name == "lse" and (not math.isfinite(max_abs) or max_abs > 0.05):
                raise RuntimeError(f"PARITY FAIL [{cell}/{name}]: max_abs={max_abs:.6f} > tol=0.05")
            cell_p[name] = round(err, 6)
        out[cell] = cell_p
    return out


def _shim_env(rt_bin: str, shim_dir: pathlib.Path) -> Dict[str, str]:
    shim_dir.mkdir(parents=True, exist_ok=True)
    wanted = ("libcuda.so", "libcublasLt.so", "libcublas.so", "libnvidia-ptxjitcompiler.so")
    search_dirs: List[str] = []
    try:
        for line in pathlib.Path("/proc/self/maps").read_text().splitlines():
            tok = line.split()[-1]
            if tok.startswith("/") and any(w in tok for w in wanted):
                p = pathlib.Path(tok)
                if p.is_file():
                    dst = shim_dir / p.name
                    if not dst.exists():
                        os.symlink(str(p), str(dst))
                    d = str(p.parent)
                    if d not in search_dirs:
                        search_dirs.append(d)
    except Exception:
        pass
    for d in search_dirs + ["/usr/lib64", "/usr/local/nvidia/lib64", "/usr/lib64/nvidia"]:
        dp = pathlib.Path(d)
        if not dp.is_dir():
            continue
        for w in wanted:
            for p in dp.glob(w + "*"):
                dst = shim_dir / p.name
                if not dst.exists():
                    try:
                        os.symlink(str(p.resolve()), str(dst))
                    except OSError:
                        pass
    env = dict(os.environ)
    env["ALIEN_ML_RT_BIN"] = rt_bin
    env["ALIEN_ML_PLAN_CG_PATCH"] = "0"
    env["ALIEN_ML_LT_TUNE_MIN_HITS"] = "1"
    env["LD_LIBRARY_PATH"] = f"{shim_dir}:{env.get('LD_LIBRARY_PATH', '')}"
    return env


def run_full_suite(bins_dir: pathlib.Path, out_json: Optional[pathlib.Path] = None, warmup: int = 25, reps: int = 25) -> Dict[str, Any]:
    rt_bin = str(bins_dir / "alien-ml-rt")
    aln_bin = str(bins_dir / "bench_p1b_b2a_pure_aln")
    manifest_p = bins_dir / "b2a_manifest.json"
    if not manifest_p.is_file():
        raise RuntimeError(f"Missing b2a_manifest.json in {bins_dir}")
    manifest = json.loads(manifest_p.read_text(encoding="utf-8"))
    runner_sha = hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()
    cand_root = pathlib.Path(__file__).resolve().parents[3] if len(pathlib.Path(__file__).resolve().parents) >= 4 else None
    _verify_manifest(manifest, runner_sha, repo_root=cand_root, bins_dir=bins_dir)

    expected_b2a = [c for cells in CANONICAL_CELLS.values() for c in cells]
    pt_round_trials: Dict[str, Dict[str, List[List[float]]]] = {
        c: {ak: [] for ak in PT_ARMS_REQ} for c in expected_b2a
    }
    aln_round_trials: Dict[str, List[List[float]]] = {c: [] for c in expected_b2a}
    aln_meta: Dict[str, Dict[str, Any]] = {}

    with tempfile.TemporaryDirectory() as td_s:
        td = pathlib.Path(td_s)
        data_dir = td / "b2a_data"
        data_dir.mkdir(parents=True, exist_ok=True)
        env = _shim_env(rt_bin, td / "shim_libs")

        cases, pt_refs = _build_pt_cases(data_dir)
        dynamo_frames_baseline = dict(torch._dynamo.utils.counters["frames"])
        parity_worst: Dict[str, Dict[str, float]] = {}

        # Identical GPU SM boost-clock prime helper called before EVERY PyTorch round
        # (exact 1000 x 4096x4096 BF16 matmuls, matching bench_p1b_b2a_pure_aln.aln 1-for-1;
        # reads SM clock during final 400 queued prime GEMMs (~200 ms > nvidia-smi spawn latency) before sync).
        def _prime_gpu_clock() -> Optional[int]:
            w_a = torch.full((4096, 4096), 0.01, device="cuda", dtype=torch.bfloat16)
            w_b = torch.full((4096, 4096), 0.01, device="cuda", dtype=torch.bfloat16)
            for _ in range(600):
                _ = w_a @ w_b
            torch.cuda.synchronize()
            for _ in range(400):
                _ = w_a @ w_b
            clk = _gpu_sm_clock_mhz()
            torch.cuda.synchronize()
            del w_a, w_b
            return clk

        print(f"=== GPU pre-stabilization complete (sm_clock_mhz={_prime_gpu_clock()}) ===", flush=True)
        round_sm_clocks: List[Dict[str, Any]] = []

        def _run_pt_round(r_idx: int) -> Tuple[Optional[int], Optional[int]]:
            clk_s = _prime_gpu_clock()
            for c in expected_b2a:
                cinfo = cases[c]
                eff_reps = reps * cinfo["reps_mult"]
                ref_snap = cinfo["ref_snap"]
                extra_v = cinfo["extra_verify"]
                rtol = cinfo["replay_tol"]
                mtol = cinfo["max_abs_tol"]
                for ak in PT_ARMS_REQ:
                    arm = cinfo["arms"][ak]
                    if arm["status"] != "ok":
                        continue
                    g_r, outs_r = _capture_default_stream_cg(arm["fn"], prewarm=2)
                    # Verify THE EXACT CAPTURED GRAPH THAT IS TIMED on every round (closes H4!)
                    snap_r, rrl_r, rma_r = _verify_replay_zeroed(g_r, outs_r, ref_snap)
                    if not math.isfinite(rrl_r) or rrl_r > rtol or not math.isfinite(rma_r) or rma_r > mtol:
                        raise RuntimeError(f"ROUND-{r_idx} TIMED-GRAPH PARITY FAIL [{c}/{ak}]: rel_l2={rrl_r:.6f} max_abs={rma_r:.6f}")
                    if extra_v is not None:
                        extra_v(snap_r)
                    arm["replay_rel_l2"] = round(max(float(arm["replay_rel_l2"]), rrl_r), 6)
                    arm["replay_max_abs"] = round(max(float(arm["replay_max_abs"]), rma_r), 6)
                    t_vals = _time_cg_default(g_r, warmup, 5, eff_reps)
                    del g_r, outs_r
                    pt_round_trials[c][ak].append(t_vals)
            # Fail loudly if ANY Dynamo recompile occurred during timed rounds (closes H4!)
            cur_frames = dict(torch._dynamo.utils.counters["frames"])
            if cur_frames != dynamo_frames_baseline:
                raise RuntimeError(f"UNEXPECTED DYNAMO RECOMPILE IN TIMED ROUND {r_idx}: {dynamo_frames_baseline} -> {cur_frames}")
            return clk_s, _gpu_sm_clock_mhz()

        def _run_aln_round(r_idx: int) -> Tuple[Optional[int], Optional[int]]:
            # Alien runs its own identical 250ms 4096x4096 BF16 prime inside its live CUDA context
            # and reports sm_clock_start_mhz / sm_clock_end_mhz while GPU 0 is actively hot (before rt-stop).
            for c in expected_b2a:
                cdir = data_dir / c
                if cdir.is_dir():
                    for old_f in cdir.glob("alien_*.bin"):
                        old_f.unlink()
            aln_json = data_dir / f"alien_b2a_r{r_idx}.json"
            cmd = [
                aln_bin,
                "--data", str(data_dir),
                "--out", str(aln_json),
                "--warmup", str(warmup),
                "--trials", "5",
                "--reps", str(reps),
                "--dump", "1",
            ]
            active_uuid = _active_gpu_uuid()
            if active_uuid:
                cmd.extend(["--gpu-uuid", active_uuid])
            res = subprocess.run(cmd, env=env, capture_output=True, text=True)
            if r_idx == 0:
                print(res.stdout, flush=True)
            if res.returncode != 0:
                raise RuntimeError(f"bench_p1b_b2a_pure_aln round {r_idx} failed rc={res.returncode}: {res.stderr}")
            doc = json.loads(aln_json.read_text(encoding="utf-8"))
            if doc.get("active_handles") != 0:
                raise RuntimeError(f"Alien leaked GPU handles on round {r_idx}: {doc.get('active_handles')}")
            clk_s = int(doc["sm_clock_start_mhz"]) if doc.get("sm_clock_start_mhz") else None
            clk_e = int(doc["sm_clock_end_mhz"]) if doc.get("sm_clock_end_mhz") else None
            rows = doc.get("rows") or []
            got_ids = [r["cell"] for r in rows]
            if len(got_ids) != 29 or set(got_ids) != set(expected_b2a):
                raise RuntimeError(f"Alien round {r_idx} cell set mismatch: got {len(got_ids)}")
            for r in rows:
                cid = r["cell"]
                if (r.get("graph_mechanism") != "native_cuda_graph"
                        or r.get("graph_captured") is not True
                        or r.get("zero_staging_copies") is not True):
                    raise RuntimeError(f"Alien round {r_idx} {cid} violated native_cuda_graph contract")
                samps = [round(float(x), 3) for x in r["samples_us"]]
                if len(samps) != 5 or not all(math.isfinite(x) and x >= 1.0 for x in samps):
                    raise RuntimeError(f"Alien round {r_idx} {cid} invalid samples: {samps}")
                aln_round_trials[cid].append(samps)
                if cid not in aln_meta:
                    aln_meta[cid] = {
                        "suite": r["suite"],
                        "arch": r["arch"],
                        "kernel_backend": r["kernel_backend"],
                        "reps": int(r["reps"]),
                    }
            # Verify all 104 Alien output tensors on EVERY round 0..5 (matching PyTorch's 6-round parity check!)
            r_par = verify_parity(data_dir, pt_refs)
            for cid, pmap in r_par.items():
                if cid not in parity_worst:
                    parity_worst[cid] = dict(pmap)
                else:
                    for k, v in pmap.items():
                        parity_worst[cid][k] = round(max(parity_worst[cid][k], v), 6)
            return clk_s, clk_e

        for r_idx, order in enumerate(ROUND_ORDER):
            print(f"=== B2A Interleaved Round {r_idx + 1}/6 ({order}, warmup={warmup}) ===", flush=True)
            if order == "PT->ALN":
                pt_cs, pt_ce = _run_pt_round(r_idx)
                al_cs, al_ce = _run_aln_round(r_idx)
            else:
                al_cs, al_ce = _run_aln_round(r_idx)
                pt_cs, pt_ce = _run_pt_round(r_idx)
            rc = {
                "round": r_idx + 1,
                "order": order,
                "pt_start_mhz": pt_cs,
                "pt_end_mhz": pt_ce,
                "aln_start_mhz": al_cs,
                "aln_end_mhz": al_ce,
            }
            round_sm_clocks.append(rc)
            print(f"=== Round {r_idx + 1}/6 complete (clocks={rc}, 104/104 Alien+PT parity PASS) ===", flush=True)

        parity = parity_worst

    suites_out: Dict[str, List[Dict[str, Any]]] = {}
    tot_w = tot_t = tot_wip = 0
    for suite, cells in CANONICAL_CELLS.items():
        srows: List[Dict[str, Any]] = []
        for c in cells:
            am = aln_meta[c]
            if am["suite"] != suite:
                raise RuntimeError(f"Misfiled Batch 2A row {c}: got {am['suite']} expected {suite}")
            a_rtr = aln_round_trials[c]
            a_flat = [x for blk in a_rtr for x in blk]
            a_rmeds = [round(float(np.median(blk)), 3) for blk in a_rtr]
            a_med = round(float(np.median(a_flat)), 3)

            pt_arms_out: Dict[str, Dict[str, Any]] = {}
            ok_arms: Dict[str, float] = {}
            for ak in PT_ARMS_REQ:
                src_arm = cases[c]["arms"][ak]
                if src_arm["status"] != "ok":
                    pt_arms_out[ak] = {
                        "status": "error",
                        "error": str(src_arm["error"]),
                        "replay_rel_l2": src_arm.get("replay_rel_l2"),
                        "replay_max_abs": src_arm.get("replay_max_abs"),
                    }
                    continue
                ar_rtr = pt_round_trials[c][ak]
                ar_flat = [x for blk in ar_rtr for x in blk]
                ar_rmeds = [round(float(np.median(blk)), 3) for blk in ar_rtr]
                ar_med = round(float(np.median(ar_flat)), 3)
                ok_arms[ak] = ar_med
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
            p_rtr = pt_round_trials[c][best_arm]
            p_flat = [x for blk in p_rtr for x in blk]
            p_rmeds = [round(float(np.median(blk)), 3) for blk in p_rtr]
            p_med = round(float(np.median(p_flat)), 3)

            sp, lo, hi = _bootstrap_ci_paired(p_rtr, a_rtr)
            st = _classify(sp, lo, hi)
            tot_w += (st == "WIN")
            tot_t += (st == "TIE")
            tot_wip += (st == "ACTIVE_WIP")
            row = {
                "cell": c,
                "arch": am["arch"],
                "kernel_backend": am["kernel_backend"],
                "graph_mechanism": "native_cuda_graph",
                "graph_captured": True,
                "zero_staging_copies": True,
                "alien_copied_bytes_per_replay": 0,
                "trials": 30,
                "reps": int(am["reps"]),
                "alien_us": a_med,
                "alien_p95_us": round(float(np.percentile(a_flat, 95)), 3),
                "pt_us": p_med,
                "pt_p95_us": round(float(np.percentile(p_flat, 95)), 3),
                "pt_best_arm": best_arm,
                "pt_eager_cg_us": ok_arms["eager_cudagraph"],
                "pt_arms": pt_arms_out,
                "speedup": round(sp, 3),
                "ci95_lo": round(lo, 3),
                "ci95_hi": round(hi, 3),
                "status": st,
                "parity_reference": "canonical_eager_cudagraph",
                "parity_rel_l2": parity[c],
                "max_rel_l2": round(max(parity[c].values()), 6),
                "alien_trials_us": a_flat,
                "pt_trials_us": p_flat,
                "alien_round_trials_us": a_rtr,
                "pt_round_trials_us": p_rtr,
                "alien_round_medians_us": a_rmeds,
                "pt_round_medians_us": p_rmeds,
            }
            srows.append(row)
            print(
                f"[{suite:13s}] {c:40s} | aln={a_med:7.2f} | pt={p_med:7.2f} ({best_arm:18.18s}) | "
                f"{sp:5.3f}x [{lo:.3f},{hi:.3f}] {st:10s} | max_l2={row['max_rel_l2']:.5f}",
                flush=True,
            )
        suites_out[suite] = srows

    props = torch.cuda.get_device_properties(0)
    cc = f"sm_{props.major}{props.minor}"
    doc = {
        "schema": "alien_ml_p1b_b2a_pure_aln_v2",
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
            "rounds": 6,
            "round_order": list(ROUND_ORDER),
            "warmup_replays": int(warmup),
            "trials_per_round": 5,
            "pooled_trials": 30,
            "ci_method": "paired_block_bootstrap_2000",
            "round_sm_clocks_mhz": round_sm_clocks,
        },
        "provenance": manifest,
        "summary": {
            "total_cells": tot_w + tot_t + tot_wip,
            "wins": tot_w,
            "ties": tot_t,
            "active_wip": tot_wip,
            "win_rate": f"{tot_w}/{tot_w + tot_t + tot_wip} ({100.0 * tot_w / (tot_w + tot_t + tot_wip):.1f}%)",
        },
        "suites": suites_out,
    }
    if out_json is not None:
        out_json.write_text(json.dumps(doc, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    print(f"=== B2A SUMMARY ({props.name} / {cc}): {doc['summary']['win_rate']} WIN, {tot_t} TIE, {tot_wip} ACTIVE_WIP (29/29 LIVE PARITY PASS) ===", flush=True)
    print("===VERBATIM_B2A_JSON_START===", flush=True)
    print(json.dumps(doc, allow_nan=False), flush=True)
    print("===VERBATIM_B2A_JSON_END===", flush=True)
    return doc


def _extract_verbatim_json_from_log(log_path: pathlib.Path, label: str) -> Dict[str, Any]:
    if not log_path.is_file():
        raise ValueError(f"{label} capture log missing: {log_path}")
    txt = log_path.read_text(encoding="utf-8", errors="replace")
    m = re.search(
        r"===VERBATIM_B2A_JSON_START===\s*(?:\[[^\]]+\]\s*)?(\{.*?\})\s*(?:\[[^\]]+\]\s*)?===VERBATIM_B2A_JSON_END===",
        txt,
        re.S,
    )
    if not m:
        raise ValueError(f"{label} capture log lacks VERBATIM_B2A_JSON markers: {log_path}")
    return _loads_strict(m.group(1))


def _validate_and_project_wheel_info(w: Any, live_w: Dict[str, Any], label: str) -> Dict[str, Any]:
    if not isinstance(w, dict):
        raise ValueError(f"{label}: torch_wheel must be a dict")
    tr = w.get("triton")
    live_tr = live_w["triton"]
    if not isinstance(tr, dict):
        raise ValueError(f"{label}: torch_wheel.triton must be a dict")
    for k in (
        "torch_version", "dist_name", "installer",
        "installed_record_raw_sha256", "dist_info_metadata_sha256", "dist_info_wheel_file_sha256",
    ):
        v = w.get(k)
        if not isinstance(v, str) or v != live_w[k]:
            raise ValueError(f"{label}: torch_wheel.{k}={v!r} != live {live_w[k]!r}")
    wt = w.get("wheel_tags")
    if not isinstance(wt, list) or not all(isinstance(t, str) for t in wt) or wt != live_w["wheel_tags"]:
        raise ValueError(f"{label}: torch_wheel.wheel_tags={wt!r} != live {live_w['wheel_tags']!r}")
    for k in (
        "dist_name", "installer",
        "installed_record_raw_sha256", "dist_info_metadata_sha256", "dist_info_wheel_file_sha256",
    ):
        v = tr.get(k)
        if not isinstance(v, str) or v != live_tr[k]:
            raise ValueError(f"{label}: torch_wheel.triton.{k}={v!r} != live {live_tr[k]!r}")
    trt = tr.get("wheel_tags")
    if not isinstance(trt, list) or not all(isinstance(t, str) for t in trt) or trt != live_tr["wheel_tags"]:
        raise ValueError(f"{label}: torch_wheel.triton.wheel_tags={trt!r} != live {live_tr['wheel_tags']!r}")
    return {
        "dist_origin": "official_pytorch_cu128_wheel_installed_dist_info",
        "provenance_note": (
            "Raw-byte hashes of installed dist-info RECORD/METADATA/WHEEL files; "
            "original .whl archives are not retained after pip install."
        ),
        "torch_version": live_w["torch_version"],
        "dist_name": live_w["dist_name"],
        "wheel_tags": list(live_w["wheel_tags"]),
        "installer": live_w["installer"],
        "installed_record_raw_sha256": live_w["installed_record_raw_sha256"],
        "dist_info_metadata_sha256": live_w["dist_info_metadata_sha256"],
        "dist_info_wheel_file_sha256": live_w["dist_info_wheel_file_sha256"],
        "triton": {
            "dist_name": live_tr["dist_name"],
            "wheel_tags": list(live_tr["wheel_tags"]),
            "installer": live_tr["installer"],
            "installed_record_raw_sha256": live_tr["installed_record_raw_sha256"],
            "dist_info_metadata_sha256": live_tr["dist_info_metadata_sha256"],
            "dist_info_wheel_file_sha256": live_tr["dist_info_wheel_file_sha256"],
        },
    }


def _project_gate_s(gs: Dict[str, Any]) -> Dict[str, Any]:
    return {
        "status": "PASS",
        "toolchains": ["12.8", "13.0"],
        "ptx_files": int(gs["ptx_files"]),
        "total": int(gs["total"]),
        "passed": int(gs["passed"]),
        "warns": 0,
        "stacks": 0,
        "spills": 0,
        "fails": 0,
        "kernels": sorted(gs["kernels"]),
    }


def _project_gate_m(gm: Dict[str, Any]) -> Dict[str, Any]:
    return {
        "status": "PASS",
        "scope": "cert_p1b_b2a_smoke_cg_patch_0",
        "gpu": str(gm["gpu"]),
        "compute_capability": str(gm["compute_capability"]),
        "sm_count": int(gm["sm_count"]),
        "cg_patch": 0,
        "cert_pass": True,
        "cert_binary_sha256": str(gm["cert_binary_sha256"]),
        "rt_binary_sha256": str(gm["rt_binary_sha256"]),
        "tools": {t: 0 for t in ("memcheck", "racecheck", "initcheck", "synccheck")},
        **(
            {
                "traps_verified": True,
                "traps_stdout_sha256": str(gm["traps_stdout_sha256"]),
            }
            if gm.get("traps_verified") is True
            else {}
        ),
    }


def _validate_and_reduce_b2a(
    repo: pathlib.Path,
    bins_dir: pathlib.Path,
    h100_raw_path: Optional[pathlib.Path],
    a100_raw_path: pathlib.Path,
    h100_log_path: Optional[pathlib.Path],
    a100_log_path: pathlib.Path,
    gate_s_json_path: pathlib.Path,
    gate_m_h100_json_path: Optional[pathlib.Path],
    gate_m_a100_json_path: pathlib.Path,
    a100_traps_log_path: Optional[pathlib.Path] = None,
) -> None:
    a100_only = h100_raw_path is None
    if not a100_only:
        assert h100_raw_path is not None and h100_log_path is not None and gate_m_h100_json_path is not None
        h_raw_bytes = h100_raw_path.read_bytes()
        h_raw_sha = hashlib.sha256(h_raw_bytes).hexdigest()
        h_doc = _loads_strict(h_raw_bytes.decode("utf-8"))
        if h_doc != _extract_verbatim_json_from_log(h100_log_path, "H100"):
            raise ValueError("H100 raw JSON does not match verbatim capture log payload")
        gate_m_h100 = _loads_strict(gate_m_h100_json_path.read_text(encoding="utf-8"))
    else:
        h_raw_sha = ""
        h_doc = {}
        gate_m_h100 = {}
    a_raw_bytes = a100_raw_path.read_bytes()
    a_raw_sha = hashlib.sha256(a_raw_bytes).hexdigest()
    a_doc = _loads_strict(a_raw_bytes.decode("utf-8"))
    if a_doc != _extract_verbatim_json_from_log(a100_log_path, "A100"):
        raise ValueError("A100 raw JSON does not match verbatim capture log payload")

    gate_s = _loads_strict(gate_s_json_path.read_text(encoding="utf-8"))
    gate_m_a100 = _loads_strict(gate_m_a100_json_path.read_text(encoding="utf-8"))

    if not bins_dir.is_dir():
        raise ValueError(f"--bins-dir missing: {bins_dir}")
    disk_bins: Dict[str, str] = {}
    for bname in ("bench_p1b_b2a_pure_aln", "cert_p1b_b2a", "alien-ml-rt"):
        bp = bins_dir / bname
        if not bp.is_file():
            raise ValueError(f"Required staged binary missing: {bp}")
        disk_bins[bname] = hashlib.sha256(bp.read_bytes()).hexdigest()
    checkout_rt = repo / "ext/ml/build/alien-ml-rt"
    if not checkout_rt.is_file():
        raise ValueError(f"Missing checkout runtime: {checkout_rt}")
    if hashlib.sha256(checkout_rt.read_bytes()).hexdigest() != disk_bins["alien-ml-rt"]:
        raise ValueError("Checkout alien-ml-rt SHA != staged alien-ml-rt SHA")

    exp_manifest = compute_b2a_manifest(repo, bins_dir)
    runner_sha = exp_manifest["runner_sha256"]

    live_wheel = _torch_wheel_info()
    live_tr = live_wheel.get("triton") or {}
    if (live_wheel.get("torch_version") != "2.11.0+cu128"
            or live_wheel.get("dist_name") != "torch==2.11.0+cu128"
            or live_tr.get("dist_name") != "triton==3.6.0"):
        raise ValueError(f"Reducer must run in pinned torch==2.11.0+cu128 + triton==3.6.0 env; got {live_wheel!r}")
    for k in ("installed_record_raw_sha256", "dist_info_metadata_sha256", "dist_info_wheel_file_sha256"):
        if not _valid_sha256(live_wheel.get(k)) or not _valid_sha256(live_tr.get(k)):
            raise ValueError(f"Reducer must run in pinned official torch 2.11.0+cu128 + triton 3.6.0 env; missing {k}")

    # Gate S: exact canonical kernel inventory across CUDA 12.8 & 13.0
    gs_k = gate_s.get("kernels") or []
    if (gate_s.get("status") != "PASS"
            or not isinstance(gs_k, list) or len(gs_k) != len(CANONICAL_GATE_S_KERNELS)
            or set(gs_k) != CANONICAL_GATE_S_KERNELS
            or gate_s.get("ptx_files") != len(CANONICAL_GATE_S_KERNELS)
            or set(gate_s.get("toolchains") or []) != {"12.8", "13.0"} or len(gate_s.get("toolchains") or []) != 2
            or gate_s.get("total") != len(CANONICAL_GATE_S_KERNELS) * 2
            or gate_s.get("passed") != gate_s.get("total")
            or gate_s.get("warns") != 0 or gate_s.get("stacks") != 0
            or gate_s.get("spills") != 0 or gate_s.get("fails") != 0):
        raise ValueError(f"Gate S failed exact {len(CANONICAL_GATE_S_KERNELS)}-kernel invariants: {gate_s!r}")

    def _check_gm(gm: Dict[str, Any], label: str, exact_gpu: str, exp_cc: str, exact_sms: int, require_traps: bool) -> None:
        gpu_s = gm.get("gpu")
        sms = gm.get("sm_count")
        if (gm.get("status") != "PASS" or gm.get("cert_pass") is not True
                or gm.get("scope") != "cert_p1b_b2a_smoke_cg_patch_0"
                or gm.get("cg_patch") != 0
                or gpu_s != exact_gpu
                or gm.get("compute_capability") != exp_cc
                or isinstance(sms, bool) or sms != exact_sms
                or gm.get("cert_binary_sha256") != disk_bins["cert_p1b_b2a"]
                or gm.get("rt_binary_sha256") != disk_bins["alien-ml-rt"]):
            raise ValueError(f"Gate M {label} failed invariants: {gm!r}")
        if require_traps:
            if a100_traps_log_path is None or not a100_traps_log_path.is_file():
                raise ValueError(f"Gate M {label} requires --a100-traps-log pointing to standalone cert_p1b_b2a output")
            traps_bytes = a100_traps_log_path.read_bytes()
            traps_text = traps_bytes.decode("utf-8", errors="strict")
            tlines = traps_text.splitlines()
            _fl = r"[0-9]+(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?"
            exp_patterns = [
                r"^=== Pure-Alien P1-B Batch 2A Certification \(sm_80, arch=sm_80\) ===$",
                rf"^  \[oracle\] recsys_cross bfm_bf16_tc rel_l2={_fl} \(arch=sm_80\)$",
                rf"^  \[oracle\] recsys_cross dcn_bf16_silu fwd rel_l2={_fl} db rel_l2={_fl} \(arch=sm_80\)$",
                r"^PASS \[1/4\]: recsys_cross \(BFM BF16 TC \+ DCN-v2 fwd/bwd/colsum_s2 launched \+ CPU FP64 oracles\)$",
                rf"^  \[oracle\] recsys_mmoe bf16 rel_l2={_fl} \(arch=sm_80\)$",
                r"^PASS \[2/4\]: recsys_mmoe \(BF16 fwd\+bwd \+ CPU FP64 oracle\)$",
                rf"^  \[oracle\] recsys_loss bce_f32 rel_l2={_fl} focal_bf16 rel_l2={_fl} \(arch=sm_80\)$",
                r"^PASS \[3/4\]: recsys_loss \(BCE F32 \+ Focal BF16 \+ CPU FP64 oracles\)$",
                rf"^  \[oracle\] listwise_attn self_bf16_d64 rel_l2={_fl} \(arch=sm_80\)$",
                rf"^  \[oracle\] listwise_attn pma_bf16_d128_masked rel_l2={_fl} \(arch=sm_80\)$",
                r"^PASS \[4/4\]: listwise_attn \(Self D=64 \+ Masked PMA D=128 BF16 TC train \+ CPU FP64 oracles\)$",
                r"^PASS \[5/5\]: b2a_opt_kernels \(all 22 new optimized Pure-Alien PTX kernels independently CPU-FP64 verified & sanitizer-clean\)$",
                r"^PASS \[5b/5\]: b2a_opt_guard_traps \(11/11 CUDA 719 refusals \+ 4/4 adjacent valid boundary controls verified\)$",
                r"^ALL PURE-ALIEN P1-B BATCH 2A CERTIFICATION TESTS PASSED \(sm_80\)!$",
            ]
            if len(tlines) != len(exp_patterns):
                raise ValueError(
                    f"Gate M {label} traps log must have exact {len(exp_patterns)} canonical lines (got {len(tlines)})"
                )
            for li, (ln, pat) in enumerate(zip(tlines, exp_patterns)):
                if not re.fullmatch(pat, ln):
                    raise ValueError(f"Gate M {label} traps log line {li + 1} mismatch: {ln!r}")
            computed_tsha = hashlib.sha256(traps_bytes).hexdigest()
            tsha = gm.get("traps_stdout_sha256")
            if gm.get("traps_verified") is not True or tsha != computed_tsha:
                raise ValueError(f"Gate M {label} traps_stdout_sha256 mismatch: json={tsha!r} computed={computed_tsha!r}")
        tools = gm.get("tools") or {}
        for t in ("memcheck", "racecheck", "initcheck", "synccheck"):
            if tools.get(t) != 0:
                raise ValueError(f"Gate M {label} tool {t} != 0")

    if not a100_only:
        _check_gm(gate_m_h100, "H100", "NVIDIA H100", "sm_90", 132, False)
    _check_gm(gate_m_a100, "A100", "NVIDIA PG509-210", "sm_80", 108, True)

    def _validate_round_trials(rtr: Any, flat: Any, rmeds: Any, tag: str) -> Tuple[List[List[float]], List[float], float]:
        if not isinstance(rtr, list) or len(rtr) != 6:
            raise ValueError(f"{tag}: expected 6 round blocks")
        clean_rtr: List[List[float]] = []
        recomp_meds: List[float] = []
        for bi, blk in enumerate(rtr):
            if not isinstance(blk, list) or len(blk) != 5:
                raise ValueError(f"{tag}: round {bi} must have 5 trials")
            cblk = []
            for x in blk:
                if isinstance(x, bool) or not isinstance(x, (int, float)) or not math.isfinite(float(x)) or float(x) < 1.0:
                    raise ValueError(f"{tag}: invalid trial {x!r} (< 1.0 us)")
                cblk.append(round(float(x), 3))
            clean_rtr.append(cblk)
            recomp_meds.append(round(float(np.median(cblk)), 3))
        concat = [x for blk in clean_rtr for x in blk]
        if flat is not None:
            if not isinstance(flat, list) or len(flat) != 30:
                raise ValueError(f"{tag}: expected 30 pooled trials")
            for a, b in zip(concat, flat):
                if isinstance(b, bool) or not isinstance(b, (int, float)) or abs(a - float(b)) > 0.002:
                    raise ValueError(f"{tag}: pooled trials mismatch")
        if rmeds is not None:
            if not isinstance(rmeds, list) or len(rmeds) != 6:
                raise ValueError(f"{tag}: expected 6 round medians")
            for a, b in zip(recomp_meds, rmeds):
                if isinstance(b, bool) or not isinstance(b, (int, float)) or abs(a - float(b)) > 0.002:
                    raise ValueError(f"{tag}: round medians mismatch")
        med = float(np.median(concat))
        if max(concat) > 2.0 * med:
            raise ValueError(f"{tag}: trial spread {max(concat) / med:.3f}x > 2.0x")
        if max(recomp_meds) > 2.0 * float(np.median(recomp_meds)):
            raise ValueError(f"{tag}: round-median spread > 2.0x")
        return clean_rtr, recomp_meds, med

    f32_cells = {
        "bfm_f32_b4096_d1024_r128_train",
        "mmoe_b2048_t7_e6_h512_f32_fwd", "mmoe_b2048_t7_e6_h512_f32_train",
        "bce_f32_b4096_t7", "bce_f32_b10240_t3", "focal_f32_b4096_t7", "focal_f32_b10240_t3",
        "self_20x20_d64_f32_train",
    }

    def _clean_doc(doc: Dict[str, Any], label: str, exact_gpu: str, exp_cc: str, exact_sms: int, mem_lo: float, mem_hi: float) -> Dict[str, List[Dict[str, Any]]]:
        if (doc.get("benchmark_status") != "certified_public_pypi_pytorch"
                or doc.get("pytorch") != "2.11.0+cu128"
                or doc.get("cuda") != "12.8"
                or doc.get("triton") != "3.6.0"
                or doc.get("tf32_enabled") is not False):
            raise ValueError(f"{label}: invalid software/status header")
        if not _valid_iso_utc(doc.get("date_utc")):
            raise ValueError(f"{label}: invalid date_utc={doc.get('date_utc')!r}")
        mem_gib = doc.get("total_memory_gib")
        if isinstance(mem_gib, bool) or not isinstance(mem_gib, (int, float)) or not math.isfinite(float(mem_gib)) or not (mem_lo <= float(mem_gib) <= mem_hi):
            raise ValueError(f"{label}: invalid total_memory_gib={mem_gib!r} (expected {mem_lo}..{mem_hi})")
        _validate_and_project_wheel_info(doc.get("torch_wheel"), live_wheel, label)
        gpu_name = doc.get("gpu")
        cc = doc.get("compute_capability")
        sms = doc.get("sm_count")
        pci = doc.get("pci_bus_id")
        pci_ok = (pci is None) or (isinstance(pci, str) and bool(_PCI_BUS_RE.fullmatch(pci)) and not pci.endswith(":00:00"))
        if gpu_name != exact_gpu or cc != exp_cc or isinstance(sms, bool) or sms != exact_sms or not pci_ok:
            raise ValueError(f"{label}: invalid GPU identity gpu={gpu_name!r} cc={cc!r} sm_count={sms!r} pci={pci!r}")
        inter = doc.get("interleaving") or {}
        if inter.get("rounds") != 6 or inter.get("trials_per_round") != 5 or inter.get("round_order") != ROUND_ORDER:
            raise ValueError(f"{label}: invalid interleaving metadata")
        _verify_manifest(doc.get("provenance") or {}, runner_sha, repo_root=repo, bins_dir=bins_dir)

        suites = doc.get("suites") or {}
        if set(suites.keys()) != set(CANONICAL_CELLS.keys()):
            raise ValueError(f"{label}: suite keys mismatch")
        cleaned: Dict[str, List[Dict[str, Any]]] = {}
        for sk, exp_ids in CANONICAL_CELLS.items():
            rows = suites[sk]
            if not isinstance(rows, list) or [r.get("cell") for r in rows] != exp_ids:
                raise ValueError(f"{label}.{sk}: canonical cell list mismatch")
            crows: List[Dict[str, Any]] = []
            for row in rows:
                cid = row["cell"]
                exp_kb = f"{exp_cc}_{_CANONICAL_BACKEND_SUFFIX[cid]}"
                exp_reps = 50 if sk == "recsys_loss" else 25
                if (row.get("arch") != exp_cc or row.get("kernel_backend") != exp_kb
                        or row.get("graph_mechanism") != "native_cuda_graph"
                        or row.get("graph_captured") is not True
                        or row.get("zero_staging_copies") is not True
                        or row.get("trials") != 30 or row.get("reps") != exp_reps):
                    raise ValueError(f"{label}.{sk}.{cid}: canonical metadata mismatch")
                a_rtr, a_rmeds, a_med = _validate_round_trials(
                    row.get("alien_round_trials_us"), row.get("alien_trials_us"), row.get("alien_round_medians_us"),
                    f"{label}.{sk}.{cid}.alien",
                )
                a_flat = [x for blk in a_rtr for x in blk]
                pt_arms = row.get("pt_arms")
                if not isinstance(pt_arms, dict) or set(pt_arms.keys()) != set(PT_ARMS_REQ):
                    raise ValueError(f"{label}.{sk}.{cid}: pt_arms keys mismatch")
                tol = 0.005 if cid in f32_cells else 0.03
                clean_arms: Dict[str, Dict[str, Any]] = {}
                ok_arms: Dict[str, float] = {}
                arm_rtrs: Dict[str, List[List[float]]] = {}
                ok_comp = 0
                for ak in PT_ARMS_REQ:
                    av = pt_arms[ak]
                    if not isinstance(av, dict) or av.get("status") not in ("ok", "error"):
                        raise ValueError(f"{label}.{sk}.{cid}.{ak}: invalid arm status")
                    if av["status"] == "error":
                        err_s = str(av.get("error", ""))
                        if not (label == "H100" and cid in _DISCLOSED_H100_MAX_AUTOTUNE_PARITY_CELLS
                                and ak == "compile_max-autotune-no-cudagraphs_cudagraph"
                                and err_s == "inductor_max_autotune_replay_parity_fail"):
                            raise ValueError(f"{label}.{sk}.{cid}.{ak}: unexpected arm error {err_s!r}")
                        err_rl = av.get("replay_rel_l2")
                        if isinstance(err_rl, bool) or not isinstance(err_rl, (int, float)) or not math.isfinite(float(err_rl)) or float(err_rl) <= tol:
                            raise ValueError(f"{label}.{sk}.{cid}.{ak}: excluded arm must record replay_rel_l2 > {tol}, got {err_rl!r}")
                        clean_err: Dict[str, Any] = {"status": "error", "error": err_s, "replay_rel_l2": round(float(err_rl), 6)}
                        if isinstance(av.get("replay_max_abs"), (int, float)) and not isinstance(av.get("replay_max_abs"), bool) and math.isfinite(float(av["replay_max_abs"])):
                            clean_err["replay_max_abs"] = round(float(av["replay_max_abs"]), 6)
                        clean_arms[ak] = clean_err
                        continue
                    ar_rtr, ar_rm, ar_med = _validate_round_trials(
                        av.get("round_trials_us"), None, av.get("round_medians_us"),
                        f"{label}.{sk}.{cid}.{ak}",
                    )
                    u_rep = av.get("us")
                    if isinstance(u_rep, bool) or not isinstance(u_rep, (int, float)) or abs(round(ar_med, 3) - float(u_rep)) > 0.005:
                        raise ValueError(f"{label}.{sk}.{cid}.{ak}: reported us mismatch")
                    gb = av.get("graph_breaks")
                    exp_gb = 0 if ak == "eager_cudagraph" else CANONICAL_GRAPH_BREAKS[cid]
                    if isinstance(gb, bool) or not isinstance(gb, int) or gb != exp_gb:
                        raise ValueError(f"{label}.{sk}.{cid}.{ak}: graph_breaks={gb!r} != expected {exp_gb}")
                    rrl = av.get("replay_rel_l2")
                    rma = av.get("replay_max_abs")
                    if (isinstance(rrl, bool) or not isinstance(rrl, (int, float)) or not math.isfinite(float(rrl)) or not (0.0 <= float(rrl) <= tol)
                            or isinstance(rma, bool) or not isinstance(rma, (int, float)) or not math.isfinite(float(rma)) or not (0.0 <= float(rma) <= 2.0)):
                        raise ValueError(f"{label}.{sk}.{cid}.{ak}: invalid replay parity")
                    ok_arms[ak] = round(ar_med, 3)
                    arm_rtrs[ak] = ar_rtr
                    clean_arms[ak] = {
                        "status": "ok",
                        "us": round(ar_med, 3),
                        "round_trials_us": ar_rtr,
                        "round_medians_us": ar_rm,
                        "graph_breaks": gb,
                        "replay_rel_l2": round(float(rrl), 6),
                        "replay_max_abs": round(float(rma), 6),
                    }
                    if ak.startswith("compile_"):
                        ok_comp += 1
                if ok_comp < 1:
                    raise ValueError(f"{label}.{sk}.{cid}: expected at least 1 valid torch.compile arm")
                best_arm = min(ok_arms.items(), key=lambda kv: (kv[1], kv[0]))[0]
                if row.get("pt_best_arm") != best_arm:
                    raise ValueError(f"{label}.{sk}.{cid}: pt_best_arm mismatch")
                p_rtr, p_rmeds, p_med = _validate_round_trials(
                    row.get("pt_round_trials_us"), row.get("pt_trials_us"), row.get("pt_round_medians_us"),
                    f"{label}.{sk}.{cid}.pt",
                )
                if p_rtr != arm_rtrs[best_arm]:
                    raise ValueError(f"{label}.{sk}.{cid}: row pt_round_trials_us != selected arm")
                p_flat = [x for blk in p_rtr for x in blk]
                pr = row.get("parity_rel_l2")
                exp_out_names = CANONICAL_OUTPUT_NAMES[cid]
                if not isinstance(pr, dict) or set(pr.keys()) != set(exp_out_names):
                    raise ValueError(f"{label}.{sk}.{cid}: parity_rel_l2 keys {sorted(pr.keys()) if isinstance(pr, dict) else pr!r} != {list(exp_out_names)}")
                clean_pr: Dict[str, float] = {}
                for pk in sorted(pr.keys()):
                    pv = pr[pk]
                    ptol = 0.005 if (pk in ("lse", "gate_probs", "task_stats", "total_loss") or cid in f32_cells) else 0.03
                    if isinstance(pv, bool) or not isinstance(pv, (int, float)) or not math.isfinite(float(pv)) or not (0.0 <= float(pv) <= ptol):
                        raise ValueError(f"{label}.{sk}.{cid}: invalid parity_rel_l2[{pk}]={pv!r} (tol={ptol})")
                    clean_pr[pk] = round(float(pv), 6)
                cbytes = row.get("alien_copied_bytes_per_replay")
                exp_cbytes = CANONICAL_COPIED_BYTES[cid]
                if isinstance(cbytes, bool) or not isinstance(cbytes, int) or cbytes != exp_cbytes:
                    raise ValueError(f"{label}.{sk}.{cid}: alien_copied_bytes_per_replay={cbytes!r} != expected {exp_cbytes}")
                sp, lo, hi = _bootstrap_ci_paired(p_rtr, a_rtr)
                computed = {
                    "cell": cid,
                    "arch": exp_cc,
                    "kernel_backend": exp_kb,
                    "graph_mechanism": "native_cuda_graph",
                    "graph_captured": True,
                    "zero_staging_copies": True,
                    "alien_copied_bytes_per_replay": cbytes,
                    "trials": 30,
                    "reps": exp_reps,
                    "alien_us": round(a_med, 3),
                    "alien_p95_us": round(float(np.percentile(a_flat, 95)), 3),
                    "pt_us": round(p_med, 3),
                    "pt_p95_us": round(float(np.percentile(p_flat, 95)), 3),
                    "pt_best_arm": best_arm,
                    "pt_eager_cg_us": ok_arms["eager_cudagraph"],
                    "pt_arms": clean_arms,
                    "speedup": round(sp, 3),
                    "ci95_lo": round(lo, 3),
                    "ci95_hi": round(hi, 3),
                    "status": _classify(sp, lo, hi),
                    "parity_reference": "canonical_eager_cudagraph",
                    "parity_rel_l2": clean_pr,
                    "max_rel_l2": round(max(clean_pr.values()), 6),
                    "alien_trials_us": a_flat,
                    "pt_trials_us": p_flat,
                    "alien_round_trials_us": a_rtr,
                    "pt_round_trials_us": p_rtr,
                    "alien_round_medians_us": a_rmeds,
                    "pt_round_medians_us": p_rmeds,
                }
                crows.append({k: computed[k] for k in _ROW_KEY_ORDER})
            cleaned[sk] = crows
        return cleaned

    h_suites = _clean_doc(h_doc, "H100", "NVIDIA H100", "sm_90", 132, 90.0, 97.0) if not a100_only else {}
    a_suites = _clean_doc(a_doc, "A100", "NVIDIA PG509-210", "sm_80", 108, 78.0, 82.0)

    def _summarize(rows: List[Dict[str, Any]]) -> Dict[str, Any]:
        wins = sum(1 for r in rows if r["status"] == "WIN")
        ties = sum(1 for r in rows if r["status"] == "TIE")
        wips = sum(1 for r in rows if r["status"] == "ACTIVE_WIP")
        gm = math.exp(sum(math.log(float(np.median(r["pt_trials_us"])) / float(np.median(r["alien_trials_us"]))) for r in rows) / len(rows))
        return {
            "total_cells": len(rows),
            "wins": wins,
            "ties": ties,
            "active_wip": wips,
            "win_rate": f"{wins}/{len(rows)} ({100.0 * wins / len(rows):.1f}%)",
            "geomean_vs_best_pt": round(gm, 4),
        }

    def _is_cublaslt(r: Dict[str, Any]) -> bool:
        return "cublaslt" in str(r.get("kernel_backend", "")).lower()

    h_all = [r for rows in h_suites.values() for r in rows]
    a_all = [r for rows in a_suites.values() for r in rows]
    a_parity_tensors = sum(len(r["parity_rel_l2"]) for r in a_all)
    h_parity_tensors = sum(len(r["parity_rel_l2"]) for r in h_all) if not a100_only else a_parity_tensors
    if h_parity_tensors != a_parity_tensors:
        raise ValueError(f"Parity tensor count mismatch H100={h_parity_tensors} vs A100={a_parity_tensors}")

    gate_m_note = (
        "cert_p1b_b2a eager smoke + CPU-FP64 numerical verification of all 22 optimized Batch-2A Pure-Alien PTX kernels "
        "+ 11 isolated CUDA 719 trap probes and 4 adjacent valid boundary controls across the 4 guard families "
        "(MMoE fwd, MMoE TC bwd, Loss reduce, DCN TC) "
        "(CUDA Graphs disabled; cuBLASLt-backed DCN-v2/F32-BFM GEMM stages are excluded from sanitizer smoke to "
        "avoid external CUTLASS racecheck noise and are parity-verified live across all "
        f"{a_parity_tensors} output tensors in bench_p1b_b2a_pure_aln_pt.py; verified 4/4 tools 0/0/0/0)."
    )

    proj_prov = {
        "implementation": exp_manifest["implementation"],
        "reproduce_build": exp_manifest["reproduce_build"],
        "closure_scope": exp_manifest["closure_scope"],
        "source_count": exp_manifest["source_count"],
        "closure_count": exp_manifest["closure_count"],
        "source_manifest_sha256": exp_manifest["source_manifest_sha256"],
        "closure_manifest_sha256": exp_manifest["closure_manifest_sha256"],
        "binary_manifest_sha256": exp_manifest["binary_manifest_sha256"],
        "runner_sha256": exp_manifest["runner_sha256"],
        "binary_files": dict(sorted(exp_manifest["binary_files"].items())),
        "files": dict(sorted(exp_manifest["files"].items())),
        "closure_files": dict(sorted(exp_manifest["closure_files"].items())),
    }
    proj_gs = _project_gate_s(gate_s)
    proj_gm_h = _project_gate_m(gate_m_h100) if not a100_only else {}
    proj_gm_a = _project_gate_m(gate_m_a100)
    proj_wheel_h = _validate_and_project_wheel_info(h_doc["torch_wheel"], live_wheel, "H100") if not a100_only else {}
    proj_wheel_a = _validate_and_project_wheel_info(a_doc["torch_wheel"], live_wheel, "A100")

    def _proj_inter(src_doc: Dict[str, Any], require_clocks: bool) -> Dict[str, Any]:
        src_i = src_doc.get("interleaving") or {}
        wrep = src_i.get("warmup_replays")
        if isinstance(wrep, bool) or not isinstance(wrep, int) or wrep < 1:
            raise ValueError(f"Missing/invalid interleaving.warmup_replays: {wrep!r}")
        clks = src_i.get("round_sm_clocks_mhz")
        if not isinstance(clks, list) or len(clks) != 6:
            raise ValueError(f"Missing/invalid interleaving.round_sm_clocks_mhz (expected 6 rounds): {clks!r}")
        for idx, rc in enumerate(clks):
            rnum = rc.get("round") if isinstance(rc, dict) else None
            if (not isinstance(rc, dict) or isinstance(rnum, bool) or not isinstance(rnum, int)
                    or rnum != idx + 1 or rc.get("order") != ROUND_ORDER[idx]):
                raise ValueError(f"Invalid round_sm_clocks_mhz[{idx}]: {rc!r}")
            for ck in ("pt_start_mhz", "pt_end_mhz", "aln_start_mhz", "aln_end_mhz"):
                v = rc.get(ck)
                if require_clocks:
                    if isinstance(v, bool) or not isinstance(v, int) or not (1000 <= v <= 2200):
                        raise ValueError(f"Missing/out-of-range clock {ck}={v!r} in round {idx + 1}")
                elif v is not None and (isinstance(v, bool) or not isinstance(v, int) or not (1000 <= v <= 2200)):
                    raise ValueError(f"Invalid clock {ck}={v!r} in round {idx + 1}")
            if require_clocks:
                if abs(int(rc["pt_start_mhz"]) - int(rc["aln_start_mhz"])) > 30:
                    raise ValueError(f"Round {idx + 1} start clocks diverged: pt={rc['pt_start_mhz']} aln={rc['aln_start_mhz']}")
                if abs(int(rc["pt_end_mhz"]) - int(rc["aln_end_mhz"])) > 30:
                    raise ValueError(f"Round {idx + 1} end clocks diverged: pt={rc['pt_end_mhz']} aln={rc['aln_end_mhz']}")
        return {
            "schedule": "6 interleaved alternating suite rounds (PT->ALN, ALN->PT x3; 12 exposures)",
            "rounds": 6,
            "round_order": list(ROUND_ORDER),
            "warmup_replays": wrep,
            "trials_per_round": 5,
            "pooled_trials": 30,
            "ci_method": "paired_block_bootstrap_2000",
            "round_sm_clocks_mhz": clks,
        }

    proj_inter_a = _proj_inter(a_doc, True)
    proj_inter = _proj_inter(h_doc, False) if not a100_only else proj_inter_a

    staged_objs: Dict[pathlib.Path, Dict[str, Any]] = {}
    staged_outputs: Dict[pathlib.Path, str] = {}

    a_pure = [r for r in a_all if not _is_cublaslt(r)]
    a_lt = [r for r in a_all if _is_cublaslt(r)]
    a_pub = {
        "schema": "alien_ml_p1b_b2a_pure_aln_v2",
        "date_utc": str(a_doc["date_utc"]),
        "benchmark_status": "certified_public_pypi_pytorch",
        "gpu": str(a_doc["gpu"]),
        "compute_capability": "sm_80",
        "sm_count": int(a_doc["sm_count"]),
        "total_memory_gib": round(float(a_doc["total_memory_gib"]), 2),
        "pci_bus_id": a_doc["pci_bus_id"],
        "pytorch": "2.11.0+cu128",
        "cuda": "12.8",
        "triton": "3.6.0",
        "tf32_enabled": False,
        "torch_wheel": proj_wheel_a,
        "interleaving": proj_inter_a,
        "provenance": proj_prov,
        "raw_capture_sha256": a_raw_sha,
        "summary": _summarize(a_all),
        "pure_alien_summary": _summarize(a_pure),
        "certification": {
            "pure_alien_gpu": False,
            "execution_scope": "mixed_pure_alien_ptx_and_cublaslt_recsys_cross",
            "pure_alien_cells": len(a_pure),
            "cublaslt_cells": len(a_lt),
            "cu_budget": 0,
            "graph_mechanism": "native_cuda_graph",
            "gate_m_scope_note": gate_m_note,
            "gate_s_ptxas_12_8_and_13_0": proj_gs,
            "gate_m_compute_sanitizer": proj_gm_a,
        },
        "suites": a_suites,
    }
    a_dst = repo / "bench/ml/results/results_a100_p1b_b2a_pure_aln.json"
    staged_objs[a_dst] = a_pub
    staged_outputs[a_dst] = _dumps_compact(a_pub)

    out_map = {} if a100_only else {
        "recsys_cross": ("bench/ml/results/results_h100_recsys_cross.json", "alien_ml_h100_recsys_cross_pure_aln_v2"),
        "recsys_mmoe": ("bench/ml/results/results_h100_recsys_mmoe.json", "alien_ml_h100_recsys_mmoe_pure_aln_v2"),
        "recsys_loss": ("bench/ml/results/results_h100_recsys_loss.json", "alien_ml_h100_recsys_loss_pure_aln_v2"),
        "listwise_attn": ("bench/ml/results/results_h100_listwise_attn.json", "alien_ml_h100_listwise_attn_pure_aln_v2"),
    }
    h_sms = int(h_doc["sm_count"]) if not a100_only else 0
    for sk, (rel_out, schema_name) in out_map.items():
        rows = h_suites[sk]
        lt_rows = [r for r in rows if _is_cublaslt(r)]
        pure_rows = [r for r in rows if not _is_cublaslt(r)]
        is_pure = (len(lt_rows) == 0)
        suite_tensors = sum(len(r["parity_rel_l2"]) for r in rows)
        cert_b: Dict[str, Any] = {
            "pure_alien_gpu": is_pure,
            "execution_scope": "pure_alien_ptx_only" if is_pure else "mixed_pure_alien_ptx_and_cublaslt_recsys_cross",
            "pure_alien_cells": len(pure_rows),
            "cublaslt_cells": len(lt_rows),
            "parity_tensors_verified": suite_tensors,
            "cu_budget": 0,
            "graph_mechanism": "native_cuda_graph",
            "cg_patch": 0,
            "device_capability": "sm_90",
            "gate_m_scope_note": gate_m_note,
            "gate_s_ptxas_12_8_and_13_0": proj_gs,
            "gate_m_compute_sanitizer": proj_gm_h,
            "companion_a100_summary": _summarize(a_suites[sk]),
        }
        if not is_pure:
            cert_b["pure_alien_summary"] = _summarize(pure_rows)
        sdoc = {
            "schema": schema_name,
            "suite": sk,
            "date_utc": str(h_doc["date_utc"]),
            "benchmark_status": "certified_public_pypi_pytorch",
            "hardware": {
                "gpu": str(h_doc["gpu"]),
                "compute_capability": "sm_90",
                "sm_count": h_sms,
                "total_memory_gib": round(float(h_doc["total_memory_gib"]), 2),
                "pci_bus_id": h_doc["pci_bus_id"],
                "allocation": f"single_gpu_captured_{h_sms}sm",
            },
            "software": {
                "pytorch_version": "2.11.0+cu128",
                "cuda_version": "12.8",
                "triton_version": "3.6.0",
                "tf32_enabled": False,
                "torch_wheel": proj_wheel_h,
            },
            "interleaving": proj_inter,
            "provenance": proj_prov,
            "raw_capture_sha256": h_raw_sha,
            "certification": cert_b,
            "protocol": (
                "6 interleaved alternating suite rounds (PT->ALN, ALN->PT x3; 5 trials/round = 30 pooled trials per side; "
                "paired-block 2000-resample bootstrap CI preserving round pairing) using queued async on-device "
                "CUDA-event CUDA-Graph replay timing on both Alien (native CUDA Graph capture, zero output staging copies "
                "per replay, allow_tf32=False across all 4 suites, identical per-cell warmup and per-round GPU SM clock "
                "prime on both arms with SM clocks logged per round) and official PyTorch cu128 wheel 2.11.0+cu128 "
                "(allow_tf32=False, fastest valid arm across Eager CG, torch.compile(default)+CG, and "
                "torch.compile(max-autotune-no-cudagraphs)+CG with unique per-(cell,arm) code objects, zero-recompile "
                "assertion during timed rounds, and zeroed-buffer post-replay verification on every timed graph; "
                "listwise_attn uses fused aten._scaled_dot_product_efficient_attention plus independent FP32 logsumexp "
                "oracle), classified under the 3% tie band (>=1.03x and paired 95% CI > 1.0 WIN; <=0.97x or paired "
                f"95% CI < 1.0 ACTIVE_WIP; else TIE) and live whole-tensor float64 parity across all {suite_tensors} "
                f"suite output tensors ({h_parity_tensors} total across all 29 cells)."
            ),
            "summary": _summarize(rows),
            "rows": rows,
        }
        dst_p = repo / rel_out
        staged_objs[dst_p] = sdoc
        staged_outputs[dst_p] = _dumps_compact(sdoc)

    for dst_p, sobj in staged_objs.items():
        _assert_no_local_paths(sobj, dst_p.name)
    for dst_p, payload in staged_outputs.items():
        if _LOCAL_PATH_RE.search(payload):
            raise ValueError(f"Public-scope hygiene violation: local path leaked into {dst_p.name}")

    for dst_p in staged_outputs:
        if dst_p.exists() and dst_p.is_dir():
            raise IsADirectoryError(f"Destination is a directory: {dst_p}")
    pid = os.getpid()
    tmp_pairs: List[Tuple[pathlib.Path, pathlib.Path, pathlib.Path]] = []
    replaced: List[Tuple[pathlib.Path, pathlib.Path, bool]] = []
    try:
        for dst_p, payload in staged_outputs.items():
            tmp_p = dst_p.with_suffix(dst_p.suffix + f".tmp.{pid}")
            bak_p = dst_p.with_suffix(dst_p.suffix + f".bak.{pid}")
            tmp_p.write_text(payload, encoding="utf-8")
            if dst_p.is_file():
                bak_p.write_bytes(dst_p.read_bytes())
            tmp_pairs.append((tmp_p, dst_p, bak_p))
        for tmp_p, dst_p, bak_p in tmp_pairs:
            had_bak = bak_p.is_file()
            os.replace(tmp_p, dst_p)
            replaced.append((dst_p, bak_p, had_bak))
    except Exception:
        rollback_ok = True
        for dst_p, bak_p, had_bak in reversed(replaced):
            try:
                if had_bak and bak_p.is_file():
                    os.replace(bak_p, dst_p)
                elif dst_p.is_file():
                    dst_p.unlink()
            except OSError:
                rollback_ok = False
        for tmp_p, _, bak_p in tmp_pairs:
            try:
                if tmp_p.exists():
                    tmp_p.unlink()
            except OSError:
                pass
            if rollback_ok:
                try:
                    if bak_p.exists():
                        bak_p.unlink()
                except OSError:
                    pass
        raise

    for _, _, bak_p in tmp_pairs:
        try:
            if bak_p.exists():
                bak_p.unlink()
        except OSError:
            pass

    a_sum = a_pub["summary"]
    if not a100_only:
        h_sum = _summarize(h_all)
        print(f"B2A_REDUCED_OK: H100={h_sum['win_rate']} gm={h_sum['geomean_vs_best_pt']}x | A100={a_sum['win_rate']} gm={a_sum['geomean_vs_best_pt']}x")
    else:
        print(f"B2A_REDUCED_A100_OK: A100={a_sum['win_rate']} gm={a_sum['geomean_vs_best_pt']}x")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=["write_manifest", "run_full", "reduce", "reduce_a100"], default="run_full")
    ap.add_argument("--repo", default=str(pathlib.Path(__file__).resolve().parents[3]))
    ap.add_argument("--bins-dir", required=True)
    ap.add_argument("--out", default="")
    ap.add_argument("--h100-raw", default="")
    ap.add_argument("--a100-raw", default="")
    ap.add_argument("--h100-log", default="")
    ap.add_argument("--a100-log", default="")
    ap.add_argument("--gate-s-json", default="")
    ap.add_argument("--gate-m-h100-json", default="")
    ap.add_argument("--gate-m-a100-json", default="")
    ap.add_argument("--a100-traps-log", default="")
    ap.add_argument("--warmup", type=int, default=120)
    ap.add_argument("--reps", type=int, default=25)
    args = ap.parse_args()
    if args.mode == "write_manifest":
        m = compute_b2a_manifest(pathlib.Path(args.repo).resolve(), pathlib.Path(args.bins_dir))
        pathlib.Path(args.out).write_text(json.dumps(m, indent=2) + "\n", encoding="utf-8")
        print(f"WROTE_B2A_MANIFEST: {args.out}")
    elif args.mode == "reduce":
        if not args.h100_log or not args.a100_log or not args.a100_traps_log:
            raise SystemExit("--h100-log, --a100-log, and --a100-traps-log are required for --mode reduce")
        _validate_and_reduce_b2a(
            pathlib.Path(args.repo).resolve(),
            pathlib.Path(args.bins_dir),
            pathlib.Path(args.h100_raw),
            pathlib.Path(args.a100_raw),
            pathlib.Path(args.h100_log),
            pathlib.Path(args.a100_log),
            pathlib.Path(args.gate_s_json),
            pathlib.Path(args.gate_m_h100_json),
            pathlib.Path(args.gate_m_a100_json),
            pathlib.Path(args.a100_traps_log),
        )
    elif args.mode == "reduce_a100":
        if not args.a100_log or not args.a100_traps_log:
            raise SystemExit("--a100-log and --a100-traps-log are required for --mode reduce_a100")
        _validate_and_reduce_b2a(
            pathlib.Path(args.repo).resolve(),
            pathlib.Path(args.bins_dir),
            None,
            pathlib.Path(args.a100_raw),
            None,
            pathlib.Path(args.a100_log),
            pathlib.Path(args.gate_s_json),
            None,
            pathlib.Path(args.gate_m_a100_json),
            pathlib.Path(args.a100_traps_log),
        )
    else:
        run_full_suite(
            pathlib.Path(args.bins_dir),
            pathlib.Path(args.out) if args.out else None,
            args.warmup,
            args.reps,
        )


if __name__ == "__main__":
    main()
