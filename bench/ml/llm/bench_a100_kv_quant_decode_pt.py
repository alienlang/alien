#!/usr/bin/env python3
"""bench/ml/llm/bench_a100_kv_quant_decode_pt.py -- A100 A-B-B-A certification runner for Llama-3-8B GQA decode
(Hq=32, Hkv=8, D=128) across B={1,4,8}, Tkv={2048,8192,16384,32768}.

Compares Alien INT8-KV (sf16), FP8-E4M3FN-KV (sf16) and dense BF16 PagedAttention Flash-Decode with the official
PyTorch 2.11.0+cu128 dense BF16 SDPA (FlashAttention-2) inside a 100x-amortized CUDA Graph. PyTorch eager is timed
too, for information only: it carries no speedup claim. The torch wheel is verified BEFORE torch is imported.

run_full is fail-closed: FlashAttention-2 only, SM clocks warmed before each pass, the two pass medians of the
PyTorch CUDA Graph arm and of every Alien arm within 1.05x (eager is not gated), CUDA libraries hashed on every
PyTorch and Alien pass and compared across passes, and every Alien pass output validated. With --baseline-rt-bin it
also times a second daemon (built with the pre-change kernels) on passes inside the same run."""

import argparse
import base64
import csv
import hashlib
import importlib.metadata as importlib_metadata
import importlib.util
import json
import marshal
import math
import os
import pathlib
import random
import re
import shutil
import statistics
import struct
import subprocess
import sys
import tempfile
import threading
import time
import types
from typing import Any, Dict, List, Optional, Tuple

