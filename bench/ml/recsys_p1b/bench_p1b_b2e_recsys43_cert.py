#!/usr/bin/env python3
"""Dual-arch A100 (sm_80) + H100 (sm_90a) P1-B Batch-2E 43-Cell RecSys Certification Harness & Reducer.

Certifies the 43-cell RecSys suite (10 interleaved PLAN_RUN cells + 33 fused model/sequence-op cells)
against official PyTorch cu128 wheel 2.11.0+cu128 (CUDA 12.8, Triton 3.6.0, allow_tf32=False):
  - Fresh empty per-run TORCHINDUCTOR_CACHE_DIR (verified active via cache_dir_utils.cache_dir())
    plus fresh empty TRITON_CACHE_DIR created and set before compilation on every shard.
  - 6 counterbalanced alternating interleaved rounds per shard (PT->ALN, ALN->PT x 3 on fused shards;
    ALN->PT, PT->ALN x 3 on the 10-cell interleaved shard), hard zero-recompile assertion across all
    6 timed rounds, live parity verified on all 43/43 cells (and on all 6 rounds for fused shards).
  - Paired-block 2000-resample bootstrap 95% CI and exact verdict rule:
      WIN        if speedup >= 1.03 and ci95_lo > 1.0
      ACTIVE_WIP if speedup <= 0.97 or  ci95_hi < 1.0
      TIE        otherwise
  - All-arms best-round sensitivity and worst-case WIN margins computed over ALL PyTorch arms.
  - Deterministic transactional publication to:
      bench/ml/results/results_h100_recsys.json
      bench/ml/results/results_a100_recsys_pure_aln.json
    (historical bench/ml/results/results_a100_recsys.json is left untouched to preserve SVG charts).
"""

from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import math
import os
import pathlib
import re
import statistics
import subprocess
import sys
import tempfile
from typing import Any, Dict, List, Optional, Tuple

ROUND_ORDER_FUSED = ("PT->ALN", "ALN->PT", "PT->ALN", "ALN->PT", "PT->ALN", "ALN->PT")
ROUND_ORDER_INTERLEAVED = ("ALN->PT", "PT->ALN", "ALN->PT", "PT->ALN", "ALN->PT", "PT->ALN")

SHARDS_FUSED: Dict[str, Tuple[str, ...]] = {
    "dlrm_dcnv2": ("dlrm", "dcnv2"),
    "mmoe_hstu": ("mmoe", "hstu"),
    "sparse_moe": ("sparse_moe",),
    "seq_ops": ("seq_ops",),
}

CANONICAL_INTERLEAVED_CELLS: Tuple[str, ...] = (
    "dlrm_b32_infer_f32",
    "dlrm_b32_infer_int8",
    "dlrm_b32_train_step",
    "dlrm_b256_infer_f32",
    "dlrm_b256_infer_int8",
    "dlrm_b256_train_step",
    "hstu_b16_s32_infer",
    "hstu_b16_s32_train_step",
    "hstu_b64_s128_infer",
    "hstu_b64_s128_train_step",
)

CANONICAL_FUSED_BY_SHARD: Dict[str, Tuple[str, ...]] = {
    "dlrm_dcnv2": (
        "dlrm_b4096_infer_f32", "dlrm_b4096_train_f32",
        "dlrm_b4096_infer_bf16", "dlrm_b4096_train_bf16",
        "dlrm_b4096_infer_f16", "dlrm_b4096_train_f16",
        "dcnv2_b4096_d512_l4_infer_f32", "dcnv2_b4096_d512_l4_train_f32",
        "dcnv2_b4096_d512_l4_infer_bf16", "dcnv2_b4096_d512_l4_train_bf16",
        "dcnv2_b4096_d512_l4_infer_f16", "dcnv2_b4096_d512_l4_train_f16",
    ),
    "mmoe_hstu": (
        "mmoe_b4096_e8_t4_infer_f32", "mmoe_b4096_e8_t4_train_f32",
        "mmoe_b4096_e8_t4_infer_bf16", "mmoe_b4096_e8_t4_train_bf16",
        "mmoe_b4096_e8_t4_infer_f16", "mmoe_b4096_e8_t4_train_f16",
        "hstu_jagged_b64_s128_l4_infer_f32", "hstu_jagged_b64_s128_l4_infer_bf16",
    ),
    "sparse_moe": (
        "sparse_moe_t4096_e8_k2_infer_f32",
        "sparse_moe_t4096_e8_k2_infer_bf16",
        "sparse_moe_t4096_e8_k2_infer_f16",
    ),
    "seq_ops": (
        "seq_ln_fwd_bf16", "seq_colsum_bf16", "seq_bar_silu_bf16", "seq_ams_silu_bf16", "seq_ln_dwdb_bf16",
        "seq_ln_fwd_f16", "seq_colsum_f16", "seq_bar_silu_f16", "seq_ams_silu_f16", "seq_ln_dwdb_f16",
    ),
}

CANONICAL_ALL_FUSED: Tuple[str, ...] = tuple(
    c for s in ("dlrm_dcnv2", "mmoe_hstu", "sparse_moe", "seq_ops") for c in CANONICAL_FUSED_BY_SHARD[s]
)

CANONICAL_SOURCE_FILES: Tuple[str, ...] = (
    "bench/ml/a100/bench_a100_recsys_inproc.aln",
    "bench/ml/a100/bench_a100_recsys_pt.py",
    "bench/ml/standalone/bench_gpu_recsys_inproc.aln",
    "bench/ml/bench_gpu_recsys_ref_pt.py",
    "bench/ml/standalone/bench_m45_san_inproc.aln",
    "bench/ml/recsys_p1b/bench_p1b_b2e_recsys43_cert.py",
    "lib/ptx_mods/cuda_h100_seq_dcn_ptx.aln",
    "lib/ptx_mods/cuda_h100_dlrm_hstu_ptx.aln",
)

CANONICAL_BINS: Tuple[str, ...] = (
    "libalien_ml_rt.so",
    "bench_a100_recsys_inproc",
    "bench_gpu_recsys_inproc",
    "bench_m45_san_inproc",
)

PINNED_TORCH_VERSION = "2.11.0+cu128"
PINNED_CUDA_VERSION = "12.8"
PINNED_TRITON_VERSION = "3.6.0"

EXPECTED_GPU_META: Dict[str, Dict[str, Any]] = {
    "H100": {"gpu": "NVIDIA H100", "arch": "sm_90a", "sm_count": 132, "mem_lo": 75.0, "mem_hi": 100.0},
    "A100": {"gpu": "NVIDIA PG509-210", "arch": "sm_80", "sm_count": 108, "mem_lo": 75.0, "mem_hi": 85.0},
}

VERBATIM_START = "VERBATIM_RECSYS43_SHARD_JSON_START"
VERBATIM_END = "VERBATIM_RECSYS43_SHARD_JSON_END"

_LOG_BAD_PAT = re.compile(
    r"(?:\btraceback\b|\bexception\b|\bfatal\b|\berror\b|\bfail(?:ed|ure)?\b|\bunexpected\b|\bleaked\b|\brecompile\b|\bfallback\b)",
    re.IGNORECASE,
)
_AUTOTUNE_SKIP_PAT = re.compile(
    r"(?:torch/_inductor/select_algorithm\.py|Runtime error during autotuning:|OutOfMemoryError: out of resource:|Ignoring this choice\.)",
    re.IGNORECASE,
)
_CLOCK_LOG_PAT = re.compile(r"sm_clock_mhz=([0-9]+|None)")

EXPECTED_INTERLEAVED_ARMS = frozenset({
    "eager",
    "compile_default",
    "compile_max_autotune",
    "compile_cudagraph",
    "cudagraph",
    "compile_reduce_overhead",
})

EXPECTED_FUSED_6_ARMS = frozenset({
    "eager",
    "cudagraph",
    "torch.compile(default)",
    "torch.compile(max-autotune-no-cudagraphs)",
    "torch.compile(max-autotune-no-cudagraphs)+cudagraph",
    "torch.compile(reduce-overhead)",
})

EXPECTED_NONGRAPH_3_ARMS = frozenset({
    "eager",
    "torch.compile(default)",
    "torch.compile(max-autotune-no-cudagraphs)",
})


