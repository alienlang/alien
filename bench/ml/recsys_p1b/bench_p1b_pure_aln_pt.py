#!/usr/bin/env python3
"""External PyTorch CUDA-Graph rival comparator, whole-tensor parity verifier, and
scorecard generator for Pure-Alien Tier P1-B Batch 1 (all 5 suites, 54 cells).

4-pass interleaved A-B-B-A protocol (PT1 -> ALN1 -> ALN2 -> PT2, 5 trials/pass = 10 trials/side,
strict allow_tf32=False):
  - PR1 Ops (24 cells): cudnn.benchmark=True, single faster pure arm of eager_cgraph vs
    torch.compile(mode="max-autotune-no-cudagraphs")+cgraph (compile errors fail closed).
  - RecSys HSTU (8 cells): handwritten eager_cgraph FP32-cast materialized attention comparator
    (BF16 inputs cast to FP32, TF32 disabled, no torch.compile) with whole-tensor parity on out/dq/dk/dv.
  - RecSys FusedLN (7 cells): handwritten eager_cgraph FP32 Residual+Bias+LN/RMS+SiLU comparator
    (no torch.compile) with whole-tensor parity on out/dx/dgamma/dbeta.
  - RecSys AdamW Fused (8 cells): PyTorch fused capturable AdamW (eager_cgraph) with step-1 reset &
    parity on p/m/v/w_bf16/w_fp8.
  - RecSys SparseEmb (7 cells): single-call packed F.embedding_bag (eager_cgraph) on identical packed
    tables & global indices.
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import math
import os
import pathlib
import random
import re
import subprocess
import sys
from typing import Any, Callable, Dict, List, Optional, Tuple

import numpy as np
import torch
import torch.nn.functional as F


CANONICAL_PR1_IDS = [
    "lt_acc_mlp_bf16", "lt_acc_mlp_f16", "lt_acc_lora_bf16", "lt_acc_grad_f32",
    "conv1d_whisper1_bf16", "conv1d_whisper2_bf16", "conv1d_dw_f32", "conv1d_std_f32",
    "conv2d_1x1_bf16", "conv2d_3x3_bf16", "conv2d_patch_bf16", "conv2d_3x3_f32",
    "convT2d_3x3_bf16", "convT2d_3x5_f32",
    "sdpa_causal_bf16", "sdpa_full_bf16", "sdpa_bias_bf16", "sdpa_causal_f32",
    "rope_il_bf16", "rope_il_f32",
    "pad1d_const_bf16", "pad1d_reflect_f32", "pad2d_const_bf16", "pad2d_reflect_f32",
]

CANONICAL_PURE_ALN_SRCS = [
    "bench/ml/a100/pr1_a100_opt_ptx.aln",
    "ext/ml/kernels/emit_sm90a_f16_gemm_acc.aln",
    "ext/ml/kernels/rt_cublaslt_leaves.aln",
    "ext/ml/rt_cublaslt.h",
    "lib/ptx_mods/cuda_a100_p1b_opt_ptx.aln",
    "lib/ml/cuda_recsys_mods/cuda_hstu_sm90a.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ops.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ptx_elem.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ptx_f32.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ptx_sm90a.aln",
    "lib/ml/cuda_ops_mods/cuda_pr1_ptx_tc.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_adamw_fused.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_fused_ln.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_hstu.aln",
    "lib/ml/cuda_recsys_mods/cuda_recsys_sparse_emb.aln",
]


def _check_repo_path(repo_root: pathlib.Path, rel: str) -> pathlib.Path:
    p = repo_root / rel
    if p.is_file() or not rel.startswith("lib/"):
        return p
    parent, name = rel.rsplit("/", 1)
    hits = sorted((repo_root / parent).glob(f"*_mods/{name}"))
    return hits[0] if len(hits) == 1 else p


def compute_pure_aln_manifest(repo_root: pathlib.Path) -> Dict[str, Any]:
    def _hs(rels):
        out, h = {}, hashlib.sha256()
        for r in sorted(rels):
            fh = hashlib.sha256(_check_repo_path(repo_root, r).read_bytes()).hexdigest()
            out[r] = fh
            h.update(f"{r}:{fh}\n".encode())
        return out, h.hexdigest()
    files, hs = _hs(CANONICAL_SOURCE_FILES)
    cfiles, hc = _hs(CANONICAL_CLOSURE_FILES)
    return {
        "source_count": len(files), "closure_count": len(cfiles),
        "runner_sha256": cfiles["bench/ml/recsys_p1b/bench_p1b_pure_aln_pt.py"],
        "source_manifest_sha256": hs, "closure_manifest_sha256": hc,
        "files": files, "closure_files": cfiles,
    }


PINNED_OFFICIAL_TORCH_WHEELS: Dict[str, Dict[str, str]] = {
    "2.11.0+cu128": {
        "index_url": "https://download.pytorch.org/whl/cu128",
        "metadata_sha256": "de881a744ff66b27fffc338c1624660cf7c87d3019574ad71e3dda886b2a172b",
        "wheel_sha256": "31dd866a935a959679b86804364abd496557a1837c86126738913ea64c75750d",
        "torch_record_non_pyc_sha256": "3ce5815f0993a046e175700b255584ab7e763c6e2b3af845eaf6e52102e1eb09",
    },
}


def _code_obj_eq(c1: Any, c2: Any) -> bool:
    """Recursively compare two Python code objects (bytecode, exception table, constants, names, flags) for exact equivalence."""
    if type(c1) is not type(c2):
        return False
    if not hasattr(c1, "co_code"):
        if isinstance(c1, float) and math.isnan(c1) and math.isnan(c2):
            return True
        return c1 == c2
    if (c1.co_code != c2.co_code
            or getattr(c1, "co_exceptiontable", b"") != getattr(c2, "co_exceptiontable", b"")
            or c1.co_names != c2.co_names
            or c1.co_varnames != c2.co_varnames or c1.co_freevars != c2.co_freevars
            or c1.co_cellvars != c2.co_cellvars or c1.co_argcount != c2.co_argcount
            or c1.co_kwonlyargcount != c2.co_kwonlyargcount or c1.co_posonlyargcount != c2.co_posonlyargcount
            or c1.co_nlocals != c2.co_nlocals or c1.co_stacksize != c2.co_stacksize
            or c1.co_flags != c2.co_flags or len(c1.co_consts) != len(c2.co_consts)):
        return False
    for a, b in zip(c1.co_consts, c2.co_consts):
        if type(a) is type(c1):
            if not _code_obj_eq(a, b):
                return False
        elif isinstance(a, float) and isinstance(b, float) and math.isnan(a) and math.isnan(b):
            continue
        elif type(a) is not type(b) or a != b:
            return False
    return True


def _verify_torch_installed_files(
    dist: Any,
    expected_record_sha256: Optional[str] = None,
    torch_file_override: Optional[pathlib.Path] = None,
) -> Tuple[bool, int, int, str]:
    """Verify torch.__file__ is unshadowed, the canonical non-__pycache__ torch/ RECORD manifest matches
    expected_record_sha256 with zero blank hashes, every listed file matches disk SHA-256 + size,
    zero unlisted non-__pycache__ files exist under torch/, and every __pycache__/*.pyc matches its
    pinned .py source bytecode + exception table (killing stale/tampered bytecode overrides)."""
    import base64
    import csv
    import importlib.util
    import marshal

    dp = pathlib.Path(getattr(dist, "_path", ""))
    rec_p = dp / "RECORD"
    if not dp.is_dir() or not rec_p.is_file():
        return False, 0, 0, "dist-info RECORD missing"
    site = dp.parent.resolve()
    torch_root = (site / "torch").resolve()
    torch_file = (torch_file_override if torch_file_override is not None else pathlib.Path(getattr(torch, "__file__", ""))).resolve()
    if not torch_file.is_relative_to(torch_root):
        return False, 0, 0, f"torch.__file__ shadowed outside site-packages ({torch_file})"
    canonical_rows: List[str] = []
    listed: set = set()
    src_bytes_map: Dict[str, bytes] = {}
    checked = 0
    pyc_checked = 0
    with rec_p.open("r", encoding="utf-8", newline="") as f:
        for row in csv.reader(f):
            if len(row) < 3:
                continue
            rel, hspec, sz = row[0], row[1], row[2]
            if not rel.startswith("torch/"):
                continue
            if "/__pycache__/" in f"/{rel}" and rel.endswith(".pyc"):
                continue
            if not hspec or not sz or "=" not in hspec:
                return False, checked, pyc_checked, f"blank or malformed RECORD entry for {rel}"
            algo, b64 = hspec.split("=", 1)
            if algo != "sha256" or not b64:
                return False, checked, pyc_checked, f"unsupported RECORD hash algo {algo} for {rel}"
            try:
                exp_sz = int(sz)
            except ValueError:
                return False, checked, pyc_checked, f"non-integer RECORD size for {rel}: {sz}"
            if rel in listed:
                return False, checked, pyc_checked, f"duplicate RECORD entry for {rel}"
            listed.add(rel)
            canonical_rows.append(f"{rel},{hspec},{sz}\n")
            fp = (site / rel).resolve()
            if not fp.is_relative_to(torch_root) or not fp.is_file():
                return False, checked, pyc_checked, f"missing installed torch file {rel}"
            raw = fp.read_bytes()
            if len(raw) != exp_sz:
                return False, checked, pyc_checked, f"size mismatch for {rel}: got={len(raw)} expected={exp_sz}"
            got = base64.urlsafe_b64encode(hashlib.sha256(raw).digest()).rstrip(b"=").decode("ascii")
            if got != b64:
                return False, checked, pyc_checked, f"sha256 mismatch for {rel}"
            if rel.endswith(".py"):
                src_bytes_map[rel] = raw
            checked += 1
    if checked < 1000:
        return False, checked, pyc_checked, f"too few verified torch/ files in RECORD ({checked})"
    canonical_rows.sort()
    got_rec_sha = hashlib.sha256("".join(canonical_rows).encode("utf-8")).hexdigest()
    if expected_record_sha256 is not None and got_rec_sha != expected_record_sha256:
        return False, checked, pyc_checked, f"pinned torch/ RECORD manifest mismatch: got={got_rec_sha} expected={expected_record_sha256}"
    magic = importlib.util.MAGIC_NUMBER
    if torch_root.is_symlink():
        return False, checked, pyc_checked, "symlinked torch/ root is disallowed"
    walk_errors: List[str] = []

    def _on_walk_err(exc: OSError) -> None:
        walk_errors.append(f"unreadable directory under torch/: {exc.strerror or type(exc).__name__}")

    for dirpath, dirnames, filenames in os.walk(str(torch_root), followlinks=False, onerror=_on_walk_err):
        if walk_errors:
            return False, checked, pyc_checked, walk_errors[0]
        dp_cur = pathlib.Path(dirpath)
        for dname in dirnames:
            d_fp = dp_cur / dname
            if d_fp.is_symlink():
                return False, checked, pyc_checked, f"symlinked directory under torch/: {d_fp.relative_to(site).as_posix()}"
        for fname in filenames:
            fp = dp_cur / fname
            rel = fp.relative_to(site).as_posix()
            if fp.is_symlink():
                return False, checked, pyc_checked, f"symlinked file under torch/: {rel}"
            if not fp.is_file():
                continue
            if "/__pycache__/" in f"/{rel}" and rel.endswith(".pyc"):
                stem = fp.name.split(".", 1)[0]
                src_fp = fp.parent.parent / f"{stem}.py"
                src_rel = src_fp.relative_to(site).as_posix()
                if src_rel not in src_bytes_map:
                    return False, checked, pyc_checked, f"orphan bytecode without listed source: {rel}"
                pyc_raw = fp.read_bytes()
                if len(pyc_raw) < 16 or pyc_raw[:4] != magic:
                    return False, checked, pyc_checked, f"invalid or mismatched .pyc magic header: {rel}"
                opt = 1 if ".opt-1." in fp.name else (2 if ".opt-2." in fp.name else 0)
                try:
                    co_pyc = marshal.loads(pyc_raw[16:])
                    co_src = compile(src_bytes_map[src_rel], str(src_fp), "exec", dont_inherit=True, optimize=opt)
                except Exception as exc:
                    return False, checked, pyc_checked, f"failed to decode/compile bytecode {rel}: {exc}"
                if not _code_obj_eq(co_pyc, co_src):
                    return False, checked, pyc_checked, f"bytecode mismatch vs pinned source for {rel}"
                pyc_checked += 1
                continue
            if rel not in listed:
                return False, checked, pyc_checked, f"unlisted file under torch/: {rel}"
    if walk_errors:
        return False, checked, pyc_checked, walk_errors[0]
    return True, checked, pyc_checked, got_rec_sha


def _dist_raw_provenance(dist_name: str) -> Dict[str, Any]:
    import importlib.metadata as importlib_metadata
    dist = importlib_metadata.distribution(dist_name)
    out: Dict[str, Any] = {"version": str(dist.version)}
    dp = pathlib.Path(getattr(dist, "_path", ""))
    for fname in ("METADATA", "WHEEL", "RECORD"):
        fp = dp / fname
        if fp.is_file():
            raw_b = fp.read_bytes()
        else:
            raw_t = dist.read_text(fname)
            raw_b = raw_t.encode("utf-8") if raw_t is not None else None
        if raw_b is not None:
            out[f"{fname.lower()}_sha256"] = hashlib.sha256(raw_b).hexdigest()
    return out


def _clean_pt_version() -> Tuple[str, str, str, Optional[Dict[str, Any]]]:
    import importlib.metadata as importlib_metadata
    raw = str(torch.__version__)
    pinned = PINNED_OFFICIAL_TORCH_WHEELS.get(raw)
    if pinned is not None:
        try:
            dist = importlib_metadata.distribution("torch")
            tw = _dist_raw_provenance("torch")
            meta_ok = (
                tw.get("metadata_sha256") == pinned["metadata_sha256"]
                and tw.get("wheel_sha256") == pinned["wheel_sha256"]
            )
            files_ok, n_verified, n_pyc_verified, rec_sha = (
                _verify_torch_installed_files(dist, expected_record_sha256=pinned["torch_record_non_pyc_sha256"])
                if meta_ok
                else (False, 0, 0, "meta mismatch")
            )
        except Exception:
            meta_ok, files_ok, n_verified, n_pyc_verified, rec_sha, tw = False, False, 0, 0, "", {}
        if meta_ok and files_ok:
            tr: Dict[str, Any] = {}
            try:
                tr = _dist_raw_provenance("triton")
            except Exception:
                tr = {"version": "unknown"}
            cudnn_dist: Dict[str, Any] = {}
            try:
                cudnn_dist = _dist_raw_provenance("nvidia-cudnn-cu12")
            except Exception:
                cudnn_dist = {"version": str(torch.backends.cudnn.version())}
            wheel = {
                "dist_origin": "installed_official_pytorch_cu128_wheel",
                "index_url": pinned["index_url"],
                "record_files_verified": n_verified,
                "pyc_files_verified": n_pyc_verified,
                "torch_record_non_pyc_sha256": rec_sha,
                "provenance_note": (
                    "Raw-byte SHA-256 of torch dist-info METADATA/WHEEL and the sorted non-__pycache__ torch/ RECORD "
                    f"manifest matched PINNED_OFFICIAL_TORCH_WHEELS; all {n_verified} listed torch/ files matched "
                    f"disk size + SHA-256 with zero blank hashes, zero unlisted non-__pycache__ files, and all {n_pyc_verified} "
                    "__pycache__/*.pyc under torch/ verified bytecode-identical to its pinned .py source. "
                    "Runtime dependencies outside torch/ (triton, nvidia-cudnn-cu12) are recorded below (unpinned); "
                    "original .whl archives are not retained after pip install."
                ),
                "torch_version": raw,
                **tw,
                "triton": tr,
                "cudnn": cudnn_dist,
            }
            return (
                raw,
                f"Installed official PyTorch cu128 wheel ({pinned['index_url']}; torch METADATA/WHEEL + canonical torch/ RECORD pinned; {n_verified} torch/ files + all torch/ .pyc bytecode verified; triton & cuDNN recorded unpinned).",
                "certified_official_pytorch_cu128",
                wheel,
            )
    m = re.match(r"^([0-9]+\.[0-9]+\.[0-9]+(?:a0|b0|rc[0-9]+)?)", raw)
    clean = m.group(1) if m else raw.split("+")[0]
    note = (
        "Unpinned, shadowed, or modified PyTorch runtime (failed METADATA/WHEEL pin or RECORD "
        "file integrity check); retained as provisional_offline_host_pytorch."
    )
    return clean, note, "provisional_offline_host_pytorch", None


def _active_gpu_identity(dev: int = 0) -> Dict[str, str]:
    """Resolve PyTorch's active CUDA device UUID and PCI bus ID and cross-check against nvidia-smi."""
    props = torch.cuda.get_device_properties(dev)
    uuid_raw = str(getattr(props, "uuid", "")).strip()
    if not uuid_raw:
        raise AssertionError("Unable to read CUDA device UUID from torch.cuda.get_device_properties")
    gpu_uuid = uuid_raw if uuid_raw.startswith("GPU-") else f"GPU-{uuid_raw}"
    pt_bus = _pci_bus_id(dev).lower()
    out = subprocess.check_output(
        ["nvidia-smi", "-i", gpu_uuid, "--query-gpu=uuid,pci.bus_id,name", "--format=csv,noheader"],
        text=True, timeout=5,
    ).strip().splitlines()[0]
    parts = [p.strip() for p in out.split(",")]
    if len(parts) < 3 or parts[0] != gpu_uuid:
        raise AssertionError(f"nvidia-smi UUID mismatch for {gpu_uuid}: got {out!r}")
    smi_bus = parts[1].lower()
    if not smi_bus.endswith(pt_bus.split(":", 1)[1] + ".0") and pt_bus not in smi_bus:
        raise AssertionError(f"GPU PCI bus mismatch: pytorch={pt_bus} nvidia-smi={smi_bus}")
    return {"gpu_uuid": gpu_uuid, "pci_bus_id": smi_bus, "device_name": parts[2]}


def _sample_sm_clock(gpu_uuid: Optional[str] = None) -> Dict[str, Any]:
    try:
        cmd = ["nvidia-smi"]
        if gpu_uuid:
            cmd += ["-i", gpu_uuid]
        cmd += ["--query-gpu=clocks.sm,temperature.gpu,power.draw", "--format=csv,noheader,nounits"]
        out = subprocess.check_output(cmd, text=True, timeout=5).strip().splitlines()[0]
        parts = [p.strip() for p in out.split(",")]
        return {"sm_mhz": int(float(parts[0])), "temp_c": int(float(parts[1])), "power_w": round(float(parts[2]), 1)}
    except Exception:
        return {"sm_mhz": -1, "temp_c": -1, "power_w": -1.0}


def _descendant_pids(root_pid: int) -> List[int]:
    """Return [root_pid] plus all live descendant PIDs rooted at root_pid via /proc/<pid>/status PPid."""
    children: Dict[int, List[int]] = {}
    try:
        for pid_d in pathlib.Path("/proc").iterdir():
            if not pid_d.name.isdigit():
                continue
            pid = int(pid_d.name)
            try:
                for ln in (pid_d / "status").read_text(errors="ignore").splitlines():
                    if ln.startswith("PPid:"):
                        ppid = int(ln.split(":", 1)[1].strip())
                        children.setdefault(ppid, []).append(pid)
                        break
            except Exception:
                pass
    except Exception:
        return [root_pid]
    seen, stack = [root_pid], [root_pid]
    while stack:
        cur = stack.pop()
        for ch in children.get(cur, ()):
            seen.append(ch)
            stack.append(ch)
    return seen


def _summarize_telemetry(phase: str, samples: List[Dict[str, Any]], gpu_uuid: Optional[str]) -> Dict[str, Any]:
    if not samples:
        s0 = _sample_sm_clock(gpu_uuid)
        if s0["sm_mhz"] > 0:
            samples.append(s0)
    clks = [int(x["sm_mhz"]) for x in samples]
    temps = [int(x["temp_c"]) for x in samples]
    pwrs = [float(x["power_w"]) for x in samples]
    return {
        "phase": phase,
        "n_samples": len(samples),
        "sm_mhz_min": min(clks) if clks else -1,
        "sm_mhz_median": int(round(float(np.median(clks)))) if clks else -1,
        "sm_mhz_max": max(clks) if clks else -1,
        "temp_c_max": max(temps) if temps else -1,
        "power_w_max": max(pwrs) if pwrs else -1.0,
    }


def _run_with_active_telemetry(
    phase: str,
    fn: Callable[[], Any],
    gpu_uuid: Optional[str] = None,
) -> Tuple[Any, Dict[str, Any]]:
    """Run fn while polling nvidia-smi SM clocks/temp/power every 0.35s for the exact pinned GPU."""
    import threading

    stop_ev = threading.Event()
    samples: List[Dict[str, Any]] = []

    def _poll() -> None:
        while not stop_ev.is_set():
            s = _sample_sm_clock(gpu_uuid)
            if s["sm_mhz"] > 0:
                samples.append(s)
            stop_ev.wait(0.35)

    th = threading.Thread(target=_poll, daemon=True)
    th.start()
    try:
        res = fn()
    finally:
        stop_ev.set()
        th.join(timeout=5.0)
    return res, _summarize_telemetry(phase, samples, gpu_uuid)


CUDA_LIB_FAMILIES = (
    "libcuda.so",
    "libcudart.so",
    "libcublasLt.so",
    "libcublas.so",
    "libnvidia-ptxjitcompiler.so",
    "libnvJitLink.so",
    "libnvrtc.so",
    "libnvrtc-builtins.so",
    "libnvfatbin.so",
    "libcurand.so",
    "libcusparse.so",
    "libcusparseLt.so",
    "libcufft.so",
    "libcusolver.so",
    "libcupti.so",
    "libcufile.so",
    "libnccl.so",
    "libnvToolsExt.so",
    "libcudnn",
)

# Libraries whose official CUDA 12.8 wheel SONAME is .so.12 (so .so.11 or .so.13 always signals a cross-toolkit mismatch).
# Note: libcufft.so.11 and libcusolver.so.11 are legitimate CUDA 12.8 SONAMEs and are validated by exact SHA-256 match.
CU12_VERSIONED_FAMILIES = (
    "libcudart.so",
    "libcublas.so",
    "libcublasLt.so",
    "libcusparse.so",
    "libcupti.so",
    "libnvJitLink.so",
    "libnvrtc.so",
    "libnvrtc-builtins.so",
    "libnvfatbin.so",
)

CUDA_PREFIX_CATCHALL = (
    "libcuda",
    "libcudnn",
    "libcublas",
    "libcufft",
    "libcurand",
    "libcusparse",
    "libcusolver",
    "libcupti",
    "libcufile",
    "libnvidia",
    "libnvrtc",
    "libnvJitLink",
    "libnvfatbin",
    "libnvToolsExt",
    "libnvshmem",
    "libnccl",
)


def _cuda_lib_family(lib_name: str) -> Optional[str]:
    """Map any CUDA/NVIDIA/NCCL shared-library basename to its canonical family without false-matching libcurl/libnvme."""
    for fam in CUDA_LIB_FAMILIES:
        if fam == "libcudnn":
            if lib_name.startswith("libcudnn") and ".so" in lib_name:
                return lib_name.split(".so", 1)[0] + ".so"
        elif lib_name == fam or lib_name.startswith(fam + "."):
            return fam
    if ".so" in lib_name and any(lib_name.startswith(pfx) for pfx in CUDA_PREFIX_CATCHALL):
        return lib_name.split(".so", 1)[0] + ".so"
    return None


def _parse_proc_maps_cuda_paths(maps_text: str) -> Tuple[List[str], List[str]]:
    """Parse /proc/<pid>/maps lines using column 6+ so '(deleted)' CUDA library mappings are caught fail-closed."""
    live: List[str] = []
    deleted: List[str] = []
    for ln in maps_text.splitlines():
        parts = ln.split(None, 5)
        if len(parts) < 6:
            continue
        pfield = parts[5].strip()
        is_del = pfield.endswith(" (deleted)")
        clean = pfield[:-len(" (deleted)")] if is_del else pfield
        if not clean.startswith("/"):
            continue
        if _cuda_lib_family(pathlib.Path(clean).name) is None:
            continue
        if is_del:
            deleted.append(pfield)
        else:
            live.append(clean)
    return live, deleted


def _hash_observed_paths(phase: str, observed_paths: List[str], deleted_paths: Optional[List[str]] = None) -> Dict[str, str]:
    """Hash every resolved library path freshly for this single pass (never cached across passes);
    fail closed on any '(deleted)' mapping or disappeared file."""
    if deleted_paths:
        raise AssertionError(f"[{phase}] Disallowed deleted CUDA library mapping(s) in /proc/<pid>/maps: {sorted(set(deleted_paths))}")
    pass_libs: Dict[str, str] = {}
    for pstr in sorted(set(observed_paths)):
        fp = pathlib.Path(pstr).resolve()
        if not fp.is_file():
            raise AssertionError(f"[{phase}] Observed CUDA library path disappeared before hashing: {pstr}")
        h = hashlib.sha256(fp.read_bytes()).hexdigest()
        if fp.name in pass_libs and pass_libs[fp.name] != h:
            raise AssertionError(f"[{phase}] Conflicting SHA-256 for {fp.name} within single pass")
        pass_libs[fp.name] = h
    return pass_libs


def _run_subprocess_with_telemetry(
    phase: str,
    cmd: List[str],
    env: Dict[str, str],
    gpu_uuid: Optional[str],
) -> Tuple[int, str, str, Dict[str, Any], Dict[str, str]]:
    """Launch subprocess, poll nvidia-smi on gpu_uuid AND collect resolved /proc/<pid>/maps paths strictly
    for this child PID and its descendants (zero SHA-256 hashing during timed execution), then hash freshly."""
    import threading

    samples: List[Dict[str, Any]] = []
    observed_paths: set = set()
    deleted_paths: set = set()
    stop_ev = threading.Event()
    proc = subprocess.Popen(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)

    def _poll() -> None:
        while not stop_ev.is_set():
            s = _sample_sm_clock(gpu_uuid)
            if s["sm_mhz"] > 0:
                samples.append(s)
            for pid in _descendant_pids(proc.pid):
                try:
                    live_ps, del_ps = _parse_proc_maps_cuda_paths(pathlib.Path(f"/proc/{pid}/maps").read_text(errors="ignore"))
                    observed_paths.update(live_ps)
                    deleted_paths.update(del_ps)
                except Exception:
                    pass
            stop_ev.wait(0.35)

    th = threading.Thread(target=_poll, daemon=True)
    th.start()
    try:
        stdout, stderr = proc.communicate()
    finally:
        stop_ev.set()
        th.join(timeout=5.0)
    pass_libs = _hash_observed_paths(phase, list(observed_paths), list(deleted_paths))
    return proc.returncode, stdout, stderr, _summarize_telemetry(phase, samples, gpu_uuid), pass_libs


def _group_libs_by_family(libs: Dict[str, str], label: str) -> Dict[str, Tuple[str, str]]:
    """Group a lib-name -> sha256 map by canonical family, failing closed on duplicates or unknown entries."""
    out: Dict[str, Tuple[str, str]] = {}
    for name, digest in sorted(libs.items()):
        fam = _cuda_lib_family(name)
        if fam is None:
            raise AssertionError(f"[{label}] Unrecognized CUDA library entry: {name}")
        if fam in out and out[fam][1] != digest:
            raise AssertionError(f"[{label}] Multiple conflicting libraries in family {fam}: {out[fam]} vs {(name, digest)}")
        if fam in out and out[fam][0] != name:
            raise AssertionError(f"[{label}] Multiple versioned entries in family {fam}: {out[fam][0]} vs {name}")
        out[fam] = (name, digest)
    return out


def _verify_matched_cuda_libs(
    pt_libs: Dict[str, str],
    aln_libs: Dict[str, str],
    require_cublas: bool = True,
    label: str = "alien",
) -> None:
    """Fail closed unless EVERY CUDA/cuBLAS/cuDNN/PTX-JIT library observed in this Alien pass (including
    versioned names such as libcublas.so.12.8.4.1, .so.11, .so.13, or unversioned .so) matches the exact
    SHA-256 of PyTorch's loaded library for that family, and required families (libcuda + cuBLAS when required)
    are present."""
    if not aln_libs:
        raise AssertionError(f"[{label}] Empty /proc/<pid>/maps observation; cannot verify loaded CUDA libraries")
    pt_fams = _group_libs_by_family(pt_libs, f"{label}:pytorch")
    aln_fams = _group_libs_by_family(aln_libs, label)
    req_fams = ("libcuda.so", "libcublasLt.so", "libcublas.so") if require_cublas else ("libcuda.so",)
    for fam in req_fams:
        if fam not in pt_fams:
            raise AssertionError(f"[{label}] PyTorch /proc/self/maps missing required family {fam}: got {sorted(pt_libs)}")
        if fam not in aln_fams:
            raise AssertionError(f"[{label}] Alien /proc/<pid>/maps missing required family {fam}: got {sorted(aln_libs)}")
    for fam, (aname, adig) in aln_fams.items():
        if fam in CU12_VERSIONED_FAMILIES and (".so.13" in aname or ".so.11" in aname):
            raise AssertionError(f"[{label}] Alien loaded disallowed CUDA library version: {aname} ({adig})")
        if fam not in pt_fams:
            raise AssertionError(f"[{label}] Alien loaded unmatched CUDA library family {fam}: {aname} ({adig}); pytorch has {sorted(pt_fams)}")
        pname, pdig = pt_fams[fam]
        if adig != pdig:
            raise AssertionError(
                f"[{label}] CUDA library SHA-256 mismatch on family {fam}: alien=({aname}, {adig}) pytorch=({pname}, {pdig})"
            )


def _compact_json(doc: Dict[str, Any]) -> str:
    txt = json.dumps(doc, indent=2, allow_nan=False) + "\n"
    txt = re.sub(
        r'("(?:alien_trials_us|pt_trials_us|alien_pass_medians_us|pt_pass_medians_us|sm_clocks_mhz)": \[)\s+([\d.,eE+\-\s]+?)\s+(\])',
        lambda m: m.group(1) + re.sub(r"\s+", " ", m.group(2).strip()) + m.group(3),
        txt,
    )
    return txt


def _pci_bus_id(dev: int = 0) -> str:
    try:
        props = torch.cuda.get_device_properties(dev)
        if hasattr(props, "pci_bus_id"):
            return f"0000:{props.pci_bus_id:02x}:{getattr(props, 'pci_device_id', 0):02x}"
    except Exception:
        pass
    return "0000:00:00"


def _save_tensor(path: pathlib.Path, t: torch.Tensor) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tc = t.detach().cpu().contiguous()
    if tc.dtype == torch.bfloat16:
        path.write_bytes(tc.view(torch.uint16).numpy().tobytes())
    else:
        path.write_bytes(tc.numpy().tobytes())


def _load_tensor(path: pathlib.Path, shape: Tuple[int, ...], dt: torch.dtype) -> torch.Tensor:
    raw = path.read_bytes()
    if dt == torch.bfloat16:
        arr = np.frombuffer(raw, dtype=np.uint16).copy().reshape(shape)
        return torch.from_numpy(arr).view(torch.bfloat16)
    np_dt = {
        torch.float32: np.float32,
        torch.float16: np.float16,
        torch.float64: np.float64,
        torch.int32: np.int32,
        torch.uint8: np.uint8,
    }[dt]
    arr = np.frombuffer(raw, dtype=np_dt).copy().reshape(shape)
    return torch.from_numpy(arr)


def _rel_l2_max(a: torch.Tensor, b: torch.Tensor) -> Tuple[float, float]:
    af = a.detach().to(torch.float64).reshape(-1)
    bf = b.detach().to(torch.float64).reshape(-1)
    if not (torch.isfinite(af).all() and torch.isfinite(bf).all()):
        return float("inf"), float("inf")
    diff = (af - bf).abs()
    denom = float(torch.linalg.vector_norm(bf).item())
    num = float(torch.linalg.vector_norm(diff).item())
    return (num / max(denom, 1e-12), float(diff.max().item()))


def _within_run_trial_band(pt_trials: List[float], aln_trials: List[float], seed: int = 42) -> Tuple[float, float, float]:
    """Compute pooled median speedup and descriptive within-run 2.5th-97.5th trial-resample band
    (NOT an independent-pass 95% confidence interval, since trials within a pass share one process/thermal state)."""
    rng = random.Random(seed)
    n_p, n_a = len(pt_trials), len(aln_trials)
    med_p = float(np.median(pt_trials))
    med_a = float(np.median(aln_trials))
    sp = med_p / max(med_a, 1e-9)
    boots: List[float] = []
    for _ in range(1000):
        sp_b = float(np.median([pt_trials[rng.randrange(n_p)] for _ in range(n_p)]))
        sa_b = float(np.median([aln_trials[rng.randrange(n_a)] for _ in range(n_a)]))
        boots.append(sp_b / max(sa_b, 1e-9))
    boots.sort()
    return sp, boots[25], boots[975]


def _classify(
    trial_lo: float,
    trial_hi: float,
    aln_pass_meds: Optional[List[float]] = None,
    pt_pass_meds: Optional[List[float]] = None,
) -> Tuple[str, Optional[float], Optional[float]]:
    """Classify WIN/TIE/ACTIVE_WIP requiring BOTH pass-level separation across all unpaired pass pairs
    (pass_speedup_lo = min(pt_pass)/max(aln_pass) > 1.0 for WIN; pass_speedup_hi = max(pt_pass)/min(aln_pass) < 1.0
    for ACTIVE_WIP) AND within-run trial-band agreement."""
    pass_lo: Optional[float] = None
    pass_hi: Optional[float] = None
    if aln_pass_meds and pt_pass_meds:
        pass_lo = min(pt_pass_meds) / max(aln_pass_meds)
        pass_hi = max(pt_pass_meds) / min(aln_pass_meds)
    if pass_lo is not None and pass_lo > 1.0 and trial_lo > 1.0:
        return "WIN", pass_lo, pass_hi
    if pass_hi is not None and pass_hi < 1.0 and trial_hi < 1.0:
        return "ACTIVE_WIP", pass_lo, pass_hi
    return "TIE", pass_lo, pass_hi


def _time_cg_trials(fn, cap_stream: torch.cuda.Stream, warmup: int, reps: int, trials: int) -> List[float]:
    torch.cuda.synchronize()
    with torch.cuda.stream(cap_stream):
        for _ in range(5):
            fn()
        cap_stream.synchronize()
        g = torch.cuda.CUDAGraph()
        with torch.cuda.graph(g, stream=cap_stream):
            fn()
        cap_stream.synchronize()
        for _ in range(warmup):
            g.replay()
        cap_stream.synchronize()
        e0 = torch.cuda.Event(enable_timing=True)
        e1 = torch.cuda.Event(enable_timing=True)
        out: List[float] = []
        for _ in range(trials):
            e0.record(cap_stream)
            for _ in range(reps):
                g.replay()
            e1.record(cap_stream)
            cap_stream.synchronize()
            out.append(e0.elapsed_time(e1) * 1000.0 / float(reps))
    return out


HSTU_CELLS = [
    ("hstu_bf16_b64_h4_l128_d64_causal_fwd",          False, 64, 4, 128,  64, False, "none"),
    ("hstu_bf16_b64_h4_l256_d64_causal_fwd",          False, 64, 4, 256,  64, False, "none"),
    ("hstu_bf16_b32_h4_l512_d64_causal_jagged_fwd",   False, 32, 4, 512,  64, True,  "shared"),
    ("hstu_bf16_b16_h4_l1024_d64_causal_fwd",         False, 16, 4, 1024, 64, False, "none"),
    ("hstu_bf16_b64_h4_l128_d64_causal_train",        True,  64, 4, 128,  64, False, "none"),
    ("hstu_bf16_b32_h4_l256_d64_causal_jagged_train", True,  32, 4, 256,  64, True,  "shared"),
    ("hstu_bf16_b32_h4_l512_d64_causal_train",        True,  32, 4, 512,  64, False, "none"),
    ("hstu_bf16_b16_h4_l512_d128_causal_train",       True,  16, 4, 512, 128, False, "none"),
]

FLN_CELLS = [
    ("fln_ln_silu_bf16_65536x128_fwd",    False, "ln",  65536, 128),
    ("fln_ln_silu_bf16_65536x128_train",  True,  "ln",  65536, 128),
    ("fln_ln_silu_bf16_32768x256_train",  True,  "ln",  32768, 256),
    ("fln_ln_silu_bf16_16384x512_train",  True,  "ln",  16384, 512),
    ("fln_ln_silu_bf16_8192x1024_train",  True,  "ln",   8192, 1024),
    ("fln_ln_silu_bf16_4096x2048_train",  True,  "ln",   4096, 2048),
    ("fln_rms_silu_bf16_16384x512_train", True,  "rms", 16384, 512),
]

ADAMW_CELLS = [
    ("adamw_bf16_clip_bf16sh_4m",       "bf16", True,  False, True,   4194304),
    ("adamw_bf16_clip_bf16sh_16m",      "bf16", True,  False, True,  16777216),
    ("adamw_bf16_clip_bf16sh_40m",      "bf16", True,  False, True,  41943040),
    ("adamw_bf16_clip_bf16_fp8_16m",    "bf16", True,  True,  True,  16777216),
    ("adamw_bf16_clip_bf16_fp8_40m",    "bf16", True,  True,  True,  41943040),
    ("adamw_bf16_noclip_bf16sh_16m",    "bf16", True,  False, False, 16777216),
    ("adamw_f32_clip_bf16sh_16m",       "f32",  True,  False, True,  16777216),
    ("adamw_bf16_clip_bf16_fp8_64m",    "bf16", True,  True,  True,  67108864),
]

EMB_CELLS = [
    ("dlrm_t26_b512_d64_bf16_fwd",    "bf16", "sum",  False, 512,  26, 4096, 8, 64),
    ("dlrm_t26_b4096_d64_bf16_fwd",   "bf16", "sum",  False, 4096, 26, 4096, 8, 64),
    ("dlrm_t26_b4096_d64_bf16_train", "bf16", "sum",  True,  4096, 26, 4096, 8, 64),
    ("dlrm_t64_b1024_d64_bf16_fwd",   "bf16", "mean", False, 1024, 64, 2048, 8, 64),
    ("dlrm_t64_b1024_d64_bf16_train", "bf16", "mean", True,  1024, 64, 2048, 8, 64),
    ("dlrm_t26_b2048_d128_f32_fwd",   "f32",  "mean", False, 2048, 26, 4096, 8, 128),
    ("dlrm_t26_b2048_d128_f32_train", "f32",  "mean", True,  2048, 26, 4096, 8, 128),
]


def _hstu_ref(q, k, v, seq_lens, rab, has_sl: bool, rm: str, scale: float, alpha: float):
    B, H, L, D = q.shape
    qf, kf, vf = q.float(), k.float(), v.float()
    s = torch.matmul(qf, kf.transpose(-1, -2)) * scale
    if rm == "shared":
        s = s + rab.view(1, 1, L, L)
    idx = torch.arange(L, device=q.device)
    causal_m = idx.view(1, 1, L, 1) >= idx.view(1, 1, 1, L)
    if has_sl:
        sl = seq_lens.view(B, 1, 1, 1)
        valid_q = idx.view(1, 1, L, 1) < sl
        valid_k = idx.view(1, 1, 1, L) < sl
        mask = causal_m & valid_q & valid_k
    else:
        mask = causal_m
    p = F.silu(s) * alpha
    p = p.masked_fill(~mask, 0.0)
    out = torch.matmul(p, vf).to(q.dtype)
    if has_sl:
        out = out.masked_fill(~(idx.view(1, 1, L, 1) < seq_lens.view(B, 1, 1, 1)), 0.0)
    return out


def _fln_ref(x, resid, bias, gamma, beta, norm: str):
    # Matches cuda_recsys_fused_ln.aln: h = x + resid + bias remains FP32 through native PyTorch normalization.
    hf = x.float() + resid.float() + bias.float().view(1, -1)
    d = hf.shape[-1]
    if norm == "ln":
        y = F.layer_norm(hf, (d,), gamma.float(), beta.float(), 1e-5)
    else:
        y = F.rms_norm(hf, (d,), gamma.float(), 1e-5)
    return F.silu(y).to(torch.bfloat16)


def run_recsys_pt_and_gen(data_dir: pathlib.Path, warmup: int, reps: int, trials: int) -> Dict[str, Any]:
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    if hasattr(torch.autograd.graph, "set_override_stale_capture_stream"):
        torch.autograd.graph.set_override_stale_capture_stream(True)
    cap_stream = torch.cuda.Stream()
    pt_results: Dict[str, Any] = {}
    torch.cuda.synchronize()
    with torch.cuda.stream(cap_stream):
        # 1. HSTU (8 cells)
        return _run_recsys_pt_on_stream(data_dir, cap_stream, warmup, reps, trials, pt_results)


def _run_recsys_pt_on_stream(
    data_dir: pathlib.Path,
    cap_stream: torch.cuda.Stream,
    warmup: int,
    reps: int,
    trials: int,
    pt_results: Dict[str, Any],
) -> Dict[str, Any]:
    # 1. HSTU (8 cells)
    for idx_c, (cell, train, B, H, L, D, has_sl, rm) in enumerate(HSTU_CELLS):
        g = torch.Generator(device="cpu").manual_seed(1000 + idx_c)
        cdir = data_dir / cell
        q = (torch.randn((B, H, L, D), generator=g) * 0.25).to(torch.bfloat16).cuda()
        k = (torch.randn((B, H, L, D), generator=g) * 0.25).to(torch.bfloat16).cuda()
        v = (torch.randn((B, H, L, D), generator=g) * 0.25).to(torch.bfloat16).cuda()
        if has_sl:
            sl = torch.tensor([min(L, L // 4 + ((i + 1) * 73) % (3 * L // 4 + 1)) for i in range(B)], dtype=torch.int32, device="cuda")
        else:
            sl = torch.full((B,), L, dtype=torch.int32, device="cuda")
        rab = (torch.randn((L * L if rm == "shared" else 1,), generator=g) * 0.05).to(torch.float32).cuda()
        _save_tensor(cdir / "q.bin", q); _save_tensor(cdir / "k.bin", k); _save_tensor(cdir / "v.bin", v)
        _save_tensor(cdir / "seq_lens.bin", sl); _save_tensor(cdir / "rab.bin", rab)
        # Also save packed [T,H,D] ([B,L,H,D]) layout for Hopper sm_90a WGMMA dense rab=none forward verification
        if (not train) and (not has_sl) and rm == "none" and D == 64:
            _save_tensor(cdir / "q_thd.bin", q.permute(0, 2, 1, 3).contiguous())
            _save_tensor(cdir / "k_thd.bin", k.permute(0, 2, 1, 3).contiguous())
            _save_tensor(cdir / "v_thd.bin", v.permute(0, 2, 1, 3).contiguous())
        scale = 1.0 / math.sqrt(D); alpha = 1.0 / float(L)
        if train:
            dout = (torch.randn((B, H, L, D), generator=g) * 0.1).to(torch.bfloat16).cuda()
            _save_tensor(cdir / "dout.bin", dout)
            q.requires_grad_(True); k.requires_grad_(True); v.requires_grad_(True)
            def step():
                o = _hstu_ref(q, k, v, sl, rab, has_sl, rm, scale, alpha)
                dq, dk, dv = torch.autograd.grad(o, (q, k, v), dout)
                return o, dq, dk, dv
            ref_o, ref_dq, ref_dk, ref_dv = step()
            _save_tensor(cdir / "ref_out.bin", ref_o)
            _save_tensor(cdir / "ref_dq.bin", ref_dq)
            _save_tensor(cdir / "ref_dk.bin", ref_dk)
            _save_tensor(cdir / "ref_dv.bin", ref_dv)
            ts = _time_cg_trials(step, cap_stream, warmup, reps, trials)
        else:
            def step():
                return _hstu_ref(q, k, v, sl, rab, has_sl, rm, scale, alpha)
            _save_tensor(cdir / "ref_out.bin", step())
            ts = _time_cg_trials(step, cap_stream, warmup, reps, trials)
        pt_results[cell] = {"pt_us": float(np.median(ts)), "pt_p95_us": float(np.percentile(ts, 95)), "pt_trials_us": ts}

    # 2. FusedLN (7 cells)
    for idx_c, (cell, train, norm, M, D) in enumerate(FLN_CELLS):
        g = torch.Generator(device="cpu").manual_seed(2000 + idx_c)
        cdir = data_dir / cell
        x = (torch.randn((M, D), generator=g) * 0.3).to(torch.bfloat16).cuda()
        resid = (torch.randn((M, D), generator=g) * 0.3).to(torch.bfloat16).cuda()
        bias = (torch.randn((D,), generator=g) * 0.05).to(torch.bfloat16).cuda()
        gamma = (torch.ones((D,)) + torch.randn((D,), generator=g) * 0.05).to(torch.bfloat16).cuda()
        beta = (torch.randn((D,), generator=g) * 0.05).to(torch.bfloat16).cuda() if norm == "ln" else None
        _save_tensor(cdir / "x.bin", x); _save_tensor(cdir / "resid.bin", resid)
        _save_tensor(cdir / "bias.bin", bias); _save_tensor(cdir / "gamma.bin", gamma)
        if beta is not None:
            _save_tensor(cdir / "beta.bin", beta)
        if train:
            dout = (torch.randn((M, D), generator=g) * 0.1).to(torch.bfloat16).cuda()
            dh_skip = (torch.randn((M, D), generator=g) * 0.05).to(torch.bfloat16).cuda()
            _save_tensor(cdir / "dout.bin", dout); _save_tensor(cdir / "dh_skip.bin", dh_skip)
            x.requires_grad_(True); gamma.requires_grad_(True)
            if beta is not None:
                beta.requires_grad_(True)
            def step():
                h = (x.float() + resid.float() + bias.float().view(1, -1)).requires_grad_(True)
                if norm == "ln":
                    y = F.silu(F.layer_norm(h, (D,), gamma.float(), beta.float(), 1e-5)).to(torch.bfloat16)
                    dh, dg, db = torch.autograd.grad(y, (h, gamma, beta), dout)
                    dx = (dh + dh_skip.float()).to(torch.bfloat16)
                    return y, dx, dg, db
                else:
                    y = F.silu(F.rms_norm(h, (D,), gamma.float(), 1e-5)).to(torch.bfloat16)
                    dh, dg = torch.autograd.grad(y, (h, gamma), dout)
                    dx = (dh + dh_skip.float()).to(torch.bfloat16)
                    return y, dx, dg
            outs = step()
            _save_tensor(cdir / "ref_out.bin", outs[0])
            _save_tensor(cdir / "ref_dx.bin", outs[1])
            _save_tensor(cdir / "ref_dgamma.bin", outs[2])
            if norm == "ln":
                _save_tensor(cdir / "ref_dbeta.bin", outs[3])
            ts = _time_cg_trials(step, cap_stream, warmup, reps, trials)
        else:
            def step():
                return _fln_ref(x, resid, bias, gamma, beta, norm)
            _save_tensor(cdir / "ref_out.bin", step())
            ts = _time_cg_trials(step, cap_stream, warmup, reps, trials)
        pt_results[cell] = {"pt_us": float(np.median(ts)), "pt_p95_us": float(np.percentile(ts, 95)), "pt_trials_us": ts}

    # 3. AdamW Fused (8 cells; matched step-1 reset & exact float64 reference!)
    for idx_c, (cell, gdt_s, has_bf16, has_fp8, has_clip, N) in enumerate(ADAMW_CELLS):
        g = torch.Generator(device="cpu").manual_seed(3000 + idx_c)
        cdir = data_dir / cell
        gdt = torch.bfloat16 if gdt_s == "bf16" else torch.float32
        p0 = (torch.randn((N,), generator=g) * 0.5).to(torch.float32).cuda()
        gr = (torch.randn((N,), generator=g) * 0.02).to(gdt).cuda()
        m0 = torch.zeros((N,), dtype=torch.float32, device="cuda")
        v0 = torch.full((N,), 1e-4, dtype=torch.float32, device="cuda")
        _save_tensor(cdir / "p.bin", p0); _save_tensor(cdir / "g.bin", gr)
        _save_tensor(cdir / "m.bin", m0); _save_tensor(cdir / "v.bin", v0)

        # Exact FP64 step-1 reference matching faw-ctrl-vec(lr=1e-3, b1=0.9, b2=0.999, eps=1e-8, wd=0.01, clip=1.0)
        gf64 = gr.to(torch.float64)
        if has_clip:
            gn = float(torch.linalg.vector_norm(gf64).item())
            sc = min(1.0, 1.0 / (gn + 1e-12)) if gn > 1.0 else 1.0
            gf64 = gf64 * sc
        m1 = 0.9 * m0.to(torch.float64) + 0.1 * gf64
        v1 = 0.999 * v0.to(torch.float64) + 0.001 * gf64 * gf64
        p1 = p0.to(torch.float64) * (1.0 - 1e-3 * 0.01) - 1e-3 * (m1 / 0.1) / (torch.sqrt(v1 / 0.001) + 1e-8)
        _save_tensor(cdir / "ref_p.bin", p1.to(torch.float32))
        _save_tensor(cdir / "ref_m.bin", m1.to(torch.float32))
        _save_tensor(cdir / "ref_v.bin", v1.to(torch.float32))
        if has_bf16:
            _save_tensor(cdir / "ref_w_bf16.bin", p1.to(torch.float32).to(torch.bfloat16))
        if has_fp8:
            # Delayed FP8 cast on step 1 uses ctrl.fp8_inv_scale = 1.0 (while computing amax for step 2)
            fp8_ref = torch.clamp(p1.to(torch.float32), -448.0, 448.0).to(torch.float8_e4m3fn)
            _save_tensor(cdir / "ref_w_fp8.bin", fp8_ref.view(torch.uint8))

        # PyTorch fused capturable AdamW comparator: matched initial state (p0, m0, v0, step=0) and
        # matched delayed-scaling FP8 semantics (apply fixed inv_scale from previous step + record next amax).
        p = p0.clone().requires_grad_(True)
        g_f32 = torch.empty((N,), device="cuda", dtype=torch.float32)
        w_bf16 = torch.empty((N,), device="cuda", dtype=torch.bfloat16) if has_bf16 else None
        w_fp8 = torch.empty((N,), device="cuda", dtype=torch.uint8) if has_fp8 else None
        inv_scale_buf = torch.ones((1,), device="cuda", dtype=torch.float32)
        amax_buf = torch.empty((1,), device="cuda", dtype=torch.float32)
        opt = torch.optim.AdamW([p], lr=1e-3, betas=(0.9, 0.999), eps=1e-8, weight_decay=0.01, fused=True, capturable=True)
        # Initialize state tensors once, then reset p/m/v/step to exact (p0, m0, v0, 0) matching Alien
        p.grad = gr.float()
        opt.step()
        with torch.no_grad():
            p.copy_(p0)
            opt.state[p]["exp_avg"].copy_(m0)
            opt.state[p]["exp_avg_sq"].copy_(v0)
            opt.state[p]["step"].zero_()
        def step():
            g_f32.copy_(gr)
            p.grad = g_f32
            if has_clip:
                gn_t = torch.linalg.vector_norm(g_f32)
                s_t = torch.clamp(1.0 / (gn_t + 1e-12), max=1.0)
                g_f32.mul_(s_t)
            opt.step()
            if has_bf16:
                w_bf16.copy_(p)
            if has_fp8:
                # Delayed-scaling FP8 matching Alien: quantize with prior inv_scale and track next-step amax
                w_fp8.copy_(torch.clamp(p * inv_scale_buf, -448.0, 448.0).to(torch.float8_e4m3fn).view(torch.uint8))
                amax_buf[0] = p.abs().amax()
        c_reps = reps
        ts = _time_cg_trials(step, cap_stream, warmup, c_reps, trials)
        pt_results[cell] = {"pt_us": float(np.median(ts)), "pt_p95_us": float(np.percentile(ts, 95)), "pt_trials_us": ts}

    # 4. SparseEmb (7 cells; UNWEAKENED single-call packed F.embedding_bag comparator!)
    for idx_c, (cell, dt_s, mode, is_train, B, ntab, rpt, K, D) in enumerate(EMB_CELLS):
        g = torch.Generator(device="cpu").manual_seed(4000 + idx_c)
        cdir = data_dir / cell
        dt = torch.bfloat16 if dt_s == "bf16" else torch.float32
        nb = B * ntab
        nr = ntab * rpt
        nnz = nb * K
        w = (torch.randn((nr, D), generator=g) * 0.1).to(dt).cuda()
        offs32 = torch.arange(0, (nb + 1) * K, K, dtype=torch.int32, device="cuda")
        # Table-partitioned global indices matching Alien's packed table layout
        bag_ids = torch.arange(nb, dtype=torch.int64).repeat_interleave(K)
        t_ids = bag_ids % ntab
        local_r = torch.randint(0, rpt, (nnz,), generator=g, dtype=torch.int64)
        idxs32 = (t_ids * rpt + local_r).to(torch.int32).cuda()
        offs64_pt = offs32[:-1].to(torch.int64)
        idxs64_pt = idxs32.to(torch.int64)
        _save_tensor(cdir / "w.bin", w)
        _save_tensor(cdir / "idxs.bin", idxs32)
        _save_tensor(cdir / "offs.bin", offs32)
        if is_train:
            dout = (torch.randn((nb, D), generator=g) * 0.05).to(dt).cuda()
            _save_tensor(cdir / "dout.bin", dout)
            w.requires_grad_(True)
            def step():
                y = F.embedding_bag(idxs64_pt, w, offs64_pt, mode=mode)
                (dw,) = torch.autograd.grad(y, (w,), dout)
                return y, dw
            ref_y, ref_dw = step()
            _save_tensor(cdir / "ref_out.bin", ref_y)
            _save_tensor(cdir / "ref_dw.bin", ref_dw.to(torch.float32))
            ts = _time_cg_trials(step, cap_stream, warmup, reps, trials)
        else:
            def step():
                return F.embedding_bag(idxs64_pt, w, offs64_pt, mode=mode)
            _save_tensor(cdir / "ref_out.bin", step())
            ts = _time_cg_trials(step, cap_stream, warmup, reps, trials)
        pt_results[cell] = {"pt_us": float(np.median(ts)), "pt_p95_us": float(np.percentile(ts, 95)), "pt_trials_us": ts}

    return pt_results


def verify_recsys_parity(data_dir: pathlib.Path) -> Dict[str, Dict[str, float]]:
    parity: Dict[str, Dict[str, float]] = {}

    for cell, train, B, H, L, D, has_sl, rm in HSTU_CELLS:
        cdir = data_dir / cell
        shp = (B, H, L, D)
        ro = _load_tensor(cdir / "ref_out.bin", shp, torch.bfloat16)
        ao = _load_tensor(cdir / "alien_out.bin", shp, torch.bfloat16)
        rl, ma = _rel_l2_max(ao, ro)
        if rl > 0.03:
            raise AssertionError(f"PARITY FAIL HSTU {cell} out: rel_l2={rl:.5f} max_abs={ma:.5f}")
        max_rl = rl; max_ma = ma
        if train:
            for k in ("dq", "dk", "dv"):
                r = _load_tensor(cdir / f"ref_{k}.bin", shp, torch.bfloat16)
                a = _load_tensor(cdir / f"alien_{k}.bin", shp, torch.bfloat16)
                rlk, mak = _rel_l2_max(a, r)
                if rlk > 0.06:
                    raise AssertionError(f"PARITY FAIL HSTU {cell} {k}: rel_l2={rlk:.5f} max_abs={mak:.5f}")
                max_rl = max(max_rl, rlk); max_ma = max(max_ma, mak)
        entry = {"rel_l2": max_rl, "max_abs": max_ma}
        # On Hopper, verify packed [T,H,D] sm_90a WGMMA output against the exact same reference!
        wgmma_p = cdir / "alien_wgmma_thd.bin"
        if (not train) and (not has_sl) and rm == "none" and D == 64:
            cc_major = torch.cuda.get_device_properties(0).major
            if cc_major >= 9 and not wgmma_p.exists():
                raise AssertionError(f"PARITY FAIL HSTU {cell}: missing Hopper alien_wgmma_thd.bin")
            if wgmma_p.exists():
                aw = _load_tensor(wgmma_p, (B, L, H, D), torch.float32).permute(0, 2, 1, 3).contiguous()
                rlw, maw = _rel_l2_max(aw, ro)
                if rlw > 0.03:
                    raise AssertionError(f"PARITY FAIL HSTU {cell} sm90a_wgmma: rel_l2={rlw:.5f} max_abs={maw:.5f}")
                entry["wgmma_rel_l2"] = rlw
                entry["wgmma_max_abs"] = maw
        parity[cell] = entry

    for cell, train, norm, M, D in FLN_CELLS:
        cdir = data_dir / cell
        ro = _load_tensor(cdir / "ref_out.bin", (M, D), torch.bfloat16)
        ao = _load_tensor(cdir / "alien_out.bin", (M, D), torch.bfloat16)
        rl, ma = _rel_l2_max(ao, ro)
        if rl > 0.02:
            raise AssertionError(f"PARITY FAIL FLN {cell} out: rel_l2={rl:.5f} max_abs={ma:.5f}")
        max_rl = rl; max_ma = ma
        if train:
            for k, shp in [("dx", (M, D)), ("dgamma", (D,))] + ([("dbeta", (D,))] if norm == "ln" else []):
                r = _load_tensor(cdir / f"ref_{k}.bin", shp, torch.bfloat16)
                a = _load_tensor(cdir / f"alien_{k}.bin", shp, torch.bfloat16)
                rlk, mak = _rel_l2_max(a, r)
                if rlk > 0.04:
                    raise AssertionError(f"PARITY FAIL FLN {cell} {k}: rel_l2={rlk:.5f} max_abs={mak:.5f}")
                max_rl = max(max_rl, rlk); max_ma = max(max_ma, mak)
        parity[cell] = {"rel_l2": max_rl, "max_abs": max_ma}

    for cell, gdt_s, has_bf16, has_fp8, has_clip, N in ADAMW_CELLS:
        cdir = data_dir / cell
        max_rl = 0.0; max_ma = 0.0
        p0_ref = _load_tensor(cdir / "p.bin", (N,), torch.float32)
        for k, dt, tol in [("p", torch.float32, 1e-3), ("m", torch.float32, 1e-3), ("v", torch.float32, 2e-3)]:
            r = _load_tensor(cdir / f"ref_{k}.bin", (N,), dt)
            a = _load_tensor(cdir / f"alien_{k}.bin", (N,), dt)
            rlk, mak = _rel_l2_max(a, r)
            if not math.isfinite(rlk) or rlk > tol:
                raise AssertionError(f"PARITY FAIL ADAMW {cell} {k}: rel_l2={rlk:.6f} max_abs={mak:.6f}")
            max_rl = max(max_rl, rlk); max_ma = max(max_ma, mak)
        # Step-1 parameter UPDATE-DELTA check (prevents tiny lr*step from hiding a no-op write)
        ap1 = _load_tensor(cdir / "alien_p.bin", (N,), torch.float32)
        rp1 = _load_tensor(cdir / "ref_p.bin", (N,), torch.float32)
        rl_dp1, _ = _rel_l2_max(ap1 - p0_ref, rp1 - p0_ref)
        if not math.isfinite(rl_dp1) or rl_dp1 > 1e-2:
            raise AssertionError(f"PARITY FAIL ADAMW {cell} step1 delta_p: rel_l2={rl_dp1:.6f}")
        if has_bf16:
            r = _load_tensor(cdir / "ref_w_bf16.bin", (N,), torch.bfloat16)
            a = _load_tensor(cdir / "alien_w_bf16.bin", (N,), torch.bfloat16)
            rlk, mak = _rel_l2_max(a, r)
            if not math.isfinite(rlk) or rlk > 0.01:
                raise AssertionError(f"PARITY FAIL ADAMW {cell} w_bf16: rel_l2={rlk:.6f}")
            max_rl = max(max_rl, rlk); max_ma = max(max_ma, mak)
        if has_fp8:
            r = _load_tensor(cdir / "ref_w_fp8.bin", (N,), torch.uint8).view(torch.float8_e4m3fn).to(torch.float32)
            a = _load_tensor(cdir / "alien_w_fp8.bin", (N,), torch.uint8).view(torch.float8_e4m3fn).to(torch.float32)
            rlk, mak = _rel_l2_max(a, r)
            if not math.isfinite(rlk) or rlk > 0.08:
                raise AssertionError(f"PARITY FAIL ADAMW {cell} w_fp8: rel_l2={rlk:.6f}")
            max_rl = max(max_rl, rlk); max_ma = max(max_ma, mak)
        # Verify multi-step PLAN_CG_PATCH CUDA-Graph replay state propagation:
        # scratch-captured plan -> 1 eager step + 2 async graph replays = exact step 3 (1 step per call),
        # checking ALL 3 finite state_cg fields (raw step == 3.0, float32(beta1)^3, float32(beta2)^3),
        # update delta (p_cg - p0), negative control vs step 2, m_cg/v_cg full state + negative control,
        # and FP32-exact amax + negative control vs step 2 + next_inv_scale!
        st_cg = _load_tensor(cdir / "alien_state_cg.bin", (3,), torch.float64)
        if not bool(torch.isfinite(st_cg).all().item()):
            raise AssertionError(f"PARITY FAIL ADAMW {cell} non-finite state_cg={st_cg.tolist()}")
        raw_step = float(st_cg[0].item())
        if raw_step != 3.0:
            raise AssertionError(f"PARITY FAIL ADAMW {cell} cg_steps={raw_step!r} (expected exact 3.0)")
        k_steps = 3
        b1_ctrl = float(np.float32(0.9))
        b2_ctrl = float(np.float32(0.999))
        exp_b1k = b1_ctrl ** k_steps
        exp_b2k = b2_ctrl ** k_steps
        if abs(float(st_cg[1].item()) - exp_b1k) > 1e-12 or abs(float(st_cg[2].item()) - exp_b2k) > 1e-12:
            raise AssertionError(f"PARITY FAIL ADAMW {cell} state_cg beta powers mismatch: got={st_cg.tolist()} exp=[{k_steps}, {exp_b1k}, {exp_b2k}]")
        p_sim = p0_ref.to(torch.float64)
        g_dt = torch.bfloat16 if gdt_s == "bf16" else torch.float32
        g_sim = _load_tensor(cdir / "g.bin", (N,), g_dt).to(torch.float64)
        m_sim = _load_tensor(cdir / "m.bin", (N,), torch.float32).to(torch.float64)
        v_sim = _load_tensor(cdir / "v.bin", (N,), torch.float32).to(torch.float64)
        if has_clip:
            gn = float(torch.linalg.vector_norm(g_sim).item())
            if gn > 1.0:
                g_sim = g_sim * min(1.0, 1.0 / (gn + 1e-12))
        b1p = 1.0; b2p = 1.0
        p_prev = p_sim; m_prev = m_sim
        for st_i in range(k_steps):
            if st_i == k_steps - 1:
                p_prev = p_sim.clone(); m_prev = m_sim.clone()
            b1p *= 0.9; b2p *= 0.999
            m_sim = 0.9 * m_sim + 0.1 * g_sim
            v_sim = 0.999 * v_sim + 0.001 * g_sim * g_sim
            p_sim = p_sim * (1.0 - 1e-3 * 0.01) - 1e-3 * (m_sim / (1.0 - b1p)) / (torch.sqrt(v_sim / (1.0 - b2p)) + 1e-8)
        ap_cg = _load_tensor(cdir / "alien_p_cg.bin", (N,), torch.float32)
        am_cg = _load_tensor(cdir / "alien_m_cg.bin", (N,), torch.float32)
        av_cg = _load_tensor(cdir / "alien_v_cg.bin", (N,), torch.float32)
        rl_cg, ma_cg = _rel_l2_max(ap_cg, p_sim.to(torch.float32))
        rl_dp_cg, _ = _rel_l2_max(ap_cg - p0_ref, p_sim.to(torch.float32) - p0_ref)
        rl_prev_p, _ = _rel_l2_max(ap_cg, p_prev.to(torch.float32))
        rl_m_cg, _ = _rel_l2_max(am_cg, m_sim.to(torch.float32))
        rl_prev_m, _ = _rel_l2_max(am_cg, m_prev.to(torch.float32))
        rl_v_cg, _ = _rel_l2_max(av_cg, v_sim.to(torch.float32))
        if (not math.isfinite(rl_dp_cg) or rl_dp_cg > 1e-2 or rl_cg >= 0.25 * rl_prev_p
                or not math.isfinite(rl_m_cg) or rl_m_cg > 2e-3 or rl_m_cg >= 0.25 * rl_prev_m
                or not math.isfinite(rl_v_cg) or rl_v_cg > 2e-3):
            raise AssertionError(
                f"PARITY FAIL ADAMW {cell} cg (step {k_steps}): dp={rl_dp_cg:.6f} p={rl_cg:.6e} vs prev={rl_prev_p:.6e} "
                f"m={rl_m_cg:.6e} vs prev={rl_prev_m:.6e} v={rl_v_cg:.6e}"
            )
        max_rl = max(max_rl, rl_cg, rl_m_cg, rl_v_cg); max_ma = max(max_ma, ma_cg)
        if has_fp8:
            amax_prev_f32 = float(p_prev.to(torch.float32).abs().amax().item())
            amax_ref_f32 = float(p_sim.to(torch.float32).abs().amax().item())
            nscale_ref = 448.0 / max(amax_ref_f32, 1e-12)
            amax_got = float(_load_tensor(cdir / "alien_amax_cg.bin", (1,), torch.float32)[0].item())
            nscale_got = float(_load_tensor(cdir / "alien_next_scale_cg.bin", (1,), torch.float32)[0].item())
            err_am = abs(amax_got - amax_ref_f32)
            err_am_prev = abs(amax_got - amax_prev_f32)
            if (not math.isfinite(amax_got)
                    or err_am / max(amax_ref_f32, 1e-12) > 1e-5
                    or err_am >= 0.25 * err_am_prev):
                raise AssertionError(
                    f"PARITY FAIL ADAMW {cell} amax_cg: got={amax_got} ref_f32={amax_ref_f32} "
                    f"prev_f32={amax_prev_f32} err={err_am:.3e} vs prev={err_am_prev:.3e}"
                )
            if not math.isfinite(nscale_got) or abs(nscale_got - nscale_ref) / max(nscale_ref, 1e-12) > 1e-5:
                raise AssertionError(f"PARITY FAIL ADAMW {cell} next_scale_cg: got={nscale_got} ref={nscale_ref}")
        parity[cell] = {"rel_l2": max_rl, "max_abs": max_ma}

    for cell, dt_s, mode, is_train, B, ntab, rpt, K, D in EMB_CELLS:
        cdir = data_dir / cell
        dt = torch.bfloat16 if dt_s == "bf16" else torch.float32
        nb = B * ntab; nr = ntab * rpt
        ro = _load_tensor(cdir / "ref_out.bin", (nb, D), dt)
        ao = _load_tensor(cdir / "alien_out.bin", (nb, D), dt)
        rl, ma = _rel_l2_max(ao, ro)
        if rl > (0.01 if dt == torch.bfloat16 else 1e-4):
            raise AssertionError(f"PARITY FAIL EMB {cell} out: rel_l2={rl:.6f}")
        max_rl = rl; max_ma = ma
        if is_train:
            rdw = _load_tensor(cdir / "ref_dw.bin", (nr, D), torch.float32)
            adw = _load_tensor(cdir / "alien_dw.bin", (nr, D), torch.float32)
            rlk, mak = _rel_l2_max(adw, rdw)
            if rlk > (0.01 if dt == torch.bfloat16 else 1e-4):
                raise AssertionError(f"PARITY FAIL EMB {cell} dw: rel_l2={rlk:.6f}")
            max_rl = max(max_rl, rlk); max_ma = max(max_ma, mak)
        parity[cell] = {"rel_l2": max_rl, "max_abs": max_ma}

    return parity


def build_combined_doc(
    pr1_pt: Dict[str, Any],
    pr1_aln: Dict[str, Any],
    recsys_pt: Dict[str, Any],
    recsys_aln: Dict[str, Any],
    recsys_parity: Dict[str, Dict[str, float]],
    pr1_parity: Dict[str, Dict[str, float]],
    manifest: Dict[str, Any],
    runner_sha: str,
    cuda_libs_pt: Optional[Dict[str, str]] = None,
    cuda_libs_aln_passes: Optional[Dict[str, Dict[str, str]]] = None,
    device_identity: Optional[Dict[str, str]] = None,
    binary_sha256: Optional[Dict[str, str]] = None,
    clock_samples: Optional[List[Dict[str, Any]]] = None,
    active_handles_end: Optional[int] = None,
) -> Dict[str, Any]:
    props = torch.cuda.get_device_properties(0)
    pt_ver, pt_note, bench_status, wheel_info = _clean_pt_version()

    suites: Dict[str, List[Dict[str, Any]]] = {
        "pr1_ops": [],
        "recsys_hstu": [],
        "recsys_fused_ln": [],
        "recsys_adamw_fused": [],
        "recsys_sparse_emb": [],
    }

    # PR1 Ops rows: symmetric fail-closed validation on BOTH Alien and PyTorch before indexing or scoring!
    pt_pr1_ids = [c["id"] for c in pr1_pt["cells"]]
    aln_pr1_ids = [c["id"] for c in pr1_aln["cells"]]
    if (len(pt_pr1_ids) != 24 or len(set(pt_pr1_ids)) != 24 or set(pt_pr1_ids) != set(CANONICAL_PR1_IDS)
            or len(aln_pr1_ids) != 24 or len(set(aln_pr1_ids)) != 24 or set(aln_pr1_ids) != set(CANONICAL_PR1_IDS)):
        raise AssertionError(f"PR1 canonical cell set mismatch: aln={len(aln_pr1_ids)} pt={len(pt_pr1_ids)}")
    pt_pr1_map = {c["id"]: c for c in pr1_pt["cells"]}
    pr1_trials = int(pr1_aln["trials"])
    if pr1_trials < 1 or int(pr1_pt["trials"]) != pr1_trials:
        raise AssertionError(f"PR1 declared trial count mismatch: aln={pr1_trials} pt={pr1_pt['trials']}")
    for c in pr1_aln["cells"]:
        cid = c["id"]
        if cid not in pr1_parity:
            raise AssertionError(f"Missing live parity entry for PR1 cell: {cid}")
        pt_c = pt_pr1_map[cid]
        if c["dtype"] != pt_c["dtype"] or c["dtype"] not in ("bf16", "f16", "f32"):
            raise AssertionError(f"PR1 dtype mismatch for {cid}: aln={c['dtype']} pt={pt_c['dtype']}")
        aln_ts = [float(x) * 1000.0 for x in c["trials_ms"]]
        pt_ts = [float(x) * 1000.0 for x in pt_c["trials_ms"]]
        if (len(aln_ts) != pr1_trials or len(pt_ts) != pr1_trials
                or not all(math.isfinite(x) and x > 0.0 for x in aln_ts)
                or not all(math.isfinite(x) and x > 0.0 for x in pt_ts)):
            raise AssertionError(f"Invalid PR1 timing samples for {cid}: aln={aln_ts} pt={pt_ts}")
        sp, lo, hi = _within_run_trial_band(pt_ts, aln_ts)
        aln_pmeds = [float(x) * 1000.0 for x in c["pass_medians_ms"]] if "pass_medians_ms" in c else None
        pt_pmeds = [float(x) * 1000.0 for x in pt_c["pass_medians_ms"]] if "pass_medians_ms" in pt_c else None
        st, pass_lo, pass_hi = _classify(lo, hi, aln_pmeds, pt_pmeds)
        par = pr1_parity[cid]
        if not (math.isfinite(par["rel_l2"]) and math.isfinite(par["max_abs"])):
            raise AssertionError(f"Non-finite PR1 parity for {cid}: {par}")
        pr1_row: Dict[str, Any] = {
            "cell": cid,
            "op": c["op"],
            "dtype": c["dtype"],
            "kernel_backend": c["kernel_backend"],
            "pt_execution_mode": pt_c.get("mode", "eager_cgraph"),
            "trials": pr1_trials,
            "reps": int(pr1_aln["reps"]),
            "cg_k": int(pr1_aln["cg_k"]),
            "alien_us": round(float(np.median(aln_ts)), 3),
            "alien_p95_us": round(float(np.percentile(aln_ts, 95)), 3),
            "pt_us": round(float(np.median(pt_ts)), 3),
            "pt_p95_us": round(float(np.percentile(pt_ts, 95)), 3),
            "speedup": round(sp, 3),
            "within_run_trial_band_lo": round(lo, 3),
            "within_run_trial_band_hi": round(hi, 3),
            "status": st,
            "rel_l2": round(par["rel_l2"], 6),
            "max_abs": round(par["max_abs"], 6),
            "alien_trials_us": [round(x, 3) for x in aln_ts],
            "pt_trials_us": [round(x, 3) for x in pt_ts],
        }
        if pass_lo is not None and pass_hi is not None:
            pr1_row["pass_speedup_lo"] = round(pass_lo, 3)
            pr1_row["pass_speedup_hi"] = round(pass_hi, 3)
        if "eager_ms" in pt_c:
            pr1_row["pt_eager_us"] = round(float(pt_c["eager_ms"]) * 1000.0, 3)
        if "compiled_ms" in pt_c and pt_c["compiled_ms"] is not None:
            pr1_row["pt_compiled_us"] = round(float(pt_c["compiled_ms"]) * 1000.0, 3)
        if pt_c.get("compile_error"):
            pr1_row["pt_compile_error"] = str(pt_c["compile_error"])
        if "pass_medians_ms" in c:
            pr1_row["alien_pass_medians_us"] = [round(float(x) * 1000.0, 3) for x in c["pass_medians_ms"]]
        if "pass_medians_ms" in pt_c:
            pr1_row["pt_pass_medians_us"] = [round(float(x) * 1000.0, 3) for x in pt_c["pass_medians_ms"]]
        suites["pr1_ops"].append(pr1_row)

    # RecSys rows: symmetric fail-closed validation on BOTH Alien and PyTorch before indexing or scoring!
    expected_suite_of: Dict[str, str] = {}
    for c in HSTU_CELLS:
        expected_suite_of[c[0]] = "recsys_hstu"
    for c in FLN_CELLS:
        expected_suite_of[c[0]] = "recsys_fused_ln"
    for c in ADAMW_CELLS:
        expected_suite_of[c[0]] = "recsys_adamw_fused"
    for c in EMB_CELLS:
        expected_suite_of[c[0]] = "recsys_sparse_emb"
    wgmma_cells = {c[0] for c in HSTU_CELLS if (not c[1]) and (not c[6]) and c[7] == "none" and c[5] == 64}
    got_recsys = [r["cell"] for r in recsys_aln["rows"]]
    pt_recsys_ids = list(recsys_pt.keys())
    if (len(got_recsys) != 30 or len(set(got_recsys)) != 30 or set(got_recsys) != set(expected_suite_of.keys())
            or len(pt_recsys_ids) != 30 or set(pt_recsys_ids) != set(expected_suite_of.keys())):
        raise AssertionError(f"RecSys canonical cell set mismatch: aln={len(got_recsys)} pt={len(pt_recsys_ids)} expected=30")
    for r in recsys_aln["rows"]:
        cid = r["cell"]
        sk = r["suite"]
        if expected_suite_of[cid] != sk:
            raise AssertionError(f"Misfiled RecSys row {cid}: got suite={sk} expected={expected_suite_of[cid]}")
        if cid not in recsys_parity:
            raise AssertionError(f"Missing live parity entry for RecSys cell: {cid}")
        pt_r = recsys_pt[cid]
        aln_ts = [float(x) for x in r["trials_us"]]
        pt_ts = [float(x) for x in pt_r["pt_trials_us"]]
        rec_trials = int(r["trials"])
        if (rec_trials < 1 or len(aln_ts) != rec_trials or len(pt_ts) != rec_trials
                or not all(math.isfinite(x) and x > 0.0 for x in aln_ts)
                or not all(math.isfinite(x) and x > 0.0 for x in pt_ts)):
            raise AssertionError(f"Invalid RecSys timing samples for {cid}: aln={aln_ts} pt={pt_ts}")
        sp, lo, hi = _within_run_trial_band(pt_ts, aln_ts)
        aln_pmeds = [float(x) for x in r["pass_medians_us"]] if "pass_medians_us" in r else None
        pt_pmeds = [float(x) for x in pt_r["pt_pass_medians_us"]] if "pt_pass_medians_us" in pt_r else None
        st, pass_lo, pass_hi = _classify(lo, hi, aln_pmeds, pt_pmeds)
        par = recsys_parity[cid]
        if not (math.isfinite(par["rel_l2"]) and math.isfinite(par["max_abs"])):
            raise AssertionError(f"Non-finite RecSys parity for {cid}: {par}")
        row_out: Dict[str, Any] = {
            "cell": cid,
            "arch": r["arch"],
            "kernel_backend": r["kernel_backend"],
            "pt_execution_mode": "eager_cgraph",
            "trials": rec_trials,
            "reps": int(r["reps"]),
            "alien_us": round(float(np.median(aln_ts)), 3),
            "alien_p95_us": round(float(np.percentile(aln_ts, 95)), 3),
            "pt_us": round(float(np.median(pt_ts)), 3),
            "pt_p95_us": round(float(np.percentile(pt_ts, 95)), 3),
            "speedup": round(sp, 3),
            "within_run_trial_band_lo": round(lo, 3),
            "within_run_trial_band_hi": round(hi, 3),
            "status": st,
            "rel_l2": round(par["rel_l2"], 6),
            "max_abs": round(par["max_abs"], 6),
            "alien_trials_us": [round(x, 3) for x in aln_ts],
            "pt_trials_us": [round(x, 3) for x in pt_ts],
        }
        if pass_lo is not None and pass_hi is not None:
            row_out["pass_speedup_lo"] = round(pass_lo, 3)
            row_out["pass_speedup_hi"] = round(pass_hi, 3)
        if props.major >= 9 and cid in wgmma_cells:
            wgmma_us = float(r["sm90a_wgmma_us"]) if "sm90a_wgmma_us" in r else float("nan")
            if not (math.isfinite(wgmma_us) and wgmma_us > 0.0 and "wgmma_rel_l2" in par and math.isfinite(par["wgmma_rel_l2"])):
                raise AssertionError(f"Invalid or missing Hopper sm90a_wgmma timing or parity for {cid}: us={wgmma_us!r}")
            row_out["sm90a_wgmma_us"] = round(wgmma_us, 3)
            row_out["sm90a_wgmma_rel_l2"] = round(float(par["wgmma_rel_l2"]), 6)
        elif "sm90a_wgmma_us" in r:
            wgmma_us = float(r["sm90a_wgmma_us"])
            if not math.isfinite(wgmma_us) or wgmma_us < 0.0:
                raise AssertionError(f"Non-finite or negative sm90a_wgmma_us for {cid}: {wgmma_us!r}")
            if wgmma_us > 0.0:
                if "wgmma_rel_l2" not in par or not math.isfinite(par["wgmma_rel_l2"]):
                    raise AssertionError(f"Missing wgmma_rel_l2 for {cid}")
                row_out["sm90a_wgmma_us"] = round(wgmma_us, 3)
                row_out["sm90a_wgmma_rel_l2"] = round(float(par["wgmma_rel_l2"]), 6)
        if "pass_medians_us" in r:
            row_out["alien_pass_medians_us"] = [round(float(x), 3) for x in r["pass_medians_us"]]
        if "pt_pass_medians_us" in pt_r:
            row_out["pt_pass_medians_us"] = [round(float(x), 3) for x in pt_r["pt_pass_medians_us"]]
        if "alien_gbps" in r:
            row_out["alien_gbps"] = round(float(r["alien_gbps"]), 2)
        suites[sk].append(row_out)

    all_rows = [row for rows in suites.values() for row in rows]
    wins = sum(1 for r in all_rows if r["status"] == "WIN")
    ties = sum(1 for r in all_rows if r["status"] == "TIE")
    wips = sum(1 for r in all_rows if r["status"] == "ACTIVE_WIP")

    doc: Dict[str, Any] = {
        "schema": "alien_ml_p1b_pure_aln_v1",
        "date_utc": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "benchmark_status": bench_status,
        "gpu": props.name,
        "compute_capability": f"sm_{props.major}{props.minor}",
        "sm_count": int(props.multi_processor_count),
        "total_memory_gib": round(props.total_memory / (1024.0 ** 3), 2),
        "pci_bus_id": _pci_bus_id(0),
        "pytorch": pt_ver,
        "pytorch_build_note": pt_note,
        "cuda": str(torch.version.cuda),
        "provenance": {
            "implementation": "0 non-.aln LOC growth under ext/ml/; custom kernels in Pure-Alien "
            "(.aln -> PTX), non-eligible PR1 GEMM/Conv paths via lib/ml/cuda_ops_mods/cuda_cublaslt.aln "
            "(tagged per row in kernel_backend)",
            "source_count": manifest["source_count"], "closure_count": manifest["closure_count"],
            "source_manifest_sha256": manifest["source_manifest_sha256"],
            "closure_manifest_sha256": manifest["closure_manifest_sha256"],
            "runner_sha256": runner_sha,
            "files": manifest["files"],
            "closure_files": manifest["closure_files"],
        },
        "summary": {
            "total_cells": len(all_rows),
            "wins": wins,
            "ties": ties,
            "active_wip": wips,
            "win_rate": f"{wins}/{len(all_rows)} ({100.0 * wins / len(all_rows):.1f}%)",
        },
        "suites": suites,
    }
    if wheel_info is not None:
        doc["torch_wheel"] = wheel_info
    if device_identity is not None:
        doc["provenance"]["device_identity"] = device_identity
    if binary_sha256 is not None:
        doc["provenance"]["binary_sha256"] = binary_sha256
    if cuda_libs_pt is not None:
        doc["provenance"]["cuda_libs_pytorch"] = cuda_libs_pt
    if cuda_libs_aln_passes is not None:
        doc["provenance"]["cuda_libs_alien_passes"] = cuda_libs_aln_passes
    if active_handles_end is not None:
        doc["active_handles_end"] = int(active_handles_end)
    if clock_samples is not None:
        tf32_mm = bool(torch.backends.cuda.matmul.allow_tf32)
        tf32_dn = bool(torch.backends.cudnn.allow_tf32)
        if tf32_mm or tf32_dn:
            raise AssertionError(
                f"TF32 readback is not disabled (cuda_matmul_allow_tf32={tf32_mm}, cudnn_allow_tf32={tf32_dn}); refusing to certify"
            )
        doc["protocol"] = {
            "interleaving": "A-B-B-A (PT1 -> ALN1 -> ALN2 -> PT2, 5 trials/pass = 10 trials/side, per-pass SM clock stabilization)",
            "verdict_rule": (
                "WIN iff pass_speedup_lo (min(pt_pass)/max(aln_pass)) > 1.0 AND within_run_trial_band_lo > 1.0; "
                "ACTIVE_WIP iff pass_speedup_hi (max(pt_pass)/min(aln_pass)) < 1.0 AND within_run_trial_band_hi < 1.0; else TIE. "
                "Note: within_run_trial_band_{lo,hi} is a descriptive within-run trial dispersion band, NOT an independent-pass 95% CI."
            ),
            "pr1_pytorch_arms": "single faster pure arm of eager_cgraph vs torch.compile(mode='max-autotune-no-cudagraphs')+cgraph (never pooled across arms; compile errors fail closed) with cudnn.benchmark=True",
            "recsys_pytorch_arms": "handwritten eager_cgraph comparators (HSTU casts BF16 inputs to FP32 and materializes [B,H,L,L] attention eagerly with TF32 off; FusedLN runs eager FP32 normalization without torch.compile; AdamW runs fused capturable AdamW; SparseEmb runs single-call packed F.embedding_bag)",
            "tf32_enabled": bool(tf32_mm or tf32_dn),
            "tf32_readback": {"cuda_matmul_allow_tf32": tf32_mm, "cudnn_allow_tf32": tf32_dn},
            "active_telemetry": clock_samples,
        }
    return doc


def _shim_env(rt_bin: str, shim_dir: pathlib.Path, gpu_uuid: str) -> Tuple[Dict[str, str], Dict[str, str]]:
    """Build a scrubbed environment pinning Alien to the EXACT physical GPU and CUDA/cuBLAS/cuBLASLt libraries loaded by PyTorch."""
    shim_dir.mkdir(parents=True, exist_ok=True)
    _a = torch.randn(32, 32, device="cuda", dtype=torch.bfloat16)
    _ = _a @ _a
    del _a
    torch.cuda.synchronize()
    live_ps, del_ps = _parse_proc_maps_cuda_paths(pathlib.Path("/proc/self/maps").read_text())
    if del_ps:
        raise AssertionError(f"PyTorch process has deleted CUDA library mappings: {del_ps}")
    cuda_libs: Dict[str, str] = {}
    for tok in live_ps:
        p = pathlib.Path(tok)
        if p.is_file():
            dst = shim_dir / p.name
            if not dst.exists():
                os.symlink(str(p), str(dst))
            base = p.name.split(".so")[0] + ".so"
            aliases = (
                (base, base + ".1")
                if ("libcuda.so" in base or "ptxjit" in base)
                else (base, base + ".12", base + ".13")
            )
            for alias in aliases:
                adst = shim_dir / alias
                if not adst.exists():
                    try:
                        os.symlink(str(p), str(adst))
                    except OSError:
                        pass
            if p.name not in cuda_libs:
                cuda_libs[p.name] = hashlib.sha256(p.read_bytes()).hexdigest()
    env = {
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
        "HOME": os.environ.get("HOME", "/tmp"),
        "TMPDIR": os.environ.get("TMPDIR", "/tmp"),
        "CUDA_DEVICE_ORDER": "PCI_BUS_ID",
        "CUDA_VISIBLE_DEVICES": gpu_uuid,
        "LD_LIBRARY_PATH": str(shim_dir),
        "ALIEN_ML_RT_BIN": rt_bin,
        "ALIEN_ML_PLAN_CG_PATCH": "1",
        "ALIEN_ML_LT_TUNE_MIN_HITS": "1",
    }
    return env, cuda_libs


CANONICAL_SOURCE_FILES = frozenset(CANONICAL_PURE_ALN_SRCS)

CANONICAL_CLOSURE_FILES = frozenset(CANONICAL_SOURCE_FILES | {
    "bench/ml/a100/bench_a100_pr1_ops.aln",
    "bench/ml/a100/bench_a100_pr1_ops.py",
    "bench/ml/recsys_p1b/bench_p1b_pure_aln_pt.py",
    "bench/ml/recsys_p1b/bench_p1b_recsys_pure_aln.aln",
    "bench/ml/recsys_p1b/test_p1b_pure_aln_cert.aln",
    "tests/ml/m42_pr1_cuda_ops_test.aln",
    "tests/ml/m45_wip_sweeper_pure_aln_test.aln",
})


def _verify_manifest(
    manifest: Dict[str, Any],
    runner_sha: str,
    pr1_py: Optional[pathlib.Path] = None,
    repo_root: Optional[pathlib.Path] = None,
) -> Optional[bytes]:
    """Validate manifest canonical sets, runner + PR1 comparator hashes, recomputed digests, and disk files when in-tree.
    When pr1_py is provided, reads its bytes once, verifies SHA-256, and returns those exact bytes to avoid TOCTOU/.pyc cache bypass."""
    if manifest.get("runner_sha256") != runner_sha:
        raise AssertionError(f"Manifest runner_sha256 mismatch: manifest={manifest.get('runner_sha256')} live={runner_sha}")
    files = manifest.get("files")
    cfiles = manifest.get("closure_files")
    if not isinstance(files, dict) or not isinstance(cfiles, dict):
        raise AssertionError("Manifest missing files / closure_files maps")
    if set(files.keys()) != CANONICAL_SOURCE_FILES:
        raise AssertionError(f"Manifest files set mismatch: got={len(files)} expected={len(CANONICAL_SOURCE_FILES)}")
    if set(cfiles.keys()) != CANONICAL_CLOSURE_FILES:
        raise AssertionError(f"Manifest closure_files set mismatch: got={len(cfiles)} expected={len(CANONICAL_CLOSURE_FILES)}")
    if manifest.get("source_count") != len(files) or manifest.get("closure_count") != len(cfiles):
        raise AssertionError("Manifest source_count / closure_count mismatch")
    if cfiles.get("bench/ml/recsys_p1b/bench_p1b_pure_aln_pt.py") != runner_sha:
        raise AssertionError("Manifest closure_files runner hash does not match live runner SHA-256")
    for k, v in files.items():
        if cfiles.get(k) != v:
            raise AssertionError(f"Manifest source file {k} missing or mismatched in closure_files")
    pr1_bytes: Optional[bytes] = None
    if pr1_py is not None:
        if not pr1_py.is_file():
            raise AssertionError(f"PR1 comparator missing: {pr1_py}")
        pr1_bytes = pr1_py.read_bytes()
        got_pr1 = hashlib.sha256(pr1_bytes).hexdigest()
        if got_pr1 != cfiles["bench/ml/a100/bench_a100_pr1_ops.py"]:
            raise AssertionError(f"PR1 comparator SHA mismatch: live={got_pr1} manifest={cfiles['bench/ml/a100/bench_a100_pr1_ops.py']}")
    hs = hashlib.sha256()
    for rel in sorted(files.keys()):
        hs.update(f"{rel}:{files[rel]}\n".encode())
    if hs.hexdigest() != manifest.get("source_manifest_sha256"):
        raise AssertionError(
            f"Manifest source_manifest_sha256 mismatch: expected={hs.hexdigest()} got={manifest.get('source_manifest_sha256')}"
        )
    hc = hashlib.sha256()
    for rel in sorted(cfiles.keys()):
        hc.update(f"{rel}:{cfiles[rel]}\n".encode())
    if hc.hexdigest() != manifest.get("closure_manifest_sha256"):
        raise AssertionError(
            f"Manifest closure_manifest_sha256 mismatch: expected={hc.hexdigest()} got={manifest.get('closure_manifest_sha256')}"
        )
    in_checkout = (
        repo_root is not None
        and ((repo_root / ".git").exists() or ((repo_root / "lib").is_dir() and (repo_root / "bench").is_dir()))
    )
    if in_checkout:
        for rel, exp in cfiles.items():
            p = _check_repo_path(repo_root, rel)
            if not p.is_file():
                raise AssertionError(f"Manifest closure file missing on disk: {p}")
            got = hashlib.sha256(p.read_bytes()).hexdigest()
            if got != exp:
                raise AssertionError(f"Live disk hash mismatch for {rel}: got={got} manifest={exp}")
    return pr1_bytes


def _merge_pr1_pt_pure_arm(p1: Dict[str, Any], p2: Dict[str, Any], require_compiled: bool = True) -> Dict[str, Any]:
    """Merge two PR1 PyTorch passes WITHOUT ever mixing eager and compiled trials in one cell.
    When require_compiled=True, fails closed on any compile_error or missing compiled arm."""
    m2 = {c["id"]: c for c in p2["cells"]}
    merged = []
    for c1 in p1["cells"]:
        c2 = m2[c1["id"]]
        ce = c1.get("compile_error") or c2.get("compile_error")
        has_comp = ("compiled_trials_ms" in c1) and ("compiled_trials_ms" in c2)
        if require_compiled and (ce or not has_comp):
            raise AssertionError(
                f"PR1 compiled arm missing or failed for {c1['id']}: compile_error={ce!r} has_comp={has_comp}"
            )
        e1 = [float(x) for x in c1["eager_trials_ms"]]
        e2 = [float(x) for x in c2["eager_trials_ms"]]
        e_ts = e1 + e2
        e_med = float(np.median(e_ts))
        c_med: Optional[float] = None
        c_ts: Optional[List[float]] = None
        if has_comp:
            ct1 = [float(x) for x in c1["compiled_trials_ms"]]
            ct2 = [float(x) for x in c2["compiled_trials_ms"]]
            c_ts = ct1 + ct2
            c_med = float(np.median(c_ts))
        if c_ts is not None and c_med is not None and c_med < e_med:
            mode = "compile_max_autotune_cgraph"
            best_ts = c_ts
            best_med = c_med
            pass_meds = [float(np.median(c1["compiled_trials_ms"])), float(np.median(c2["compiled_trials_ms"]))]
        else:
            mode = "eager_cgraph"
            best_ts = e_ts
            best_med = e_med
            pass_meds = [float(np.median(e1)), float(np.median(e2))]
        row: Dict[str, Any] = {
            **c1,
            "trials_ms": best_ts,
            "ms_median": best_med,
            "mode": mode,
            "eager_ms": e_med,
            "compiled_ms": c_med,
            "pass_medians_ms": pass_meds,
        }
        if ce:
            row["compile_error"] = ce
        merged.append(row)
    return {**p1, "trials": int(p1["trials"]) + int(p2["trials"]), "cells": merged}


def _stabilize_gpu_clocks(iters: int = 180) -> None:
    w = torch.randn(4096, 4096, device="cuda", dtype=torch.bfloat16)
    for _ in range(iters):
        _ = w @ w
    del w
    torch.cuda.synchronize()


def _run_self_tests() -> None:
    """Fast fail-closed self-test suite for pinned RECORD integrity, pure-arm merge, and per-pass library matching."""
    import base64
    import tempfile
    import types

    # 1. Live provenance fail-closed checks
    orig_v = torch.__version__
    try:
        v, _, st, w = _clean_pt_version()
        if orig_v in PINNED_OFFICIAL_TORCH_WHEELS:
            assert st == "certified_official_pytorch_cu128" and w is not None and w["record_files_verified"] >= 1000
        torch.__version__ = "9.9.9+cu128"
        _, _, st_fake, w_fake = _clean_pt_version()
        assert st_fake == "provisional_offline_host_pytorch" and w_fake is None
        torch.__version__ = orig_v
        if orig_v in PINNED_OFFICIAL_TORCH_WHEELS:
            orig_h = PINNED_OFFICIAL_TORCH_WHEELS[orig_v]["metadata_sha256"]
            PINNED_OFFICIAL_TORCH_WHEELS[orig_v]["metadata_sha256"] = "0" * 64
            try:
                _, _, st_bad, w_bad = _clean_pt_version()
                assert st_bad == "provisional_offline_host_pytorch" and w_bad is None
            finally:
                PINNED_OFFICIAL_TORCH_WHEELS[orig_v]["metadata_sha256"] = orig_h
    finally:
        torch.__version__ = orig_v

    # 2. Synthetic RECORD + bytecode integrity negative controls (edited file, regenerated RECORD, blank hash, unlisted file, tampered .pyc, orphan .pyc)
    import importlib.util
    import marshal
    with tempfile.TemporaryDirectory() as td_s:
        sp = pathlib.Path(td_s)
        td = sp / "torch"
        dp = sp / "torch-2.11.0+cu128.dist-info"
        td.mkdir(); dp.mkdir()
        (td / "__pycache__").mkdir()
        rows = []
        init_src = b"def f():\n    try:\n        return 1 // 0\n    except ZeroDivisionError:\n        return 42\n"
        for idx in range(1005):
            fn = "__init__.py" if idx == 0 else f"m_{idx}.py"
            fp = td / fn
            raw = init_src if idx == 0 else f"x = {idx}\n".encode()
            fp.write_bytes(raw)
            b64 = base64.urlsafe_b64encode(hashlib.sha256(raw).digest()).rstrip(b"=").decode("ascii")
            rows.append(f"torch/{fn},sha256={b64},{len(raw)}\n")
        rows.sort()
        pin_sha = hashlib.sha256("".join(rows).encode("utf-8")).hexdigest()
        (dp / "RECORD").write_text("".join(rows), encoding="utf-8")
        init_pyc = td / "__pycache__" / "__init__.cpython-314.pyc"
        valid_co = compile(init_src, str(td / "__init__.py"), "exec", dont_inherit=True)
        valid_pyc = importlib.util.MAGIC_NUMBER + b"\x00" * 12 + marshal.dumps(valid_co)
        init_pyc.write_bytes(valid_pyc)
        fake_dist = types.SimpleNamespace(_path=dp)
        ok, cnt, pyc_cnt, got_sha = _verify_torch_installed_files(fake_dist, expected_record_sha256=pin_sha, torch_file_override=td / "__init__.py")
        assert ok and cnt == 1005 and pyc_cnt == 1 and got_sha == pin_sha

        # 2a. Edited file rejected
        (td / "__init__.py").write_bytes(b"x = 999\n")
        ok_ed, _, _, _ = _verify_torch_installed_files(fake_dist, expected_record_sha256=pin_sha, torch_file_override=td / "__init__.py")
        assert not ok_ed

        # 2b. Edited file + regenerated RECORD still rejected because pin_sha mismatches
        raw_ed = b"x = 999\n"
        b64_ed = base64.urlsafe_b64encode(hashlib.sha256(raw_ed).digest()).rstrip(b"=").decode("ascii")
        rows_ed = [r if not r.startswith("torch/__init__.py,") else f"torch/__init__.py,sha256={b64_ed},{len(raw_ed)}\n" for r in rows]
        (dp / "RECORD").write_text("".join(rows_ed), encoding="utf-8")
        ok_regen, _, _, _ = _verify_torch_installed_files(fake_dist, expected_record_sha256=pin_sha, torch_file_override=td / "__init__.py")
        assert not ok_regen

        # 2c. Blank hash row rejected
        rows_blk = [r if not r.startswith("torch/__init__.py,") else "torch/__init__.py,,\n" for r in rows]
        (dp / "RECORD").write_text("".join(rows_blk), encoding="utf-8")
        ok_blk, _, _, _ = _verify_torch_installed_files(fake_dist, expected_record_sha256=pin_sha, torch_file_override=td / "__init__.py")
        assert not ok_blk

        # Restore pristine, then test 2d tampered .pyc bytecode AND tampered co_exceptiontable, 2e unlisted file, 2f orphan .pyc
        (td / "__init__.py").write_bytes(init_src)
        (dp / "RECORD").write_text("".join(rows), encoding="utf-8")
        tampered_pyc = importlib.util.MAGIC_NUMBER + b"\x00" * 12 + marshal.dumps(compile(b"x = 9\n", str(td / "__init__.py"), "exec", dont_inherit=True))
        init_pyc.write_bytes(tampered_pyc)
        ok_pyc, _, _, _ = _verify_torch_installed_files(fake_dist, expected_record_sha256=pin_sha, torch_file_override=td / "__init__.py")
        assert not ok_pyc, "Expected tampered .pyc bytecode to be rejected"
        # Tamper ONLY co_exceptiontable of nested function f() (same bytecode, same consts, broken try/except!)
        if hasattr(valid_co, "replace"):
            new_consts = tuple(
                c.replace(co_exceptiontable=b"") if (isinstance(c, types.CodeType) and getattr(c, "co_exceptiontable", b"")) else c
                for c in valid_co.co_consts
            )
            tampered_exc_co = valid_co.replace(co_consts=new_consts)
            init_pyc.write_bytes(importlib.util.MAGIC_NUMBER + b"\x00" * 12 + marshal.dumps(tampered_exc_co))
            ok_exc, _, _, _ = _verify_torch_installed_files(fake_dist, expected_record_sha256=pin_sha, torch_file_override=td / "__init__.py")
            assert not ok_exc, "Expected tampered .pyc co_exceptiontable to be rejected"
        init_pyc.write_bytes(valid_pyc)

        (td / "extra_unlisted.py").write_bytes(b"evil = 1\n")
        ok_un, _, _, _ = _verify_torch_installed_files(fake_dist, expected_record_sha256=pin_sha, torch_file_override=td / "__init__.py")
        assert not ok_un
        (td / "extra_unlisted.py").unlink()
        (td / "__pycache__" / "ghost.cpython-314.pyc").write_bytes(valid_pyc)
        ok_orp, _, _, _ = _verify_torch_installed_files(fake_dist, expected_record_sha256=pin_sha, torch_file_override=td / "__init__.py")
        assert not ok_orp
        (td / "__pycache__" / "ghost.cpython-314.pyc").unlink()

        # 2f-bis. Symlinked __pycache__ holding tampered bytecode MUST fail closed (never skipped by walk!)
        import shutil
        ext_cache = sp / "ext_pycache"
        ext_cache.mkdir()
        (ext_cache / "__init__.cpython-314.pyc").write_bytes(tampered_pyc)
        shutil.rmtree(td / "__pycache__")
        os.symlink(str(ext_cache), str(td / "__pycache__"))
        ok_sym, _, _, _ = _verify_torch_installed_files(fake_dist, expected_record_sha256=pin_sha, torch_file_override=td / "__init__.py")
        assert not ok_sym, "Expected symlinked __pycache__ directory to be rejected"
        (td / "__pycache__").unlink()
        (td / "__pycache__").mkdir()
        (td / "__pycache__" / "__init__.cpython-314.pyc").write_bytes(valid_pyc)

        # 2f-ter. Execute-only (0111) __pycache__ MUST fail closed via os.walk onerror (never silently skipped!)
        os.chmod(td / "__pycache__", 0o111)
        try:
            ok_xonly, _, _, _ = _verify_torch_installed_files(fake_dist, expected_record_sha256=pin_sha, torch_file_override=td / "__init__.py")
            assert not ok_xonly, "Expected execute-only (0111) __pycache__ directory to be rejected"
        finally:
            os.chmod(td / "__pycache__", 0o755)

        # 2g. Fresh per-pass hashing never returns stale digests AND fails closed on deleted/missing mappings
        dyn_so = sp / "libcuda.so.580.126.09"
        dyn_so.write_bytes(b"pass1_bytes")
        h1 = _hash_observed_paths("p1", [str(dyn_so)])
        dyn_so.write_bytes(b"pass2_mutated_bytes")
        h2 = _hash_observed_paths("p2", [str(dyn_so)])
        assert h1["libcuda.so.580.126.09"] != h2["libcuda.so.580.126.09"]
        live_m, del_m = _parse_proc_maps_cuda_paths(
            "7f00-7f01 r-xp 0000 00:00 1 /usr/lib64/libnvJitLink.so.12\n"
            "7f02-7f03 r-xp 0000 00:00 2 /tmp/libnccl.so.2 (deleted)\n"
            "7f04-7f05 r-xp 0000 00:00 3 /tmp/libcusparseLt.so.0 (deleted)\n"
            "7f06-7f07 r-xp 0000 00:00 4 /tmp/libcufile.so.0 (deleted)\n"
        )
        assert live_m == ["/usr/lib64/libnvJitLink.so.12"] and len(del_m) == 3
        for bad_args in (([str(dyn_so)], del_m), ([str(sp / "missing_libcuda.so.1")], None)):
            failed_del = False
            try:
                _hash_observed_paths("p_bad", bad_args[0], bad_args[1])
            except AssertionError:
                failed_del = True
            assert failed_del, f"Expected fail-closed on {bad_args}"

    # 3. Pure-arm PR1 merge never pools eager + compiled trials, fails closed on compile error, and pass-level classification downgrades drifting/missing-pass cells
    p1 = {"trials": 2, "cells": [{"id": "c0", "op": "sdpa", "dtype": "bf16", "mode": "eager_cgraph",
                                   "trials_ms": [0.10, 0.11], "eager_trials_ms": [0.10, 0.11],
                                   "compiled_trials_ms": [0.12, 0.13]}]}
    p2 = {"trials": 2, "cells": [{"id": "c0", "op": "sdpa", "dtype": "bf16", "mode": "compile_max_autotune_cgraph",
                                   "trials_ms": [0.08, 0.09], "eager_trials_ms": [0.11, 0.12],
                                   "compiled_trials_ms": [0.08, 0.09]}]}
    m = _merge_pr1_pt_pure_arm(p1, p2)["cells"][0]
    assert m["mode"] == "compile_max_autotune_cgraph" and m["trials_ms"] == [0.12, 0.13, 0.08, 0.09]
    p2_err = {"trials": 2, "cells": [{"id": "c0", "op": "sdpa", "dtype": "bf16", "mode": "eager_cgraph",
                                       "trials_ms": [0.11, 0.12], "eager_trials_ms": [0.11, 0.12],
                                       "compile_error": "boom"}]}
    failed_ce = False
    try:
        _merge_pr1_pt_pure_arm(p1, p2_err, require_compiled=True)
    except AssertionError:
        failed_ce = True
    assert failed_ce, "Expected fail-closed on compile_error"
    st_drift, p_lo, p_hi = _classify(1.001, 1.063, [1943.0, 2049.8], [2044.5, 2066.0])
    assert st_drift == "TIE" and p_lo is not None and p_lo < 1.0 and p_hi is not None
    st_nopass, p_lo0, p_hi0 = _classify(1.200, 1.300, None, None)
    assert st_nopass == "TIE" and p_lo0 is None and p_hi0 is None
    st_clean, p_lo2, p_hi2 = _classify(1.007, 1.009, [159.9, 160.1], [161.4, 161.1])
    assert st_clean == "WIN" and p_lo2 is not None and p_lo2 > 1.0 and p_hi2 is not None

    # 4. Per-pass family-based CUDA library verification (incl. nccl/cusparseLt/cufile, valid cu128 libcufft.so.11/libcusolver.so.11, and zero false-match on libcurl/libnvme)
    assert _cuda_lib_family("libcurl.so.4") is None and _cuda_lib_family("libnvme.so.1") is None
    for fam_so in ("libnvJitLink.so.12", "libnvrtc.so.12", "libcurand.so.10", "libcusparse.so.12",
                   "libcusparseLt.so.0", "libcufft.so.11", "libcusolver.so.11", "libnccl.so.2", "libcufile.so.0"):
        assert _cuda_lib_family(fam_so) is not None, f"Missing family for {fam_so}"
    pt_ref = {
        "libcuda.so.580.126.09": "ddd",
        "libcublasLt.so.12": "aaa",
        "libcublas.so.12": "bbb",
        "libcudart.so.12": "eee",
        "libcufft.so.11": "fff",
        "libcusolver.so.11": "ggg",
    }
    _verify_matched_cuda_libs(pt_ref, dict(pt_ref), require_cublas=True, label="pr1_ok")
    _verify_matched_cuda_libs(pt_ref, {"libcuda.so.580.126.09": "ddd", "libcufft.so.11": "fff", "libcusolver.so.11": "ggg"}, require_cublas=False, label="rec_ok")
    for req_cb, bad in (
        (True,  {}),
        (True,  {"libcuda.so.580.126.09": "WRONG", "libcublasLt.so.12": "aaa", "libcublas.so.12": "bbb"}),
        (True,  {"libcuda.so.580.126.09": "ddd", "libcublasLt.so.12": "zzz", "libcublas.so.12": "bbb"}),
        (True,  {"libcuda.so.580.126.09": "ddd", "libcublasLt.so.12": "aaa", "libcublas.so.12": "bbb", "libcublasLt.so.13": "ccc"}),
        (True,  {"libcuda.so.580.126.09": "ddd", "libcublas.so.12": "bbb"}),
        (False, {}),
        (False, {"libcuda.so.580.126.09": "WRONG"}),
        (False, {"libcuda.so.580.126.09": "ddd", "libcublasLt.so.13": "ccc"}),
        (False, {"libcuda.so.580.126.09": "ddd", "libcublas.so.12.8.4.1": "WRONG"}),
        (False, {"libcuda.so.580.126.09": "ddd", "libcublasLt.so.12.8.4.1": "WRONG"}),
        (False, {"libcuda.so.580.126.09": "ddd", "libcudart.so.12.8.90": "WRONG"}),
        (False, {"libcuda.so.580.126.09": "ddd", "libcublas.so.11": "bbb"}),
        (False, {"libcuda.so.580.126.09": "ddd", "libcublasLt.so": "WRONG"}),
        (False, {"libcuda.so.580.126.09": "ddd", "libnvidia-ptxjitcompiler.so.580.126.09": "UNMATCHED"}),
        (False, {"libcuda.so.580.126.09": "ddd", "libnvJitLink.so.12": "UNMATCHED"}),
        (False, {"libcuda.so.580.126.09": "ddd", "libnvrtc.so.12": "UNMATCHED"}),
    ):
        failed = False
        try:
            _verify_matched_cuda_libs(pt_ref, bad, require_cublas=req_cb, label="neg")
        except AssertionError:
            failed = True
        assert failed, f"Expected library mismatch failure for req_cb={req_cb} bad={bad}"
    print("P1B_PURE_ALN_SELF_TEST_PASS")


def run_full_suite(bins_dir: pathlib.Path, py_dir: pathlib.Path, out_json: Optional[pathlib.Path] = None) -> Dict[str, Any]:
    import sys
    import tempfile
    import types

    if hasattr(torch.cuda, "set_override_stale_capture_stream"):
        torch.cuda.set_override_stale_capture_stream(True)
    _stabilize_gpu_clocks(180)
    rt_bin = str(bins_dir / "alien-ml-rt")
    manifest = json.loads((bins_dir / "pure_aln_manifest.json").read_text())
    runner_sha = hashlib.sha256(pathlib.Path(__file__).read_bytes()).hexdigest()
    pr1_p = py_dir / "bench_a100_pr1_ops.py"
    cand_root = pathlib.Path(__file__).resolve().parents[3] if len(pathlib.Path(__file__).resolve().parents) >= 4 else None
    pr1_bytes = _verify_manifest(manifest, runner_sha, pr1_py=pr1_p, repo_root=cand_root)
    assert pr1_bytes is not None
    pr1_mod = types.ModuleType("bench_a100_pr1_ops")
    pr1_mod.__file__ = str(pr1_p)
    exec(compile(pr1_bytes, str(pr1_p), "exec"), pr1_mod.__dict__)

    # Persistent side stream for CUDA-Graph capture across PyTorch 2.x releases (unweakened cudnn.benchmark=True)
    cap_stream = torch.cuda.Stream()
    def _safe_time_cg(fn, warmup, reps, trials, cg_k):
        torch.backends.cudnn.benchmark = True
        torch.cuda.synchronize()
        with torch.cuda.stream(cap_stream):
            for _ in range(5):
                y_ref = fn()
            y_ref = y_ref.detach().clone()
            cap_stream.synchronize()
            g = torch.cuda.CUDAGraph()
            with torch.cuda.graph(g, stream=cap_stream):
                for _ in range(cg_k):
                    fn()
            cap_stream.synchronize()
            for _ in range(warmup):
                g.replay()
            cap_stream.synchronize()
            e0 = torch.cuda.Event(enable_timing=True)
            e1 = torch.cuda.Event(enable_timing=True)
            ms_list = []
            denom = float(reps * cg_k)
            for _ in range(trials):
                e0.record(cap_stream)
                for _ in range(reps):
                    g.replay()
                e1.record(cap_stream)
                cap_stream.synchronize()
                ms_list.append(e0.elapsed_time(e1) / denom)
        return pr1_mod.median_linear(ms_list), ms_list, y_ref
    pr1_mod.time_cuda_graph = _safe_time_cg

    def _merge_pr1_aln(a1: Dict[str, Any], a2: Dict[str, Any]) -> Dict[str, Any]:
        m2 = {c["id"]: c for c in a2["cells"]}
        merged = []
        for c1 in a1["cells"]:
            c2 = m2[c1["id"]]
            t1 = [float(x) for x in c1["trials_ms"]]
            t2 = [float(x) for x in c2["trials_ms"]]
            ts = t1 + t2
            merged.append({
                **c1, "trials_ms": ts, "ms_median": float(np.median(ts)),
                "pass_medians_ms": [float(np.median(t1)), float(np.median(t2))],
            })
        return {**a1, "trials": int(a1["trials"]) + int(a2["trials"]), "cells": merged}

    def _merge_rec_pt(p1: Dict[str, Any], p2: Dict[str, Any]) -> Dict[str, Any]:
        out: Dict[str, Any] = {}
        for k, v1 in p1.items():
            t1 = [float(x) for x in v1["pt_trials_us"]]
            t2 = [float(x) for x in p2[k]["pt_trials_us"]]
            ts = t1 + t2
            out[k] = {
                "pt_us": float(np.median(ts)), "pt_p95_us": float(np.percentile(ts, 95)),
                "pt_trials_us": ts, "pt_pass_medians_us": [float(np.median(t1)), float(np.median(t2))],
            }
        return out

    def _merge_rec_aln(a1: Dict[str, Any], a2: Dict[str, Any]) -> Dict[str, Any]:
        m2 = {r["cell"]: r for r in a2["rows"]}
        merged = []
        for r1 in a1["rows"]:
            r2 = m2[r1["cell"]]
            t1 = [float(x) for x in r1["trials_us"]]
            t2 = [float(x) for x in r2["trials_us"]]
            ts = t1 + t2
            merged.append({
                **r1, "trials": int(r1["trials"]) + int(r2["trials"]), "trials_us": ts,
                "pass_medians_us": [float(np.median(t1)), float(np.median(t2))],
            })
        return {**a1, "rows": merged}

    clock_samples: List[Dict[str, Any]] = []
    cuda_libs_aln_passes: Dict[str, Dict[str, str]] = {}
    binary_sha256: Dict[str, str] = {
        nm: hashlib.sha256((bins_dir / nm).read_bytes()).hexdigest()
        for nm in ("alien-ml-rt", "bench_pr1_ops", "bench_p1b_recsys_pure_aln")
    }
    dev_id = _active_gpu_identity(0)
    gpu_uuid = dev_id["gpu_uuid"]
    with tempfile.TemporaryDirectory() as td_s:
        td = pathlib.Path(td_s)
        aenv, cuda_libs_pt = _shim_env(rt_bin, td / "shim_libs", gpu_uuid)

        # 1. PR1 Ops A-B-B-A (PT1 -> ALN1 -> ALN2 -> PT2, 5 trials/pass = 10 trials/side, --compile + cudnn.benchmark=True)
        pr1_data = td / "pr1_data"
        pr1_pt1_p, pr1_pt2_p = td / "pr1_pt1.json", td / "pr1_pt2.json"
        pr1_aln1_p, pr1_aln2_p = td / "pr1_aln1.json", td / "pr1_aln2.json"

        def _run_pr1_pt(out_p: pathlib.Path, write_data: bool) -> None:
            _stabilize_gpu_clocks(150)
            old_argv = sys.argv
            try:
                argv = ["bench_a100_pr1_ops.py", "--mode", "pt", "--compile",
                        "--out-json", str(out_p), "--trials", "5", "--reps", "10", "--cg-k", "10"]
                if write_data:
                    argv += ["--data", str(pr1_data)]
                sys.argv = argv
                pr1_mod.main()
            finally:
                sys.argv = old_argv

        def _run_pr1_aln(phase: str, out_p: pathlib.Path) -> Dict[str, Any]:
            _stabilize_gpu_clocks(150)
            rc, out_s, err_s, cs, pass_libs = _run_subprocess_with_telemetry(
                phase,
                [str(bins_dir / "bench_pr1_ops"), "--rt", rt_bin, "--data", str(pr1_data),
                 "--out", str(out_p), "--warmup", "10", "--reps", "10", "--trials", "5", "--cg-k", "10"],
                env=aenv, gpu_uuid=gpu_uuid,
            )
            if rc != 0:
                raise RuntimeError(f"bench_pr1_ops ({phase}) failed: {out_s}\n{err_s}")
            if "active_handles=0" not in out_s:
                raise AssertionError(f"bench_pr1_ops ({phase}) did not confirm active_handles=0:\n{out_s[-400:]}")
            _verify_matched_cuda_libs(cuda_libs_pt, pass_libs, require_cublas=True, label=phase)
            cuda_libs_aln_passes[phase] = pass_libs
            return cs

        _, cs1 = _run_with_active_telemetry("pr1_pt1", lambda: _run_pr1_pt(pr1_pt1_p, True), gpu_uuid=gpu_uuid); clock_samples.append(cs1)
        clock_samples.append(_run_pr1_aln("pr1_aln1", pr1_aln1_p))
        clock_samples.append(_run_pr1_aln("pr1_aln2", pr1_aln2_p))
        _, cs4 = _run_with_active_telemetry("pr1_pt2", lambda: _run_pr1_pt(pr1_pt2_p, False), gpu_uuid=gpu_uuid); clock_samples.append(cs4)

        pr1_pt = _merge_pr1_pt_pure_arm(json.loads(pr1_pt1_p.read_text()), json.loads(pr1_pt2_p.read_text()), require_compiled=True)
        pr1_aln = _merge_pr1_aln(json.loads(pr1_aln1_p.read_text()), json.loads(pr1_aln2_p.read_text()))
        # Validate canonical PR1 sets symmetrically BEFORE opening any parity file or indexing
        pt_pr1_ids = [c["id"] for c in pr1_pt["cells"]]
        aln_pr1_ids = [c["id"] for c in pr1_aln["cells"]]
        if (len(pt_pr1_ids) != 24 or len(set(pt_pr1_ids)) != 24 or set(pt_pr1_ids) != set(CANONICAL_PR1_IDS)
                or len(aln_pr1_ids) != 24 or len(set(aln_pr1_ids)) != 24 or set(aln_pr1_ids) != set(CANONICAL_PR1_IDS)):
            raise AssertionError(f"PR1 canonical cell set mismatch before parity lookup: aln={len(aln_pr1_ids)} pt={len(pt_pr1_ids)}")
        pr1_parity: Dict[str, Dict[str, float]] = {}
        dt_map = {"bf16": torch.bfloat16, "f16": torch.float16, "f32": torch.float32}
        for c in pr1_aln["cells"]:
            cid = c["id"]
            if c["dtype"] not in dt_map:
                raise AssertionError(f"Unsupported PR1 dtype for {cid}: {c['dtype']}")
            dt = dt_map[c["dtype"]]
            ref = _load_tensor(pr1_data / cid / "ref.bin", (-1,), dt)
            got = _load_tensor(pr1_data / cid / "alien.bin", (-1,), dt)
            if ref.numel() == 0 or ref.numel() != got.numel():
                raise AssertionError(f"PR1 PARITY SHAPE MISMATCH {cid}: ref={ref.numel()} got={got.numel()}")
            rl, ma = _rel_l2_max(got, ref)
            tol = 0.025 if dt in (torch.bfloat16, torch.float16) else 0.005
            if not math.isfinite(rl) or rl > tol:
                raise AssertionError(f"PR1 PARITY FAIL {cid}: rel_l2={rl:.6f} > {tol}")
            pr1_parity[cid] = {"rel_l2": rl, "max_abs": ma}

        # 2. RecSys A-B-B-A (PT1 -> ALN1 -> ALN2 -> PT2, 5 trials/pass = 10 trials/side)
        rec_data = td / "rec_data"
        rec_aln1_p, rec_aln2_p = td / "rec_aln1.json", td / "rec_aln2.json"

        def _run_rec_aln(phase: str, out_p: pathlib.Path) -> Dict[str, Any]:
            _stabilize_gpu_clocks(150)
            rc, out_s, err_s, cs, pass_libs = _run_subprocess_with_telemetry(
                phase,
                [str(bins_dir / "bench_p1b_recsys_pure_aln"), "--data", str(rec_data),
                 "--out", str(out_p), "--warmup", "15", "--reps", "10", "--trials", "5"],
                env=aenv, gpu_uuid=gpu_uuid,
            )
            if rc != 0:
                raise RuntimeError(f"bench_recsys_pure_aln ({phase}) failed: {out_s}\n{err_s}")
            _verify_matched_cuda_libs(cuda_libs_pt, pass_libs, require_cublas=False, label=phase)
            cuda_libs_aln_passes[phase] = pass_libs
            return cs

        def _run_rec_pt() -> Dict[str, Any]:
            _stabilize_gpu_clocks(150)
            return run_recsys_pt_and_gen(rec_data, warmup=15, reps=10, trials=5)

        rec_pt1, cs5 = _run_with_active_telemetry("rec_pt1", _run_rec_pt, gpu_uuid=gpu_uuid); clock_samples.append(cs5)
        clock_samples.append(_run_rec_aln("rec_aln1", rec_aln1_p))
        clock_samples.append(_run_rec_aln("rec_aln2", rec_aln2_p))
        rec_pt2, cs8 = _run_with_active_telemetry("rec_pt2", _run_rec_pt, gpu_uuid=gpu_uuid); clock_samples.append(cs8)

        rec_pt = _merge_rec_pt(rec_pt1, rec_pt2)
        rec_aln = _merge_rec_aln(json.loads(rec_aln1_p.read_text()), json.loads(rec_aln2_p.read_text()))
        rec_parity = verify_recsys_parity(rec_data)

    doc = build_combined_doc(
        pr1_pt, pr1_aln, rec_pt, rec_aln, rec_parity, pr1_parity, manifest, runner_sha,
        cuda_libs_pt=cuda_libs_pt, cuda_libs_aln_passes=cuda_libs_aln_passes,
        device_identity=dev_id, binary_sha256=binary_sha256, clock_samples=clock_samples, active_handles_end=0,
    )
    if out_json is not None:
        out_json.write_text(_compact_json(doc))
    print(f"\n=== PURE-ALIEN P1-B SUMMARY ({doc['gpu']}, {doc['compute_capability']}): {doc['summary']['win_rate']} WIN, {doc['summary']['ties']} TIE, {doc['summary']['active_wip']} ACTIVE_WIP ===")
    for sk, rows in doc["suites"].items():
        w = sum(1 for r in rows if r["status"] == "WIN")
        t_c = sum(1 for r in rows if r["status"] == "TIE")
        wip = sum(1 for r in rows if r["status"] == "ACTIVE_WIP")
        print(f"  {sk:20s}: {w}/{len(rows)} WIN, {t_c} TIE, {wip} WIP")
        for r in rows:
            ex = f" wgmma={r['sm90a_wgmma_us']:.2f}us(l2={r.get('sm90a_wgmma_rel_l2',0.0):.5f})" if "sm90a_wgmma_us" in r else ""
            print(f"    {r['cell']:42s} aln={r['alien_us']:8.2f} pt={r['pt_us']:8.2f} sp={r['speedup']:6.3f}x pass=[{r.get('pass_speedup_lo',0):.3f},{r.get('pass_speedup_hi',0):.3f}] {r['status']:10s} l2={r['rel_l2']:.5f}{ex}")
    print("===VERBATIM_PURE_ALN_JSON_START===")
    print(json.dumps(doc, allow_nan=False))
    print("===VERBATIM_PURE_ALN_JSON_END===")
    return doc


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=["gen_recsys", "verify_recsys", "run_full", "self_test"], required=True)
    ap.add_argument("--data", default="")
    ap.add_argument("--out-pt", default="")
    ap.add_argument("--bins-dir", default="")
    ap.add_argument("--py-dir", default="")
    ap.add_argument("--out", default="")
    ap.add_argument("--warmup", type=int, default=15)
    ap.add_argument("--reps", type=int, default=10)
    ap.add_argument("--trials", type=int, default=10)
    args = ap.parse_args()
    if args.mode == "self_test":
        _run_self_tests()
        return
    if args.mode == "run_full":
        if not args.bins_dir:
            raise SystemExit("--bins-dir is required for --mode run_full")
        py_dir = pathlib.Path(args.py_dir) if args.py_dir else pathlib.Path(__file__).resolve().parents[1] / "a100"
        out_p = pathlib.Path(args.out) if args.out else None
        run_full_suite(pathlib.Path(args.bins_dir), py_dir, out_p)
    elif args.mode == "gen_recsys":
        dd = pathlib.Path(args.data)
        res = run_recsys_pt_and_gen(dd, args.warmup, args.reps, args.trials)
        pathlib.Path(args.out_pt).write_text(json.dumps(res, indent=2, allow_nan=False) + "\n")
        print(f"GEN_RECSYS_OK ({len(res)} cells)")
    else:
        dd = pathlib.Path(args.data)
        par = verify_recsys_parity(dd)
        print(f"PARITY_RECSYS_OK ({len(par)}/30 cells)")
        for k, v in par.items():
            print(f"  [PARITY] {k:42s} rel_l2={v['rel_l2']:.6f} max_abs={v['max_abs']:.6f}")


if __name__ == "__main__":
    main()