sys.path.insert(0, str(Path := pathlib.Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

SHAPES = [
    ("B1_T2048",  1, 32, 8, 128, 2048),
    ("B1_T8192",  1, 32, 8, 128, 8192),
    ("B1_T16384", 1, 32, 8, 128, 16384),
    ("B1_T32768", 1, 32, 8, 128, 32768),
    ("B4_T2048",  4, 32, 8, 128, 2048),
    ("B4_T8192",  4, 32, 8, 128, 8192),
    ("B4_T16384", 4, 32, 8, 128, 16384),
    ("B8_T2048",  8, 32, 8, 128, 2048),
    ("B8_T8192",  8, 32, 8, 128, 8192),
]

PINNED_OFFICIAL_TORCH_WHEELS: Dict[str, Dict[str, str]] = {
    "2.11.0+cu128": {
        "index_url": "https://download.pytorch.org/whl/cu128",
        "metadata_sha256": "de881a744ff66b27fffc338c1624660cf7c87d3019574ad71e3dda886b2a172b",
        "wheel_sha256": "31dd866a935a959679b86804364abd496557a1837c86126738913ea64c75750d",
        "torch_record_non_pyc_sha256": "3ce5815f0993a046e175700b255584ab7e763c6e2b3af845eaf6e52102e1eb09",
    },
}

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


def _const_key(c: Any) -> Any:
    """Key of a code object or constant: type, float bits (sign and NaN payload), and the code attributes that
    compile() sets, including the file name."""
    if isinstance(c, types.CodeType):
        return (
            "code", c.co_filename, c.co_code, getattr(c, "co_exceptiontable", b""), c.co_name,
            getattr(c, "co_qualname", ""),
            c.co_names, c.co_varnames, c.co_freevars, c.co_cellvars, c.co_argcount, c.co_posonlyargcount,
            c.co_kwonlyargcount, c.co_nlocals, c.co_stacksize, c.co_flags, c.co_firstlineno,
            c.co_linetable if hasattr(c, "co_linetable") else c.co_lnotab, tuple(_const_key(x) for x in c.co_consts),
        )
    if isinstance(c, float):
        return ("float", struct.pack(">d", c))
    if isinstance(c, complex):
        return ("complex", struct.pack(">dd", c.real, c.imag))
    if isinstance(c, tuple):
        return ("tuple", tuple(_const_key(x) for x in c))
    if isinstance(c, frozenset):
        return ("frozenset", tuple(sorted((_const_key(x) for x in c), key=repr)))
    return (type(c).__name__, c)


def _code_obj_eq(c1: Any, c2: Any) -> bool:
    return _const_key(c1) == _const_key(c2)


def _verify_torch_wheel_preimport(
    dist_override: Optional[Any] = None,
    expected_pins: Optional[Dict[str, str]] = None,
) -> Tuple[bool, Dict[str, Any]]:
    """Verify official PyPI PyTorch wheel integrity via stdlib ONLY BEFORE importing torch:
    - Pins raw-byte SHA-256 of dist-info METADATA, WHEEL, and canonical sorted non-__pycache__ torch/ RECORD.
    - Verifies every listed torch/ file (size + SHA-256, zero blank/malformed/duplicate rows).
    - Walks torch/ via os.walk(followlinks=False, onerror=...) rejecting ANY symlink or unreadable directory.
    - Verifies zero unlisted non-__pycache__ files under torch/ and exact code-object equality (incl. co_exceptiontable)
      for every __pycache__/*.pyc against its pinned .py source (dont_inherit=True).
    - Confirms importlib.util.find_spec('torch') resolves inside the verified site-packages/torch directory."""
    try:
        dist = dist_override if dist_override is not None else importlib_metadata.distribution("torch")
        ver = str(dist.version)
        dp = pathlib.Path(getattr(dist, "_path", ""))
    except Exception as exc:
        return False, {"reason": f"torch distribution lookup failed: {type(exc).__name__}"}

    pins = expected_pins if expected_pins is not None else PINNED_OFFICIAL_TORCH_WHEELS.get(ver)
    if not pins:
        return False, {"version": ver, "reason": f"unpinned torch version {ver}"}

    if not dp.is_dir():
        return False, {"version": ver, "reason": "dist-info directory missing"}
    meta_p, wheel_p, rec_p = dp / "METADATA", dp / "WHEEL", dp / "RECORD"
    if not (meta_p.is_file() and wheel_p.is_file() and rec_p.is_file()):
        return False, {"version": ver, "reason": "dist-info METADATA/WHEEL/RECORD missing"}

    meta_sha = hashlib.sha256(meta_p.read_bytes()).hexdigest()
    wheel_sha = hashlib.sha256(wheel_p.read_bytes()).hexdigest()
    if meta_sha != pins["metadata_sha256"] or wheel_sha != pins["wheel_sha256"]:
        return False, {"version": ver, "reason": "dist-info METADATA/WHEEL sha256 mismatch"}

    site = dp.parent.resolve()
    torch_root = (site / "torch").resolve()
    if not torch_root.is_dir() or (site / "torch").is_symlink():
        return False, {"version": ver, "reason": "torch/ root missing or symlinked"}

    if dist_override is None:
        spec = importlib.util.find_spec("torch")
        if spec is None or not spec.origin:
            return False, {"version": ver, "reason": "find_spec('torch') returned no origin"}
        origin = pathlib.Path(spec.origin).resolve()
        if not origin.is_relative_to(torch_root):
            return False, {"version": ver, "reason": "torch module origin shadowed outside verified site-packages"}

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
                return False, {"version": ver, "reason": f"blank or malformed RECORD row: {rel}"}
            algo, b64 = hspec.split("=", 1)
            if algo != "sha256" or not b64:
                return False, {"version": ver, "reason": f"unsupported RECORD hash algo for {rel}"}
            try:
                exp_sz = int(sz)
            except ValueError:
                return False, {"version": ver, "reason": f"non-integer RECORD size for {rel}"}
            if rel in listed:
                return False, {"version": ver, "reason": f"duplicate RECORD entry for {rel}"}
            listed.add(rel)
            canonical_rows.append(f"{rel},{hspec},{sz}\n")
            fp = (site / rel).resolve()
            if not fp.is_relative_to(torch_root) or not fp.is_file():
                return False, {"version": ver, "reason": f"missing installed torch file {rel}"}
            raw = fp.read_bytes()
            if len(raw) != exp_sz:
                return False, {"version": ver, "reason": f"size mismatch for {rel}"}
            got = base64.urlsafe_b64encode(hashlib.sha256(raw).digest()).rstrip(b"=").decode("ascii")
            if got != b64:
                return False, {"version": ver, "reason": f"sha256 mismatch for {rel}"}
            if rel.endswith(".py"):
                src_bytes_map[rel] = raw
            checked += 1

    if checked < 1000:
        return False, {"version": ver, "reason": f"too few verified torch/ files ({checked})"}
    canonical_rows.sort()
    got_rec_sha = hashlib.sha256("".join(canonical_rows).encode("utf-8")).hexdigest()
    if got_rec_sha != pins["torch_record_non_pyc_sha256"]:
        return False, {"version": ver, "reason": "pinned torch/ RECORD manifest sha256 mismatch"}

    magic = importlib.util.MAGIC_NUMBER
    walk_errors: List[str] = []

    def _on_walk_err(exc: OSError) -> None:
        walk_errors.append(f"unreadable directory under torch/: {exc.strerror or type(exc).__name__}")

    for dirpath, dirnames, filenames in os.walk(str(torch_root), followlinks=False, onerror=_on_walk_err):
        if walk_errors:
            return False, {"version": ver, "reason": walk_errors[0]}
        dp_cur = pathlib.Path(dirpath)
        for dname in dirnames:
            d_fp = dp_cur / dname
            if d_fp.is_symlink():
                return False, {"version": ver, "reason": f"symlinked directory under torch/: {d_fp.relative_to(site).as_posix()}"}
        for fname in filenames:
            fp = dp_cur / fname
            rel = fp.relative_to(site).as_posix()
            if fp.is_symlink():
                return False, {"version": ver, "reason": f"symlinked file under torch/: {rel}"}
            if not fp.is_file():
                continue
            if "/__pycache__/" in f"/{rel}" and rel.endswith(".pyc"):
                stem = fp.name.split(".", 1)[0]
                src_fp = fp.parent.parent / f"{stem}.py"
                src_rel = src_fp.relative_to(site).as_posix()
                if src_rel not in src_bytes_map:
                    return False, {"version": ver, "reason": f"orphan bytecode without listed source: {rel}"}
                pyc_raw = fp.read_bytes()
                if len(pyc_raw) < 16 or pyc_raw[:4] != magic:
                    return False, {"version": ver, "reason": f"invalid .pyc magic header: {rel}"}
                opt = 1 if ".opt-1." in fp.name else (2 if ".opt-2." in fp.name else 0)
                try:
                    co_pyc = marshal.loads(pyc_raw[16:])
                    # The install-time path is kept in the .pyc (a venv may be moved): it must name this module,
                    # and the source is compiled under it so that every code attribute compares exactly.
                    built_as = str(getattr(co_pyc, "co_filename", ""))
                    if not built_as.endswith("/" + src_rel):
                        return False, {"version": ver, "reason": f"bytecode built for another file: {rel}"}
                    co_src = compile(src_bytes_map[src_rel], built_as, "exec", dont_inherit=True, optimize=opt)
                except Exception as exc:
                    return False, {"version": ver, "reason": f"failed to decode/compile bytecode {rel}: {type(exc).__name__}"}
                if not _code_obj_eq(co_pyc, co_src):
                    return False, {"version": ver, "reason": f"bytecode mismatch vs pinned source: {rel}"}
                pyc_checked += 1
                continue
            if rel not in listed:
                return False, {"version": ver, "reason": f"unlisted file under torch/: {rel}"}
    if walk_errors:
        return False, {"version": ver, "reason": walk_errors[0]}

    return True, {
        "verified": True,
        "dist_origin": "installed_official_pytorch_cu128_wheel",
        "torch_version": ver,
        "index_url": pins["index_url"],
        "metadata_sha256": meta_sha,
        "wheel_sha256": wheel_sha,
        "torch_record_non_pyc_sha256": got_rec_sha,
        "record_files_verified": checked,
        "pyc_files_verified": pyc_checked,
        "verified_before_import": True,
    }


def _cuda_lib_family(lib_name: str) -> Optional[str]:
    """Map any CUDA/NVIDIA/NCCL shared library basename to its canonical family without matching libcurl/libnvme."""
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
    """Parse /proc/<pid>/maps column 6+ catching both live and '(deleted)' CUDA/NVIDIA/NCCL mappings fail-closed."""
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
    if deleted_paths:
        raise AssertionError(f"[{phase}] Disallowed deleted CUDA library mapping(s): {sorted(set(deleted_paths))}")
    out: Dict[str, str] = {}
    for pstr in sorted(set(observed_paths)):
        fp = pathlib.Path(pstr).resolve()
        if not fp.is_file():
            raise AssertionError(f"[{phase}] Observed CUDA library path disappeared before hashing: {pstr}")
        h = hashlib.sha256(fp.read_bytes()).hexdigest()
        if fp.name in out and out[fp.name] != h:
            raise AssertionError(f"[{phase}] Conflicting SHA-256 for {fp.name} within single pass")
        out[fp.name] = h
    return out


def _group_libs_by_family(libs: Dict[str, str], label: str) -> Dict[str, Tuple[str, str]]:
    out: Dict[str, Tuple[str, str]] = {}
    for name, digest in sorted(libs.items()):
        fam = _cuda_lib_family(name)
        if fam is None:
            raise AssertionError(f"[{label}] Unrecognized CUDA library name: {name}")
        if fam in out and out[fam] != (name, digest):
            raise AssertionError(f"[{label}] Conflicting entries in family {fam}: {out[fam]} vs {(name, digest)}")
        out[fam] = (name, digest)
    return out


def _verify_matched_cuda_libs(pt_libs: Dict[str, str], aln_libs: Dict[str, str], label: str = "alien") -> None:
    if not aln_libs:
        raise AssertionError(f"[{label}] Empty /proc/<pid>/maps observation")
    pt_fams = _group_libs_by_family(pt_libs, f"{label}:pytorch")
    aln_fams = _group_libs_by_family(aln_libs, label)
    if "libcuda.so" not in pt_fams or "libcuda.so" not in aln_fams:
        raise AssertionError(f"[{label}] Missing required libcuda.so family")
    for fam, (aname, adig) in aln_fams.items():
        if fam in CU12_VERSIONED_FAMILIES and (".so.13" in aname or ".so.11" in aname):
            raise AssertionError(f"[{label}] Disallowed CUDA library version: {aname}")
        if fam not in pt_fams:
            raise AssertionError(f"[{label}] Alien loaded unmatched CUDA library family {fam}: {aname}")
        pname, pdig = pt_fams[fam]
        if adig != pdig:
            raise AssertionError(f"[{label}] SHA-256 mismatch on {fam}: alien={aname} pytorch={pname}")


def _merge_libs(union: Dict[str, str], libs: Dict[str, str], label: str) -> None:
    """Add one pass's libraries to union; a family that already has another file name or hash is an error."""
    have = _group_libs_by_family(union, label)
    for fam, entry in _group_libs_by_family(libs, label).items():
        if fam in have and have[fam] != entry:
            raise AssertionError(f"[{label}] CUDA library family {fam} differs from an earlier pass: {have[fam]} vs {entry}")
    union.update(libs)


def _within_run_trial_band(pt_trials: List[float], aln_trials: List[float], seed: int = 42) -> Tuple[float, float, float]:
    """Pooled median speedup + descriptive within-run 2.5th-97.5th trial-resample band (NOT an across-pass 95% CI)."""
    rng = random.Random(seed)
    n_p, n_a = len(pt_trials), len(aln_trials)
    sp = statistics.median(pt_trials) / max(statistics.median(aln_trials), 1e-9)
    boots: List[float] = []
    for _ in range(1000):
        mp = statistics.median([pt_trials[rng.randrange(n_p)] for _ in range(n_p)])
        ma = statistics.median([aln_trials[rng.randrange(n_a)] for _ in range(n_a)])
        boots.append(mp / max(ma, 1e-9))
    boots.sort()
    return sp, boots[25], boots[975]


def _classify(
    trial_lo: float,
    trial_hi: float,
    aln_pass_meds: Optional[List[float]],
    pt_pass_meds: Optional[List[float]],
) -> Tuple[str, Optional[float], Optional[float]]:
    """Fail-closed pass-level classification: WIN iff pass_speedup_lo > 1.0 AND within_run_trial_band_lo > 1.0."""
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


def _query_gpu_identity() -> Dict[str, str]:
    out = subprocess.check_output(
        ["nvidia-smi", "--query-gpu=uuid,name,pci.bus_id,driver_version,memory.total", "--format=csv,noheader", "-i", "0"],
        text=True,
    ).strip().splitlines()[0]
    parts = [p.strip() for p in out.split(",")]
    return {
        "gpu_uuid": parts[0],
        "gpu_name": parts[1],
        "pci_bus_id": parts[2],
        "driver_version": parts[3],
        "memory_total": parts[4],
    }


def _sample_sm_clock(gpu_uuid: str) -> int:
    try:
        r = subprocess.check_output(
            ["nvidia-smi", "--query-gpu=clocks.sm", "--format=csv,noheader,nounits", "-i", gpu_uuid],
            text=True, timeout=2.0,
        ).strip()
        return int(r.splitlines()[0].strip())
    except Exception:
        return 0


def _descendants_of(root_pid: int, parent_of: Dict[int, int]) -> List[int]:
    children: Dict[int, List[int]] = {}
    for pid, ppid in parent_of.items():
        children.setdefault(ppid, []).append(pid)
    seen, stack = [root_pid], [root_pid]
    while stack:
        for ch in children.get(stack.pop(), ()):
            if ch not in seen:
                seen.append(ch)
                stack.append(ch)
    return sorted(seen)


def _descendant_pids(root_pid: int) -> List[int]:
    parent_of: Dict[int, int] = {}
    for entry in pathlib.Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            parent_of[int(entry.name)] = int((entry / "stat").read_text().rsplit(")", 1)[1].split()[1])
        except (OSError, ValueError, IndexError):
            continue
    return _descendants_of(root_pid, parent_of)


def _stabilize_clocks(torch_mod: Any, gpu_uuid: str, timeout_s: float = 60.0, need: int = 8) -> Dict[str, Any]:
    """Load the GPU until `need` consecutive SM clock samples are >= 90% of the maximum, i.e. the clock has left the
    application-clock floor it idles at. Under load the SW power cap still moves it; the pass drift gate bounds that."""
    max_mhz = int(subprocess.check_output(
        ["nvidia-smi", "--query-gpu=clocks.max.sm", "--format=csv,noheader,nounits", "-i", gpu_uuid], text=True
    ).strip().splitlines()[0])
    w = torch_mod.randn(4096, 4096, device="cuda", dtype=torch_mod.bfloat16)
    seen: List[int] = []
    t0 = time.monotonic()
    while time.monotonic() - t0 < timeout_s:
        for _ in range(40):
            _ = w @ w
        clk = _sample_sm_clock(gpu_uuid)
        torch_mod.cuda.synchronize()
        seen.append(clk)
        tail = seen[-need:]
        if len(tail) == need and min(tail) >= int(0.90 * max_mhz):
            return {"sm_mhz_last": tail, "sm_max_mhz": max_mhz, "seconds": round(time.monotonic() - t0, 2)}
    raise AssertionError(f"SM clock did not stabilise within {timeout_s}s (max {max_mhz} MHz, last {seen[-need:]})")


def _run_subprocess_with_telemetry(
    phase: str, cmd: List[str], env: Dict[str, str], gpu_uuid: str
) -> Tuple[int, str, str, Dict[str, Any], Dict[str, str]]:
    clocks: List[int] = []
    observed_paths: set = set()
    deleted_paths: set = set()
    stop_ev = threading.Event()
    proc = subprocess.Popen(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)

    def _poll() -> None:
        while not stop_ev.is_set():
            clk = _sample_sm_clock(gpu_uuid)
            if clk > 0:
                clocks.append(clk)
            for pid in _descendant_pids(proc.pid):
                try:
                    live_ps, del_ps = _parse_proc_maps_cuda_paths(pathlib.Path(f"/proc/{pid}/maps").read_text(errors="ignore"))
                    observed_paths.update(live_ps)
                    deleted_paths.update(del_ps)
                except Exception:
                    pass
            stop_ev.wait(0.25)

    th = threading.Thread(target=_poll, daemon=True)
    th.start()
    try:
        stdout, stderr = proc.communicate()
    finally:
        stop_ev.set()
        th.join(timeout=5.0)
    pass_libs = _hash_observed_paths(phase, list(observed_paths), list(deleted_paths))
    tel = {
        "phase": phase,
        "samples": len(clocks),
        "sm_clock_min_mhz": min(clocks) if clocks else 0,
        "sm_clock_median_mhz": int(statistics.median(clocks)) if clocks else 0,
        "sm_clock_max_mhz": max(clocks) if clocks else 0,
    }
    return proc.returncode, stdout, stderr, tel, pass_libs


def _build_shim_env(gpu_uuid: str, shim_dir: pathlib.Path, pt_live_paths: List[str]) -> Dict[str, str]:
    shim_dir.mkdir(parents=True, exist_ok=True)
    for tok in pt_live_paths:
        p = pathlib.Path(tok)
        if not p.is_file():
            continue
        dst = shim_dir / p.name
        if not dst.exists():
            os.symlink(str(p), str(dst))
        base = p.name.split(".so")[0] + ".so"
        aliases = (base, base + ".1") if ("libcuda.so" in base or "ptxjit" in base) else (base, base + ".12", base + ".13")
        for alias in aliases:
            adst = shim_dir / alias
            if not adst.exists():
                try:
                    os.symlink(str(p), str(adst))
                except OSError:
                    pass
    env = dict(os.environ)
    env.pop("ALIEN_ML_TF32", None)
    env["CUDA_VISIBLE_DEVICES"] = gpu_uuid
    prev_ld = env.get("LD_LIBRARY_PATH", "")
    env["LD_LIBRARY_PATH"] = f"{shim_dir}:{prev_ld}" if prev_ld else str(shim_dir)
    return env


def _run_pt_pass(
    trials: int = 5, reps: int = 100, warmup: int = 20, strict: bool = False
) -> Tuple[List[Dict[str, Any]], str, Dict[str, Any]]:
    import torch
    import torch.nn.functional as F
    from torch.nn.attention import SDPBackend, sdpa_kernel

    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    tf32_mm = bool(torch.backends.cuda.matmul.allow_tf32)
    tf32_dn = bool(torch.backends.cudnn.allow_tf32)
    if tf32_mm or tf32_dn:
        raise AssertionError(f"PyTorch TF32 readback is not False: matmul={tf32_mm} cudnn={tf32_dn}")

    device = torch.device("cuda")
    # Clock stabilization warmup before timing shape 1
    _w = torch.randn(2048, 2048, device=device, dtype=torch.bfloat16)
    for _ in range(15):
        _ = _w @ _w
    del _w
    torch.cuda.synchronize()

    results: List[Dict[str, Any]] = []
    backends = set()
    for name, B, Hq, Hkv, D, Tkv in SHAPES:
        torch.manual_seed(42)
        q = torch.randn(B, Hq, 1, D, device=device, dtype=torch.bfloat16)
        k = torch.randn(B, Hkv, Tkv, D, device=device, dtype=torch.bfloat16)
        v = torch.randn(B, Hkv, Tkv, D, device=device, dtype=torch.bfloat16)
        scale = 1.0 / math.sqrt(D)
        backend_name, backend_enum = "auto", None
        for bname, be in (
            ("flash_attention_2", SDPBackend.FLASH_ATTENTION),
            ("efficient_attention", SDPBackend.EFFICIENT_ATTENTION),
            ("math", SDPBackend.MATH),
        ):
            try:
                with sdpa_kernel([be]):
                    _ = F.scaled_dot_product_attention(q, k, v, is_causal=False, scale=scale, enable_gqa=True)
                torch.cuda.synchronize()
                backend_name, backend_enum = bname, be
                break
            except Exception:
                continue
        if strict and backend_name != "flash_attention_2":
            raise AssertionError(f"[{name}] PyTorch SDPA fell back to {backend_name}; certification needs flash_attention_2")
        backends.add(backend_name)

        def _run():
            if backend_enum is not None:
                with sdpa_kernel([backend_enum]):
                    return F.scaled_dot_product_attention(q, k, v, is_causal=False, scale=scale, enable_gqa=True)
            return F.scaled_dot_product_attention(q, k, v, is_causal=False, scale=scale, enable_gqa=True)

        for _ in range(warmup):
            _ = _run()
        torch.cuda.synchronize()
        eager_trials: List[float] = []
        for _ in range(trials):
            s_ev = torch.cuda.Event(enable_timing=True)
            e_ev = torch.cuda.Event(enable_timing=True)
            s_ev.record()
            for _ in range(reps):
                _ = _run()
            e_ev.record()
            torch.cuda.synchronize()
            eager_trials.append(round(s_ev.elapsed_time(e_ev) * 1000.0 / reps, 3))

        g = torch.cuda.CUDAGraph()
        torch.cuda.synchronize()
        with torch.cuda.graph(g):
            for _ in range(reps):
                _ = _run()
        torch.cuda.synchronize()
        for _ in range(20):
            g.replay()
        torch.cuda.synchronize()
        cg_trials: List[float] = []
        for _ in range(trials):
            s_ev = torch.cuda.Event(enable_timing=True)
            e_ev = torch.cuda.Event(enable_timing=True)
            s_ev.record()
            g.replay()
            e_ev.record()
            torch.cuda.synchronize()
            cg_trials.append(round(s_ev.elapsed_time(e_ev) * 1000.0 / reps, 3))

        cg_us = statistics.median(cg_trials)
        eager_us = statistics.median(eager_trials)
        bf16_kv_bytes = 2 * B * Hkv * Tkv * D * 2
        results.append({
            "name": name, "B": B, "Hq": Hq, "Hkv": Hkv, "D": D, "Tkv": Tkv,
            "backend": backend_name,
            "eager_us": round(eager_us, 2),
            "cgraph_us": round(cg_us, 2),
            "eager_trials_us": eager_trials,
            "cgraph_trials_us": cg_trials,
            "bf16_bw_gbs": round(bf16_kv_bytes / (cg_us * 1e3), 1),
        })
        del g, q, k, v

    tf32_post = {
        "cuda_matmul_allow_tf32": bool(torch.backends.cuda.matmul.allow_tf32),
        "cudnn_allow_tf32": bool(torch.backends.cudnn.allow_tf32),
    }
    if tf32_post["cuda_matmul_allow_tf32"] or tf32_post["cudnn_allow_tf32"]:
        raise AssertionError(f"PyTorch TF32 flipped True during run: {tf32_post}")
    return results, ",".join(sorted(backends)), tf32_post


def _run_pt_pass_certified(
    phase: str, trials: int, gpu_uuid: str
) -> Tuple[List[Dict[str, Any]], str, Dict[str, Any], Dict[str, str], Dict[str, Any]]:
    """One strict PyTorch pass: stabilised clocks, SM clock samples, and /proc/self/maps polled during the pass."""
    import torch

    warm = _stabilize_clocks(torch, gpu_uuid)
    clocks: List[int] = []
    observed: set = set()
    deleted: set = set()
    stop_ev = threading.Event()

    def _sample() -> None:
        clk = _sample_sm_clock(gpu_uuid)
        if clk > 0:
            clocks.append(clk)
        live_ps, del_ps = _parse_proc_maps_cuda_paths(pathlib.Path("/proc/self/maps").read_text(errors="ignore"))
        observed.update(live_ps)
        deleted.update(del_ps)

    def _poll() -> None:
        while not stop_ev.is_set():
            _sample()
            stop_ev.wait(0.25)

    th = threading.Thread(target=_poll, daemon=True)
    th.start()
    try:
        rows, backend, tf32 = _run_pt_pass(trials=trials, strict=True)
    finally:
        stop_ev.set()
        th.join(timeout=5.0)
    _sample()
    libs = _hash_observed_paths(phase, list(observed), list(deleted))
    if not libs:
        raise AssertionError(f"[{phase}] no CUDA libraries observed")
    tel = {
        "phase": phase,
        "clock_warmup": warm,
        "samples": len(clocks),
        "sm_clock_min_mhz": min(clocks) if clocks else 0,
        "sm_clock_median_mhz": int(statistics.median(clocks)) if clocks else 0,
        "sm_clock_max_mhz": max(clocks) if clocks else 0,
    }
    return rows, backend, tf32, libs, tel


def _validate_alien_doc(doc: Dict[str, Any], trials: int, label: str) -> None:
    """Reject an Alien pass whose shapes, timings, accuracy, arch or handle count are not what certification states."""
    if doc.get("framework") != "alien_ml_kv_quant" or doc.get("tf32_enabled") is not False:
        raise AssertionError(f"[{label}] unexpected framework or TF32 flag")
    if doc.get("sm_arch") != "sm_80" or doc.get("active_handles_end") != 0:
        raise AssertionError(f"[{label}] sm_arch={doc.get('sm_arch')} active_handles_end={doc.get('active_handles_end')}")
    got = [(r["name"], r["B"], r["Hq"], r["Hkv"], r["D"], r["Tkv"]) for r in doc.get("shapes", [])]
    if got != [tuple(x) for x in SHAPES]:
        raise AssertionError(f"[{label}] shape set differs from the PyTorch arm")
    for r in doc["shapes"]:
        for arm in ("bf16", "int8", "fp8"):
            ts = r.get(f"{arm}_trials_us", [])
            if len(ts) != trials or not all(math.isfinite(t) and t > 0.0 for t in ts):
                raise AssertionError(f"[{label}] {r['name']} {arm}: bad trial list")
        if not (r["int8_cos"] >= 0.998 and r["fp8_cos"] >= 0.994 and r["int8_rel_l2"] <= 0.025
                and r["fp8_rel_l2"] <= 0.055 and r["bf16_l2"] > 0.0):
            raise AssertionError(f"[{label}] {r['name']}: accuracy gate failed")


def _pass_drift(meds: List[float]) -> float:
    return max(meds) / max(min(meds), 1e-9)


MAX_PASS_DRIFT = 1.05


def _check_drift(label: str, meds: List[float]) -> float:
    d = _pass_drift(meds)
    if not d <= MAX_PASS_DRIFT:
        raise AssertionError(f"[{label}] pass-to-pass drift {d:.3f} exceeds {MAX_PASS_DRIFT}: {meds}; rerun on an idle GPU")
    return d


def _run_self_tests() -> None:
    # 1. Pre-import wheel verifier negative + positive controls (incl. co_exceptiontable, symlink, execute-only 0111)
    with tempfile.TemporaryDirectory() as tmp:
        sp = pathlib.Path(tmp)
        dp = sp / "torch-2.11.0+cu128.dist-info"
        td = sp / "torch"
        dp.mkdir()
        (td / "__pycache__").mkdir(parents=True)
        meta_raw = b"Metadata-Version: 2.1\nName: torch\nVersion: 2.11.0+cu128\n"
        wheel_raw = b"Wheel-Version: 1.0\nTag: cp314-cp314-manylinux_2_28_x86_64\n"
        (dp / "METADATA").write_bytes(meta_raw)
        (dp / "WHEEL").write_bytes(wheel_raw)
        init_src = b"def f():\n    try:\n        return 1 // 0\n    except ZeroDivisionError:\n        return 42\n"
        rows = []
        for idx in range(1005):
            fn = "__init__.py" if idx == 0 else f"m_{idx}.py"
            raw = init_src if idx == 0 else f"x = {idx}\n".encode()
            (td / fn).write_bytes(raw)
            b64 = base64.urlsafe_b64encode(hashlib.sha256(raw).digest()).rstrip(b"=").decode("ascii")
            rows.append(f"torch/{fn},sha256={b64},{len(raw)}\n")
        rows.sort()
        (dp / "RECORD").write_text("".join(rows), encoding="utf-8")
        pins = {
            "index_url": "https://download.pytorch.org/whl/cu128",
            "metadata_sha256": hashlib.sha256(meta_raw).hexdigest(),
            "wheel_sha256": hashlib.sha256(wheel_raw).hexdigest(),
            "torch_record_non_pyc_sha256": hashlib.sha256("".join(rows).encode("utf-8")).hexdigest(),
        }
        valid_co = compile(init_src, str(td / "__init__.py"), "exec", dont_inherit=True)
        valid_pyc = importlib.util.MAGIC_NUMBER + b"\x00" * 12 + marshal.dumps(valid_co)
        init_pyc = td / "__pycache__" / "__init__.cpython-314.pyc"
        init_pyc.write_bytes(valid_pyc)
        fake_dist = types.SimpleNamespace(_path=dp, version="2.11.0+cu128")

        ok, info = _verify_torch_wheel_preimport(fake_dist, pins)
        assert ok and info["record_files_verified"] == 1005 and info["pyc_files_verified"] == 1, f"clean failed: {info}"

        # Tampered co_exceptiontable rejected (the field exists from Python 3.11 on)
        if hasattr(valid_co, "co_exceptiontable"):
            nc = tuple(
                c.replace(co_exceptiontable=b"") if (isinstance(c, types.CodeType) and c.co_exceptiontable) else c
                for c in valid_co.co_consts
            )
            init_pyc.write_bytes(importlib.util.MAGIC_NUMBER + b"\x00" * 12 + marshal.dumps(valid_co.replace(co_consts=nc)))
            ok_exc, _ = _verify_torch_wheel_preimport(fake_dist, pins)
            assert not ok_exc, "Expected tampered co_exceptiontable to be rejected"
            init_pyc.write_bytes(valid_pyc)

        # Code equality is type-exact and sign-exact, also inside tuple and frozenset constants
        assert not _code_obj_eq((-0.0, True), (0.0, 1)) and not _code_obj_eq(frozenset([-0.0]), frozenset([0.0]))
        assert _code_obj_eq((float("nan"), 1), (float("nan"), 1))
        assert not _code_obj_eq(float("nan"), -float("nan"))
        assert not _code_obj_eq(valid_co, valid_co.replace(co_filename="other.py"))
        assert not _code_obj_eq(valid_co, valid_co.replace(co_name="other"))
        init_pyc.write_bytes(importlib.util.MAGIC_NUMBER + b"\x00" * 12
                             + marshal.dumps(valid_co.replace(co_filename="/elsewhere/other.py")))
        assert not _verify_torch_wheel_preimport(fake_dist, pins)[0], "bytecode of another file accepted"
        init_pyc.write_bytes(valid_pyc)
        assert not _code_obj_eq(valid_co, valid_co.replace(co_firstlineno=valid_co.co_firstlineno + 1))

        # Symlinked __pycache__ rejected
        ext_cache = sp / "ext_pycache"
        ext_cache.mkdir()
        (ext_cache / "__init__.cpython-314.pyc").write_bytes(valid_pyc)
        shutil.rmtree(td / "__pycache__")
        os.symlink(str(ext_cache), str(td / "__pycache__"))
        ok_sym, _ = _verify_torch_wheel_preimport(fake_dist, pins)
        assert not ok_sym, "Expected symlinked __pycache__ to be rejected"
        (td / "__pycache__").unlink()
        (td / "__pycache__").mkdir()
        init_pyc.write_bytes(valid_pyc)

        # Execute-only (0111) __pycache__ rejected
        os.chmod(td / "__pycache__", 0o111)
        try:
            ok_x, _ = _verify_torch_wheel_preimport(fake_dist, pins)
            assert not ok_x, "Expected 0111 execute-only __pycache__ to be rejected"
        finally:
            os.chmod(td / "__pycache__", 0o755)

    # 2. Scoped CUDA family matching + deleted mapping rejection + cu128 SONAME checks
    assert _cuda_lib_family("libcurl.so.4") is None and _cuda_lib_family("libnvme.so.1") is None
    for nm in ("libnccl.so.2", "libcusparseLt.so.0", "libcufile.so.0", "libcufft.so.11", "libcusolver.so.11"):
        assert _cuda_lib_family(nm) is not None
    live_m, del_m = _parse_proc_maps_cuda_paths(
        "7f00-7f01 r-xp 0000 00:00 1 /usr/lib64/libcurl.so.4 (deleted)\n"
        "7f02-7f03 r-xp 0000 00:00 2 /tmp/libnccl.so.2 (deleted)\n"
    )
    assert live_m == [] and del_m == ["/tmp/libnccl.so.2 (deleted)"]
    pt_ref = {"libcuda.so.580.126.09": "ddd", "libcufft.so.11": "fff", "libcusolver.so.11": "ggg", "libcusparse.so.12": "sss"}
    _verify_matched_cuda_libs(pt_ref, dict(pt_ref), "ok")
    for bad in (
        {"libcuda.so.580.126.09": "ddd", "libcusparse.so.11": "sss"},
        {"libcuda.so.580.126.09": "ddd", "libcusparse.so.13": "sss"},
        {"libcuda.so.580.126.09": "ddd", "libnccl.so.2": "zzz"},
    ):
        failed = False
        try:
            _verify_matched_cuda_libs(pt_ref, bad, "neg")
        except AssertionError:
            failed = True
        assert failed, f"Expected failure on {bad}"

    # A library that changes between passes is refused before the passes are merged
    seen = {"libcuda.so.580": "a", "libcudnn.so.9": "b"}
    _merge_libs(seen, {"libcudnn.so.9": "b", "libnccl.so.2": "n"}, "ok")
    for changed in ({"libcudnn.so.9": "c"}, {"libcudnn.so.9.1": "b"}):
        try:
            _merge_libs(dict(seen), changed, "neg")
        except AssertionError:
            continue
        raise AssertionError(f"Expected a changed library to be refused: {changed}")

    # 3. Fail-closed _classify
    st0, p_lo0, _ = _classify(1.5, 1.8, None, None)
    assert st0 == "TIE" and p_lo0 is None
    st1, p_lo1, _ = _classify(1.05, 1.15, [10.0, 12.0], [11.5, 11.8])
    assert st1 == "TIE" and p_lo1 is not None and p_lo1 < 1.0
    st2, p_lo2, _ = _classify(1.5, 1.6, [10.0, 10.2], [15.5, 15.8])
    assert st2 == "WIN" and p_lo2 is not None and p_lo2 > 1.0
    # 4. Descendants are found whatever the /proc order; drift gate and Alien output validation fail closed
    assert _descendants_of(1, {30: 20, 20: 10, 10: 1, 40: 2}) == [1, 10, 20, 30]
    assert _check_drift("ok", [10.0, 10.4]) > 1.0
    good = {
        "framework": "alien_ml_kv_quant", "tf32_enabled": False, "sm_arch": "sm_80", "active_handles_end": 0,
        "shapes": [
            {"name": n, "B": b, "Hq": hq, "Hkv": hkv, "D": d, "Tkv": t, "bf16_trials_us": [1.0],
             "int8_trials_us": [1.0], "fp8_trials_us": [1.0], "int8_cos": 1.0, "fp8_cos": 1.0,
             "int8_rel_l2": 0.0, "fp8_rel_l2": 0.0, "bf16_l2": 1.0}
            for n, b, hq, hkv, d, t in SHAPES
        ],
    }
    _validate_alien_doc(good, 1, "ok")
    bad_docs = [dict(good, sm_arch="sm_90"), dict(good, active_handles_end=1), dict(good, shapes=good["shapes"][1:])]
    for key, val in (("int8_cos", 0.9), ("fp8_rel_l2", 0.2), ("bf16_trials_us", [0.0]), ("int8_trials_us", [])):
        bad_docs.append(dict(good, shapes=[dict(good["shapes"][0], **{key: val})] + good["shapes"][1:]))
    for bad_doc in bad_docs:
        try:
            _validate_alien_doc(bad_doc, 1, "neg")
        except AssertionError:
            continue
        raise AssertionError("Expected a bad Alien document to be rejected")
    try:
        _check_drift("neg", [10.0, 11.0])
    except AssertionError:
        pass
    else:
        raise AssertionError("Expected pass drift above the bound to be rejected")
    print("KV_QUANT_DECODE_SELF_TEST_PASS")


A100_80GB_PCI_DEVICE_ID = "0x20B210DE"
ARMS = ("bf16", "int8", "fp8")


def _query_pci_device_id(gpu_uuid: str) -> str:
    return subprocess.check_output(
        ["nvidia-smi", "--query-gpu=pci.device_id", "--format=csv,noheader", "-i", gpu_uuid], text=True
    ).strip().splitlines()[0]


def _run_full_abba(
    bench_bin: pathlib.Path,
    rt_bin: pathlib.Path,
    out_json: pathlib.Path,
    trials: int,
    baseline_rt: Optional[pathlib.Path] = None,
    baseline_label: str = "",
) -> None:
    wheel_ok, wheel_info = _verify_torch_wheel_preimport()
    if not wheel_ok:
        raise AssertionError(f"Pre-import official PyPI PyTorch wheel verification failed: {wheel_info}")

    gpu_id = _query_gpu_identity()
    gpu_uuid = gpu_id["gpu_uuid"]
    gpu_id["pci_device_id"] = _query_pci_device_id(gpu_uuid)
    os.environ["CUDA_VISIBLE_DEVICES"] = gpu_uuid

    import torch

    props = torch.cuda.get_device_properties(0)
    sm_arch = f"sm_{props.major}{props.minor}"
    if sm_arch != "sm_80" or gpu_id["pci_device_id"] != A100_80GB_PCI_DEVICE_ID:
        raise AssertionError(f"not an A100-SXM4-80GB: {sm_arch} pci {gpu_id['pci_device_id']}")

    # Touch CUDA so PyTorch maps its wheel libraries into /proc/self/maps
    _z = torch.randn(32, 32, device="cuda", dtype=torch.bfloat16)
    _ = _z @ _z
    del _z
    torch.cuda.synchronize()
    probe_paths, probe_del = _parse_proc_maps_cuda_paths(pathlib.Path("/proc/self/maps").read_text())
    probe_libs = _hash_observed_paths("probe", probe_paths, probe_del)

    repo_root = pathlib.Path(__file__).resolve().parents[3]
    source_files = [
        "ext/ml/kernels/emit_flux_mods/emit_kv_quant_decode.aln",
        "ext/ml/kernels/emit_llm_mods/emit_paged_attn_decode.aln",
        "bench/ml/llm/bench_a100_kv_quant_decode.aln",
        "bench/ml/llm/bench_a100_kv_quant_decode_pt.py",
    ]
    source_sha = {rel: hashlib.sha256((repo_root / rel).read_bytes()).hexdigest() for rel in source_files}
    binary_sha = {
        "alien_ml_rt": hashlib.sha256(rt_bin.read_bytes()).hexdigest(),
        "bench_a100_kv_quant_decode": hashlib.sha256(bench_bin.read_bytes()).hexdigest(),
    }
    if baseline_rt is not None:
        binary_sha["alien_ml_rt_baseline"] = hashlib.sha256(baseline_rt.read_bytes()).hexdigest()

    with tempfile.TemporaryDirectory(prefix="kvq_cert_") as td_s:
        td = pathlib.Path(td_s)
        aln_env = _build_shim_env(gpu_uuid, td / "cu128_shim", probe_paths)

        pt_libs_passes: Dict[str, Dict[str, str]] = {}
        aln_libs_passes: Dict[str, Dict[str, str]] = {}
        telemetry: Dict[str, Any] = {}

        def _pt(phase: str) -> Tuple[List[Dict[str, Any]], str, Dict[str, Any]]:
            rows, backend, tf32, libs, tel = _run_pt_pass_certified(phase, trials, gpu_uuid)
            pt_libs_passes[phase] = libs
            telemetry[phase] = tel
            return rows, backend, tf32

        def _aln(phase: str, daemon: pathlib.Path) -> Dict[str, Any]:
            warm = _stabilize_clocks(torch, gpu_uuid)
            out_p = td / f"{phase}.json"
            cmd = [str(bench_bin), "--rt", str(daemon), "--trials", str(trials), "--out-json", str(out_p)]
            rc, so, se, tel, libs = _run_subprocess_with_telemetry(phase, cmd, aln_env, gpu_uuid)
            if rc != 0:
                raise AssertionError(f"Alien pass {phase} failed (rc={rc}):\n{so}\n{se}")
            doc = json.loads(out_p.read_text())
            _validate_alien_doc(doc, trials, phase)
            tel["clock_warmup"] = warm
            telemetry[phase] = tel
            aln_libs_passes[phase] = libs
            return doc

        pt1_rows, be1, tf32_1 = _pt("PT1")
        base_docs: List[Dict[str, Any]] = []
        if baseline_rt is not None:
            base_docs.append(_aln("BASE1", baseline_rt))
        aln_passes = [_aln("ALN1", rt_bin), _aln("ALN2", rt_bin)]
        if baseline_rt is not None:
            base_docs.append(_aln("BASE2", baseline_rt))
        pt2_rows, be2, tf32_2 = _pt("PT2")
        if be1 != be2 or be1 != "flash_attention_2":
            raise AssertionError(f"PyTorch SDPA backend drifted: PT1={be1} PT2={be2}")

        pt_union: Dict[str, str] = dict(probe_libs)
        for phase, libs in pt_libs_passes.items():
            _merge_libs(pt_union, libs, phase)
        for phase, libs in aln_libs_passes.items():
            _verify_matched_cuda_libs(pt_union, libs, label=phase)

        pt1_map = {r["name"]: r for r in pt1_rows}
        pt2_map = {r["name"]: r for r in pt2_rows}
        aln_maps = [{r["name"]: r for r in d["shapes"]} for d in aln_passes]
        base_maps = [{r["name"]: r for r in d["shapes"]} for d in base_docs]

        shapes_out: List[Dict[str, Any]] = []
        wins = {arm: 0 for arm in ARMS}
        max_drift: Dict[str, float] = {}
        eager_drift = 1.0
        for name, B, Hq, Hkv, D, Tkv in SHAPES:
            p1, p2 = pt1_map[name], pt2_map[name]
            a1, a2 = aln_maps[0][name], aln_maps[1][name]
            pt_cg_ts = p1["cgraph_trials_us"] + p2["cgraph_trials_us"]
            pt_eg_ts = p1["eager_trials_us"] + p2["eager_trials_us"]
            pt_cg_meds = [statistics.median(p1["cgraph_trials_us"]), statistics.median(p2["cgraph_trials_us"])]
            pt_cg_us = statistics.median(pt_cg_ts)
            pt_eg_us = statistics.median(pt_eg_ts)
            drift = {"pytorch_cgraph": _check_drift(f"{name}:pytorch_cgraph", pt_cg_meds)}

            bf_bytes = 2 * B * Hkv * Tkv * D * 2
            q_bytes = 2 * B * Hkv * Tkv * (D + 2)
            row: Dict[str, Any] = {"name": name, "B": B, "Hq": Hq, "Hkv": Hkv, "D": D, "Tkv": Tkv}
            for arm in ARMS:
                ts = a1[f"{arm}_trials_us"] + a2[f"{arm}_trials_us"]
                meds = [statistics.median(a1[f"{arm}_trials_us"]), statistics.median(a2[f"{arm}_trials_us"])]
                drift[arm] = _check_drift(f"{name}:alien_{arm}", meds)
                us = statistics.median(ts)
                sp, lo, hi = _within_run_trial_band(pt_cg_ts, ts)
                status, p_lo, p_hi = _classify(lo, hi, meds, pt_cg_meds)
                if status == "WIN":
                    wins[arm] += 1
                row[f"alien_{arm}_us"] = round(us, 2)
                row[f"alien_{arm}_gbs"] = round((bf_bytes if arm == "bf16" else q_bytes) / (us * 1e3), 2)
                if arm != "bf16":
                    row[f"alien_{arm}_cos"] = round(min(float(a1[f"{arm}_cos"]), float(a2[f"{arm}_cos"])), 5)
                    row[f"alien_{arm}_rel_l2"] = round(max(float(a1[f"{arm}_rel_l2"]), float(a2[f"{arm}_rel_l2"])), 5)
                row[f"speedup_{arm}_vs_pt_cgraph"] = round(sp, 3)
                row[f"{arm}_pass_speedup_lo"] = round(p_lo, 3)
                row[f"{arm}_pass_speedup_hi"] = round(p_hi, 3)
                row[f"{arm}_within_run_trial_band_lo"] = round(lo, 3)
                row[f"{arm}_within_run_trial_band_hi"] = round(hi, 3)
                row[f"{arm}_status"] = status
                row[f"alien_{arm}_trials_us"] = ts
                if base_maps:
                    b1, b2 = base_maps[0][name], base_maps[1][name]
                    base_ts = b1[f"{arm}_trials_us"] + b2[f"{arm}_trials_us"]
                    base_meds = [statistics.median(b1[f"{arm}_trials_us"]), statistics.median(b2[f"{arm}_trials_us"])]
                    drift[f"baseline_{arm}"] = _check_drift(f"{name}:baseline_{arm}", base_meds)
                    row[f"baseline_{arm}_us"] = round(statistics.median(base_ts), 2)
                    row[f"{arm}_speedup_vs_baseline"] = round(statistics.median(base_ts) / us, 3)
                    row[f"{arm}_vs_baseline_pass_speedup_lo"] = round(min(base_meds) / max(meds), 3)
                    row[f"{arm}_vs_baseline_pass_speedup_hi"] = round(max(base_meds) / min(meds), 3)
                    row[f"baseline_{arm}_trials_us"] = base_ts
            row["pytorch_sdpa_fa2_cgraph_us"] = round(pt_cg_us, 2)
            row["pytorch_sdpa_fa2_eager_us"] = round(pt_eg_us, 2)
            row["pytorch_bf16_gbs"] = round(bf_bytes / (pt_cg_us * 1e3), 1)
            eg_meds = [statistics.median(p1["eager_trials_us"]), statistics.median(p2["eager_trials_us"])]
            row["pytorch_sdpa_fa2_eager_pass_us"] = [round(x, 2) for x in eg_meds]
            eager_drift = round(max(eager_drift, _pass_drift(eg_meds)), 4)
            row["pt_cgraph_trials_us"] = pt_cg_ts
            row["pt_eager_trials_us"] = pt_eg_ts
            for key, val in drift.items():
                max_drift[key] = round(max(val, max_drift.get(key, 1.0)), 4)
            shapes_out.append(row)

        passes = "PT1 -> BASE1 -> ALN1 -> ALN2 -> BASE2 -> PT2" if base_docs else "PT1 -> ALN1 -> ALN2 -> PT2"
        meta: Dict[str, Any] = {
            "hardware_profile": "1x-a100-80gb",
            "gpu_model": "NVIDIA A100-SXM4-80GB",
            "device_identity": gpu_id,
            "sm_arch": sm_arch,
            "execution_mode": "100x_cudagraph_gpu_event_abba",
            "timing_protocol": (
                f"A-B-B-A ({passes}, {trials} trials/pass = {2 * trials} trials/side) "
                "pure GPU CUDA-event timing inside 100x-amortized static CUDA Graphs (last_batch_ms on Alien; "
                "torch.cuda.Event around CUDA Graph replay on official PyPI PyTorch 2.11.0+cu128 SDPA FLASH_ATTENTION); "
                "SM clocks warmed to >= 90% of maximum under load before every pass; non-constant FILL_RAND KV pools; "
                "explicit output zeroing before parity checks."
            ),
            "verdict_rule": (
                "WIN iff pass_speedup_lo (min(pt_pass)/max(aln_pass)) > 1.0 AND within_run_trial_band_lo > 1.0; "
                "ACTIVE_WIP iff pass_speedup_hi < 1.0 AND within_run_trial_band_hi < 1.0; else TIE. "
                "within_run_trial_band_{lo,hi} is a descriptive within-run trial dispersion band, NOT an across-pass 95% CI. "
                f"The run fails if the two pass medians of the PyTorch CUDA Graph arm or of any Alien arm differ by more "
                f"than {MAX_PASS_DRIFT}x. PyTorch eager is not gated."
            ),
            "max_pass_drift": max_drift,
            "pytorch_eager_note": (
                f"Eager timings are informational: they are host bound, their two passes differ by up to {eager_drift}x, "
                "they are not drift gated and no speedup is claimed from them."
            ),
            "pytorch_version": torch.__version__,
            "pytorch_backend": be1,
            "pytorch_note": (
                "Dense BF16 KV cache (2x larger KV footprint than Alien INT8/FP8-E4M3FN quantized KV cache); "
                "Alien BF16 vs PyTorch Dense BF16 SDPA is apples-to-apples dense BF16; Alien INT8/FP8 vs PyTorch "
                "Dense BF16 compares 2x-compressed quantized paged KV cache against dense BF16 FA2 SDPA."
            ),
            "tf32_enabled": False,
            "tf32_evidence": {
                "PT1": tf32_1,
                "PT2": tf32_2,
                "alien": "SET_TF32 0 acknowledged by the daemon; ALIEN_ML_TF32 removed from its environment; "
                         "the daemon has no TF32 readback",
            },
            "active_handles_end": 0,
            "torch_wheel": wheel_info,
            "source_sha256": source_sha,
            "binary_sha256": binary_sha,
            "cuda_libs_probe": probe_libs,
            "cuda_libs_pytorch_passes": pt_libs_passes,
            "cuda_libs_alien_passes": aln_libs_passes,
            "telemetry": telemetry,
        }
        if base_docs:
            meta["baseline"] = baseline_label
        summary: Dict[str, Any] = {
            "total_shapes": len(shapes_out),
            "alien_int8_wins_vs_pt_cgraph": wins["int8"],
            "alien_fp8_wins_vs_pt_cgraph": wins["fp8"],
            "alien_bf16_wins_vs_pt_cgraph": wins["bf16"],
        }
        for arm in ARMS:
            summary[f"peak_{arm}_bw_gbs"] = max(r[f"alien_{arm}_gbs"] for r in shapes_out)
            for tag, key in (("vs_pt_cgraph", f"speedup_{arm}_vs_pt_cgraph"),) + (
                    (("vs_baseline", f"{arm}_speedup_vs_baseline"),) if base_docs else ()):
                summary[f"{arm}_speedup_{tag}_min"] = min(r[key] for r in shapes_out)
                summary[f"{arm}_speedup_{tag}_max"] = max(r[key] for r in shapes_out)
        summary["min_int8_cos"] = min(r["alien_int8_cos"] for r in shapes_out)
        summary["min_fp8_cos"] = min(r["alien_fp8_cos"] for r in shapes_out)
        doc = {"benchmark_status": "certified_official_pytorch_cu128", "meta": meta, "summary": summary,
               "shapes": shapes_out}
        write_compact_json(str(out_json), doc)
        print(f"=== A100 KV-QUANT DECODE A-B-B-A SUMMARY (PyTorch {torch.__version__}, {be1}) ===")
        for key, val in summary.items():
            print(f"  {key}: {val}")
        print(f"  max pass drift: {max_drift}")
        print(f"[KVQ-CERT] Written {out_json}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=("pt_only", "run_full", "self_test"), default="pt_only")
    ap.add_argument("--bench-bin", default="")
    ap.add_argument("--rt-bin", default="ext/ml/build/alien-ml-rt")
    ap.add_argument("--trials", type=int, default=5)
    ap.add_argument("--out-json", default="")
    ap.add_argument("--baseline-rt-bin", default="", help="daemon built with the pre-change kernels")
    ap.add_argument("--baseline-label", default="", help="what the baseline daemon was built from")
    args = ap.parse_args()

    if args.mode == "self_test":
        _run_self_tests()
        return

    if args.mode == "run_full":
        if not args.bench_bin or not args.out_json:
            raise SystemExit("--mode run_full requires --bench-bin and --out-json")
        _run_full_abba(
            pathlib.Path(args.bench_bin), pathlib.Path(args.rt_bin), pathlib.Path(args.out_json), args.trials,
            pathlib.Path(args.baseline_rt_bin) if args.baseline_rt_bin else None, args.baseline_label,
        )
        return

    # Backward-compatible standalone PyTorch baseline mode
    wheel_ok, wheel_info = _verify_torch_wheel_preimport()
    import torch

    results, be_str, tf32_rb = _run_pt_pass(trials=args.trials)
    props = torch.cuda.get_device_properties(0)
    print(f"[PT-DENSE-BF16-SDPA] PyTorch {torch.__version__} Dense BF16 SDPA (backend={be_str}, CGraph + Eager) | GPU={props.name} sm_{props.major}{props.minor}")
    for entry in results:
        print(f"  {entry['name']:10s} (B={entry['B']}, Tkv={entry['Tkv']:5d}, {entry['backend']}): eager={entry['eager_us']:7.2f} us  cgraph={entry['cgraph_us']:7.2f} us  bf16_bw={entry['bf16_bw_gbs']:6.1f} GB/s")
    payload = {
        "framework": f"pytorch_dense_bf16_sdpa_{be_str}",
        "backend": be_str,
        "label": f"PyTorch {torch.__version__} Dense BF16 SDPA ({be_str}, CGraph + Eager)",
        "note": "Dense BF16 KV cache (2x larger KV footprint than Alien INT8/FP8-E4M3FN quantized KV cache)",
        "torch_version": torch.__version__,
        "torch_wheel_verified": wheel_ok,
        "torch_wheel": wheel_info,
        "tf32_readback": tf32_rb,
        "gpu": props.name,
        "shapes": results,
    }
    if args.out_json:
        write_compact_json(args.out_json, payload)
        print(f"[PT-SDPA] Written {args.out_json}")


if __name__ == "__main__":
    main()