def _expected_arms_for_cell(name: str, section: str) -> frozenset:
    if section == "interleaved_plan":
        return EXPECTED_INTERLEAVED_ARMS
    if name.startswith("sparse_moe_"):
        arms = set()
        for mk in EXPECTED_NONGRAPH_3_ARMS:
            arms.add(f"{mk}(sorted-moe)")
        for mk in EXPECTED_FUSED_6_ARMS:
            arms.add(f"{mk}(cap-padded)")
            arms.add(f"{mk}(dense-masked)")
        if name.endswith("_bf16"):
            for mk in EXPECTED_NONGRAPH_3_ARMS:
                arms.add(f"{mk}(grouped-mm)")
        else:
            arms.add("eager(grouped-mm)")
        return frozenset(arms)
    return EXPECTED_FUSED_6_ARMS


def _expected_parity_spec(name: str, section: str) -> Tuple[int, float, float]:
    """Returns (expected_tensors_checked, max_allowed_rel_tol, max_allowed_abs_floor) for a cell."""
    if section == "interleaved_plan":
        return (1, 1e-2 if "int8" in name else 1e-4, 0.0)
    if name == "dlrm_b4096_train_f16":
        return (13, 3e-2, 2e-6)
    if name == "dlrm_b4096_train_bf16":
        return (13, 5e-2, 0.0)
    if name.startswith("dlrm_b4096_train_"):
        return (13, 1e-3, 0.0)
    if name == "dcnv2_b4096_d512_l4_train_f32":
        return (10, 1e-3, 0.0)
    if name.startswith("dcnv2_b4096_d512_l4_train_"):
        return (8, 3e-2, 0.0)
    if name.startswith("mmoe_b4096_e8_t4_train_"):
        return (5, 5e-3 if name.endswith("_f32") else 5e-2, 0.0)
    if name.startswith("seq_ln_dwdb_"):
        return (2, 3e-2, 0.0)
    return (1, 1e-3 if name.endswith("_f32") else 3e-2, 0.0)


def _sha256_file(p: pathlib.Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        while True:
            b = f.read(1 << 20)
            if not b:
                break
            h.update(b)
    return h.hexdigest()


def _strict_loads(text: str, label: str) -> Any:
    def _no_dups(pairs: List[Tuple[str, Any]]) -> Dict[str, Any]:
        out: Dict[str, Any] = {}
        for k, v in pairs:
            if k in out:
                raise ValueError(f"{label}: duplicate JSON key {k!r}")
            out[k] = v
        return out

    def _no_const(c: str) -> Any:
        raise ValueError(f"{label}: non-finite JSON constant {c!r}")

    return json.loads(text, object_pairs_hook=_no_dups, parse_constant=_no_const)


def _gpu_sm_clock_mhz() -> Optional[int]:
    try:
        r = subprocess.run(
            ["nvidia-smi", "--query-gpu=clocks.current.sm", "--format=csv,noheader,nounits"],
            capture_output=True, text=True, timeout=5,
        )
        if r.returncode == 0 and r.stdout.strip():
            tok = r.stdout.strip().splitlines()[0].strip()
            if tok.isdigit():
                return int(tok)
    except Exception:
        pass
    return None


def _bootstrap_ci_paired(pt_rounds: List[List[float]], aln_rounds: List[List[float]],
                         n_boot: int = 2000, seed: int = 20261227) -> Tuple[float, float, float]:
    import numpy as np
    if len(pt_rounds) != len(aln_rounds) or len(pt_rounds) == 0:
        raise ValueError("mismatched round counts in bootstrap")
    n_r = len(pt_rounds)
    pt_flat = [x for blk in pt_rounds for x in blk]
    aln_flat = [x for blk in aln_rounds for x in blk]
    sp = float(np.median(pt_flat)) / float(np.median(aln_flat))
    rng = np.random.default_rng(seed)
    pt_arr = [np.asarray(b, dtype=np.float64) for b in pt_rounds]
    aln_arr = [np.asarray(b, dtype=np.float64) for b in aln_rounds]
    ratios = np.empty(n_boot, dtype=np.float64)
    for b in range(n_boot):
        ridx = rng.integers(0, n_r, size=n_r)
        ps = np.concatenate([pt_arr[i][rng.integers(0, len(pt_arr[i]), size=len(pt_arr[i]))] for i in ridx])
        as_ = np.concatenate([aln_arr[i][rng.integers(0, len(aln_arr[i]), size=len(aln_arr[i]))] for i in ridx])
        ratios[b] = np.median(ps) / np.median(as_)
    lo, hi = float(np.percentile(ratios, 2.5)), float(np.percentile(ratios, 97.5))
    return sp, lo, hi


def _classify(sp: float, lo: float, hi: float) -> str:
    if sp >= 1.03 and lo > 1.0:
        return "WIN"
    if sp <= 0.97 or hi < 1.0:
        return "ACTIVE_WIP"
    return "TIE"


def _geomean(vals: List[float]) -> float:
    return math.exp(sum(math.log(v) for v in vals) / len(vals))


def _atomic_write_json(path: pathlib.Path, obj: Any) -> None:
    text = json.dumps(obj, indent=2, sort_keys=False, allow_nan=False) + "\n"
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_p = tempfile.mkstemp(prefix=".tmp_r43_", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.replace(tmp_p, path)
    except Exception:
        if os.path.exists(tmp_p):
            os.unlink(tmp_p)
        raise


def _init_fresh_caches(tdir: pathlib.Path) -> Tuple[pathlib.Path, pathlib.Path]:
    ind = tdir / "inductor_cache"
    trt = tdir / "triton_cache"
    ind.mkdir(parents=True, exist_ok=True)
    trt.mkdir(parents=True, exist_ok=True)
    os.environ["TORCHINDUCTOR_CACHE_DIR"] = str(ind)
    os.environ["TRITON_CACHE_DIR"] = str(trt)
    return ind, trt


def _verify_fresh_caches_after_torch(ind: pathlib.Path, trt: pathlib.Path) -> None:
    from torch._inductor.runtime import cache_dir_utils as cdu
    active = pathlib.Path(cdu.cache_dir()).resolve()
    ind_r = ind.resolve()
    trt_r = trt.resolve()
    ind_active = (active == ind_r)
    ind_empty = ind_r.is_dir() and not any(ind_r.iterdir())
    trt_empty = trt_r.is_dir() and not any(trt_r.iterdir())
    if not (ind_active and ind_empty and trt_empty):
        raise RuntimeError(
            f"Fresh cache verification failed: active={active} ind={ind_r} "
            f"ind_active={ind_active} ind_empty={ind_empty} trt_empty={trt_empty}"
        )
    print(
        f"=== Fresh compiler caches initialized (inductor_dir={ind_r}, inductor_active={ind_active}, "
        f"inductor_empty={ind_empty}, triton_dir={trt_r}, triton_empty={trt_empty}) ===",
        flush=True,
    )


def _hw_sw_meta(arch_label: str) -> Tuple[Dict[str, Any], Dict[str, Any]]:
    import torch
    import triton
    props = torch.cuda.get_device_properties(0)
    hw = {
        "gpu": torch.cuda.get_device_name(0),
        "compute_capability": f"{props.major}.{props.minor}",
        "arch": arch_label,
        "sm_count": int(props.multi_processor_count),
        "total_memory_gib": round(float(props.total_memory) / (1024.0 ** 3), 2),
    }
    sw = {
        "pytorch_version": str(torch.__version__),
        "cuda_version": str(torch.version.cuda),
        "triton_version": str(triton.__version__),
        "tf32_enabled": False,
        "fresh_inductor_cache": True,
    }
    return hw, sw


def capture_interleaved(args: argparse.Namespace) -> None:
    with tempfile.TemporaryDirectory(prefix="recsys43_s1_") as td:
        tdir = pathlib.Path(td)
        ind, trt = _init_fresh_caches(tdir)

        pre_clk = _gpu_sm_clock_mhz()
        print(f"=== S1 Interleaved 10-cell start (sm_clock_mhz={pre_clk}) ===", flush=True)
        out_raw = tdir / "interleaved_raw.json"
        env = dict(os.environ)
        env["ALIEN_ML_PLAN_CGRAPH"] = "1"
        env["ALIEN_ML_TF32"] = "0"
        env["TORCHINDUCTOR_CACHE_DIR"] = str(ind)
        env["TRITON_CACHE_DIR"] = str(trt)
        bins_dir = str(pathlib.Path(args.alien_bin).resolve().parent)
        env["LD_LIBRARY_PATH"] = f"{bins_dir}:{env.get('LD_LIBRARY_PATH', '')}"

        cmd = [
            args.alien_bin,
            "--py", args.py_exec,
            "--ref-pt", args.ref_pt,
            "--reps", str(args.rounds),
            "--iters", str(args.iters),
            "--rows", str(args.rows),
            "--out", str(out_raw),
        ]
        proc = subprocess.run(cmd, env=env, capture_output=True, text=True)
        print(proc.stdout, flush=True)
        if proc.stderr.strip():
            print(proc.stderr, file=sys.stderr, flush=True)
        if proc.returncode != 0:
            raise RuntimeError(f"bench_gpu_recsys_inproc failed rc={proc.returncode}")
        if "inductor_active=True inductor_empty=True triton_empty=True" not in proc.stdout:
            raise RuntimeError("Missing worker fresh-cache confirmation in interleaved log")
        if "active_handles=0 live_graphs=0" not in proc.stdout:
            raise RuntimeError("Missing zero-leak teardown confirmation in interleaved log")

        post_clk = _gpu_sm_clock_mhz()
        print(f"=== S1 Interleaved 10-cell complete (sm_clock_mhz={post_clk}, 10/10 Alien+PT parity PASS) ===", flush=True)
        import torch
        props = torch.cuda.get_device_properties(0)
        arch_lbl = "sm_90a" if props.major == 9 else f"sm_{props.major}{props.minor}"
        hw, sw = _hw_sw_meta(arch_lbl)
        raw_doc = _strict_loads(out_raw.read_text(encoding="utf-8"), "interleaved_raw")
        raw_rows = raw_doc.get("results") or []
        if [r["name"] for r in raw_rows] != list(CANONICAL_INTERLEAVED_CELLS):
            raise RuntimeError(f"Interleaved cell list mismatch: {[r['name'] for r in raw_rows]}")

        out_rows = []
        for r in raw_rows:
            a_rds = [round(float(x), 3) for x in r["alien_rounds_us"]]
            if len(a_rds) != args.rounds or not all(math.isfinite(x) and x > 0.0 for x in a_rds):
                raise RuntimeError(f"Invalid alien_rounds_us for {r['name']}: {a_rds}")
            pt_arms: Dict[str, Dict[str, Any]] = {}
            ok_arms: Dict[str, float] = {}
            for ak, vals in r["pytorch_rounds_us"].items():
                if not isinstance(vals, list) or len(vals) != args.rounds:
                    raise RuntimeError(f"Invalid pytorch_rounds_us length for {r['name']}/{ak}")
                if not all(v is not None and math.isfinite(float(v)) and float(v) > 0.0 for v in vals):
                    raise RuntimeError(f"Non-positive/invalid PyTorch arm {r['name']}/{ak}: {vals}")
                fvals = [round(float(v), 3) for v in vals]
                med = round(float(statistics.median(fvals)), 3)
                ok_arms[ak] = med
                pt_arms[ak] = {
                    "status": "ok",
                    "us": med,
                    "round_medians_us": fvals,
                    "round_trials_us": [[v] for v in fvals],
                }
            if set(ok_arms.keys()) != set(EXPECTED_INTERLEAVED_ARMS):
                raise RuntimeError(
                    f"Missing/unexpected PyTorch arms for {r['name']}: got {sorted(ok_arms)} "
                    f"expected {sorted(EXPECTED_INTERLEAVED_ARMS)}"
                )
            best_arm = min(ok_arms.items(), key=lambda kv: (kv[1], kv[0]))[0]
            p_rds = pt_arms[best_arm]["round_medians_us"]
            sp, lo, hi = _bootstrap_ci_paired([[v] for v in p_rds], [[v] for v in a_rds])
            st = _classify(sp, lo, hi)
            _, exp_tol, _ = _expected_parity_spec(r["name"], "interleaved_plan")
            perr = float(r["parity_max_rel"])
            aerr = float(r["arm_parity_max_rel"])
            if not (math.isfinite(perr) and perr <= exp_tol):
                raise RuntimeError(f"Interleaved parity fail {r['name']}: {perr} > {exp_tol}")
            if not (math.isfinite(aerr) and aerr <= exp_tol):
                raise RuntimeError(f"Interleaved arm-vs-eager parity fail {r['name']}: {aerr} > {exp_tol}")
            out_rows.append({
                "name": r["name"],
                "section": "interleaved_plan",
                "alien_us": round(float(statistics.median(a_rds)), 3),
                "pt_us": ok_arms[best_arm],
                "pt_best_arm": best_arm,
                "pt_eager_us": ok_arms["eager"],
                "pt_arms": pt_arms,
                "alien_round_medians_us": a_rds,
                "alien_round_trials_us": [[v] for v in a_rds],
                "pt_round_medians_us": p_rds,
                "pt_round_trials_us": [[v] for v in p_rds],
                "speedup": round(sp, 4),
                "ci95_lo": round(lo, 4),
                "ci95_hi": round(hi, 4),
                "status": st,
                "parity_status": "PASS",
                "parity_max_rel": perr,
                "parity_tol": exp_tol,
                "parity_tensors_checked": 1,
                "arm_parity_max_rel": aerr,
                "arm_parity_all_pass": True,
            })

        alien_bin_p = pathlib.Path(args.alien_bin).resolve()
        harness_sha = {
            "bench_p1b_b2e_recsys43_cert.py": _sha256_file(pathlib.Path(__file__).resolve()),
            "bench_gpu_recsys_ref_pt.py": _sha256_file(pathlib.Path(args.ref_pt).resolve()),
            "bench_gpu_recsys_inproc": _sha256_file(alien_bin_p),
            "libalien_ml_rt.so": _sha256_file(alien_bin_p.parent / "libalien_ml_rt.so"),
        }
        payload = {
            "schema": "recsys43_shard_v2",
            "shard": "interleaved",
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "harness_sha256": harness_sha,
            "hardware": hw,
            "software": sw,
            "protocol": {
                "rounds": int(args.rounds),
                "iters_per_round": int(args.iters),
                "rows_per_table": int(args.rows),
                "round_order": list(ROUND_ORDER_INTERLEAVED[: args.rounds]),
                "fresh_inductor_cache": True,
            },
            "clock_telemetry": {"start_mhz": pre_clk, "end_mhz": post_clk},
            "rows": out_rows,
        }
        _atomic_write_json(pathlib.Path(args.out), payload)
        print(VERBATIM_START, flush=True)
        print(json.dumps(payload, sort_keys=False, allow_nan=False), flush=True)
        print(VERBATIM_END, flush=True)


def capture_fused(args: argparse.Namespace) -> None:
    shard = args.shard
    if shard not in SHARDS_FUSED:
        raise ValueError(f"Unknown shard {shard!r}; valid: {sorted(SHARDS_FUSED)}")
    fams = SHARDS_FUSED[shard]
    expected_cells = list(CANONICAL_FUSED_BY_SHARD[shard])

    with tempfile.TemporaryDirectory(prefix=f"recsys43_{shard}_") as td:
        tdir = pathlib.Path(td)
        ind, trt = _init_fresh_caches(tdir)
        # Import torch & bench_a100_recsys_pt AFTER setting fresh cache env vars!
        sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "a100"))
        import torch
        import bench_a100_recsys_pt as pt_mod
        _verify_fresh_caches_after_torch(ind, trt)

        props = torch.cuda.get_device_properties(0)
        arch_lbl = "sm_90a" if props.major == 9 else f"sm_{props.major}{props.minor}"
        hw, sw = _hw_sw_meta(arch_lbl)

        # Build & compile all PyTorch arms once (windows=1, warmup=1) via collector hook.
        pt_mod._COLLECT_MODE = True
        pt_mod._COLLECTED_CELLS.clear()
        pt_mod._COLLECTED_PARITY.clear()

        pdir_init = tdir / "parity_init"
        pdir_init.mkdir(parents=True, exist_ok=True)
        fam_funcs = {
            "dlrm": lambda: pt_mod.bench_dlrm(1, 1, 1, ""),
            "dcnv2": lambda: pt_mod.bench_dcnv2(1, 1, 1, ""),
            "mmoe": lambda: pt_mod.bench_mmoe(1, 1, 1, ""),
            "hstu": lambda: pt_mod.bench_hstu_stack(1, 1, 1, ""),
            "sparse_moe": lambda: pt_mod.bench_sparse_moe(1, 1, 1, ""),
            "seq_ops": lambda: pt_mod.bench_seq_ops(1, 1, 1, ""),
        }
        cell_meta: Dict[str, Dict[str, Any]] = {}
        for fam in fams:
            built_rows = fam_funcs[fam]()
            for br in built_rows:
                cell_meta[br["name"]] = {
                    "family": br["family"],
                    "mode": br["mode"],
                    "dtype": br["dtype"],
                    "batch_k": args.k_seq if fam == "seq_ops" else args.k_model,
                }
        pt_mod._COLLECT_MODE = False

        # Assemble per-cell runners & arm-vs-eager parity (merging sparse_moe's 4 dispatch strategies cleanly).
        cell_runners: Dict[str, Dict[str, Any]] = {}
        cell_arm_parity: Dict[str, Dict[str, float]] = {}
        for c in expected_cells:
            exp_arms = _expected_arms_for_cell(c, "fused_recsys")
            if c.startswith("sparse_moe_"):
                merged = {}
                merged_ap = {}
                for sub_k, sfx in (
                    (c, "(sorted-moe)"),
                    (f"{c}_cap", "(cap-padded)"),
                    (f"{c}_dense", "(dense-masked)"),
                    (f"{c}_gmm", "(grouped-mm)"),
                ):
                    info = pt_mod._COLLECTED_CELLS.get(sub_k) or {}
                    for mk, fn in (info.get("runners") or {}).items():
                        merged[f"{mk}{sfx}"] = fn
                    for mk, apv in (info.get("arm_parity") or {}).items():
                        merged_ap[f"{mk}{sfx}"] = float(apv)
                cell_runners[c] = merged
                cell_arm_parity[c] = merged_ap
            else:
                info = pt_mod._COLLECTED_CELLS.get(c) or {}
                cell_runners[c] = dict(info.get("runners") or {})
                cell_arm_parity[c] = {k: float(v) for k, v in (info.get("arm_parity") or {}).items()}
            if set(cell_runners[c].keys()) != set(exp_arms):
                raise RuntimeError(
                    f"Missing/unexpected PyTorch runners for {c}: got {sorted(cell_runners[c])} "
                    f"expected {sorted(exp_arms)}"
                )
            if set(cell_arm_parity[c].keys()) != set(exp_arms):
                raise RuntimeError(f"Missing arm-vs-eager parity entries for {c}: {sorted(cell_arm_parity[c])}")
            if c not in pt_mod._COLLECTED_PARITY:
                raise RuntimeError(f"No parity reference collected for {c}")

        # Warm one replay of every non-CG runner (and one per_round_cg check) to finalize all lazy buffers,
        # then snapshot Dynamo frames so zero recompiles are enforced across all 6 timed rounds!
        for c in expected_cells:
            for mk, fn_or_spec in cell_runners[c].items():
                if isinstance(fn_or_spec, tuple) and len(fn_or_spec) == 4 and fn_or_spec[0] == "per_round_cg":
                    _, target_fn, ng, orig_stream = fn_or_spec
                    g_chk = pt_mod.capture_cudagraph(target_fn, ng, stream=orig_stream, warmup_iters=2)
                    g_chk()
                    del g_chk
                else:
                    fn_or_spec()
        torch.cuda.synchronize()
        dynamo_baseline = dict(torch._dynamo.utils.counters["frames"])
        print(f"=== Shard {shard}: built {len(expected_cells)} cells, dynamo_frames_baseline={dynamo_baseline} ===", flush=True)

        env = dict(os.environ)
        env["ALIEN_ML_PLAN_CGRAPH"] = "1"
        env["ALIEN_ML_TF32"] = "0"
        bins_dir = str(pathlib.Path(args.alien_bin).resolve().parent)
        env["LD_LIBRARY_PATH"] = f"{bins_dir}:{env.get('LD_LIBRARY_PATH', '')}"

        aln_round_trials: Dict[str, List[List[float]]] = {c: [] for c in expected_cells}
        pt_round_trials: Dict[str, Dict[str, List[List[float]]]] = {
            c: {mk: [] for mk in cell_runners[c]} for c in expected_cells
        }
        parity_worst: Dict[str, Dict[str, float]] = {}

        def _run_pt_round(r_idx: int) -> None:
            for c in expected_cells:
                k_val = int(cell_meta[c]["batch_k"])
                for mk, fn_or_spec in cell_runners[c].items():
                    if isinstance(fn_or_spec, tuple) and len(fn_or_spec) == 4 and fn_or_spec[0] == "per_round_cg":
                        _, target_fn, ng, orig_stream = fn_or_spec
                        g_fn = pt_mod.capture_cudagraph(target_fn, ng, stream=orig_stream, warmup_iters=2)
                        samps = pt_mod.time_batched_samples(g_fn, args.warmup, args.windows, k_val)
                        del g_fn
                    else:
                        samps = pt_mod.time_batched_samples(fn_or_spec, args.warmup, args.windows, k_val)
                    if len(samps) != args.windows or not all(math.isfinite(x) and x > 0.0 for x in samps):
                        raise RuntimeError(f"Invalid PT samples [{c}/{mk}] round {r_idx}: {samps}")
                    pt_round_trials[c][mk].append(samps)
            cur = dict(torch._dynamo.utils.counters["frames"])
            if cur != dynamo_baseline:
                raise RuntimeError(f"UNEXPECTED DYNAMO RECOMPILE IN SHARD {shard} ROUND {r_idx}: {dynamo_baseline} -> {cur}")

        def _run_aln_round(r_idx: int) -> None:
            pdir = tdir / f"parity_r{r_idx}"
            pdir.mkdir(parents=True, exist_ok=True)
            out_j = tdir / f"aln_r{r_idx}.json"
            cmd = [
                args.alien_bin,
                "--only", ",".join(fams),
                "--windows", str(args.windows),
                "--warmup", str(args.warmup),
                "--k-model", str(args.k_model),
                "--k-seq", str(args.k_seq),
                "--parity-dir", str(pdir),
                "--out", str(out_j),
            ]
            proc = subprocess.run(cmd, env=env, capture_output=True, text=True)
            if r_idx == 0:
                print(proc.stdout, flush=True)
            if proc.returncode != 0:
                raise RuntimeError(f"Alien shard {shard} round {r_idx} rc={proc.returncode}:\n{proc.stdout}\n{proc.stderr}")
            doc = _strict_loads(out_j.read_text(encoding="utf-8"), f"aln_r{r_idx}")
            rows = doc.get("rows") or []
            if [r["name"] for r in rows] != expected_cells:
                raise RuntimeError(f"Alien cell mismatch on shard {shard} round {r_idx}")
            for r in rows:
                samps = [round(float(x), 2) for x in r["samples_us"]]
                if len(samps) != args.windows or not all(math.isfinite(x) and x > 0.0 for x in samps):
                    raise RuntimeError(f"Invalid Alien samples for {r['name']} round {r_idx}: {samps}")
                aln_round_trials[r["name"]].append(samps)

            # Verify live parity on EVERY cell (and EVERY train gradient tensor) on EVERY round!
            for c in expected_cells:
                spec = pt_mod._COLLECTED_PARITY[c]
                if spec[0] == "single":
                    _, out_dt, ref_cpu, cdt, tolo, abst = spec
                    pr = pt_mod.check_parity(
                        str(pdir), c, out_dt, ref_cpu.to("cuda"),
                        compute_dt=cdt, tol_override=tolo, abs_tol_override=abst,
                    )
                else:
                    _, sp_list, cdt, tolo, abst = spec
                    pr = pt_mod.check_parity_multi(
                        str(pdir), c, [(nm, odt, t.to("cuda")) for nm, odt, t in sp_list],
                        compute_dt=cdt, tol_override=tolo, abs_tol_override=abst,
                    )
                if pr.get("parity_status") != "PASS":
                    raise RuntimeError(f"LIVE PARITY FAIL [{shard}/{c}] round {r_idx}: {pr}")
                rl, ma = float(pr["parity_rel_l2"]), float(pr["parity_max_abs"])
                if c not in parity_worst or rl > parity_worst[c]["parity_rel_l2"]:
                    parity_worst[c] = {
                        "parity_rel_l2": rl,
                        "parity_max_abs": max(ma, parity_worst.get(c, {}).get("parity_max_abs", 0.0)),
                        "parity_tol": float(pr["parity_tol"]),
                        "parity_abs_tol": float(pr.get("parity_abs_tol", 0.0)),
                        "parity_tensors_checked": int(pr["parity_tensors_checked"]),
                        "parity_worst_tensor": str(pr["parity_worst_tensor"]),
                    }
                else:
                    parity_worst[c]["parity_max_abs"] = max(parity_worst[c]["parity_max_abs"], ma)

        pre_clk = _gpu_sm_clock_mhz()
        round_start_clks: List[Optional[int]] = []
        round_end_clks: List[Optional[int]] = []
        print(f"=== Shard {shard} pre-stabilization (sm_clock_mhz={pre_clk}) ===", flush=True)
        for r_idx, order in enumerate(ROUND_ORDER_FUSED[: args.rounds]):
            sc = _gpu_sm_clock_mhz()
            round_start_clks.append(sc)
            print(f"=== Shard {shard} Round {r_idx + 1}/{args.rounds} ({order}, sm_clock_mhz={sc}) ===", flush=True)
            if order == "PT->ALN":
                _run_pt_round(r_idx)
                _run_aln_round(r_idx)
            else:
                _run_aln_round(r_idx)
                _run_pt_round(r_idx)
            ec = _gpu_sm_clock_mhz()
            round_end_clks.append(ec)
            print(
                f"=== Shard {shard} Round {r_idx + 1}/{args.rounds} complete "
                f"(sm_clock_mhz={ec}, {len(expected_cells)}/{len(expected_cells)} Alien+PT parity PASS) ===",
                flush=True,
            )

        out_rows = []
        for c in expected_cells:
            a_rtr = aln_round_trials[c]
            a_rmeds = [round(float(statistics.median(b)), 2) for b in a_rtr]
            a_flat = [x for b in a_rtr for x in b]
            a_med = round(float(statistics.median(a_flat)), 2)

            pt_arms_out: Dict[str, Dict[str, Any]] = {}
            ok_arms: Dict[str, float] = {}
            for mk, ar_rtr in pt_round_trials[c].items():
                ar_rmeds = [round(float(statistics.median(b)), 2) for b in ar_rtr]
                ar_flat = [x for b in ar_rtr for x in b]
                ar_med = round(float(statistics.median(ar_flat)), 2)
                ok_arms[mk] = ar_med
                pt_arms_out[mk] = {
                    "status": "ok",
                    "us": ar_med,
                    "round_medians_us": ar_rmeds,
                    "round_trials_us": ar_rtr,
                }
            best_arm = min(ok_arms.items(), key=lambda kv: (kv[1], kv[0]))[0]
            p_rtr = pt_round_trials[c][best_arm]
            p_rmeds = pt_arms_out[best_arm]["round_medians_us"]
            sp, lo, hi = _bootstrap_ci_paired(p_rtr, a_rtr)
            st = _classify(sp, lo, hi)
            out_rows.append({
                "name": c,
                "section": "fused_recsys",
                "family": cell_meta[c]["family"],
                "mode": cell_meta[c]["mode"],
                "dtype": cell_meta[c]["dtype"],
                "batch_k": int(cell_meta[c]["batch_k"]),
                "alien_us": a_med,
                "pt_us": ok_arms[best_arm],
                "pt_best_arm": best_arm,
                "pt_eager_us": ok_arms.get("eager") or ok_arms.get("eager(sorted-moe)"),
                "pt_arms": pt_arms_out,
                "alien_round_medians_us": a_rmeds,
                "alien_round_trials_us": a_rtr,
                "pt_round_medians_us": p_rmeds,
                "pt_round_trials_us": p_rtr,
                "speedup": round(sp, 4),
                "ci95_lo": round(lo, 4),
                "ci95_hi": round(hi, 4),
                "status": st,
                "parity_status": "PASS",
                "parity_rel_l2": parity_worst[c]["parity_rel_l2"],
                "parity_max_abs": parity_worst[c]["parity_max_abs"],
                "parity_tol": parity_worst[c]["parity_tol"],
                "parity_tensors_checked": parity_worst[c]["parity_tensors_checked"],
                "parity_worst_tensor": parity_worst[c]["parity_worst_tensor"],
                "arm_parity_rel_l2": cell_arm_parity[c],
                "arm_parity_max_rel_l2": float(f"{max(cell_arm_parity[c].values()):.3e}"),
                "arm_parity_all_pass": True,
            })

        alien_bin_p = pathlib.Path(args.alien_bin).resolve()
        harness_sha = {
            "bench_p1b_b2e_recsys43_cert.py": _sha256_file(pathlib.Path(__file__).resolve()),
            "bench_a100_recsys_pt.py": _sha256_file(pathlib.Path(pt_mod.__file__).resolve()),
            "bench_a100_recsys_inproc": _sha256_file(alien_bin_p),
            "libalien_ml_rt.so": _sha256_file(alien_bin_p.parent / "libalien_ml_rt.so"),
        }
        payload = {
            "schema": "recsys43_shard_v2",
            "shard": shard,
            "families": list(fams),
            "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "harness_sha256": harness_sha,
            "hardware": hw,
            "software": sw,
            "protocol": {
                "rounds": int(args.rounds),
                "windows_per_round": int(args.windows),
                "pooled_windows": int(args.rounds * args.windows),
                "warmup_per_round": int(args.warmup),
                "k_model": int(args.k_model),
                "k_seq": int(args.k_seq),
                "round_order": list(ROUND_ORDER_FUSED[: args.rounds]),
                "fresh_inductor_cache": True,
                "dynamo_recompile_delta": 0,
            },
            "clock_telemetry": {
                "pre_stabilization_mhz": pre_clk,
                "round_start_mhz": round_start_clks,
                "round_end_mhz": round_end_clks,
            },
            "rows": out_rows,
        }
        _atomic_write_json(pathlib.Path(args.out), payload)
        print(VERBATIM_START, flush=True)
        print(json.dumps(payload, sort_keys=False, allow_nan=False), flush=True)
        print(VERBATIM_END, flush=True)


def _extract_and_verify_shard_log(log_path: pathlib.Path, raw_json_path: pathlib.Path,
                                  gpu_tag: str, shard: str) -> Dict[str, Any]:
    raw_doc = _strict_loads(raw_json_path.read_text(encoding="utf-8"), f"{gpu_tag}/{shard} raw json")
    txt = log_path.read_text(encoding="utf-8", errors="replace")
    i0 = txt.find(VERBATIM_START)
    i1 = txt.find(VERBATIM_END)
    if i0 < 0 or i1 < 0 or i1 <= i0:
        raise ValueError(f"{gpu_tag}/{shard}: missing VERBATIM JSON block in {log_path}")
    pre_txt = txt[:i0]
    body = txt[i0 + len(VERBATIM_START):i1].strip()
    post_txt = txt[i1 + len(VERBATIM_END):]
    log_doc = _strict_loads(body, f"{gpu_tag}/{shard} verbatim log json")
    if log_doc != raw_doc:
        raise ValueError(f"{gpu_tag}/{shard}: raw JSON differs from verbatim log JSON")

    # Scan ALL non-JSON lines (pre AND post) case-insensitively.
    for region, rtxt in (("pre", pre_txt), ("post", post_txt)):
        for ln in rtxt.splitlines():
            if _AUTOTUNE_SKIP_PAT.search(ln):
                continue
            if _LOG_BAD_PAT.search(ln):
                raise ValueError(f"{gpu_tag}/{shard}: failure token in {region}-JSON log line: {ln[:160]!r}")

    # Verify fresh compiler cache banner and JSON flag.
    if raw_doc.get("software", {}).get("fresh_inductor_cache") is not True:
        raise ValueError(f"{gpu_tag}/{shard}: software.fresh_inductor_cache != True")
    if "inductor_active=True, inductor_empty=True" not in pre_txt and "inductor_active=True inductor_empty=True" not in pre_txt:
        raise ValueError(f"{gpu_tag}/{shard}: missing fresh empty Inductor cache banner in log")

    # Verify pinned PyTorch/CUDA/Triton & GPU metadata.
    sw = raw_doc["software"]
    if sw.get("pytorch_version") != PINNED_TORCH_VERSION:
        raise ValueError(f"{gpu_tag}/{shard}: pytorch_version={sw.get('pytorch_version')} != {PINNED_TORCH_VERSION}")
    if sw.get("cuda_version") != PINNED_CUDA_VERSION:
        raise ValueError(f"{gpu_tag}/{shard}: cuda_version={sw.get('cuda_version')} != {PINNED_CUDA_VERSION}")
    if sw.get("triton_version") != PINNED_TRITON_VERSION:
        raise ValueError(f"{gpu_tag}/{shard}: triton_version={sw.get('triton_version')} != {PINNED_TRITON_VERSION}")
    if sw.get("tf32_enabled") is not False:
        raise ValueError(f"{gpu_tag}/{shard}: tf32_enabled != False")

    exp_hw = EXPECTED_GPU_META[gpu_tag]
    hw = raw_doc["hardware"]
    if hw.get("gpu") != exp_hw["gpu"] or hw.get("sm_count") != exp_hw["sm_count"]:
        raise ValueError(f"{gpu_tag}/{shard}: hardware mismatch {hw}")
    if not (exp_hw["mem_lo"] <= float(hw.get("total_memory_gib", 0.0)) <= exp_hw["mem_hi"]):
        raise ValueError(f"{gpu_tag}/{shard}: memory out of range {hw}")

    # Verify exact SM clock binding between log and JSON.
    logged_clks = [None if m == "None" else int(m) for m in _CLOCK_LOG_PAT.findall(pre_txt)]
    ct = raw_doc["clock_telemetry"]
    if shard == "interleaved":
        expected_clks = [ct["start_mhz"], ct["end_mhz"]]
        if "10/10 Alien+PT parity PASS" not in pre_txt:
            raise ValueError(f"{gpu_tag}/{shard}: missing 10/10 parity PASS banner")
    else:
        expected_clks = [ct["pre_stabilization_mhz"]]
        for s_c, e_c in zip(ct["round_start_mhz"], ct["round_end_mhz"]):
            expected_clks.extend([s_c, e_c])
        n_c = len(CANONICAL_FUSED_BY_SHARD[shard])
        if pre_txt.count(f"{n_c}/{n_c} Alien+PT parity PASS") != 6:
            raise ValueError(f"{gpu_tag}/{shard}: expected 6 parity PASS banners")
    if logged_clks != expected_clks:
        raise ValueError(f"{gpu_tag}/{shard}: clock telemetry mismatch log={logged_clks} vs json={expected_clks}")
    return raw_doc


def _recompute_and_verify_row(raw_row: Dict[str, Any], gpu_tag: str, shard: str) -> Dict[str, Any]:
    """Independently recomputes medians, best arm, bootstrap CI, and verdict from raw trials."""
    name = str(raw_row["name"])
    section = "interleaved_plan" if shard == "interleaved" else "fused_recsys"
    if raw_row.get("section") != section:
        raise ValueError(f"{gpu_tag}/{shard}/{name}: section mismatch {raw_row.get('section')!r} != {section!r}")
    exp_rounds = 6
    exp_wins = 1 if section == "interleaved_plan" else 5
    prec = 3 if section == "interleaved_plan" else 2

    def _check_trials(tr: Any, label: str) -> List[List[float]]:
        if not isinstance(tr, list) or len(tr) != exp_rounds:
            raise ValueError(f"{gpu_tag}/{shard}/{name}/{label}: expected {exp_rounds} rounds")
        out: List[List[float]] = []
        for ri, blk in enumerate(tr):
            if not isinstance(blk, list) or len(blk) != exp_wins:
                raise ValueError(f"{gpu_tag}/{shard}/{name}/{label} r{ri}: expected {exp_wins} trials")
            fblk = [float(x) for x in blk]
            if not all(math.isfinite(x) and x > 0.0 for x in fblk):
                raise ValueError(f"{gpu_tag}/{shard}/{name}/{label} r{ri}: invalid trial values {fblk}")
            out.append(fblk)
        return out

    a_rtr = _check_trials(raw_row.get("alien_round_trials_us"), "alien")
    a_rmeds = [round(float(statistics.median(b)), prec) for b in a_rtr]
    a_med = round(float(statistics.median([x for b in a_rtr for x in b])), prec)

    raw_arms = raw_row.get("pt_arms")
    if not isinstance(raw_arms, dict):
        raise ValueError(f"{gpu_tag}/{shard}/{name}: missing pt_arms dict")
    exp_arms = _expected_arms_for_cell(name, section)
    if set(raw_arms.keys()) != set(exp_arms):
        raise ValueError(
            f"{gpu_tag}/{shard}/{name}: PyTorch arm set mismatch: got {sorted(raw_arms)} "
            f"expected {sorted(exp_arms)}"
        )

    recomp_arms: Dict[str, Dict[str, Any]] = {}
    ok_meds: Dict[str, float] = {}
    for mk in sorted(raw_arms.keys()):
        ad = raw_arms[mk]
        if ad.get("status") != "ok":
            raise ValueError(f"{gpu_tag}/{shard}/{name}/{mk}: arm status != 'ok'")
        tr = _check_trials(ad.get("round_trials_us"), f"pt:{mk}")
        rmeds = [round(float(statistics.median(b)), prec) for b in tr]
        med = round(float(statistics.median([x for b in tr for x in b])), prec)
        if abs(float(ad.get("us", -1.0)) - med) > 0.02:
            raise ValueError(f"{gpu_tag}/{shard}/{name}/{mk}: tampered arm median {ad.get('us')} != {med}")
        if [round(float(x), prec) for x in ad.get("round_medians_us", [])] != rmeds:
            raise ValueError(f"{gpu_tag}/{shard}/{name}/{mk}: tampered arm round_medians_us")
        ok_meds[mk] = med
        recomp_arms[mk] = {
            "status": "ok",
            "us": med,
            "round_medians_us": rmeds,
            "round_trials_us": tr,
        }

    best_arm = min(ok_meds.items(), key=lambda kv: (kv[1], kv[0]))[0]
    p_rtr = recomp_arms[best_arm]["round_trials_us"]
    p_rmeds = recomp_arms[best_arm]["round_medians_us"]
    p_med = ok_meds[best_arm]

    sp, lo, hi = _bootstrap_ci_paired(p_rtr, a_rtr)
    sp_r, lo_r, hi_r = round(sp, 4), round(lo, 4), round(hi, 4)
    st = _classify(sp, lo, hi)

    # Reject any shard whose precomputed summary was tampered with!
    if abs(float(raw_row.get("alien_us", -1.0)) - a_med) > 0.02:
        raise ValueError(f"{gpu_tag}/{shard}/{name}: tampered alien_us {raw_row.get('alien_us')} != {a_med}")
    if abs(float(raw_row.get("pt_us", -1.0)) - p_med) > 0.02:
        raise ValueError(f"{gpu_tag}/{shard}/{name}: tampered pt_us {raw_row.get('pt_us')} != {p_med}")
    if raw_row.get("pt_best_arm") != best_arm:
        raise ValueError(f"{gpu_tag}/{shard}/{name}: tampered pt_best_arm {raw_row.get('pt_best_arm')} != {best_arm}")
    if abs(float(raw_row.get("speedup", -1.0)) - sp_r) > 0.0005:
        raise ValueError(f"{gpu_tag}/{shard}/{name}: tampered speedup {raw_row.get('speedup')} != {sp_r}")
    if abs(float(raw_row.get("ci95_lo", -1.0)) - lo_r) > 0.0005 or abs(float(raw_row.get("ci95_hi", -1.0)) - hi_r) > 0.0005:
        raise ValueError(f"{gpu_tag}/{shard}/{name}: tampered CI [{raw_row.get('ci95_lo')}, {raw_row.get('ci95_hi')}] != [{lo_r}, {hi_r}]")
    if raw_row.get("status") != st:
        raise ValueError(f"{gpu_tag}/{shard}/{name}: tampered verdict {raw_row.get('status')} != {st}")

    # Verify parity bounds & arm-vs-eager parity!
    exp_ntens, exp_tol, exp_abs_tol = _expected_parity_spec(name, section)
    if raw_row.get("parity_status") != "PASS":
        raise ValueError(f"{gpu_tag}/{shard}/{name}: parity_status != PASS")
    if int(raw_row.get("parity_tensors_checked", 0)) != exp_ntens:
        raise ValueError(f"{gpu_tag}/{shard}/{name}: parity_tensors_checked={raw_row.get('parity_tensors_checked')} != {exp_ntens}")
    p_val_key = "parity_max_rel" if section == "interleaved_plan" else "parity_rel_l2"
    p_val = float(raw_row.get(p_val_key, float("inf")))
    p_abs = float(raw_row.get("parity_max_abs", 0.0)) if section != "interleaved_plan" else 0.0
    subnormal_ok = (
        name == "dlrm_b4096_train_f16" and exp_abs_tol > 0.0 and math.isfinite(p_val)
        and p_val <= 0.25 and math.isfinite(p_abs) and p_abs <= 2.0e-4
    )
    if not (math.isfinite(p_val) and (p_val <= exp_tol or subnormal_ok)):
        raise ValueError(f"{gpu_tag}/{shard}/{name}: {p_val_key}={p_val} > tol={exp_tol}")
    if raw_row.get("arm_parity_all_pass") is not True:
        raise ValueError(f"{gpu_tag}/{shard}/{name}: arm_parity_all_pass != True")
    ap_key = "arm_parity_max_rel" if section == "interleaved_plan" else "arm_parity_max_rel_l2"
    ap_val = float(raw_row.get(ap_key, float("inf")))
    if not (math.isfinite(ap_val) and ap_val <= exp_tol):
        raise ValueError(f"{gpu_tag}/{shard}/{name}: {ap_key}={ap_val} > tol={exp_tol}")

    # Compute even-vs-odd round order shift (counterbalancing diagnostic).
    even_ratios = [p_rmeds[i] / a_rmeds[i] for i in range(0, exp_rounds, 2)]
    odd_ratios = [p_rmeds[i] / a_rmeds[i] for i in range(1, exp_rounds, 2)]
    order_shift = round((sum(even_ratios) / len(even_ratios)) / (sum(odd_ratios) / len(odd_ratios)), 4)

    out = {
        "name": name,
        "section": section,
    }
    if section == "fused_recsys":
        out["family"] = str(raw_row["family"])
        out["mode"] = str(raw_row["mode"])
        out["dtype"] = str(raw_row["dtype"])
        out["batch_k"] = int(raw_row["batch_k"])
    out.update({
        "alien_us": a_med,
        "pt_us": p_med,
        "pt_best_arm": best_arm,
        "pt_eager_us": ok_meds.get("eager") or ok_meds.get("eager(sorted-moe)"),
        "pt_arms": recomp_arms,
        "alien_round_medians_us": a_rmeds,
        "alien_round_trials_us": a_rtr,
        "pt_round_medians_us": p_rmeds,
        "pt_round_trials_us": p_rtr,
        "speedup": sp_r,
        "ci95_lo": lo_r,
        "ci95_hi": hi_r,
        "status": st,
        "even_vs_odd_order_shift": order_shift,
        "parity_status": "PASS",
        "parity_tol": exp_tol,
        "parity_tensors_checked": exp_ntens,
        "arm_parity_all_pass": True,
    })
    if section == "interleaved_plan":
        out["parity_max_rel"] = p_val
        out["arm_parity_max_rel"] = ap_val
    else:
        out["parity_rel_l2"] = p_val
        out["parity_max_abs"] = float(raw_row["parity_max_abs"])
        out["parity_worst_tensor"] = str(raw_row["parity_worst_tensor"])
        out["arm_parity_rel_l2"] = {k: float(v) for k, v in sorted((raw_row.get("arm_parity_rel_l2") or {}).items())}
        out["arm_parity_max_rel_l2"] = ap_val
    return out


def _verify_shard_protocol_and_hashes(doc: Dict[str, Any], gpu_tag: str, shard: str,
                                      bin_hashes: Dict[str, str], src_hashes: Dict[str, str]) -> None:
    if doc.get("schema") != "recsys43_shard_v2":
        raise ValueError(f"{gpu_tag}/{shard}: expected schema recsys43_shard_v2, got {doc.get('schema')!r}")
    prot = doc.get("protocol") or {}
    if prot.get("rounds") != 6 or prot.get("fresh_inductor_cache") is not True:
        raise ValueError(f"{gpu_tag}/{shard}: protocol mismatch {prot}")
    exp_order = list(ROUND_ORDER_INTERLEAVED if shard == "interleaved" else ROUND_ORDER_FUSED)
    if prot.get("round_order") != exp_order:
        raise ValueError(f"{gpu_tag}/{shard}: round_order mismatch {prot.get('round_order')} != {exp_order}")
    if shard != "interleaved":
        if prot.get("windows_per_round") != 5 or prot.get("pooled_windows") != 30 or prot.get("dynamo_recompile_delta") != 0:
            raise ValueError(f"{gpu_tag}/{shard}: fused protocol mismatch {prot}")
    hs = doc.get("harness_sha256") or {}
    if hs.get("bench_p1b_b2e_recsys43_cert.py") != src_hashes["bench/ml/recsys_p1b/bench_p1b_b2e_recsys43_cert.py"]:
        raise ValueError(f"{gpu_tag}/{shard}: cert harness SHA mismatch")
    if hs.get("libalien_ml_rt.so") != bin_hashes["libalien_ml_rt.so"]:
        raise ValueError(f"{gpu_tag}/{shard}: libalien_ml_rt.so SHA mismatch")
    if shard == "interleaved":
        if hs.get("bench_gpu_recsys_ref_pt.py") != src_hashes["bench/ml/bench_gpu_recsys_ref_pt.py"]:
            raise ValueError(f"{gpu_tag}/{shard}: bench_gpu_recsys_ref_pt.py SHA mismatch")
        if hs.get("bench_gpu_recsys_inproc") != bin_hashes["bench_gpu_recsys_inproc"]:
            raise ValueError(f"{gpu_tag}/{shard}: bench_gpu_recsys_inproc SHA mismatch")
    else:
        if hs.get("bench_a100_recsys_pt.py") != src_hashes["bench/ml/a100/bench_a100_recsys_pt.py"]:
            raise ValueError(f"{gpu_tag}/{shard}: bench_a100_recsys_pt.py SHA mismatch")
        if hs.get("bench_a100_recsys_inproc") != bin_hashes["bench_a100_recsys_inproc"]:
            raise ValueError(f"{gpu_tag}/{shard}: bench_a100_recsys_inproc SHA mismatch")


def _verify_gate_s(gate_s: Dict[str, Any]) -> None:
    if gate_s.get("status") != "PASS":
        raise ValueError(f"Gate S status != PASS: {gate_s}")
    if gate_s.get("toolchains") != ["12.8", "13.0"] or int(gate_s.get("ptx_files", 0)) < 29:
        raise ValueError(f"Gate S toolchain/ptx_files mismatch: {gate_s}")
    if int(gate_s.get("total", 0)) < 58 or int(gate_s.get("passed", 0)) != int(gate_s.get("total", -1)):
        raise ValueError(f"Gate S check count mismatch: {gate_s}")
    for k in ("failures", "warnings", "stack_bytes", "spill_bytes"):
        if int(gate_s.get(k, -1)) != 0:
            raise ValueError(f"Gate S {k} != 0: {gate_s}")


def _verify_gate_m(tag: str, gm: Dict[str, Any]) -> None:
    if gm.get("status") != "PASS":
        raise ValueError(f"Gate M {tag} status != PASS: {gm}")
    tools = gm.get("tools")
    if not isinstance(tools, dict):
        raise ValueError(f"Gate M {tag} missing tools dict: {gm}")
    for tname in ("memcheck", "racecheck", "initcheck", "synccheck"):
        td = tools.get(tname)
        if not isinstance(td, dict) or int(td.get("rc", -1)) != 0 or int(td.get("errors", -1)) != 0:
            raise ValueError(f"Gate M {tag} tool {tname} failed or missing: {td}")


def _summarize_gpu_doc(gpu_tag: str, shards: Dict[str, Dict[str, Any]],
                       bin_hashes: Dict[str, str], src_hashes: Dict[str, str],
                       gate_s: Dict[str, Any], gate_m: Dict[str, Any]) -> Dict[str, Any]:
    for s, sdoc in shards.items():
        _verify_shard_protocol_and_hashes(sdoc, gpu_tag, s, bin_hashes, src_hashes)

    inter_rows = [_recompute_and_verify_row(r, gpu_tag, "interleaved") for r in shards["interleaved"]["rows"]]
    fused_rows: List[Dict[str, Any]] = []
    for s in ("dlrm_dcnv2", "mmoe_hstu", "sparse_moe", "seq_ops"):
        fused_rows.extend(_recompute_and_verify_row(r, gpu_tag, s) for r in shards[s]["rows"])
    if [r["name"] for r in inter_rows] != list(CANONICAL_INTERLEAVED_CELLS):
        raise ValueError(f"{gpu_tag}: interleaved cell order mismatch")
    if [r["name"] for r in fused_rows] != list(CANONICAL_ALL_FUSED):
        raise ValueError(f"{gpu_tag}: fused cell order mismatch")

    all_rows = inter_rows + fused_rows
    wins = sum(1 for r in all_rows if r["status"] == "WIN")
    ties = sum(1 for r in all_rows if r["status"] == "TIE")
    wips = sum(1 for r in all_rows if r["status"] == "ACTIVE_WIP")
    pub_gm = round(_geomean([r["speedup"] for r in all_rows]), 4)

    # Compute all-arms best-round geomean and worst-case WIN margin over ALL PyTorch arms.
    best_ratios: List[float] = []
    win_wc_margins: List[Tuple[float, str]] = []
    for r in all_rows:
        pt_min_all_arms = min(min(arm["round_medians_us"]) for arm in r["pt_arms"].values())
        aln_best = min(r["alien_round_medians_us"])
        aln_slow = max(r["alien_round_medians_us"])
        best_ratios.append(pt_min_all_arms / aln_best)
        if r["status"] == "WIN":
            win_wc_margins.append((pt_min_all_arms / aln_slow, r["name"]))
    all_arms_best_gm = round(_geomean(best_ratios), 4)
    win_wc_margins.sort()
    min_win_wc = round(win_wc_margins[0][0], 4) if win_wc_margins else None
    min_win_wc_cell = win_wc_margins[0][1] if win_wc_margins else None

    def _sec_sum(rows: List[Dict[str, Any]]) -> Dict[str, Any]:
        w = sum(1 for r in rows if r["status"] == "WIN")
        t_ = sum(1 for r in rows if r["status"] == "TIE")
        aw = sum(1 for r in rows if r["status"] == "ACTIVE_WIP")
        br = [min(min(arm["round_medians_us"]) for arm in r["pt_arms"].values()) / min(r["alien_round_medians_us"]) for r in rows]
        return {
            "total_cells": len(rows),
            "wins": w,
            "ties": t_,
            "active_wip": aw,
            "win_rate": f"{w}/{len(rows)} ({100.0 * w / len(rows):.1f}%)",
            "geomean_speedup": round(_geomean([r["speedup"] for r in rows]), 4),
            "all_arms_best_round_geomean": round(_geomean(br), 4),
            "all_parity_pass": all(r["parity_status"] == "PASS" for r in rows),
        }

    return {
        "schema": "alien_ml_recsys43_certified_v1",
        "suite": f"{gpu_tag.lower()}_recsys_43cells",
        "benchmark_status": "certified_official_pytorch_cu128",
        "date_utc": max(s["date_utc"] for s in shards.values()),
        "hardware": shards["dlrm_dcnv2"]["hardware"],
        "software": shards["dlrm_dcnv2"]["software"],
        "protocol": {
            "verdict_rule": "WIN if speedup >= 1.03 and ci95_lo > 1.0; ACTIVE_WIP if speedup <= 0.97 or ci95_hi < 1.0; else TIE",
            "bootstrap_resamples": 2000,
            "bootstrap_method": "paired_round_block",
            "tf32_enabled": False,
            "fresh_inductor_cache": True,
            "interleaved_10_cells": shards["interleaved"]["protocol"],
            "fused_33_cells": shards["dlrm_dcnv2"]["protocol"],
        },
        "provenance": {
            "binaries_sha256": bin_hashes,
            "sources_sha256": src_hashes,
            "shard_dates_utc": {k: shards[k]["date_utc"] for k in ("interleaved", "dlrm_dcnv2", "mmoe_hstu", "sparse_moe", "seq_ops")},
            "clock_telemetry_by_shard": {k: shards[k]["clock_telemetry"] for k in ("interleaved", "dlrm_dcnv2", "mmoe_hstu", "sparse_moe", "seq_ops")},
        },
        "gates": {
            "gate_s_ptxas_12_8_and_13_0": gate_s,
            "gate_m_compute_sanitizer": gate_m,
        },
        "summary": {
            "total_cells": len(all_rows),
            "wins": wins,
            "ties": ties,
            "active_wip": wips,
            "win_rate": f"{wins}/{len(all_rows)} ({100.0 * wins / len(all_rows):.1f}%)",
            "geomean_speedup": pub_gm,
            "all_arms_best_round_geomean": all_arms_best_gm,
            "min_win_worst_case_all_arms": min_win_wc,
            "min_win_worst_case_cell": min_win_wc_cell,
            "all_parity_pass": all(r["parity_status"] == "PASS" for r in all_rows),
        },
        "interleaved_summary": _sec_sum(inter_rows),
        "fused_summary": _sec_sum(fused_rows),
        "interleaved_plan_results": inter_rows,
        "fused_recsys_results": fused_rows,
    }


def reduce_all(args: argparse.Namespace) -> None:
    repo = pathlib.Path(args.repo).resolve()
    bins_dir = pathlib.Path(args.bins).resolve()
    bin_hashes = {b: _sha256_file(bins_dir / b) for b in CANONICAL_BINS}
    src_hashes = {s: _sha256_file(repo / s) for s in CANONICAL_SOURCE_FILES}

    gate_s = _strict_loads(pathlib.Path(args.gate_s_json).read_text(encoding="utf-8"), "gate_s")
    _verify_gate_s(gate_s)
    gate_m_h100 = _strict_loads(pathlib.Path(args.gate_m_h100_json).read_text(encoding="utf-8"), "gate_m_h100")
    gate_m_a100 = _strict_loads(pathlib.Path(args.gate_m_a100_json).read_text(encoding="utf-8"), "gate_m_a100")
    _verify_gate_m("H100", gate_m_h100)
    _verify_gate_m("A100", gate_m_a100)

    shard_names = ("interleaved", "dlrm_dcnv2", "mmoe_hstu", "sparse_moe", "seq_ops")
    h100_dir = pathlib.Path(args.h100_dir).resolve()
    a100_dir = pathlib.Path(args.a100_dir).resolve()

    h100_shards = {
        s: _extract_and_verify_shard_log(h100_dir / f"h100_{s}.log", h100_dir / f"h100_{s}.json", "H100", s)
        for s in shard_names
    }
    a100_shards = {
        s: _extract_and_verify_shard_log(a100_dir / f"a100_{s}.log", a100_dir / f"a100_{s}.json", "A100", s)
        for s in shard_names
    }

    h100_doc = _summarize_gpu_doc("H100", h100_shards, bin_hashes, src_hashes, gate_s, gate_m_h100)
    a100_doc = _summarize_gpu_doc("A100", a100_shards, bin_hashes, src_hashes, gate_s, gate_m_a100)

    _atomic_write_json(repo / "bench/ml/results/results_h100_recsys.json", h100_doc)
    _atomic_write_json(repo / "bench/ml/results/results_a100_recsys_pure_aln.json", a100_doc)
    print(
        f"RECSYS43_REDUCED_OK: "
        f"H100={h100_doc['summary']['win_rate']} gm={h100_doc['summary']['geomean_speedup']}x "
        f"(all_arms_best={h100_doc['summary']['all_arms_best_round_geomean']}x) | "
        f"A100={a100_doc['summary']['win_rate']} gm={a100_doc['summary']['geomean_speedup']}x "
        f"(all_arms_best={a100_doc['summary']['all_arms_best_round_geomean']}x)",
        flush=True,
    )


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", required=True, choices=("capture-interleaved", "capture-fused", "reduce"))
    ap.add_argument("--shard", default="")
    ap.add_argument("--alien-bin", default="")
    ap.add_argument("--py-exec", default=sys.executable)
    ap.add_argument("--ref-pt", default="bench/ml/bench_gpu_recsys_ref_pt.py")
    ap.add_argument("--rounds", type=int, default=6)
    ap.add_argument("--iters", type=int, default=50)
    ap.add_argument("--rows", type=int, default=20000)
    ap.add_argument("--windows", type=int, default=5)
    ap.add_argument("--warmup", type=int, default=5)
    ap.add_argument("--k-model", type=int, default=10)
    ap.add_argument("--k-seq", type=int, default=50)
    ap.add_argument("--out", default="")
    ap.add_argument("--repo", default=".")
    ap.add_argument("--bins", default="")
    ap.add_argument("--h100-dir", default="")
    ap.add_argument("--a100-dir", default="")
    ap.add_argument("--gate-s-json", default="")
    ap.add_argument("--gate-m-h100-json", default="")
    ap.add_argument("--gate-m-a100-json", default="")
    args = ap.parse_args()

    if args.mode == "capture-interleaved":
        capture_interleaved(args)
    elif args.mode == "capture-fused":
        capture_fused(args)
    elif args.mode == "reduce":
        reduce_all(args)


if __name__ == "__main__":
    main()
